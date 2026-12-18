//! One VM with the Tuplet front end loaded (lib/tuplet.fth): the editor
//! compiles through it and the REPL pane types into it, so a verb compiled
//! from the editor is callable at the prompt at once.

use forthlet_vm::{Status, Vm};

/// Steps one command may take before it is interrupted (a runaway loop
/// must not hang the editor).
pub const BUDGET: u64 = 2_000_000_000;

pub struct Session {
    vm: Vm,
    pub budget: u64,
    /// The host calls granted (--allow); nothing by default.
    caps: forthlet_hostcalls::Caps,
}

/// What compiling a piece of 2D source gave.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Compiled {
    /// Stage 3: the Forth each verb lowers to (LOWER-FLT).
    pub lowered: String,
    /// Stage 4: the threaded code (SEE of each verb).
    pub compiled: String,
    /// What the call rows and the compile printed (empty after an error).
    pub run: String,
    /// The verbs compiled, by their Forth names.
    pub verbs: Vec<String>,
    /// The first `PERR kind row:col` (row in the source given; col is
    /// `None` for `row:end`).
    pub error: Option<Perr>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Perr {
    pub kind: String,
    pub row: usize,
    pub col: Option<usize>,
}

impl Perr {
    /// The first `PERR kind row:col` in `out`.
    pub fn find(out: &str) -> Option<Perr> {
        let at = out.find("PERR ")?;
        let mut f = out[at + 5..].split_whitespace();
        let kind = f.next()?.to_string();
        let (r, c) = f.next()?.split_once(':')?;
        Some(Perr {
            kind,
            row: r.parse().ok()?,
            col: c.parse().ok(),
        })
    }
}

impl Session {
    /// Boot the embedded kernel, `boot.fth` and the Tuplet front end.
    pub fn new() -> Result<Session, String> {
        let mut vm = crate::boot_vm(None, false)?;
        vm.include = crate::resolve;
        let mut s = Session { vm, budget: BUDGET, caps: forthlet_hostcalls::Caps::default() };
        s.allow(s.caps);
        s.eval("INCLUDE boot.fth");
        let out = s.eval("INCLUDE tuplet.fth");
        if out.contains('?') && out.contains("tuplet") {
            return Err(format!("loading tuplet.fth: {out}"));
        }
        Ok(s)
    }

    /// Grant host calls (docs/host-calls.md); `fs` also lets written files
    /// reach the disk.
    pub fn allow(&mut self, caps: forthlet_hostcalls::Caps) {
        self.caps = caps;
        self.vm.host = Some(forthlet_hostcalls::host_fn(caps));
    }

    /// Interpret `text` (one or more lines) and return what it printed.
    pub fn eval(&mut self, text: &str) -> String {
        self.vm.feed(text.as_bytes());
        self.vm.feed(b"\n");
        let mut out = Vec::new();
        loop {
            let status = self.vm.run(self.budget);
            out.extend(self.vm.take_output());
            for (name, data) in self.vm.take_written_files() {
                if !self.caps.fs {
                    out.extend(format!("not writing {name}: start forthlet with --allow fs\n").bytes());
                } else if let Err(e) = std::fs::write(&name, &data) {
                    out.extend(format!("{name}: {e}\n").bytes());
                }
            }
            match status {
                Status::NeedInput => break,
                Status::Halted => {
                    out.extend(b"(BYE ends the session only outside the editor)\n");
                    break;
                }
                Status::StepLimit => {
                    out.extend(format!("*** stopped after {} steps\n", self.budget).bytes());
                    self.vm.interrupt();
                }
                Status::Fault(f) => {
                    out.extend(format!("*** {f}\n").bytes());
                    break;
                }
                // The TUI answers HOST calls in process (defer_host is
                // never set), so nothing parks here.
                Status::HostCall => break,
            }
        }
        String::from_utf8_lossy(&out).into_owned()
    }

    /// A line typed at the REPL pane. A line such as `Power(2, 10)` is a
    /// Tuplet call: it runs through the registry (TUPLET checks the arity),
    /// as in the browser demo. Anything else is Forth.
    pub fn line(&mut self, line: &str) -> String {
        if is_call(line) || is_macro_row(line) {
            self.eval(&call_forth(line))
        } else {
            self.eval(line)
        }
    }

    /// Lower 2D `src`; if that found no error, compile it (the registry
    /// entries point at the new words, call rows run) and SEE each verb.
    pub fn compile(&mut self, src: &str) -> Compiled {
        let src = src.trim_end_matches('\n');
        if src.lines().any(|l| l == "}FLT") {
            return Compiled {
                error: Some(Perr { kind: "}FLT".into(), row: 1, col: None }),
                lowered: "a line that is just }FLT ends the source early: change it\n".into(),
                ..Compiled::default()
            };
        }
        self.eval(&format!("FLT{{\n{src}\n}}FLT"));
        let lowered = self.eval("FLT-SRC LOWER-FLT");
        let mut c = Compiled {
            error: Perr::find(&lowered),
            lowered,
            ..Compiled::default()
        };
        if c.error.is_some() {
            return c;
        }
        c.run = self.eval("FLT-SRC TUPLET");
        c.error = Perr::find(&c.run);
        c.verbs = c
            .lowered
            .lines()
            .filter_map(|l| l.strip_prefix(": "))
            .filter_map(|l| l.split_whitespace().next())
            .map(str::to_string)
            .collect();
        c.verbs.dedup();
        for v in &c.verbs {
            let see = self.eval(&format!("SEE {v}"));
            c.compiled.push_str(&see);
        }
        c
    }
}

/// `name(args)`, the name starting with a letter: a Tuplet call (`.( hi)`
/// and `S" x(1)" TYPE` are Forth).
pub fn is_call(line: &str) -> bool {
    let t = line.trim();
    let Some(open) = t.find('(') else { return false };
    let name = &t[..open];
    name.chars().next().is_some_and(char::is_alphabetic)
        && !name.contains(|c: char| c.is_whitespace() || c == ')' || c == '"')
        && t.ends_with(')')
}

/// A row that calls a macro: `Fold! Sum + 0`. Its first word starts with a
/// letter, ends in `!` and has a lower-case letter (Forth's `C!` and `SLOT!`
/// are upper case).
pub fn is_macro_row(line: &str) -> bool {
    let Some(w) = line.split_whitespace().next() else { return false };
    w.len() > 1
        && w.ends_with('!')
        && w.chars().next().is_some_and(char::is_alphabetic)
        && w.chars().any(char::is_lowercase)
        && !w.contains(['(', '"'])
}

/// The Forth that runs a call row: through `S" … "`, or, when the call
/// holds a quote (a string argument), as raw source between FLT{ and }FLT.
pub fn call_forth(call: &str) -> String {
    let call = call.trim();
    if call.contains('"') || is_macro_row(call) {
        format!("FLT{{\n{call}\n}}FLT\nFLT-SRC TUPLET")
    } else {
        format!("S\" {call}\" TUPLET")
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const POWER: &str = include_str!("../../../../../examples/power.flt");

    #[test]
    fn calls_and_forth() {
        assert!(is_call("Power(2, 10)"));
        assert!(is_call("  Near(1, 2, 3)  "));
        assert!(!is_call(": SQ DUP * ;"));
        assert!(!is_call("( a comment )"));
        assert!(!is_call("S\" x(1)\" TYPE"));
        assert!(!is_call(".( hi)"));
        assert!(is_macro_row("Fold! Sum + 0") && is_macro_row("  Expand! Fold! T + 0"));
        assert!(!is_macro_row("C! X") && !is_macro_row("SLOT! 2") && !is_macro_row("Power(2, 10)"));
        assert!(is_call("Ls(\"examples\")"));
        assert!(call_forth("Ls(\"a\")").starts_with("FLT{\n"));
    }

    #[test]
    fn perr_is_found() {
        let p = Perr::find("x\nPERR RAIL 4:41\n").unwrap();
        assert_eq!((p.kind.as_str(), p.row, p.col), ("RAIL", 4, Some(41)));
        assert_eq!(Perr::find("PERR BODY 3:end").unwrap().col, None);
        assert_eq!(Perr::find("ok"), None);
    }

    #[test]
    fn compile_then_call_at_the_prompt() {
        let mut s = Session::new().unwrap();
        let c = s.compile(POWER);
        assert_eq!(c.error, None, "{c:?}");
        assert_eq!(c.verbs, ["Power"]);
        assert!(c.lowered.contains(": Power"), "{}", c.lowered);
        assert!(!c.compiled.is_empty());
        assert_eq!(s.line("Power(2, 10)").trim(), "1024");
        assert_eq!(s.line("3 4 + .").trim(), "7");
    }

    #[test]
    fn a_runaway_loop_is_stopped() {
        let mut s = Session::new().unwrap();
        s.budget = 100_000;
        let out = s.line(": SPIN BEGIN AGAIN ; SPIN");
        assert!(out.contains("stopped after"), "{out}");
        s.budget = BUDGET;
        assert_eq!(s.line("1 2 + .").trim(), "3");
    }
}
