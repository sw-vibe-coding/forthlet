//! The primitive set: the words the Rust VM implements natively.
//!
//! The set follows sw-cor24-forth's `forth-in-forth/kernel.s`, so its
//! Forth layers can run on top (see `docs/new-forth-design.md` §4).
//! Number parsing and printing reuse reva-fork's `reva-words-text`
//! (`parse_single`, `format_r`). Most other bodies are new, because in
//! reva-fork they were x86 instruction bytes.

use crate::{
    CELL, DOCOL, F_HIDDEN, F_IMMEDIATE, Fault, R, Trap, VAR_BASE, VAR_HERE, VAR_LATEST, VAR_STATE,
    Vm,
};
use forthlet_words_text::number::{format_r, parse_single};

macro_rules! prims {
    ($($v:ident = $name:literal $(, $flag:ident)?;)*) => {
        /// A primitive. Its token (code-field value) is its index.
        #[derive(Debug, Clone, Copy, PartialEq, Eq)]
        #[repr(u32)]
        pub enum Prim { $($v),* }

        /// Every primitive with its Forth name and header flags.
        pub const PRIMS: &[(Prim, &str, u8)] = &[
            $((Prim::$v, $name, 0 $(| $flag)?)),*
        ];
    };
}

prims! {
    Exit = "EXIT";
    Lit = "LIT";
    Branch = "BRANCH";
    ZBranch = "0BRANCH";
    Execute = "EXECUTE";
    Plus = "+";
    Minus = "-";
    Star = "*";
    SlashMod = "/MOD";
    And = "AND";
    Or = "OR";
    Xor = "XOR";
    Nand = "NAND";
    Less = "<";
    Drop = "DROP";
    Dup = "DUP";
    Swap = "SWAP";
    Over = "OVER";
    ToR = ">R";
    RFrom = "R>";
    RFetch = "R@";
    Fetch = "@";
    Store = "!";
    CFetch = "C@";
    CStore = "C!";
    SpFetch = "SP@";
    SpStore = "SP!";
    RpFetch = "RP@";
    RpStore = "RP!";
    Here = "HERE";
    Latest = "LATEST";
    State = "STATE";
    Base = "BASE";
    Comma = ",";
    CComma = "C,";
    Allot = "ALLOT";
    LBracket = "[", F_IMMEDIATE;
    RBracket = "]";
    Find = "FIND";
    Word = "WORD";
    Create = "CREATE";
    Colon = ":";
    Semicolon = ";", F_IMMEDIATE;
    CommaDocol = ",DOCOL";
    Immediate = "IMMEDIATE";
    Number = "NUMBER";
    EolStore = "EOL!";
    Tick = "[']", F_IMMEDIATE;
    Do = "(DO)";
    QDo = "(?DO)";
    Loop = "(LOOP)";
    I = "I";
    Unloop = "UNLOOP";
    Emit = "EMIT";
    Key = "KEY";
    Type = "TYPE";
    Dot = ".";
    Bye = "BYE";
    Include = "INCLUDE";
    OpenFile = "OPEN-FILE";
    CreateFile = "CREATE-FILE";
    ReadFile = "READ-FILE";
    WriteFile = "WRITE-FILE";
    CloseFile = "CLOSE-FILE";
    SaveImage = "SAVE-IMAGE";
    PrimToken = "(PRIM)";
    Undefined = "(UNDEFINED)";
    Token = "(TOKEN)";
    More = "(MORE?)";
    OkPrompt = "(OK)";
    LShift = "LSHIFT";
    RShift = "RSHIFT";
    EvalPush = "(EVALUATE)";
    Abort = "(ABORT)";
    Host = "HOST";
    HaltCode = "HALT";
}

impl Prim {
    /// The primitive with this token.
    pub fn from_token(t: u32) -> Option<Prim> {
        PRIMS.get(t as usize).map(|p| p.0)
    }

    /// Its token.
    pub fn token(self) -> u32 {
        self as u32
    }
}

impl Vm {
    fn push_flag(&mut self, b: bool) -> Result<(), Fault> {
        self.upsh(if b { u32::MAX } else { 0 })
    }

    fn binop(&mut self, f: impl FnOnce(u32, u32) -> u32) -> R {
        let b = self.upop()?;
        let a = self.upop()?;
        Ok(self.upsh(f(a, b))?)
    }

    /// Branch by the offset in the cell at `ip`, relative to that cell.
    fn branch(&mut self) -> R {
        let off = self.fetch(self.ip)? as i32;
        self.ip = self.ip.wrapping_add(off as u32);
        Ok(())
    }

    /// `n` as text in `BASE`, signed, then a space (as reva-fork's `(.r)` digits).
    fn dot(&mut self, n: i32) -> R {
        let base = self.fetch(VAR_BASE)?.clamp(2, 36);
        if n < 0 {
            self.emit(b'-');
        }
        for b in format_r(n.unsigned_abs(), base, 0, b' ') {
            self.emit(b);
        }
        self.emit(b' ');
        Ok(())
    }

    /// Pop ( c-addr u ) as a string.
    fn string_arg(&mut self) -> Result<String, Fault> {
        let n = self.upop()?;
        let a = self.upop()?;
        Ok(String::from_utf8_lossy(self.bytes(a, n)?).into_owned())
    }

    /// `NUMBER` on the counted string at `a`: `Some(n)` if it is one.
    fn number(&self, a: u32) -> Result<Option<u32>, Fault> {
        let s = self.counted(a)?;
        let base = self.fetch(VAR_BASE)?.clamp(2, 36);
        Ok(parse_single(&s, base))
    }

    /// `CREATE`'s work: read a name and build a header.
    fn create(&mut self, flags: u8) -> R<u32> {
        let a = self.word()?;
        let name = self.counted(a)?;
        if name.is_empty() {
            return Err(Fault::MissingName.into());
        }
        Ok(self.header(&name, flags)?)
    }

    /// Toggle `flag` in the length byte of the newest word.
    fn toggle_latest(&mut self, flag: u8, on: Option<bool>) -> R {
        let entry = self.fetch(VAR_LATEST)?;
        let a = entry + CELL;
        let lb = self.cfetch(a)?;
        let v = match on {
            Some(true) => lb | flag,
            Some(false) => lb & !flag,
            None => lb ^ flag,
        };
        Ok(self.cstore(a, v)?)
    }

    /// The outer interpreter's step: read one token and interpret or
    /// compile it. Sets `more` to false at the end of the line.
    fn interpret_token(&mut self) -> R {
        let a = self.word()?;
        let name = self.counted(a)?;
        if name.is_empty() {
            return Ok(());
        }
        if let Some((xt, immediate)) = self.find(&name)? {
            if self.compiling() && !immediate {
                return Ok(self.comma(xt)?);
            }
            return self.execute(xt);
        }
        match self.number(a)? {
            Some(n) if self.compiling() => {
                self.comma(self.xt_lit)?;
                Ok(self.comma(n)?)
            }
            Some(n) => Ok(self.upsh(n)?),
            None => Err(Fault::Undefined(String::from_utf8_lossy(&name).into()).into()),
        }
    }

    /// Run primitive `p`.
    pub(crate) fn prim(&mut self, p: Prim) -> R {
        use Prim::*;
        match p {
            Exit => self.ip = self.rpop()?,
            Lit => {
                let v = self.fetch(self.ip)?;
                self.ip += CELL;
                self.upsh(v)?;
            }
            Branch => self.branch()?,
            ZBranch => {
                if self.upop()? == 0 {
                    self.branch()?;
                } else {
                    self.ip += CELL;
                }
            }
            Execute => {
                let xt = self.upop()?;
                return self.execute(xt);
            }
            Plus => self.binop(u32::wrapping_add)?,
            Minus => self.binop(u32::wrapping_sub)?,
            Star => self.binop(u32::wrapping_mul)?,
            SlashMod => {
                let d = self.ipop()?;
                let n = self.ipop()?;
                if d == 0 {
                    return Err(Fault::DivideByZero.into());
                }
                self.upsh(n.wrapping_rem(d) as u32)?;
                self.upsh(n.wrapping_div(d) as u32)?;
            }
            And => self.binop(|a, b| a & b)?,
            Or => self.binop(|a, b| a | b)?,
            Xor => self.binop(|a, b| a ^ b)?,
            // Logical shifts; 32 or more places gives 0.
            LShift => self.binop(|a, n| a.checked_shl(n).unwrap_or(0))?,
            RShift => self.binop(|a, n| a.checked_shr(n).unwrap_or(0))?,
            Nand => self.binop(|a, b| !(a & b))?,
            Less => {
                let b = self.ipop()?;
                let a = self.ipop()?;
                self.push_flag(a < b)?;
            }
            Drop => {
                self.upop()?;
            }
            Dup => self.upsh(self.pick(0)?)?,
            Swap => {
                let b = self.upop()?;
                let a = self.upop()?;
                self.upsh(b)?;
                self.upsh(a)?;
            }
            Over => self.upsh(self.pick(1)?)?,
            ToR => {
                let v = self.upop()?;
                self.rpush(v)?;
            }
            RFrom => {
                let v = self.rpop()?;
                self.upsh(v)?;
            }
            RFetch => {
                if self.rsp >= self.r0 {
                    return Err(Fault::ReturnStackUnderflow.into());
                }
                self.upsh(self.fetch(self.rsp)?)?;
            }
            Fetch => {
                let a = self.upop()?;
                self.upsh(self.fetch(a)?)?;
            }
            Store => {
                let a = self.upop()?;
                let v = self.upop()?;
                self.store(a, v)?;
            }
            CFetch => {
                let a = self.upop()?;
                self.upsh(self.cfetch(a)? as u32)?;
            }
            CStore => {
                let a = self.upop()?;
                let v = self.upop()?;
                self.cstore(a, v as u8)?;
            }
            SpFetch => self.upsh(self.dsp)?,
            SpStore => self.dsp = self.upop()?,
            RpFetch => self.upsh(self.rsp)?,
            RpStore => self.rsp = self.upop()?,
            Here => self.upsh(VAR_HERE)?,
            Latest => self.upsh(VAR_LATEST)?,
            State => self.upsh(VAR_STATE)?,
            Base => self.upsh(VAR_BASE)?,
            Comma => {
                let v = self.upop()?;
                self.comma(v)?;
            }
            CComma => {
                let v = self.upop()?;
                self.ccomma(v as u8)?;
            }
            Allot => {
                let n = self.upop()?;
                self.store(VAR_HERE, self.here().wrapping_add(n))?;
            }
            LBracket => self.store(VAR_STATE, 0)?,
            RBracket => self.store(VAR_STATE, u32::MAX)?,
            Find => {
                let a = self.upop()?;
                let name = self.counted(a)?;
                match self.find(&name)? {
                    Some((xt, imm)) => {
                        self.upsh(xt)?;
                        self.upsh(if imm { 1 } else { u32::MAX })?;
                    }
                    None => {
                        self.upsh(a)?;
                        self.upsh(0)?;
                    }
                }
            }
            Word => {
                let a = self.word()?;
                self.upsh(a)?;
            }
            Create => {
                self.create(0)?;
            }
            Colon => {
                self.create(F_HIDDEN)?;
                self.comma(DOCOL)?;
                self.store(VAR_STATE, u32::MAX)?;
            }
            Semicolon => {
                self.comma(self.xt_exit)?;
                self.toggle_latest(F_HIDDEN, Some(false))?;
                self.store(VAR_STATE, 0)?;
            }
            CommaDocol => self.comma(DOCOL)?,
            Immediate => self.toggle_latest(F_IMMEDIATE, None)?,
            Number => {
                let a = self.upop()?;
                match self.number(a)? {
                    Some(n) => {
                        self.upsh(n)?;
                        self.upsh(0)?;
                    }
                    None => {
                        self.upsh(0)?;
                        self.upsh(u32::MAX)?;
                    }
                }
            }
            EolStore => self.eol = true,
            Tick => {
                let a = self.word()?;
                let name = self.counted(a)?;
                match self.find(&name)? {
                    Some((xt, _)) => {
                        self.comma(self.xt_lit)?;
                        self.comma(xt)?;
                    }
                    None => {
                        let w = String::from_utf8_lossy(&name).into_owned();
                        return Err(Fault::Undefined(w).into());
                    }
                }
            }
            Do => {
                let start = self.upop()?;
                let limit = self.upop()?;
                self.rpush(limit)?;
                self.rpush(start)?;
            }
            QDo => {
                let start = self.upop()?;
                let limit = self.upop()?;
                if start == limit {
                    self.branch()?;
                } else {
                    self.rpush(limit)?;
                    self.rpush(start)?;
                    self.ip += CELL;
                }
            }
            Loop => {
                let index = self.rpop()?.wrapping_add(1);
                let limit = self.rpop()?;
                if index == limit {
                    self.ip += CELL;
                } else {
                    self.rpush(limit)?;
                    self.rpush(index)?;
                    self.branch()?;
                }
            }
            I => {
                if self.rsp >= self.r0 {
                    return Err(Fault::ReturnStackUnderflow.into());
                }
                self.upsh(self.fetch(self.rsp)?)?;
            }
            Unloop => {
                self.rpop()?;
                self.rpop()?;
            }
            Emit => {
                let c = self.upop()?;
                self.emit(c as u8);
            }
            Key => {
                let c = self.key()?;
                self.upsh(c as u32)?;
            }
            Type => {
                let n = self.upop()?;
                let a = self.upop()?;
                let s = self.bytes(a, n)?.to_vec();
                s.into_iter().for_each(|b| self.emit(b));
            }
            Dot => {
                let n = self.ipop()?;
                self.dot(n)?;
            }
            Bye => return Err(Trap::Halt),
            HaltCode => {
                self.exit_code = self.ipop()?;
                return Err(Trap::Halt);
            }
            OpenFile => {
                let fam = self.upop()?;
                let name = self.string_arg()?;
                let (id, ior) = self.open_file(name, fam);
                self.upsh(id)?;
                self.upsh(ior)?;
            }
            CreateFile => {
                let _fam = self.upop()?;
                let name = self.string_arg()?;
                let (id, ior) = self.create_file(name);
                self.upsh(id)?;
                self.upsh(ior)?;
            }
            ReadFile => {
                let id = self.upop()?;
                let n = self.upop()?;
                let a = self.upop()?;
                let (got, ior) = self.read_file(a, n, id)?;
                self.upsh(got)?;
                self.upsh(ior)?;
            }
            WriteFile => {
                let id = self.upop()?;
                let n = self.upop()?;
                let a = self.upop()?;
                let ior = self.write_file(a, n, id)?;
                self.upsh(ior)?;
            }
            CloseFile => {
                let id = self.upop()?;
                let ior = self.close_file(id);
                self.upsh(ior)?;
            }
            SaveImage => {
                let name = self.string_arg()?;
                let image = self.save_image()?;
                self.keep_written(name, image);
            }
            // (EVALUATE) ( addr u -- ): put the text in front of the input as
            // one line (its newlines become blanks); EVALUATE then runs
            // INTERPRET, which reads exactly that line.
            EvalPush => {
                let n = self.upop()?;
                let a = self.upop()?;
                let mut text: Vec<u8> = self
                    .bytes(a, n)?
                    .iter()
                    .map(|&b| if b == b'\n' { b' ' } else { b })
                    .collect();
                text.push(b'\n');
                self.push_front_input(&text);
            }
            PrimToken => {
                let name = self.string_arg()?;
                let t = PRIMS
                    .iter()
                    .find(|(_, n, _)| *n == name)
                    .map_or(u32::MAX, |(p, _, _)| p.token());
                self.upsh(t)?;
            }
            Undefined => {
                let a = self.upop()?;
                let name = String::from_utf8_lossy(&self.counted(a)?).into_owned();
                return Err(Fault::Undefined(name).into());
            }
            Abort => {
                let msg = self.string_arg()?;
                return Err(Fault::Abort(msg).into());
            }
            Host => {
                let max = self.upop()?;
                let buf = self.upop()?;
                let req = self.string_arg()?;
                let (mut ior, mut reply) = match &self.host {
                    Some(h) => (h.0)(&req),
                    None => (crate::HOST_UNSUPPORTED, format!("no host calls here: {req}").into_bytes()),
                };
                if reply.len() > max as usize {
                    reply.truncate(max as usize);
                    if ior == crate::HOST_OK {
                        ior = crate::HOST_TRUNCATED;
                    }
                }
                for (i, b) in reply.iter().enumerate() {
                    self.cstore(buf + i as u32, *b)?;
                }
                self.upsh(reply.len() as u32)?;
                self.upsh(ior)?;
            }
            Include => {
                let a = self.word()?;
                let name = String::from_utf8_lossy(&self.counted(a)?).into_owned();
                if name.is_empty() {
                    return Err(Fault::MissingName.into());
                }
                match (self.include)(&name) {
                    Some(mut text) => {
                        text.push(b'\n');
                        self.push_front_input(&text);
                    }
                    None => return Err(Fault::NoFile(name).into()),
                }
            }
            Token => return self.interpret_token(),
            More => self.push_flag(self.more)?,
            OkPrompt => {
                if self.prompt && !self.compiling() && !self.line_was_included() {
                    self.print(" ok\n");
                }
            }
        }
        Ok(())
    }
}
