//! The 2D editor's buffer: a grid of characters, one cell each (as in
//! JuliaMono, where every Tuplet glyph is one column). Columns count
//! characters, as Forth's lexer counts them, so `PERR kind row:col` is a
//! cell here.
//!
//! Two helps for 2D source:
//! - glyph aliases expand as they are typed (`:mint` becomes `▪`; the
//!   table is input/glyphs.tsv, see crate::glyphs);
//! - rail keeping: an edit left of a rail glyph (`╭ ┊ ╰`) on the same row
//!   takes or gives a blank just before the rail, so the rail stays in
//!   its column (when there is a blank to take).

use crate::glyphs::{self, Alias};

pub const RAILS: [char; 3] = ['╭', '┊', '╰'];

#[derive(Debug, Clone)]
pub struct Editor {
    pub lines: Vec<Vec<char>>,
    pub row: usize,
    pub col: usize,
    /// Typing replaces the cell under the cursor (Insert toggles it).
    pub overwrite: bool,
    /// Keep rails in their columns (on by default).
    pub keep_rails: bool,
    pub modified: bool,
    /// Bumped by every change (the stages view knows when it is stale).
    pub generation: u64,
    aliases: Vec<Alias>,
}

impl Default for Editor {
    fn default() -> Self {
        Editor::new("")
    }
}

impl Editor {
    pub fn new(text: &str) -> Editor {
        let mut e = Editor {
            lines: vec![],
            row: 0,
            col: 0,
            overwrite: false,
            keep_rails: true,
            modified: false,
            generation: 0,
            aliases: glyphs::aliases(),
        };
        e.set_text(text);
        e
    }

    /// Replace the buffer (tabs become 4 blanks; the cursor goes home).
    pub fn set_text(&mut self, text: &str) {
        let text = text.replace('\t', "    ").replace('\r', "");
        let text = text.strip_suffix('\n').unwrap_or(&text);
        self.lines = text.split('\n').map(|l| l.chars().collect()).collect();
        self.row = 0;
        self.col = 0;
        self.modified = false;
        self.generation += 1;
    }

    /// The buffer, one `\n` after each row.
    pub fn text(&self) -> String {
        let mut s = String::new();
        for l in &self.lines {
            s.extend(l.iter());
            s.push('\n');
        }
        s
    }

    pub fn line(&self, r: usize) -> &[char] {
        &self.lines[r]
    }

    fn changed(&mut self) {
        self.modified = true;
        self.generation += 1;
    }

    /// The first rail glyph at or after column `from` on row `r`.
    pub fn rail_after(&self, r: usize, from: usize) -> Option<usize> {
        let l = &self.lines[r];
        (from..l.len()).find(|&i| RAILS.contains(&l[i]))
    }

    /// Move the rail now at `now` on the cursor row back to column `want`,
    /// by removing or adding blanks just before it (never the last blank
    /// between it and text, never past the cursor).
    fn restore_rail(&mut self, now: usize, want: usize) {
        let floor = self.col;
        let l = &mut self.lines[self.row];
        let mut at = now;
        while at > want && at >= 2 && at > floor && l[at - 1] == ' ' && l[at - 2] == ' ' {
            l.remove(at - 1);
            at -= 1;
        }
        while at < want {
            l.insert(at, ' ');
            at += 1;
        }
    }

    /// Run `edit` on the cursor row, keeping a rail to the right of the
    /// cursor in its column.
    fn keeping<F: FnOnce(&mut Editor)>(&mut self, edit: F) {
        let rail = if self.keep_rails { self.rail_after(self.row, self.col) } else { None };
        let len = self.lines[self.row].len();
        edit(self);
        if let Some(want) = rail {
            // The rail moved by the change in the row's length.
            let now = (want + self.lines[self.row].len()).checked_sub(len);
            if let Some(now) = now.filter(|&i| self.lines[self.row].get(i).is_some_and(|c| RAILS.contains(c))) {
                self.restore_rail(now, want);
            }
        }
        self.changed();
    }

    /// Type one character (then expand an alias that it completes).
    pub fn type_char(&mut self, c: char) {
        self.pad_to_cursor();
        self.keeping(|e| {
            let l = &mut e.lines[e.row];
            if e.overwrite && e.col < l.len() {
                l[e.col] = c;
            } else {
                l.insert(e.col, c);
            }
            e.col += 1;
            e.expand_at_cursor();
        });
    }

    /// If the text before the cursor ends with an alias, put its glyph in
    /// its place. In overwrite mode the cells it frees become blanks, so
    /// what is to its right stays put.
    fn expand_at_cursor(&mut self) {
        let before: String = self.lines[self.row][..self.col].iter().collect();
        let Some(a) = self.aliases.iter().find(|a| before.ends_with(a.alias)) else {
            return;
        };
        let n = a.alias.chars().count();
        let glyph: Vec<char> = a.glyph.chars().collect();
        let start = self.col - n;
        let l = &mut self.lines[self.row];
        let pad = if self.overwrite { n.saturating_sub(glyph.len()) } else { 0 };
        l.splice(start..self.col, glyph.iter().copied().chain(std::iter::repeat_n(' ', pad)));
        self.col = start + glyph.len();
    }

    pub fn backspace(&mut self) {
        if self.col > self.lines[self.row].len() {
            self.col -= 1;
            return;
        }
        if self.col > 0 {
            self.keeping(|e| {
                e.col -= 1;
                if e.overwrite {
                    e.lines[e.row][e.col] = ' ';
                } else {
                    e.lines[e.row].remove(e.col);
                }
            });
        } else if self.row > 0 {
            let l = self.lines.remove(self.row);
            self.row -= 1;
            self.col = self.lines[self.row].len();
            self.lines[self.row].extend(l);
            self.changed();
        }
    }

    pub fn delete(&mut self) {
        self.pad_to_cursor();
        if self.col < self.lines[self.row].len() {
            self.keeping(|e| {
                e.lines[e.row].remove(e.col);
            });
        } else if self.row + 1 < self.lines.len() {
            let l = self.lines.remove(self.row + 1);
            self.lines[self.row].extend(l);
            self.changed();
        }
    }

    /// Split the row at the cursor.
    pub fn newline(&mut self) {
        let at = self.col.min(self.lines[self.row].len());
        let rest = self.lines[self.row].split_off(at);
        self.row += 1;
        self.lines.insert(self.row, rest);
        self.col = 0;
        self.changed();
    }

    // ---- moving ----
    pub fn left(&mut self) {
        if self.col > 0 {
            self.col -= 1;
        } else if self.row > 0 {
            self.row -= 1;
            self.col = self.lines[self.row].len();
        }
    }
    pub fn right(&mut self) {
        if self.col < self.lines[self.row].len() {
            self.col += 1;
        } else if self.row + 1 < self.lines.len() {
            self.row += 1;
            self.col = 0;
        }
    }
    /// Up and down keep the column, past the end of a row too: 2D source
    /// is a grid, and typing there pads the row with blanks.
    pub fn up(&mut self, n: usize) {
        self.row = self.row.saturating_sub(n);
    }
    pub fn down(&mut self, n: usize) {
        self.row = (self.row + n).min(self.lines.len() - 1);
    }
    pub fn home(&mut self) {
        self.col = 0;
    }
    pub fn end(&mut self) {
        self.col = self.lines[self.row].len();
    }

    /// Pad the cursor row with blanks up to the cursor (before typing in
    /// the virtual space past its end).
    pub fn pad_to_cursor(&mut self) {
        let l = &mut self.lines[self.row];
        if l.len() < self.col {
            l.resize(self.col, ' ');
        }
    }

    /// Put the cursor on row:col (1-based, as PERR gives them; `None`:
    /// the end of the row).
    pub fn goto(&mut self, row: usize, col: Option<usize>) {
        self.row = row.clamp(1, self.lines.len()) - 1;
        self.col = match col {
            Some(c) => c.saturating_sub(1),
            None => self.lines[self.row].len(),
        };
    }

    fn blank(&self, r: usize) -> bool {
        self.lines[r].iter().all(|c| c.is_whitespace())
    }

    /// The rows (0-based, inclusive) of the definition at row `r`: the
    /// paragraph around it, between blank rows. A blank row gives the
    /// paragraph after it.
    pub fn definition_at(&self, r: usize) -> (usize, usize) {
        let mut r = r.min(self.lines.len() - 1);
        while self.blank(r) && r + 1 < self.lines.len() {
            r += 1;
        }
        let mut top = r;
        while top > 0 && !self.blank(top - 1) {
            top -= 1;
        }
        let mut bot = r;
        while bot + 1 < self.lines.len() && !self.blank(bot + 1) {
            bot += 1;
        }
        (top, bot)
    }

    /// Rows top..=bot as text.
    pub fn rows_text(&self, top: usize, bot: usize) -> String {
        let mut s = String::new();
        for l in &self.lines[top..=bot] {
            s.extend(l.iter());
            s.push('\n');
        }
        s
    }

    /// The rail columns of rows top..=bot: the column of each `╭`.
    pub fn rail_columns(&self, top: usize, bot: usize) -> Vec<usize> {
        let mut cols: Vec<usize> = (top..=bot)
            .flat_map(|r| {
                self.lines[r]
                    .iter()
                    .enumerate()
                    .filter(|(_, c)| **c == '╭')
                    .map(|(i, _)| i)
                    .collect::<Vec<_>>()
            })
            .collect();
        cols.sort();
        cols.dedup();
        cols
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const POWER: &str = include_str!("../../../../../examples/power.flt");

    fn typed(e: &mut Editor, s: &str) {
        for c in s.chars() {
            e.type_char(c);
        }
    }

    #[test]
    fn aliases_expand_as_typed() {
        let mut e = Editor::new("");
        typed(&mut e, ":mint Sq :(x:::Z:) :maps :(y:::Z:) :<-");
        assert_eq!(e.text(), "▪ Sq ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵\n");
        assert_eq!(e.col, e.lines[0].len());
        // Forth is left alone.
        let mut f = Editor::new("");
        typed(&mut f, ": SQ DUP * ;");
        assert_eq!(f.text(), ": SQ DUP * ;\n");
    }

    #[test]
    fn the_text_round_trips() {
        let e = Editor::new(POWER);
        assert_eq!(e.text(), POWER);
        assert!(!e.modified);
    }

    #[test]
    fn rails_stay_in_their_column() {
        let mut e = Editor::new(POWER);
        let r = 3; // the anchor row
        let rail = e.rail_after(r - 1, 0).unwrap();
        // Rename Power to Powers: the blank before ┊ goes.
        e.goto(r, Some(13));
        assert_eq!(e.lines[r - 1][e.col - 1], 'r');
        e.type_char('s');
        assert_eq!(e.rail_after(r - 1, 0), Some(rail));
        assert!(e.text().contains("▪ Powers ⎛"));
        // And back: Backspace gives the blank back.
        e.backspace();
        e.backspace();
        assert_eq!(e.rail_after(r - 1, 0), Some(rail));
        // The glyph that an alias leaves is shorter: rails still hold.
        typed(&mut e, ":Z");
        assert_eq!(e.rail_after(r - 1, 0), Some(rail));
        // Off: the rail moves.
        e.keep_rails = false;
        e.type_char('x');
        assert_eq!(e.rail_after(r - 1, 0), Some(rail + 1));
    }

    #[test]
    fn overwrite_keeps_columns() {
        let mut e = Editor::new("ab  ┊ x");
        e.overwrite = true;
        e.type_char('A');
        assert_eq!(e.text(), "Ab  ┊ x\n");
        e.goto(1, Some(1));
        e.keep_rails = false;
        typed(&mut e, ":Z");
        // :Z took two cells; ℤ and a blank fill them.
        assert_eq!(e.text(), "ℤ   ┊ x\n");
    }

    #[test]
    fn definitions_are_paragraphs() {
        let e = Editor::new("# a\nA\n\n\nB\nB\n\nC");
        assert_eq!(e.definition_at(0), (0, 1));
        assert_eq!(e.definition_at(2), (4, 5));
        assert_eq!(e.definition_at(5), (4, 5));
        assert_eq!(e.definition_at(7), (7, 7));
        let p = Editor::new(POWER);
        assert_eq!(p.definition_at(2), (0, 4));
        assert_eq!(p.rail_columns(0, 4), [40]);
    }

    #[test]
    fn typing_past_the_end_pads() {
        let mut e = Editor::new("ab\n");
        e.goto(1, Some(6));
        e.pad_to_cursor();
        e.type_char('┊');
        assert_eq!(e.text(), "ab   ┊\n");
    }
}
