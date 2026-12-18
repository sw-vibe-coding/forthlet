//! Forthlet's Forth VM.
//!
//! COR24-inspired register model (see `docs/new-forth-design.md` §3):
//! `ip`, `w`, `dsp`, `rsp` over one flat byte memory. Cells are 32 bits,
//! little-endian and may be unaligned (dictionary headers are packed, as
//! in sw-cor24-forth). Code is token threaded: a code field holds a
//! primitive number or [`DOCOL`], and threaded code is a list of
//! execution tokens (code-field addresses).
//!
//! The data stack lives in memory and holds every item, so `SP@` / `SP!`
//! work as the sw-cor24-forth layers expect: `SP@` is the address of the
//! top item. The return stack does the same with `RP@`.
//!
//! Hosts drive the VM in slices: push input with [`Vm::feed`], call
//! [`Vm::run`] with a step budget, take output with [`Vm::take_output`].

mod files;
mod image;
mod kernel;
mod prims;

pub use files::{FAM_RO, FAM_RW, FAM_WO, IOR_FAIL};
pub use image::{IMAGE_MAGIC, ImageError};
pub use kernel::Kernel;
pub use prims::{PRIMS, Prim};

use std::collections::VecDeque;
use std::fmt;

/// Bytes per cell.
pub const CELL: u32 = 4;

/// Default memory size in bytes.
pub const DEFAULT_MEMORY: usize = 1 << 20;

/// Code-field token of a colon definition.
pub const DOCOL: u32 = 0x8000_0000;

/// System variables (their addresses are what `HERE`, `LATEST`, `STATE`
/// and `BASE` push).
pub const VAR_HERE: u32 = 0x10;
pub const VAR_LATEST: u32 = 0x14;
pub const VAR_STATE: u32 = 0x18;
pub const VAR_BASE: u32 = 0x1C;
/// The counted string `WORD` returns.
pub const WORD_BUFFER: u32 = 0x40;
/// Where the dictionary starts.
pub const DICT_START: u32 = 0x400;

/// Header flag: `IMMEDIATE`.
pub const F_IMMEDIATE: u8 = 0x80;
/// Header flag: hidden from `FIND` (set while a definition is compiled).
pub const F_HIDDEN: u8 = 0x40;
/// Mask of the name length in a header's length byte.
pub const LEN_MASK: u8 = 0x3F;

/// Data stack size in bytes; the return stack gets the same.
pub const STACK_BYTES: u32 = 0x4000;

/// Why [`Vm::run`] returned.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Status {
    /// `BYE`, or end of input reached by the outer interpreter.
    Halted,
    /// `KEY` or `WORD` needs input; [`Vm::feed`] more or [`Vm::close_input`].
    NeedInput,
    /// The step budget given to [`Vm::run`] is used up.
    StepLimit,
    /// A `HOST` request is waiting: take it with [`Vm::take_host_request`],
    /// answer it with [`Vm::answer_host`], then [`Vm::run`] again. Only
    /// with [`Vm::defer_host`] set.
    HostCall,
    /// A fault with no outer interpreter to recover in.
    Fault(Fault),
}

/// Something a primitive cannot do.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Fault {
    StackUnderflow,
    StackOverflow,
    ReturnStackUnderflow,
    ReturnStackOverflow,
    BadAddress(u32),
    DivideByZero,
    /// A code field holds neither a primitive nor `DOCOL`.
    BadToken {
        xt: u32,
        token: u32,
    },
    /// A defining word found no name in the input.
    MissingName,
    /// `[']` named a word that does not exist.
    Undefined(String),
    /// `(ABORT)` ( c-addr u -- ): stop with this message.
    Abort(String),
    /// `INCLUDE` could not find the file.
    NoFile(String),
}

impl fmt::Display for Fault {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Fault::StackUnderflow => write!(f, "stack underflow"),
            Fault::StackOverflow => write!(f, "stack overflow"),
            Fault::ReturnStackUnderflow => write!(f, "return stack underflow"),
            Fault::ReturnStackOverflow => write!(f, "return stack overflow"),
            Fault::BadAddress(a) => write!(f, "bad address {a:#x}"),
            Fault::DivideByZero => write!(f, "division by zero"),
            Fault::BadToken { xt, token } => {
                write!(f, "not executable: xt {xt:#x} holds {token:#x}")
            }
            Fault::MissingName => write!(f, "missing name"),
            Fault::Undefined(w) => write!(f, "{w} ?"),
            Fault::Abort(m) => write!(f, "{m}"),
            Fault::NoFile(n) => write!(f, "INCLUDE: cannot open {n}"),
        }
    }
}

/// How a primitive stops short.
#[derive(Debug, Clone, PartialEq, Eq)]
pub(crate) enum Trap {
    /// Needs input: undo this step and wait.
    Block,
    /// A deferred `HOST` request: the step is half done (its arguments
    /// are in `pending_host`) and [`Vm::answer_host`] finishes it.
    HostCall,
    /// `BYE` or end of input.
    Halt,
    Fault(Fault),
}

impl From<Fault> for Trap {
    fn from(f: Fault) -> Self {
        Trap::Fault(f)
    }
}

pub(crate) type R<T = ()> = Result<T, Trap>;

/// `HOST ( req u buf max -- n ior )`: the host answers a request line
/// (`net.get URL`, `fs.dir PATH`, ...) with an ior and reply bytes.
/// The host's answer to one request: an ior and the reply bytes.
pub type HostAnswer = (u32, Vec<u8>);

/// A `HOST` request parked between [`Vm::run`] and [`Vm::answer_host`]:
/// the request line, and where its reply goes (buffer address, capacity).
#[derive(Debug, Clone, PartialEq, Eq)]
pub(crate) struct PendingHost {
    req: String,
    buf: u32,
    max: u32,
}

#[derive(Clone)]
pub struct HostFn(pub std::sync::Arc<dyn Fn(&str) -> HostAnswer + Send + Sync>);

impl std::fmt::Debug for HostFn {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str("HostFn")
    }
}

/// `HOST` iors: it worked; it failed (the reply is the message); the
/// host refused (a capability not granted); no such service here; the
/// reply was cut to the buffer.
pub const HOST_OK: u32 = 0;
pub const HOST_FAILED: u32 = 1;
pub const HOST_DENIED: u32 = 2;
pub const HOST_UNSUPPORTED: u32 = 3;
pub const HOST_TRUNCATED: u32 = 4;

/// The machine.
#[derive(Debug, Clone)]
pub struct Vm {
    /// Flat byte memory; every address Forth sees is an offset into it.
    pub mem: Vec<u8>,
    /// Instruction pointer: next cell of threaded code.
    pub ip: u32,
    /// Execution token being executed.
    pub w: u32,
    /// Data stack pointer: address of the top item (`s0` when empty).
    pub dsp: u32,
    /// Return stack pointer: address of the top item (`r0` when empty).
    pub rsp: u32,
    /// Empty data stack.
    pub s0: u32,
    /// Empty return stack.
    pub r0: u32,
    /// Steps executed so far.
    pub steps: u64,
    /// The exit status `HALT ( code -- )` gave (0 after `BYE`).
    pub exit_code: i32,
    /// Print ` ok` after each interpreted line.
    pub prompt: bool,
    input: VecDeque<u8>,
    input_closed: bool,
    output: Vec<u8>,
    /// `EOL!` was called: the next `WORD` returns an empty token.
    eol: bool,
    /// The last `WORD` found a token (the line is not finished).
    more: bool,
    /// Where `QUIT` restarts after a fault, once a kernel is built.
    quit_body: Option<u32>,
    /// How `INCLUDE` finds a file's text (set by the host).
    pub include: fn(&str) -> Option<Vec<u8>>,
    /// How `HOST` asks the host program (set by the host; `None`: every
    /// request gets [`HOST_UNSUPPORTED`]). See docs/host-calls.md.
    pub host: Option<HostFn>,
    /// Park `HOST` requests instead of answering them: [`Vm::run`] returns
    /// [`Status::HostCall`], the driver takes the request with
    /// [`Vm::take_host_request`], answers it with [`Vm::answer_host`], and
    /// runs again. For front ends whose answers are async (a browser
    /// `fetch`, a permission prompt). See docs/host-calls.md.
    pub defer_host: bool,
    /// The request parked by [`Vm::defer_host`], until its answer.
    pending_host: Option<PendingHost>,
    /// Open files (`fileid` is index + 1).
    files: Vec<Option<files::OpenFile>>,
    /// Files written and closed, for the host to store.
    written: Vec<(String, Vec<u8>)>,
    /// How many bytes at the front of `input` came from `INCLUDE`.
    included: usize,
    /// The last newline read was an included file's.
    line_included: bool,
    /// Every file written this session, by name, for `OPEN-FILE`.
    saved: std::collections::BTreeMap<String, Vec<u8>>,
    /// Execution tokens the compiler needs.
    pub(crate) xt_lit: u32,
    pub(crate) xt_exit: u32,
}

impl Default for Vm {
    fn default() -> Self {
        Self::new(DEFAULT_MEMORY)
    }
}

impl Vm {
    /// A machine with `size` bytes of memory and no dictionary. The
    /// return stack sits at the top of memory, the data stack below it.
    pub fn new(size: usize) -> Self {
        let r0 = size as u32;
        let s0 = r0 - STACK_BYTES;
        let mut vm = Self {
            mem: vec![0; size],
            ip: 0,
            w: 0,
            dsp: s0,
            rsp: r0,
            s0,
            r0,
            steps: 0,
            exit_code: 0,
            prompt: false,
            input: VecDeque::new(),
            input_closed: false,
            output: Vec::new(),
            eol: false,
            more: false,
            quit_body: None,
            include: |_| None,
            host: None,
            defer_host: false,
            pending_host: None,
            files: Vec::new(),
            written: Vec::new(),
            saved: Default::default(),
            included: 0,
            line_included: false,
            xt_lit: 0,
            xt_exit: 0,
        };
        vm.mem_init();
        vm
    }

    fn mem_init(&mut self) {
        let _ = self.store(VAR_HERE, DICT_START);
        let _ = self.store(VAR_LATEST, 0);
        let _ = self.store(VAR_STATE, 0);
        let _ = self.store(VAR_BASE, 10);
    }

    // ---- memory -------------------------------------------------------

    fn range(&self, a: u32, n: u32) -> Result<std::ops::Range<usize>, Fault> {
        let end = a.checked_add(n).ok_or(Fault::BadAddress(a))?;
        if end as usize > self.mem.len() {
            return Err(Fault::BadAddress(a));
        }
        Ok(a as usize..end as usize)
    }

    /// The cell at `a`.
    pub fn fetch(&self, a: u32) -> Result<u32, Fault> {
        let r = self.range(a, CELL)?;
        Ok(u32::from_le_bytes(self.mem[r].try_into().unwrap()))
    }

    /// Store a cell at `a`.
    pub fn store(&mut self, a: u32, v: u32) -> Result<(), Fault> {
        let r = self.range(a, CELL)?;
        self.mem[r].copy_from_slice(&v.to_le_bytes());
        Ok(())
    }

    /// The byte at `a`.
    pub fn cfetch(&self, a: u32) -> Result<u8, Fault> {
        let r = self.range(a, 1)?;
        Ok(self.mem[r.start])
    }

    /// Store a byte at `a`.
    pub fn cstore(&mut self, a: u32, v: u8) -> Result<(), Fault> {
        let r = self.range(a, 1)?;
        self.mem[r.start] = v;
        Ok(())
    }

    /// `n` bytes at `a`.
    pub fn bytes(&self, a: u32, n: u32) -> Result<&[u8], Fault> {
        let r = self.range(a, n)?;
        Ok(&self.mem[r])
    }

    /// The dictionary pointer.
    pub fn here(&self) -> u32 {
        self.fetch(VAR_HERE).unwrap_or(0)
    }

    /// Compile a cell at `HERE` (`,`).
    pub fn comma(&mut self, v: u32) -> Result<(), Fault> {
        let h = self.here();
        self.store(h, v)?;
        self.store(VAR_HERE, h + CELL)
    }

    /// Compile a byte at `HERE` (`C,`).
    pub fn ccomma(&mut self, v: u8) -> Result<(), Fault> {
        let h = self.here();
        self.cstore(h, v)?;
        self.store(VAR_HERE, h + 1)
    }

    /// `STATE` is compiling.
    pub fn compiling(&self) -> bool {
        self.fetch(VAR_STATE).unwrap_or(0) != 0
    }

    // ---- stacks (reva-fork's Machine names: upsh, upop, nos, rpush, rpop)

    /// Push on the data stack.
    pub fn upsh(&mut self, v: u32) -> Result<(), Fault> {
        if self.dsp <= self.s0 - STACK_BYTES {
            return Err(Fault::StackOverflow);
        }
        self.dsp -= CELL;
        self.store(self.dsp, v)
    }

    /// Pop the data stack.
    pub fn upop(&mut self) -> Result<u32, Fault> {
        if self.dsp >= self.s0 {
            return Err(Fault::StackUnderflow);
        }
        let v = self.fetch(self.dsp)?;
        self.dsp += CELL;
        Ok(v)
    }

    /// Pop as a signed number.
    pub fn ipop(&mut self) -> Result<i32, Fault> {
        self.upop().map(|v| v as i32)
    }

    /// The `n`th item (0 = top) without popping.
    pub fn pick(&self, n: u32) -> Result<u32, Fault> {
        let a = self.dsp + n * CELL;
        if a >= self.s0 {
            return Err(Fault::StackUnderflow);
        }
        self.fetch(a)
    }

    /// Number of items on the data stack.
    pub fn depth(&self) -> u32 {
        self.s0.saturating_sub(self.dsp) / CELL
    }

    /// The data stack, bottom first.
    pub fn stack(&self) -> Vec<i32> {
        (0..self.depth())
            .rev()
            .map(|i| self.pick(i).unwrap_or(0) as i32)
            .collect()
    }

    /// Push on the return stack.
    pub fn rpush(&mut self, v: u32) -> Result<(), Fault> {
        if self.rsp <= self.r0 - STACK_BYTES {
            return Err(Fault::ReturnStackOverflow);
        }
        self.rsp -= CELL;
        self.store(self.rsp, v)
    }

    /// Pop the return stack.
    pub fn rpop(&mut self) -> Result<u32, Fault> {
        if self.rsp >= self.r0 {
            return Err(Fault::ReturnStackUnderflow);
        }
        let v = self.fetch(self.rsp)?;
        self.rsp += CELL;
        Ok(v)
    }

    // ---- input and output ----------------------------------------------

    /// Append input bytes.
    pub fn feed(&mut self, bytes: &[u8]) {
        self.input.extend(bytes);
    }

    /// No more input will come: at its end, the outer interpreter halts.
    pub fn close_input(&mut self) {
        self.input_closed = true;
    }

    /// Take everything printed so far.
    pub fn take_output(&mut self) -> Vec<u8> {
        std::mem::take(&mut self.output)
    }

    pub(crate) fn emit(&mut self, b: u8) {
        self.output.push(b);
    }

    pub(crate) fn print(&mut self, s: &str) {
        self.output.extend_from_slice(s.as_bytes());
    }

    /// Next input byte, or block / halt at the end.
    pub(crate) fn key(&mut self) -> R<u8> {
        match self.pop_input() {
            Some(b) => Ok(b),
            None if self.input_closed => Err(Trap::Halt),
            None => Err(Trap::Block),
        }
    }

    /// Take one input byte, keeping count of the bytes that came from
    /// `INCLUDE` (see [`Vm::push_front_input`]).
    fn pop_input(&mut self) -> Option<u8> {
        let b = self.input.pop_front()?;
        if b == b'\n' {
            self.line_included = self.included > 0;
        }
        self.included = self.included.saturating_sub(1);
        Some(b)
    }

    /// Whether the line that just ended came from an `INCLUDE`d file (then
    /// `(OK)` prints no prompt).
    pub(crate) fn line_was_included(&self) -> bool {
        self.line_included
    }

    /// Put `text` in front of the remaining input, so it is read next.
    pub fn push_front_input(&mut self, text: &[u8]) {
        self.included += text.len();
        for b in text.iter().rev() {
            self.input.push_front(*b);
        }
    }

    /// Skip the rest of the current line.
    fn skip_line(&mut self) {
        while let Some(b) = self.pop_input() {
            if b == b'\n' {
                break;
            }
        }
    }

    /// `WORD`: the next blank-delimited token as a counted string at
    /// [`WORD_BUFFER`]. An end of line gives an empty token (the newline
    /// is consumed); one blank after a token is consumed, but a
    /// terminating newline is left for the next call. Blocks if the token may continue in input not yet fed.
    pub(crate) fn word(&mut self) -> R<u32> {
        if std::mem::take(&mut self.eol) {
            self.more = false;
            self.cstore(WORD_BUFFER, 0)?;
            return Ok(WORD_BUFFER);
        }
        while matches!(self.input.front(), Some(b' ' | b'\t' | b'\r')) {
            self.pop_input();
        }
        match self.input.front() {
            None if self.input_closed => return Err(Trap::Halt),
            None => return Err(Trap::Block),
            Some(b'\n') => {
                self.pop_input();
                self.more = false;
                self.cstore(WORD_BUFFER, 0)?;
                return Ok(WORD_BUFFER);
            }
            Some(_) => {}
        }
        let len = self
            .input
            .iter()
            .position(|b| matches!(b, b' ' | b'\t' | b'\r' | b'\n'));
        let len = match len {
            Some(n) => n,
            None if self.input_closed => self.input.len(),
            None => return Err(Trap::Block),
        };
        let token: Vec<u8> = self.input.drain(..len).collect();
        self.included = self.included.saturating_sub(len);
        self.more = true;
        if matches!(self.input.front(), Some(b' ' | b'\t' | b'\r')) {
            self.pop_input();
        }
        let n = token.len().min(255);
        self.cstore(WORD_BUFFER, n as u8)?;
        for (i, b) in token[..n].iter().enumerate() {
            self.cstore(WORD_BUFFER + 1 + i as u32, *b)?;
        }
        Ok(WORD_BUFFER)
    }

    // ---- dictionary ----------------------------------------------------

    /// Build a header for `name` at `HERE` and make it `LATEST`. The code
    /// field is not written. Layout: link cell, length+flags byte, name.
    pub fn header(&mut self, name: &[u8], flags: u8) -> Result<u32, Fault> {
        let n = name.len().min(LEN_MASK as usize);
        let at = self.here();
        let latest = self.fetch(VAR_LATEST)?;
        self.comma(latest)?;
        self.ccomma(n as u8 | flags)?;
        for b in &name[..n] {
            self.ccomma(*b)?;
        }
        self.store(VAR_LATEST, at)?;
        Ok(at)
    }

    /// The execution token (code-field address) of the header at `entry`.
    pub fn xt_of(&self, entry: u32) -> Result<u32, Fault> {
        let len = self.cfetch(entry + CELL)? & LEN_MASK;
        Ok(entry + CELL + 1 + len as u32)
    }

    /// Look `name` up, newest first, skipping hidden words. Returns the
    /// execution token and whether it is immediate.
    pub fn find(&self, name: &[u8]) -> Result<Option<(u32, bool)>, Fault> {
        let mut entry = self.fetch(VAR_LATEST)?;
        while entry != 0 {
            let lb = self.cfetch(entry + CELL)?;
            let len = (lb & LEN_MASK) as u32;
            if lb & F_HIDDEN == 0
                && len as usize == name.len()
                && self.bytes(entry + CELL + 1, len)? == name
            {
                return Ok(Some((self.xt_of(entry)?, lb & F_IMMEDIATE != 0)));
            }
            entry = self.fetch(entry)?;
        }
        Ok(None)
    }

    /// The counted string at `a`.
    pub fn counted(&self, a: u32) -> Result<Vec<u8>, Fault> {
        let n = self.cfetch(a)? as u32;
        Ok(self.bytes(a + 1, n)?.to_vec())
    }

    // ---- execution -----------------------------------------------------

    /// Execute `xt`: run a primitive, or enter a colon definition.
    pub(crate) fn execute(&mut self, xt: u32) -> R {
        self.w = xt;
        let token = self.fetch(xt)?;
        if token == DOCOL {
            self.rpush(self.ip)?;
            self.ip = xt + CELL;
            return Ok(());
        }
        match Prim::from_token(token) {
            Some(p) => self.prim(p),
            None => Err(Fault::BadToken { xt, token }.into()),
        }
    }

    /// Start executing `xt` from a clean state (for tests and hosts):
    /// the return stack holds a return to address 0, which halts.
    pub fn call(&mut self, xt: u32) -> Result<(), Fault> {
        self.ip = 0;
        match self.execute(xt) {
            Ok(()) => Ok(()),
            Err(Trap::Fault(f)) => Err(f),
            Err(_) => Ok(()),
        }
    }

    /// One step of the inner interpreter.
    fn step(&mut self) -> R {
        if self.ip == 0 {
            return Err(Trap::Halt);
        }
        let xt = self.fetch(self.ip)?;
        self.ip += CELL;
        self.execute(xt)
    }

    /// Run until halted, blocked, faulted, or `budget` steps are used
    /// (0: no limit).
    pub fn run(&mut self, budget: u64) -> Status {
        let mut left = budget;
        loop {
            if budget != 0 {
                if left == 0 {
                    return Status::StepLimit;
                }
                left -= 1;
            }
            let saved = (self.ip, self.dsp, self.rsp);
            self.steps += 1;
            match self.step() {
                Ok(()) => {}
                Err(Trap::Block) => {
                    (self.ip, self.dsp, self.rsp) = saved;
                    return Status::NeedInput;
                }
                Err(Trap::HostCall) => return Status::HostCall,
                Err(Trap::Halt) => return Status::Halted,
                Err(Trap::Fault(f)) => match self.quit_body {
                    Some(q) => self.abort(&f.to_string(), q),
                    None => return Status::Fault(f),
                },
            }
        }
    }

    /// Stop the running word (a Stop button, Ctrl-C): drop pending input,
    /// drop a parked host request, print "interrupted", and go back to
    /// `QUIT`. False before boot.
    pub fn interrupt(&mut self) -> bool {
        let Some(q) = self.quit_body else {
            return false;
        };
        self.input.clear();
        self.included = 0;
        self.more = false;
        self.pending_host = None;
        self.abort("interrupted", q);
        true
    }

    /// The deferred `HOST` request [`Vm::run`] stopped at
    /// ([`Status::HostCall`]): the request line, still parked until
    /// [`Vm::answer_host`]. None when nothing waits.
    pub fn take_host_request(&mut self) -> Option<String> {
        self.pending_host.as_ref().map(|p| p.req.clone())
    }

    /// Answer the parked `HOST` request: the reply is cut to the buffer,
    /// stored, and its length and `ior` pushed, as an immediate `HOST`
    /// would have. False when no request waits (the answer is dropped).
    pub fn answer_host(&mut self, ior: u32, reply: Vec<u8>) -> bool {
        let Some(p) = self.pending_host.take() else {
            return false;
        };
        self.finish_host(ior, reply, p.buf, p.max).is_ok()
    }

    /// The tail of the `HOST` primitive: cut the reply to the buffer,
    /// store it, push length and ior.
    fn finish_host(&mut self, mut ior: u32, mut reply: Vec<u8>, buf: u32, max: u32) -> R<()> {
        if reply.len() > max as usize {
            reply.truncate(max as usize);
            if ior == HOST_OK {
                ior = HOST_TRUNCATED;
            }
        }
        for (i, b) in reply.iter().enumerate() {
            self.cstore(buf + i as u32, *b)?;
        }
        self.upsh(reply.len() as u32)?;
        Ok(self.upsh(ior)?)
    }

    /// Report `msg`, reset the stacks and state, drop the rest of the
    /// line, and restart the outer interpreter at `quit`.
    fn abort(&mut self, msg: &str, quit: u32) {
        self.print(msg);
        self.emit(b'\n');
        self.dsp = self.s0;
        self.rsp = self.r0;
        let _ = self.store(VAR_STATE, 0);
        if self.more {
            self.skip_line();
        }
        self.more = false;
        self.eol = false;
        self.ip = quit;
    }
}

#[cfg(test)]
mod tests;
