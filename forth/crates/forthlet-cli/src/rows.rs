//! 2D rows at the CLI prompt: a pasted definition compiles.
//!
//! A line whose first glyph is a rail (`╭ ┊ ╰`) starts a block; the REPL
//! keeps reading lines (a continuation prompt) until every `╭` has its
//! `╰`, then the block goes to the Forth front end (TUPLET-ROWS) as one
//! source, so rows and columns are the block's. A line starting with `▪`
//! is a one-row definition (`▪ Sq ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ forth ⟦ DUP * ⟧`) and
//! compiles at once; `Power(2, 10)` is a call through the registry.
//! Anything else is Forth. Lines between `FLT{` and `}FLT` are Forth's raw
//! input and pass through untouched.

#[derive(Debug, Default)]
pub struct Rows {
    block: Vec<String>,
    open: i64,
    raw: bool,
    /// A mint ended in `⟵`: its body (a quote, `⌜` on a later row) is to come.
    body: bool,
}

#[derive(Debug, PartialEq, Eq)]
pub enum Line {
    /// Forth, as typed.
    Forth(String),
    /// 2D source to compile (one or more rows, no final newline).
    Block(String),
    /// A Tuplet call such as `Power(2, 10)`.
    Call(String),
    /// Inside a block: read another line.
    More,
}

/// Rails (`╭` `╰`) and macro quotes (`⌜` `⌝`) opened less closed.
fn balance(line: &str) -> i64 {
    line.chars().map(|c| match c { '╭' | '⌜' => 1, '╰' | '⌝' => -1, _ => 0 }).sum()
}

impl Rows {
    /// Whether a block is open (the prompt is a continuation prompt).
    pub fn open(&self) -> bool {
        !self.block.is_empty()
    }

    /// Classify one line (without its newline).
    pub fn push(&mut self, line: &str) -> Line {
        if self.raw {
            if line == "}FLT" {
                self.raw = false;
            }
            return Line::Forth(line.to_string());
        }
        if self.open() {
            self.block.push(line.to_string());
            self.open += balance(line);
            if line.contains('⌜') {
                self.body = false;
            }
            return if self.open > 0 || self.body { Line::More } else { self.take() };
        }
        let first = line.trim_start().chars().next();
        match first {
            Some('╭' | '┊' | '╰') => {
                self.block.push(line.to_string());
                self.open = balance(line);
                if self.open > 0 { Line::More } else { self.take() }
            }
            Some('▪') if line.trim_end().ends_with('⟵') => {
                self.block.push(line.to_string());
                self.open = balance(line);
                self.body = true;
                Line::More
            }
            Some('▪') => Line::Block(line.to_string()),
            _ if crate::tui::session::is_call(line) || crate::tui::session::is_macro_row(line) => Line::Call(line.trim().to_string()),
            _ => {
                if line.split_whitespace().any(|w| w == "FLT{") {
                    self.raw = true;
                }
                Line::Forth(line.to_string())
            }
        }
    }

    /// End of input: an open block is compiled as it is (the front end
    /// reports the rail that has no `╰`).
    pub fn finish(&mut self) -> Option<String> {
        self.open().then(|| match self.take() {
            Line::Block(b) => b,
            _ => unreachable!(),
        })
    }

    fn take(&mut self) -> Line {
        self.open = 0;
        self.body = false;
        Line::Block(std::mem::take(&mut self.block).join("\n"))
    }
}

/// The Forth that compiles `block` (TUPLET-ROWS names the verbs).
pub fn compile_text(block: &str) -> String {
    format!("FLT{{\n{block}\n}}FLT\nFLT-SRC TUPLET-ROWS\n")
}

/// The Forth that runs a call row.
pub fn call_text(call: &str) -> String {
    format!("{}\n", crate::tui::session::call_forth(call))
}

#[cfg(test)]
mod tests {
    use super::*;

    const POWER: &str = include_str!("../../../../examples/power.flt");

    #[test]
    fn a_pasted_definition_is_one_block() {
        let mut r = Rows::default();
        let lines: Vec<&str> = POWER.lines().collect();
        for l in &lines[..lines.len() - 1] {
            assert_eq!(r.push(l), Line::More, "{l}");
        }
        assert_eq!(r.push(lines[lines.len() - 1]), Line::Block(POWER.trim_end().to_string()));
        assert!(!r.open());
        assert_eq!(r.push("Power(2, 10)"), Line::Call("Power(2, 10)".into()));
        assert_eq!(r.push("2 3 + ."), Line::Forth("2 3 + .".into()));
    }

    #[test]
    fn one_row_definitions_and_unclosed_rails() {
        let mut r = Rows::default();
        let sq = "     ▪ Sq ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ forth ⟦ DUP * ⟧";
        assert_eq!(r.push(sq), Line::Block(sq.into()));
        assert_eq!(r.push("   ╭"), Line::More);
        assert_eq!(r.push("   ┊ 1 ⟶"), Line::More);
        assert_eq!(r.finish(), Some("   ╭\n   ┊ 1 ⟶".into()));
        assert_eq!(r.finish(), None);
    }

    #[test]
    fn macros_mint_in_blocks_and_rows_call_them() {
        let mut r = Rows::default();
        let fold = include_str!("../../../../examples/macro-fold.flt");
        let lines: Vec<&str> = fold.lines().collect();
        let at = lines.iter().position(|l| l.contains("▪ Fold!")).unwrap();
        assert_eq!(r.push(lines[at]), Line::More);
        for l in &lines[at + 1..at + 5] {
            assert_eq!(r.push(l), Line::More, "{l}");
        }
        assert_eq!(r.push(lines[at + 5]), Line::Block(lines[at..at + 6].join("\n")));
        assert_eq!(r.push("     Fold! Sum + 0"), Line::Call("Fold! Sum + 0".into()));
        assert!(call_text("Fold! Sum + 0").starts_with("FLT{\n"));
    }

    #[test]
    fn raw_flt_lines_pass_through() {
        let mut r = Rows::default();
        assert_eq!(r.push("FLT{"), Line::Forth("FLT{".into()));
        assert_eq!(r.push("   ╭"), Line::Forth("   ╭".into()));
        assert_eq!(r.push("Power(2, 10)"), Line::Forth("Power(2, 10)".into()));
        assert_eq!(r.push("}FLT"), Line::Forth("}FLT".into()));
        assert_eq!(r.push("   ╭"), Line::More);
    }
}
