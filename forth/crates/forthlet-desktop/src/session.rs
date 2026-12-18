//! The desktop session: the VM the Tauri commands drive. The same shape
//! as the browser's Web Worker (run in slices, feed lines when Forth
//! needs input) and the CLI's host calls (forthlet-hostcalls) behind the
//! app's permission prompt: a `HOST` request parks (`defer_host`), the
//! page asks the user, and the answer completes the primitive.
//!
//! Headless tests live here, so the app's logic is testable without a
//! webview; `main.rs` wires these methods to Tauri commands.

use forthlet_embedded::embedded;
use forthlet_hostcalls::{answer, Caps};
use forthlet_vm::{Status, Vm};

/// The checked-in kernel image, built by `scripts/build-kernel.sh`.
const KERNEL_IMAGE: &str = "/forthlet/lib/kernel.img";

/// What [`Session::run`] reports, as the page's transport expects:
/// 0 halted, 1 needs input, 2 budget used up, 3 fault, 4 a host call
/// waits (see [`Session::host_request`]).
pub type RunCode = u32;

pub struct Session {
    vm: Vm,
    caps: Caps,
}

impl Session {
    /// A fresh system: kernel image booted, boot layers queued (they load
    /// on the first run), host calls parked for the permission prompt.
    pub fn boot() -> Result<Self, String> {
        let image = embedded::lib_file(KERNEL_IMAGE).ok_or("no embedded kernel image")?;
        let mut vm = Vm::default();
        vm.load_image(image).map_err(|e| e.to_string())?;
        vm.include = resolve;
        vm.prompt = true;
        vm.defer_host = true;
        vm.feed(b"INCLUDE boot.fth\n");
        Ok(Self { vm, caps: Caps::default() })
    }

    /// Run up to `budget` steps; returns the code and what Forth printed.
    /// Files Forth wrote go to disk only when `fs` is granted.
    pub fn run(&mut self, budget: u32) -> (RunCode, String) {
        let status = self.vm.run(u64::from(budget.max(1)));
        let mut out = String::from_utf8_lossy(&self.vm.take_output()).into_owned();
        for (name, data) in self.vm.take_written_files() {
            if !self.caps.fs {
                out.push_str(&format!("not writing {name}: fs is not granted (allow it when Forthlet asks)\n"));
            } else if let Err(e) = std::fs::write(&name, &data) {
                out.push_str(&format!("{name}: {e}\n"));
            }
        }
        let code = match status {
            Status::Halted => 0,
            Status::NeedInput => 1,
            Status::StepLimit => 2,
            Status::HostCall => 4,
            Status::Fault(f) => {
                out.push_str(&format!("*** {f}\n"));
                3
            }
        };
        (code, out)
    }

    /// Hand Forth a line (with its newline).
    pub fn feed(&mut self, text: &str) {
        self.vm.feed(text.as_bytes());
    }

    /// Stop the running word, back to `QUIT`.
    pub fn interrupt(&mut self) {
        self.vm.interrupt();
    }

    /// The parked `HOST` request (empty when nothing waits).
    pub fn host_request(&mut self) -> String {
        self.vm.take_host_request().unwrap_or_default()
    }

    /// Answer the parked `HOST` request; then run again.
    pub fn host_answer(&mut self, ior: u32, reply: &str) {
        self.vm.answer_host(ior, reply.as_bytes().to_vec());
    }

    /// Has a capability been granted yet?
    pub fn allows(&self, cap: &str) -> bool {
        self.caps.has(cap)
    }

    /// Grant a capability for this session (the prompt's Allow).
    pub fn grant(&mut self, cap: &str) -> Result<(), String> {
        self.caps.allow(cap)
    }

    /// Answer a parked request with the shared host calls: a declined
    /// capability is a denial, the rest is `forthlet-hostcalls`' `answer`.
    pub fn host_do(&mut self, request: &str) -> (u32, String) {
        let (service, _) = request.split_once(' ').unwrap_or((request, ""));
        let cap = match service {
            "net.get" => "net",
            "fs.dir" => "fs",
            "proc.run" => "exec",
            "env.get" => "env",
            _ => return (forthlet_vm::HOST_UNSUPPORTED, format!("no host service {service}")),
        };
        if !self.caps.has(cap) {
            return (
                forthlet_vm::HOST_DENIED,
                format!("host call {service} not allowed: it was not granted in the permission prompt"),
            );
        }
        let (ior, reply) = answer(&self.caps, request);
        (ior, String::from_utf8_lossy(&reply).into_owned())
    }
}

/// `INCLUDE`'s files: the embedded `forth/lib/` tree first, then the
/// file system (as the CLI resolves them).
fn resolve(name: &str) -> Option<Vec<u8>> {
    let embedded_path = format!("{}/{name}", embedded::LIB_ROOT);
    embedded::lib_file(&embedded_path)
        .map(<[u8]>::to_vec)
        .or_else(|| std::fs::read(name).ok())
}

/// Run to [`Status::NeedInput`] (the session's ready), in slices.
#[cfg(test)]
fn to_ready(s: &mut Session) {
    loop {
        let (code, _) = s.run(1_000_000);
        if code != 2 {
            break;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn ready() -> Session {
        let mut s = Session::boot().expect("boot");
        to_ready(&mut s);
        s
    }

    /// Run until Forth needs input again; what it printed.
    fn line(s: &mut Session, text: &str) -> String {
        s.feed(&format!("{text}\n"));
        let mut out = String::new();
        loop {
            let (code, more) = s.run(1_000_000);
            out.push_str(&more);
            if code == 1 {
                break out;
            }
            assert_eq!(code, 2, "the session must stay live");
        }
    }

    #[test]
    fn boots_and_runs_a_word() {
        let mut s = ready();
        assert_eq!(line(&mut s, "2 3 + ."), "5  ok\n");
    }

    #[test]
    fn host_call_parks_until_granted_and_answered() {
        let mut s = ready();
        s.feed(": B HERE @ 200 + ; : Q WORD DUP 1 + SWAP C@ B 64 HOST ; Q net.get . B SWAP TYPE\n");

        // The request parks: nothing is granted yet, so the prompt asks.
        let (code, _) = s.run(1_000_000);
        assert_eq!(code, 4);
        let req = s.host_request();
        assert_eq!(req, "net.get");
        assert!(!s.allows("net"));

        // A declined capability is a denial; the reply still lands and
        // Forth sees HOST_DENIED.
        let (ior, msg) = s.host_do(&req);
        assert_eq!(ior, forthlet_vm::HOST_DENIED);
        assert!(msg.contains("not granted in the permission prompt"), "{msg}");
        s.host_answer(ior, &msg);
        let out = line(&mut s, "");
        assert!(out.contains("2 host call net.get not allowed"), "{out}");

        // Granted, an fs.dir answers through the shared host calls.
        let dir = std::env::temp_dir().join(format!("forthlet-desktop-{}", std::process::id()));
        std::fs::create_dir_all(dir.join("sub")).unwrap();
        std::fs::write(dir.join("a.flt"), "").unwrap();
        assert!(s.grant("fs").is_ok());
        let (ior, names) = s.host_do(&format!("fs.dir {}", dir.display()));
        assert_eq!(ior, forthlet_vm::HOST_OK);
        assert_eq!(names, "a.flt\nsub/\n");
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn interrupt_returns_to_ready() {
        let mut s = ready();
        s.feed("2 3 + .\n");
        let (code, out) = s.run(1_000_000);
        assert_eq!(code, 1);
        assert!(out.contains('5'), "{out}");
        s.feed(": INFINITE begin 0 until ; INFINITE\n");
        let _ = s.run(1_000);
        s.interrupt();
        let (code, out) = s.run(1_000_000);
        assert_eq!(code, 1);
        assert!(out.contains("interrupted"), "{out}");
    }
}
