//! # forthlet-web — Forthlet's Forth in the browser
//!
//! A `cdylib` for `wasm32-unknown-unknown` with plain C-ABI exports and no
//! imports (after reva-fork's `components/web`; see forth/PROVENANCE.md).
//! `pages/forthlet-worker.js` drives it:
//!
//! ```text
//! fl_boot()            boot lib/kernel.img, then INCLUDE boot.fth   -> 0 ok
//! fl_input(len) -> p   a buffer for len input bytes; write them, then
//! fl_feed(len)         hand them to the VM
//! fl_run(budget)       run up to budget steps -> status (see below)
//! fl_output() -> p     take what was printed; its length is
//! fl_output_len()      ...this
//! fl_interrupt()       stop the running word, back to QUIT
//! fl_build()           the build stamp (host sha time) as output
//! ```
//!
//! Status: 0 halted (BYE), 1 needs input, 2 budget used up (call again),
//! 3 fatal fault (message in the output), 4 a `HOST` request waits: read
//! it with `fl_host_request`/`fl_host_request_len`, answer it through
//! `fl_answer_buf` and `fl_host_answer` (ior, length), then `fl_run`
//! again. The browser answers `net.get` with `fetch` (CORS applies) and
//! refuses the rest; see docs/host-calls.md.
//!
//! Files: `OPEN-FILE` sees files written in this session
//! (`CREATE-FILE` ... `CLOSE-FILE`, `SAVE-IMAGE`) first, then the embedded
//! `lib/` tree, as `INCLUDE` does. So `INCLUDE xcomp.fth` works, and so does reading back an
//! image the cross-compiler just wrote.

use std::cell::RefCell;

use forthlet_embedded::embedded;
use forthlet_vm::{Status, Vm};

/// The checked-in kernel image, embedded with the rest of `forth/lib/`.
pub const KERNEL_IMAGE: &str = "/forthlet/lib/kernel.img";

#[derive(Default)]
struct Session {
    vm: Option<Vm>,
    input: Vec<u8>,
    output: Vec<u8>,
    /// The output handed out by the last `fl_output`.
    taken: Vec<u8>,
    /// The answer bytes the page writes for `fl_host_answer`.
    answer: Vec<u8>,
    /// The request handed out by the last `fl_host_request`.
    taken_request: String,
}

thread_local! {
    static SESSION: RefCell<Session> = RefCell::new(Session::default());
}

/// `INCLUDE`'s and `OPEN-FILE`'s files: the embedded `lib/` tree (the VM
/// itself serves files written in the session).
fn resolve(name: &str) -> Option<Vec<u8>> {
    let name = name.trim_start_matches("./").trim_start_matches("lib/");
    embedded::lib_file(&format!("{}/{name}", embedded::LIB_ROOT)).map(<[u8]>::to_vec)
}

/// A booted VM with the boot layers queued (they load on the first run).
/// Host calls defer to the page: the browser answers `net.get` with
/// `fetch` and refuses the rest (docs/host-calls.md).
pub fn boot() -> Result<Vm, String> {
    let image = embedded::lib_file(KERNEL_IMAGE).ok_or("no embedded kernel image")?;
    let mut vm = Vm::default();
    vm.load_image(image).map_err(|e| e.to_string())?;
    vm.include = resolve;
    vm.defer_host = true;
    vm.feed(b"INCLUDE boot.fth\n");
    Ok(vm)
}

/// Run `vm` up to `budget` steps; keep what it wrote. Status as above.
pub fn run(vm: &mut Vm, budget: u32) -> (u32, Vec<u8>) {
    let status = vm.run(u64::from(budget.max(1)));
    // The page has no file system: written files live in the VM only.
    let _ = vm.take_written_files();
    let mut out = vm.take_output();
    let code = match status {
        Status::Halted => 0,
        Status::NeedInput => 1,
        Status::StepLimit => 2,
        Status::HostCall => 4,
        Status::Fault(f) => {
            out.extend_from_slice(format!("*** {f}\n").as_bytes());
            3
        }
    };
    (code, out)
}

#[unsafe(no_mangle)]
pub extern "C" fn fl_boot() -> u32 {
    SESSION.with(|s| {
        let mut s = s.borrow_mut();
        match boot() {
            Ok(mut vm) => {
                vm.prompt = true;
                s.vm = Some(vm);
                0
            }
            Err(e) => {
                s.output = format!("*** boot failed: {e}\n").into_bytes();
                1
            }
        }
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn fl_input(len: u32) -> *mut u8 {
    SESSION.with(|s| {
        let mut s = s.borrow_mut();
        s.input.resize(len as usize, 0);
        s.input.as_mut_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn fl_feed(len: u32) {
    SESSION.with(|s| {
        let s = &mut *s.borrow_mut();
        if let Some(vm) = s.vm.as_mut() {
            let n = (len as usize).min(s.input.len());
            vm.feed(&s.input[..n]);
        }
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn fl_run(budget: u32) -> u32 {
    SESSION.with(|s| {
        let s = &mut *s.borrow_mut();
        let Some(vm) = s.vm.as_mut() else {
            return 3;
        };
        let (code, out) = run(vm, budget);
        s.output.extend_from_slice(&out);
        code
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn fl_interrupt() {
    SESSION.with(|s| {
        if let Some(vm) = s.borrow_mut().vm.as_mut() {
            vm.interrupt();
        }
    });
}

/// The output since the last call, as a pointer valid until the next
/// export is called; `fl_output_len` gives its length.
#[unsafe(no_mangle)]
pub extern "C" fn fl_output() -> *const u8 {
    SESSION.with(|s| {
        let mut s = s.borrow_mut();
        let s = &mut *s;
        s.taken = std::mem::take(&mut s.output);
        s.taken.as_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn fl_output_len() -> u32 {
    SESSION.with(|s| s.borrow().taken.len() as u32)
}

/// Where and when this build was made, for the page's footer:
/// `host short-sha timestamp` (the facts `forthlet -V` reports).
pub fn build_stamp() -> String {
    use forthlet_version::version;
    format!(
        "{} {} {}",
        version::BUILD_HOST,
        version::BUILD_COMMIT,
        version::BUILD_TIMESTAMP
    )
}

/// The build stamp as output (read it with `fl_output`/`fl_output_len`).
#[unsafe(no_mangle)]
pub extern "C" fn fl_build() {
    SESSION.with(|s| s.borrow_mut().output = build_stamp().into_bytes());
}

/// The parked `HOST` request (see status 4), as a pointer valid until the
/// next export is called; `fl_host_request_len` gives its length. Empty
/// when nothing waits.
#[unsafe(no_mangle)]
pub extern "C" fn fl_host_request() -> *const u8 {
    SESSION.with(|s| {
        let mut s = s.borrow_mut();
        s.taken_request = s.vm.as_mut().and_then(Vm::take_host_request).unwrap_or_default();
        s.taken_request.as_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn fl_host_request_len() -> u32 {
    SESSION.with(|s| s.borrow().taken_request.len() as u32)
}

/// A buffer for `len` answer bytes; write them, then `fl_host_answer`.
#[unsafe(no_mangle)]
pub extern "C" fn fl_answer_buf(len: u32) -> *mut u8 {
    SESSION.with(|s| {
        let mut s = s.borrow_mut();
        s.answer.resize(len as usize, 0);
        s.answer.as_mut_ptr()
    })
}

/// Answer the parked `HOST` request with `ior` and the `len` bytes at the
/// answer buffer, then `fl_run` again.
#[unsafe(no_mangle)]
pub extern "C" fn fl_host_answer(ior: u32, len: u32) {
    SESSION.with(|s| {
        let s = &mut *s.borrow_mut();
        if let Some(vm) = s.vm.as_mut() {
            let n = (len as usize).min(s.answer.len());
            vm.answer_host(ior, s.answer[..n].to_vec());
        }
    });
}
