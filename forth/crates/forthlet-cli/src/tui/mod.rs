//! `forthlet --tui [FILE.flt]`: a 2D editor pane over a REPL pane, sharing
//! one VM (docs/forth-first-plan.md, "Interactive 2D definitions").
//!
//! Ctrl-Enter (or Ctrl-J, Alt-Enter, F5) compiles the definition at the
//! cursor (its paragraph) through the Forth front end; F6 compiles the
//! whole buffer. A `PERR kind row:col` moves the cursor to the cell.
//! Recompiling repoints the verb's registry entry, so calls at the prompt
//! run the new code. F2 steps the editor pane through the stages
//! (source, expanded, lowered, compiled). The app state is plain data
//! driven by [`App::key`]; tests draw it on ratatui's TestBackend.

pub mod editor;
pub mod session;

use editor::{Editor, RAILS};
use ratatui::crossterm::event::{self, Event, KeyCode, KeyEvent, KeyEventKind, KeyModifiers};
use ratatui::layout::{Constraint, Layout, Rect};
use ratatui::style::{Color, Modifier, Style};
use ratatui::text::{Line, Span};
use ratatui::widgets::{Block, Borders, Clear, Paragraph};
use ratatui::Frame;
use session::{Compiled, Session};
use unicode_width::UnicodeWidthChar;

/// The buffer when no file is given: Power and a call row, as in the
/// browser demo.
pub const DEFAULT: &str = "\
# Power, as 2D Tuplet: Ctrl-Enter compiles the definition at the cursor.
# The last row is a call: it runs once Power is compiled.
                                        ╭
                                        ┊ 1 ⟶
     ▪ Power ⎛nːℤ  eːℤ⎠ ───‣ ⎛pːℤ⎠  ⟵   ┊ loop e times     iff e is positive
                                        ┊    n ❪×❫⟶
                                        ╰
Power(2, 10)
";

pub const HELP: &str = "\
Editor (top)                         REPL (bottom)
  Ctrl-Enter, Ctrl-J, Alt-Enter, F5    Enter      run the line: Power(2, 10)
            compile the definition                 is a Tuplet call, the rest
            at the cursor (its paragraph)          is Forth
  F6        compile the whole buffer   Up/Down    history
  F2        stages: source, expanded,  PgUp/PgDn  scroll the output
            lowered, compiled
  Insert    insert / overwrite         Tab        editor <-> REPL
  Ctrl-R    rail keeping on / off      Ctrl-S     save   Ctrl-O  open
  :alias    becomes its glyph as       Ctrl-Q     quit (twice if modified)
            you type (:mint is ▪)      F1         this help
A PERR row:col moves the cursor to the cell. The rail column of the
definition at the cursor is shaded; a rail glyph out of it is red.";

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Focus {
    Editor,
    Repl,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Stage {
    Source,
    Expanded,
    Lowered,
    Compiled,
}

impl Stage {
    fn next(self) -> Stage {
        match self {
            Stage::Source => Stage::Expanded,
            Stage::Expanded => Stage::Lowered,
            Stage::Lowered => Stage::Compiled,
            Stage::Compiled => Stage::Source,
        }
    }
    fn title(self) -> &'static str {
        match self {
            Stage::Source => "1. Source",
            Stage::Expanded => "2. Expanded",
            Stage::Lowered => "3. Lowered: the Forth each definition becomes",
            Stage::Compiled => "4. Compiled: the threaded code in the dictionary",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Kind {
    Input,
    Output,
    Note,
    Error,
}

/// A prompt on the status line (open or save a file).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Ask {
    pub what: AskFor,
    pub text: String,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum AskFor {
    Open,
    SaveAs,
}

/// The last compile: what it covered and what it gave.
#[derive(Debug, Clone)]
pub struct LastCompile {
    pub top: usize,
    pub bot: usize,
    pub generation: u64,
    pub result: Compiled,
}

pub struct App {
    pub editor: Editor,
    pub session: Session,
    pub path: Option<String>,
    pub focus: Focus,
    pub stage: Stage,
    pub repl: Vec<(Kind, String)>,
    pub input: Vec<char>,
    pub icol: usize,
    pub history: Vec<String>,
    hpos: usize,
    /// Lines up from the bottom of the REPL output.
    pub repl_scroll: usize,
    pub status: String,
    pub last: Option<LastCompile>,
    /// The cell of the last error (0-based row, col).
    pub error_cell: Option<(usize, usize)>,
    pub ask: Option<Ask>,
    pub help: bool,
    pub quit: bool,
    quit_armed: bool,
    // View state, kept between frames.
    top: usize,
    left: usize,
    stage_scroll: usize,
}

impl App {
    /// A session with `text` in the editor (from `path`, if given).
    pub fn new(text: &str, path: Option<String>) -> Result<App, String> {
        Ok(App {
            editor: Editor::new(text),
            session: Session::new()?,
            path,
            focus: Focus::Editor,
            stage: Stage::Source,
            repl: vec![(Kind::Note, forthlet_version::version::BANNER.to_string())],
            input: vec![],
            icol: 0,
            history: vec![],
            hpos: 0,
            repl_scroll: 0,
            status: "F1 help  Ctrl-Enter compile  F2 stages  Tab REPL  Ctrl-Q quit".into(),
            last: None,
            error_cell: None,
            ask: None,
            help: false,
            quit: false,
            quit_armed: false,
            top: 0,
            left: 0,
            stage_scroll: 0,
        })
    }

    /// Open `path` (a file that does not exist yet is an empty buffer).
    pub fn open(path: &str) -> Result<App, String> {
        let text = match std::fs::read_to_string(path) {
            Ok(t) => t,
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => String::new(),
            Err(e) => return Err(format!("{path}: {e}")),
        };
        App::new(&text, Some(path.to_string()))
    }

    fn say(&mut self, kind: Kind, text: &str) {
        for l in text.trim_end_matches('\n').split('\n') {
            self.repl.push((kind, l.to_string()));
        }
        self.repl_scroll = 0;
    }

    /// Run Forth (the `-e` texts) and show what it printed.
    pub fn eval(&mut self, text: &str) {
        let out = self.session.eval(text);
        if !out.trim().is_empty() {
            self.say(Kind::Output, &out);
        }
    }

    // ---- compiling ----

    /// Compile the definition at the cursor (`whole`: the whole buffer).
    pub fn compile(&mut self, whole: bool) {
        let (top, bot) = if whole {
            (0, self.editor.lines.len() - 1)
        } else {
            self.editor.definition_at(self.editor.row)
        };
        let source = self.editor.rows_text(top, bot);
        let what = if whole { "the buffer".to_string() } else { format!("rows {}–{}", top + 1, bot + 1) };
        self.say(Kind::Note, &format!("── compiling {what} ──"));
        let result = self.session.compile(&source);
        self.error_cell = None;
        if let Some(p) = &result.error {
            let shown: String = result
                .lowered
                .lines()
                .chain(result.run.lines())
                .filter(|l| l.contains("PERR") || l.starts_with("error"))
                .map(|l| shift_perr(l, top))
                .collect::<Vec<_>>()
                .join("\n");
            self.say(Kind::Error, if shown.is_empty() { &result.lowered } else { &shown });
            self.editor.goto(p.row + top, p.col);
            self.error_cell = Some((self.editor.row, self.editor.col));
            self.status = format!(
                "PERR {} at {}:{}: {}",
                p.kind,
                self.editor.row + 1,
                p.col.map_or("end".to_string(), |c| c.to_string()),
                why(&p.kind)
            );
            self.stage = Stage::Source;
            self.focus = Focus::Editor;
        } else {
            if !result.run.trim().is_empty() {
                self.say(Kind::Output, &result.run);
            }
            let verbs = result.verbs.join(", ");
            self.status = if verbs.is_empty() {
                "compiled: no verbs (calls and declarations only)".into()
            } else {
                let call = result.verbs.first().map(|v| sample_call(v, &result.lowered)).unwrap_or_default();
                format!("compiled {verbs}: call it at the prompt, e.g. {call}")
            };
            self.say(Kind::Note, &self.status.clone());
        }
        self.last = Some(LastCompile {
            top,
            bot,
            generation: self.editor.generation,
            result,
        });
    }

    /// Step the stages view; the later stages compile first if the source
    /// changed since the last compile (or the cursor left that definition).
    pub fn next_stage(&mut self) {
        self.stage = self.stage.next();
        self.stage_scroll = 0;
        if matches!(self.stage, Stage::Lowered | Stage::Compiled) {
            let row = self.editor.row;
            let fresh = self.last.as_ref().is_some_and(|l| {
                l.generation == self.editor.generation && (l.top..=l.bot).contains(&row)
            });
            if !fresh {
                self.compile(false);
            }
        }
    }

    /// The text the editor pane shows in a stage other than the source.
    pub fn stage_text(&self) -> String {
        let (top, bot) = self.editor.definition_at(self.editor.row);
        let src = self.editor.rows_text(top, bot);
        match self.stage {
            Stage::Source => self.editor.text(),
            Stage::Expanded => format!("no macro calls, so the same as the source\n\n{src}"),
            Stage::Lowered => self.last.as_ref().map_or(String::new(), |l| l.result.lowered.clone()),
            Stage::Compiled => self.last.as_ref().map_or(String::new(), |l| {
                if l.result.compiled.is_empty() { l.result.lowered.clone() } else { l.result.compiled.clone() }
            }),
        }
    }

    // ---- files ----

    pub fn save(&mut self, path: &str) {
        match std::fs::write(path, self.editor.text()) {
            Ok(()) => {
                self.path = Some(path.to_string());
                self.editor.modified = false;
                self.status = format!("saved {path} ({} rows)", self.editor.lines.len());
            }
            Err(e) => self.status = format!("cannot save {path}: {e}"),
        }
    }

    pub fn load(&mut self, path: &str) {
        match std::fs::read_to_string(path) {
            Ok(t) => {
                self.editor.set_text(&t);
                self.path = Some(path.to_string());
                self.stage = Stage::Source;
                self.last = None;
                self.error_cell = None;
                self.status = format!("opened {path} ({} rows)", self.editor.lines.len());
            }
            Err(e) => self.status = format!("cannot open {path}: {e}"),
        }
    }

    // ---- keys ----

    pub fn key(&mut self, k: KeyEvent) {
        if k.kind == KeyEventKind::Release {
            return;
        }
        let ctrl = k.modifiers.contains(KeyModifiers::CONTROL);
        let alt = k.modifiers.contains(KeyModifiers::ALT);
        if self.help {
            self.help = false;
            return;
        }
        if self.ask.is_some() {
            self.ask_key(k);
            return;
        }
        let quit_armed = std::mem::take(&mut self.quit_armed);
        match k.code {
            KeyCode::Char('q') if ctrl => {
                if self.editor.modified && !quit_armed {
                    self.status = "the buffer is not saved: Ctrl-Q again quits, Ctrl-S saves".into();
                    self.quit_armed = true;
                } else {
                    self.quit = true;
                }
                return;
            }
            KeyCode::F(1) => {
                self.help = true;
                return;
            }
            KeyCode::Tab | KeyCode::BackTab => {
                self.focus = match self.focus {
                    Focus::Editor => Focus::Repl,
                    Focus::Repl => Focus::Editor,
                };
                return;
            }
            KeyCode::Char('s') if ctrl => {
                match self.path.clone() {
                    Some(p) => self.save(&p),
                    None => self.ask = Some(Ask { what: AskFor::SaveAs, text: String::new() }),
                }
                return;
            }
            KeyCode::Char('o') if ctrl => {
                self.ask = Some(Ask { what: AskFor::Open, text: String::new() });
                return;
            }
            KeyCode::F(5) => return self.compile(false),
            KeyCode::F(6) => return self.compile(true),
            KeyCode::Char('j') if ctrl => return self.compile(false),
            KeyCode::Enter if ctrl || alt => return self.compile(false),
            KeyCode::F(2) => return self.next_stage(),
            _ => {}
        }
        match self.focus {
            Focus::Editor => self.editor_key(k, ctrl),
            Focus::Repl => self.repl_key(k),
        }
    }

    fn ask_key(&mut self, k: KeyEvent) {
        let Some(ask) = self.ask.as_mut() else { return };
        match k.code {
            KeyCode::Esc => self.ask = None,
            KeyCode::Backspace => {
                ask.text.pop();
            }
            KeyCode::Char(c) => ask.text.push(c),
            KeyCode::Enter => {
                let ask = self.ask.take().unwrap();
                let p = ask.text.trim().to_string();
                if p.is_empty() {
                    return;
                }
                match ask.what {
                    AskFor::Open => self.load(&p),
                    AskFor::SaveAs => self.save(&p),
                }
            }
            _ => {}
        }
    }

    fn editor_key(&mut self, k: KeyEvent, ctrl: bool) {
        if self.stage != Stage::Source {
            // The other stages are read-only views: keys scroll them, Esc
            // (or any edit) goes back to the source.
            match k.code {
                KeyCode::Up => self.stage_scroll = self.stage_scroll.saturating_sub(1),
                KeyCode::Down => self.stage_scroll += 1,
                KeyCode::PageUp => self.stage_scroll = self.stage_scroll.saturating_sub(10),
                KeyCode::PageDown => self.stage_scroll += 10,
                _ => self.stage = Stage::Source,
            }
            return;
        }
        let e = &mut self.editor;
        match k.code {
            KeyCode::Char('r') if ctrl => {
                e.keep_rails = !e.keep_rails;
                self.status = format!("rail keeping {}", if e.keep_rails { "on" } else { "off" });
            }
            KeyCode::Char(c) if !ctrl => e.type_char(c),
            KeyCode::Enter => e.newline(),
            KeyCode::Backspace => e.backspace(),
            KeyCode::Delete => e.delete(),
            KeyCode::Left => e.left(),
            KeyCode::Right => e.right(),
            KeyCode::Up => e.up(1),
            KeyCode::Down => e.down(1),
            KeyCode::PageUp => e.up(20),
            KeyCode::PageDown => e.down(20),
            KeyCode::Home => e.home(),
            KeyCode::End => e.end(),
            KeyCode::Insert => e.overwrite = !e.overwrite,
            _ => {}
        }
    }

    fn repl_key(&mut self, k: KeyEvent) {
        match k.code {
            KeyCode::Char(c) if !k.modifiers.contains(KeyModifiers::CONTROL) => {
                self.input.insert(self.icol, c);
                self.icol += 1;
                // Aliases expand as typed here too.
                let before: String = self.input[..self.icol].iter().collect();
                if let Some(a) = crate::glyphs::aliases().into_iter().find(|a| before.ends_with(a.alias)) {
                    let n = a.alias.chars().count();
                    let g: Vec<char> = a.glyph.chars().collect();
                    self.input.splice(self.icol - n..self.icol, g.iter().copied());
                    self.icol = self.icol - n + g.len();
                }
            }
            KeyCode::Backspace if self.icol > 0 => {
                self.icol -= 1;
                self.input.remove(self.icol);
            }
            KeyCode::Delete if self.icol < self.input.len() => {
                self.input.remove(self.icol);
            }
            KeyCode::Left => self.icol = self.icol.saturating_sub(1),
            KeyCode::Right => self.icol = (self.icol + 1).min(self.input.len()),
            KeyCode::Home => self.icol = 0,
            KeyCode::End => self.icol = self.input.len(),
            KeyCode::Up if self.hpos > 0 => {
                self.hpos -= 1;
                self.input = self.history[self.hpos].chars().collect();
                self.icol = self.input.len();
            }
            KeyCode::Down => {
                self.hpos = (self.hpos + 1).min(self.history.len());
                self.input = self.history.get(self.hpos).map_or(vec![], |h| h.chars().collect());
                self.icol = self.input.len();
            }
            KeyCode::PageUp => self.repl_scroll = (self.repl_scroll + 5).min(self.repl.len()),
            KeyCode::PageDown => self.repl_scroll = self.repl_scroll.saturating_sub(5),
            KeyCode::Enter => {
                let line: String = self.input.drain(..).collect();
                self.icol = 0;
                self.enter(&line);
            }
            _ => {}
        }
    }

    /// Run a line typed at the REPL pane: echo it, then what it printed.
    pub fn enter(&mut self, line: &str) {
        if !line.trim().is_empty() {
            self.history.push(line.to_string());
        }
        self.hpos = self.history.len();
        self.say(Kind::Input, &format!("> {line}"));
        let out = self.session.line(line);
        let kind = if out.starts_with("error") || out.contains("PERR") || out.starts_with("***") {
            Kind::Error
        } else {
            Kind::Output
        };
        if !out.trim().is_empty() {
            self.say(kind, out.trim_end());
        }
    }

    // ---- drawing ----

    pub fn draw(&mut self, f: &mut Frame) {
        let [ed, repl, status] = Layout::vertical([
            Constraint::Min(6),
            Constraint::Percentage(35),
            Constraint::Length(1),
        ])
        .areas(f.area());
        self.draw_editor(f, ed);
        self.draw_repl(f, repl);
        self.draw_status(f, status);
        if self.help {
            let w = 80.min(f.area().width);
            let h = 15.min(f.area().height);
            let area = Rect::new((f.area().width - w) / 2, (f.area().height - h) / 2, w, h);
            f.render_widget(Clear, area);
            f.render_widget(
                Paragraph::new(HELP).block(Block::default().borders(Borders::ALL).title(" keys (any key closes) ")),
                area,
            );
        }
    }

    fn draw_editor(&mut self, f: &mut Frame, area: Rect) {
        let name = self.path.as_deref().unwrap_or("(new buffer)");
        let flags = format!(
            "{}{}{}",
            if self.editor.modified { " [+]" } else { "" },
            if self.editor.overwrite { " OVR" } else { "" },
            if self.editor.keep_rails { "" } else { " rails free" }
        );
        let focus = self.focus == Focus::Editor;
        let block = Block::default()
            .borders(Borders::ALL)
            .border_style(border(focus))
            .title(format!(" {name}{flags} — {} (F2) ", self.stage.title()));
        let inner = block.inner(area);
        f.render_widget(block, area);
        if self.stage != Stage::Source {
            let text = self.stage_text();
            let n = text.lines().count();
            self.stage_scroll = self.stage_scroll.min(n.saturating_sub(1));
            f.render_widget(Paragraph::new(text).scroll((self.stage_scroll as u16, 0)), inner);
            return;
        }
        let gutter = 4u16;
        let h = inner.height as usize;
        let w = inner.width.saturating_sub(gutter) as usize;
        let e = &self.editor;
        if e.row < self.top {
            self.top = e.row;
        } else if h > 0 && e.row >= self.top + h {
            self.top = e.row + 1 - h;
        }
        if e.col < self.left {
            self.left = e.col;
        } else if w > 0 && e.col >= self.left + w {
            self.left = e.col + 1 - w;
        }
        let (dtop, dbot) = e.definition_at(e.row);
        let rails = e.rail_columns(dtop, dbot);
        let mut lines = Vec::new();
        for r in self.top..(self.top + h).min(e.lines.len()) {
            let in_def = (dtop..=dbot).contains(&r);
            let mut spans = vec![Span::styled(
                format!("{:>3} ", r + 1),
                if in_def { Style::default().fg(Color::Yellow) } else { Style::default().fg(Color::DarkGray) },
            )];
            let l = e.line(r);
            let mut c = self.left;
            let mut width = 0;
            while width < w && (c < l.len() || (in_def && rails.iter().any(|&rc| rc >= c))) {
                let ch = l.get(c).copied().unwrap_or(' ');
                let mut st = Style::default();
                if in_def && rails.contains(&c) {
                    st = st.bg(Color::Rgb(40, 44, 60));
                }
                if in_def && RAILS.contains(&ch) && !rails.contains(&c) {
                    st = st.fg(Color::Red).add_modifier(Modifier::BOLD);
                }
                if self.error_cell == Some((r, c)) {
                    st = st.bg(Color::Red).fg(Color::White);
                }
                spans.push(Span::styled(ch.to_string(), st));
                width += ch.width().unwrap_or(1);
                c += 1;
            }
            lines.push(Line::from(spans));
        }
        f.render_widget(Paragraph::new(lines), inner);
        if focus && self.ask.is_none() && !self.help {
            let l = e.line(e.row);
            let x: usize = (self.left..e.col).map(|i| l.get(i).map_or(1, |c| c.width().unwrap_or(1))).sum();
            f.set_cursor_position((inner.x + gutter + x as u16, inner.y + (e.row - self.top) as u16));
        }
    }

    fn draw_repl(&mut self, f: &mut Frame, area: Rect) {
        let focus = self.focus == Focus::Repl;
        let block = Block::default()
            .borders(Borders::ALL)
            .border_style(border(focus))
            .title(" REPL: Power(2, 10) calls a verb; anything else is Forth (Tab) ");
        let inner = block.inner(area);
        f.render_widget(block, area);
        let h = inner.height.saturating_sub(1) as usize;
        let end = self.repl.len().saturating_sub(self.repl_scroll);
        let start = end.saturating_sub(h);
        let lines: Vec<Line> = self.repl[start..end]
            .iter()
            .map(|(k, t)| {
                let st = match k {
                    Kind::Input => Style::default().fg(Color::Cyan),
                    Kind::Output => Style::default(),
                    Kind::Note => Style::default().fg(Color::DarkGray),
                    Kind::Error => Style::default().fg(Color::Red),
                };
                Line::styled(t.clone(), st)
            })
            .collect();
        f.render_widget(Paragraph::new(lines), Rect { height: h as u16, ..inner });
        let prompt = Rect { y: inner.y + h as u16, height: 1, ..inner };
        let input: String = self.input.iter().collect();
        f.render_widget(Paragraph::new(format!("> {input}")), prompt);
        if focus && self.ask.is_none() && !self.help {
            let x: usize = self.input[..self.icol].iter().map(|c| c.width().unwrap_or(1)).sum();
            f.set_cursor_position((prompt.x + 2 + x as u16, prompt.y));
        }
    }

    fn draw_status(&mut self, f: &mut Frame, area: Rect) {
        if let Some(a) = &self.ask {
            let q = match a.what {
                AskFor::Open => "open .flt file: ",
                AskFor::SaveAs => "save as: ",
            };
            f.render_widget(Paragraph::new(format!("{q}{}", a.text)).style(Style::default().fg(Color::Yellow)), area);
            f.set_cursor_position((area.x + (q.len() + a.text.chars().count()) as u16, area.y));
            return;
        }
        let e = &self.editor;
        let pos = format!(" {}:{} ", e.row + 1, e.col + 1);
        let style = if self.status.starts_with("PERR") || self.status.starts_with("cannot") {
            Style::default().fg(Color::Red)
        } else {
            Style::default().fg(Color::Gray)
        };
        f.render_widget(
            Paragraph::new(Line::from(vec![
                Span::styled(pos, Style::default().add_modifier(Modifier::REVERSED)),
                Span::raw(" "),
                Span::styled(self.status.clone(), style),
            ])),
            area,
        );
    }
}

fn border(focus: bool) -> Style {
    if focus { Style::default().fg(Color::Cyan) } else { Style::default().fg(Color::DarkGray) }
}

/// `PERR kind r:c` with r moved down by `top` rows (errors name rows of
/// the paragraph sent; the editor shows rows of the buffer).
fn shift_perr(line: &str, top: usize) -> String {
    let Some(at) = line.find("PERR ") else { return line.to_string() };
    let mut parts: Vec<String> = line[at..].split(' ').map(str::to_string).collect();
    if let Some((r, c)) = parts.get(2).and_then(|rc| rc.split_once(':'))
        && let Ok(r) = r.parse::<usize>()
    {
        parts[2] = format!("{}:{c}", r + top);
    }
    format!("{}{}", &line[..at], parts.join(" "))
}

/// What a PERR kind means (the browser editor's table).
pub fn why(kind: &str) -> &'static str {
    match kind {
        "RAIL" => "a rail glyph is out of its column, or a ╭ has no ┊ in an anchor row",
        "BODY" => "the compiler does not know this row, or the verb has no rail",
        "SIG" => "the signature: ▪ name ⎛ins⎠ ───‣ ⎛outs⎠ ⟵",
        "VAR" => "a variable: ▪ name ː type",
        "TVAR" => "a tuple variable or its values",
        "MINT" => "▪ must be followed by a name",
        "CALL" => "a call: name(a, b)",
        "SLOT" => "{x} names no input, output or local",
        "HOST" => "a gen block for another host, and no plain gen do",
        "}FLT" => "a line that is just }FLT ends the source early",
        _ => "see the REPL pane",
    }
}

/// An example call with the verb's arity, from its lowered signature
/// `: Clamp ( x lo hi -- y )`.
fn sample_call(verb: &str, lowered: &str) -> String {
    let n = lowered
        .lines()
        .find_map(|l| l.strip_prefix(&format!(": {verb} (")))
        .and_then(|l| l.split("--").next())
        .map_or(0, |ins| ins.split_whitespace().count());
    let args: Vec<String> = match n {
        1 => vec!["5".into()],
        2 => vec!["2".into(), "10".into()],
        3 => vec!["15".into(), "0".into(), "10".into()],
        n => vec!["1".into(); n],
    };
    format!("{verb}({})", args.join(", "))
}

/// Run the app in the terminal until Ctrl-Q.
pub fn run(path: Option<String>, evals: &[String], caps: forthlet_hostcalls::Caps) -> Result<(), String> {
    use ratatui::crossterm::{
        event::{KeyboardEnhancementFlags, PopKeyboardEnhancementFlags, PushKeyboardEnhancementFlags},
        execute,
        terminal::supports_keyboard_enhancement,
    };
    let mut app = match &path {
        Some(p) => App::open(p)?,
        None => App::new(DEFAULT, None)?,
    };
    app.session.allow(caps);
    for e in evals {
        app.eval(e);
    }
    let mut terminal = ratatui::init();
    // Ctrl-Enter is only told apart from Enter with the kitty keyboard
    // protocol; elsewhere Ctrl-J, Alt-Enter and F5 do the same.
    let enhanced = supports_keyboard_enhancement().unwrap_or(false);
    if enhanced {
        let _ = execute!(
            std::io::stdout(),
            PushKeyboardEnhancementFlags(KeyboardEnhancementFlags::DISAMBIGUATE_ESCAPE_CODES)
        );
    }
    let result = (|| -> std::io::Result<()> {
        while !app.quit {
            terminal.draw(|f| app.draw(f))?;
            if let Event::Key(k) = event::read()? {
                app.key(k);
            }
        }
        Ok(())
    })();
    if enhanced {
        let _ = execute!(std::io::stdout(), PopKeyboardEnhancementFlags);
    }
    ratatui::restore();
    result.map_err(|e| e.to_string())
}

#[cfg(test)]
mod tests;
