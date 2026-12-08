//! The kernel dictionary, built in Rust: one header per primitive, plus
//! the outer interpreter as hand-assembled threaded code.
//!
//! ```text
//! INTERPRET:  DOCOL  L: (TOKEN) (MORE?) 0BRANCH >done  BRANCH >L  done: EXIT
//! QUIT:       DOCOL  L: INTERPRET (OK) BRANCH >L
//! ```
//!
//! `(TOKEN)` reads one token and interprets or compiles it (executing a
//! colon word returns to `(MORE?)`). This is stage A of the design
//! (§6): step 5 replaces it with a boot image built by `xcomp.fth`.

use crate::{CELL, DOCOL, Fault, PRIMS, Prim, Vm};

/// Addresses the kernel defines.
#[derive(Debug, Clone, Copy)]
pub struct Kernel {
    /// Execution token of `INTERPRET`.
    pub interpret: u32,
    /// Execution token of `QUIT`.
    pub quit: u32,
}

impl Vm {
    /// The execution token of primitive `p` (after [`Vm::boot`]).
    pub fn prim_xt(&self, p: Prim) -> u32 {
        let (_, name, _) = PRIMS[p.token() as usize];
        self.find(name.as_bytes())
            .ok()
            .flatten()
            .map(|(xt, _)| xt)
            .unwrap_or(0)
    }

    /// Start a colon definition named `name`; returns its execution token.
    pub fn colon(&mut self, name: &str) -> Result<u32, Fault> {
        self.header(name.as_bytes(), 0)?;
        let xt = self.here();
        self.comma(DOCOL)?;
        Ok(xt)
    }

    /// Compile a branch primitive to `target`, as an offset relative to
    /// the offset cell.
    pub fn branch_to(&mut self, p: Prim, target: u32) -> Result<(), Fault> {
        self.comma(self.prim_xt(p))?;
        let at = self.here();
        self.comma(target.wrapping_sub(at))
    }

    /// Build the kernel dictionary and point `ip` at `QUIT`.
    pub fn boot(&mut self) -> Result<Kernel, Fault> {
        for (p, name, flags) in PRIMS {
            self.header(name.as_bytes(), *flags)?;
            self.comma(p.token())?;
        }
        self.xt_lit = self.prim_xt(Prim::Lit);
        self.xt_exit = self.prim_xt(Prim::Exit);

        let interpret = self.colon("INTERPRET")?;
        let top = self.here();
        self.comma(self.prim_xt(Prim::Token))?;
        self.comma(self.prim_xt(Prim::More))?;
        self.comma(self.prim_xt(Prim::ZBranch))?;
        let fixup = self.here();
        self.comma(0)?;
        self.branch_to(Prim::Branch, top)?;
        let done = self.here();
        self.store(fixup, done - fixup)?;
        self.comma(self.xt_exit)?;

        let quit = self.colon("QUIT")?;
        let top = self.here();
        self.comma(interpret)?;
        self.comma(self.prim_xt(Prim::OkPrompt))?;
        self.branch_to(Prim::Branch, top)?;

        self.quit_body = Some(quit + CELL);
        self.ip = quit + CELL;
        Ok(Kernel { interpret, quit })
    }
}
