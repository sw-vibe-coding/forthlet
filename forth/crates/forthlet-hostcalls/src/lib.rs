//! Answers to `HOST` requests (docs/host-calls.md), shared by every
//! native front end: the web (`net.get`, through ureq), directories
//! (`fs.dir`), commands (`proc.run`, through the shell) and the
//! environment (`env.get`).
//!
//! Inline Forth is trusted code, and a `.flt` file can hold it, so
//! nothing is granted by default: the CLI's `--allow net,fs,exec,env`
//! (or `all`) grants capabilities, and the desktop app grants them
//! through its permission prompt. `fs` also covers writing files: the
//! front end puts files written by Forth on disk only when `fs` is
//! granted.

use forthlet_vm::{HostFn, HOST_DENIED, HOST_FAILED, HOST_OK, HOST_UNSUPPORTED};
use std::io::Read;
use std::sync::Arc;
use std::time::{Duration, Instant};

/// How long `proc.run` lets a command run.
pub const RUN_LIMIT: Duration = Duration::from_secs(30);

/// The capabilities granted with `--allow`.
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub struct Caps {
    pub net: bool,
    pub fs: bool,
    pub exec: bool,
    pub env: bool,
}

impl Caps {
    /// Grant the capabilities in a comma-separated list (`net,fs`, `all`).
    pub fn allow(&mut self, list: &str) -> Result<(), String> {
        for c in list.split(',').map(str::trim).filter(|c| !c.is_empty()) {
            match c {
                "net" => self.net = true,
                "fs" => self.fs = true,
                "exec" => self.exec = true,
                "env" => self.env = true,
                "all" => *self = Caps { net: true, fs: true, exec: true, env: true },
                _ => return Err(format!("--allow: unknown capability {c} (net, fs, exec, env, all)")),
            }
        }
        Ok(())
    }

    /// Has a capability been granted? (the desktop checks before prompting)
    pub fn has(&self, cap: &str) -> bool {
        match cap {
            "net" => self.net,
            "fs" => self.fs,
            "exec" => self.exec,
            "env" => self.env,
            _ => false,
        }
    }
}

/// The VM's `HOST` hook for these capabilities.
pub fn host_fn(caps: Caps) -> HostFn {
    HostFn(Arc::new(move |req: &str| answer(&caps, req)))
}

fn fail(msg: impl std::fmt::Display) -> (u32, Vec<u8>) {
    (HOST_FAILED, msg.to_string().into_bytes())
}

/// Answer one request line: `service argument`.
pub fn answer(caps: &Caps, req: &str) -> (u32, Vec<u8>) {
    let (service, arg) = req.split_once(' ').unwrap_or((req, ""));
    let cap = match service {
        "net.get" => "net",
        "fs.dir" => "fs",
        "proc.run" => "exec",
        "env.get" => "env",
        _ => return (HOST_UNSUPPORTED, format!("no host service {service}").into_bytes()),
    };
    if !caps.has(cap) {
        return (
            HOST_DENIED,
            format!("host call {service} not allowed: start forthlet with --allow {cap}").into_bytes(),
        );
    }
    match service {
        "net.get" => net_get(arg),
        "fs.dir" => fs_dir(arg),
        "proc.run" => proc_run(arg, RUN_LIMIT),
        _ => match std::env::var(arg) {
            Ok(v) => (HOST_OK, v.into_bytes()),
            Err(e) => fail(format!("{arg}: {e}")),
        },
    }
}

fn net_get(url: &str) -> (u32, Vec<u8>) {
    // TLS through rustls with ring (pure Rust; ureq's default would pull
    // in aws-lc-rs, which needs a C toolchain). rustls marks the ring
    // provider deprecated (no post-quantum key exchange); it still does
    // TLS 1.2 and 1.3. Installing twice is harmless.
    #[allow(deprecated)]
    let _ = rustls::crypto::ring::default_provider().install_default();
    match ureq::get(url).call() {
        Ok(mut r) => match r.body_mut().read_to_vec() {
            Ok(body) => (HOST_OK, body),
            Err(e) => fail(format!("{url}: {e}")),
        },
        Err(e) => fail(format!("{url}: {e}")),
    }
}

/// The names in a directory, sorted, one per line; directories end in /.
fn fs_dir(path: &str) -> (u32, Vec<u8>) {
    let path = if path.is_empty() { "." } else { path };
    let entries = match std::fs::read_dir(path) {
        Ok(e) => e,
        Err(e) => return fail(format!("{path}: {e}")),
    };
    let mut names: Vec<String> = entries
        .flatten()
        .map(|e| {
            let mut n = e.file_name().to_string_lossy().into_owned();
            if e.file_type().is_ok_and(|t| t.is_dir()) {
                n.push('/');
            }
            n
        })
        .collect();
    names.sort();
    (HOST_OK, names.iter().map(|n| format!("{n}\n")).collect::<String>().into_bytes())
}

/// Run a command line through the shell. The reply is the exit status on
/// its own line (-1 if there is none: killed, or over the time limit),
/// then stdout, then stderr.
fn proc_run(cmd: &str, limit: Duration) -> (u32, Vec<u8>) {
    let mut c = if cfg!(windows) {
        let mut c = std::process::Command::new("cmd");
        c.args(["/C", cmd]);
        c
    } else {
        let mut c = std::process::Command::new("sh");
        c.args(["-c", cmd]);
        c
    };
    c.stdin(std::process::Stdio::null())
        .stdout(std::process::Stdio::piped())
        .stderr(std::process::Stdio::piped());
    let mut child = match c.spawn() {
        Ok(ch) => ch,
        Err(e) => return fail(format!("{cmd}: {e}")),
    };
    let reader = |p: Option<Box<dyn Read + Send>>| {
        std::thread::spawn(move || {
            let mut v = Vec::new();
            if let Some(mut p) = p {
                let _ = p.read_to_end(&mut v);
            }
            v
        })
    };
    let out = reader(child.stdout.take().map(|p| Box::new(p) as Box<dyn Read + Send>));
    let err = reader(child.stderr.take().map(|p| Box::new(p) as Box<dyn Read + Send>));
    let start = Instant::now();
    let (status, note) = loop {
        match child.try_wait() {
            Ok(Some(s)) => break (s.code().unwrap_or(-1), String::new()),
            Ok(None) if start.elapsed() >= limit => {
                let _ = child.kill();
                let _ = child.wait();
                break (-1, format!("{cmd}: stopped after {} s\n", limit.as_secs()));
            }
            Ok(None) => std::thread::sleep(Duration::from_millis(5)),
            Err(e) => return fail(format!("{cmd}: {e}")),
        }
    };
    let mut reply = format!("{status}\n").into_bytes();
    reply.extend(out.join().unwrap_or_default());
    reply.extend(err.join().unwrap_or_default());
    reply.extend(note.into_bytes());
    (HOST_OK, reply)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn all() -> Caps {
        let mut c = Caps::default();
        c.allow("all").unwrap();
        c
    }

    #[test]
    fn nothing_is_granted_by_default() {
        let none = Caps::default();
        for (req, cap) in [("net.get http://x", "net"), ("fs.dir .", "fs"), ("proc.run true", "exec"), ("env.get HOME", "env")] {
            let (ior, msg) = answer(&none, req);
            assert_eq!(ior, HOST_DENIED, "{req}");
            assert!(String::from_utf8(msg).unwrap().ends_with(&format!("--allow {cap}")));
        }
        assert_eq!(answer(&all(), "frob x").0, HOST_UNSUPPORTED);
    }

    #[test]
    fn allow_lists() {
        let mut c = Caps::default();
        c.allow("net, fs").unwrap();
        assert_eq!(c, Caps { net: true, fs: true, exec: false, env: false });
        assert!(c.allow("disk").is_err());
    }

    #[test]
    fn dir_lists_sorted_names() {
        let dir = std::env::temp_dir().join(format!("forthlet-dir-{}", std::process::id()));
        std::fs::create_dir_all(dir.join("sub")).unwrap();
        std::fs::write(dir.join("b.flt"), "").unwrap();
        std::fs::write(dir.join("a.flt"), "").unwrap();
        let (ior, out) = answer(&all(), &format!("fs.dir {}", dir.display()));
        assert_eq!((ior, String::from_utf8(out).unwrap().as_str()), (HOST_OK, "a.flt\nb.flt\nsub/\n"));
        assert_eq!(answer(&all(), "fs.dir /no/such/dir").0, HOST_FAILED);
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn run_gives_status_then_output() {
        if cfg!(windows) {
            return;
        }
        let (ior, out) = answer(&all(), "proc.run echo hi; echo oops >&2; exit 3");
        assert_eq!((ior, String::from_utf8(out).unwrap().as_str()), (HOST_OK, "3\nhi\noops\n"));
        let (_, out) = proc_run("sleep 5", Duration::from_millis(100));
        assert!(String::from_utf8(out).unwrap().starts_with("-1\n"));
    }

    #[test]
    fn net_get_reads_a_page() {
        // A one-shot HTTP server on a free local port: no network needed.
        let l = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
        let port = l.local_addr().unwrap().port();
        let server = std::thread::spawn(move || {
            use std::io::Write;
            let (mut s, _) = l.accept().unwrap();
            let mut buf = [0u8; 1024];
            let _ = std::io::Read::read(&mut s, &mut buf);
            let body = "line 1\nline 2\n";
            write!(s, "HTTP/1.1 200 OK\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{body}", body.len()).unwrap();
        });
        let (ior, body) = answer(&all(), &format!("net.get http://127.0.0.1:{port}/"));
        server.join().unwrap();
        assert_eq!((ior, body.as_slice()), (HOST_OK, b"line 1\nline 2\n".as_slice()));
    }

    #[test]
    fn env_and_bad_urls() {
        // SAFETY: tests in this module do not read FORTHLET_TEST_VAR elsewhere.
        unsafe { std::env::set_var("FORTHLET_TEST_VAR", "yes") };
        assert_eq!(answer(&all(), "env.get FORTHLET_TEST_VAR"), (HOST_OK, b"yes".to_vec()));
        assert_eq!(answer(&all(), "env.get FORTHLET_NO_SUCH_VAR").0, HOST_FAILED);
        assert_eq!(answer(&all(), "net.get not a url").0, HOST_FAILED);
    }
}
