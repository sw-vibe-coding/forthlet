//! The app driven headlessly: keys in, state and a TestBackend screen out.

use super::*;
use ratatui::backend::TestBackend;
use ratatui::Terminal;

const POWER: &str = include_str!("../../../../../examples/power.flt");

fn key(code: KeyCode) -> KeyEvent {
    KeyEvent::new(code, KeyModifiers::NONE)
}
fn ctrl(c: char) -> KeyEvent {
    KeyEvent::new(KeyCode::Char(c), KeyModifiers::CONTROL)
}
fn ctrl_enter() -> KeyEvent {
    KeyEvent::new(KeyCode::Enter, KeyModifiers::CONTROL)
}
fn typed(app: &mut App, s: &str) {
    for c in s.chars() {
        app.key(key(KeyCode::Char(c)));
    }
}

/// The screen as text, one row per line.
fn screen(app: &mut App) -> String {
    let mut t = Terminal::new(TestBackend::new(110, 36)).unwrap();
    t.draw(|f| app.draw(f)).unwrap();
    let buf = t.backend().buffer().clone();
    let mut s = String::new();
    for y in 0..buf.area.height {
        for x in 0..buf.area.width {
            s.push_str(buf[(x, y)].symbol());
        }
        s.push('\n');
    }
    s
}

fn outputs(app: &App) -> Vec<String> {
    app.repl.iter().filter(|(k, _)| *k == Kind::Output).map(|(_, t)| t.trim().to_string()).collect()
}

#[test]
fn compile_the_default_and_its_call_row_runs() {
    let mut app = App::new(DEFAULT, None).unwrap();
    app.editor.goto(5, Some(1));
    app.key(ctrl_enter());
    assert!(app.status.starts_with("compiled Power"), "{}", app.status);
    assert_eq!(outputs(&app).last().unwrap(), "1024");
    let s = screen(&mut app);
    assert!(s.contains("▪ Power ⎛nːℤ  eːℤ⎠ ───‣ ⎛pːℤ⎠  ⟵   ┊ loop e times"), "{s}");
    assert!(s.contains("compiled Power: call it at the prompt, e.g. Power(2, 10)"), "{s}");
}

#[test]
fn the_repl_calls_what_the_editor_compiled() {
    let mut app = App::new(POWER, None).unwrap();
    app.key(ctrl('j'));
    app.key(key(KeyCode::Tab));
    assert_eq!(app.focus, Focus::Repl);
    typed(&mut app, "Power(3, 4)");
    app.key(key(KeyCode::Enter));
    typed(&mut app, "2 3 + .");
    app.key(key(KeyCode::Enter));
    assert_eq!(outputs(&app), ["81", "5"]);
    let s = screen(&mut app);
    assert!(s.contains("> Power(3, 4)") && s.contains("81"), "{s}");
    // History.
    app.key(key(KeyCode::Up));
    app.key(key(KeyCode::Up));
    assert_eq!(app.input.iter().collect::<String>(), "Power(3, 4)");
}

#[test]
fn recompiling_repoints_the_verb() {
    let mut app = App::new(POWER, None).unwrap();
    app.key(key(KeyCode::F(5)));
    app.enter("Power(2, 10)");
    // Seed 2 instead of 1: the same call now gives twice as much.
    app.editor.goto(2, Some(43));
    assert_eq!(app.editor.lines[1][42], '1');
    app.key(key(KeyCode::Insert));
    typed(&mut app, "2");
    app.key(ctrl_enter());
    app.enter("Power(2, 10)");
    assert_eq!(outputs(&app), ["1024", "2048"]);
}

#[test]
fn an_error_moves_the_cursor_to_its_cell() {
    // One rail glyph a column to the right.
    let bad = POWER.replacen("                                        ┊    n", "                                         ┊    n", 1);
    let mut app = App::new(&format!("# above\n\n{bad}"), None).unwrap();
    app.editor.goto(5, Some(1));
    app.key(ctrl_enter());
    assert!(app.status.starts_with("PERR RAIL at 6:41"), "{}", app.status);
    // Rows count in the buffer, not the paragraph sent.
    assert_eq!((app.editor.row, app.editor.col), (5, 40));
    assert_eq!(app.error_cell, Some((5, 40)));
    assert!(app.repl.iter().any(|(k, t)| *k == Kind::Error && t.contains("PERR RAIL 6:41")));
    let s = screen(&mut app);
    assert!(s.contains("PERR RAIL at 6:41"), "{s}");
}

#[test]
fn glyph_aliases_expand_as_typed() {
    let mut app = App::new("", None).unwrap();
    typed(&mut app, ":mint Square :(x:::Z:) :maps :(y:::Z:)  :<- forth :[ DUP * :]");
    assert_eq!(app.editor.text(), "▪ Square ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠  ⟵ forth ⟦ DUP * ⟧\n");
    app.key(ctrl_enter());
    app.enter("Square(12)");
    assert_eq!(outputs(&app).last().unwrap(), "144");
}

#[test]
fn stages_view() {
    let mut app = App::new(POWER, None).unwrap();
    app.key(key(KeyCode::F(2)));
    assert_eq!(app.stage, Stage::Expanded);
    assert!(screen(&mut app).contains("no macro calls"));
    // Lowered compiles first: nothing was compiled yet.
    app.key(key(KeyCode::F(2)));
    assert_eq!(app.stage, Stage::Lowered);
    let s = screen(&mut app);
    assert!(s.contains("3. Lowered") && s.contains(": Power ( n e -- p )"), "{s}");
    app.key(key(KeyCode::F(2)));
    let s = screen(&mut app);
    assert!(s.contains("4. Compiled"), "{s}");
    // Any edit key goes back to the source, without editing.
    app.key(key(KeyCode::Char('x')));
    assert_eq!(app.stage, Stage::Source);
    assert_eq!(app.editor.text(), POWER);
}

#[test]
fn rails_are_shown_and_kept() {
    let mut app = App::new(POWER, None).unwrap();
    app.editor.goto(3, Some(13));
    typed(&mut app, "s");
    assert!(app.editor.text().contains("▪ Powers ⎛nːℤ  eːℤ⎠ ───‣ ⎛pːℤ⎠  ⟵  ┊"));
    app.key(ctrl_enter());
    assert!(app.status.starts_with("compiled Powers"), "{}", app.status);
    app.key(ctrl('r'));
    assert!(!app.editor.keep_rails);
    assert!(screen(&mut app).contains("rails free"));
}

#[test]
fn save_and_open() {
    let dir = std::env::temp_dir().join(format!("forthlet-tui-{}", std::process::id()));
    std::fs::create_dir_all(&dir).unwrap();
    let path = dir.join("p.flt").display().to_string();
    let mut app = App::new(POWER, None).unwrap();
    app.key(ctrl('s'));
    assert_eq!(app.ask.as_ref().map(|a| a.what), Some(AskFor::SaveAs));
    typed(&mut app, &path);
    app.key(key(KeyCode::Enter));
    assert_eq!(std::fs::read_to_string(&path).unwrap(), POWER);
    assert_eq!(app.path.as_deref(), Some(path.as_str()));
    // Open it in a fresh app, edit, Ctrl-S saves in place.
    let mut b = App::open(&path).unwrap();
    assert_eq!(b.editor.text(), POWER);
    b.editor.goto(6, None);
    b.key(key(KeyCode::Enter));
    typed(&mut b, "Power(2, 3)");
    b.key(ctrl('s'));
    assert!(std::fs::read_to_string(&path).unwrap().ends_with("╰\nPower(2, 3)\n"));
    assert!(!b.editor.modified);
    // Ctrl-O.
    let mut c = App::new("", None).unwrap();
    c.key(ctrl('o'));
    typed(&mut c, &path);
    c.key(key(KeyCode::Enter));
    assert!(c.editor.text().contains("Power(2, 3)"));
    std::fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn quit_asks_twice_when_modified() {
    let mut app = App::new("", None).unwrap();
    app.key(ctrl('q'));
    assert!(app.quit);
    let mut b = App::new("", None).unwrap();
    typed(&mut b, "x");
    b.key(ctrl('q'));
    assert!(!b.quit);
    b.key(ctrl('q'));
    assert!(b.quit);
}

#[test]
fn every_compiling_gallery_example_compiles_in_the_editor() {
    for name in ["power", "factorial", "triangle", "clamp", "abs", "gcd", "near", "sum-squares", "collatz", "inline-forth"] {
        let path = format!("{}/../../../examples/{name}.flt", env!("CARGO_MANIFEST_DIR"));
        let mut app = App::open(&path).unwrap();
        app.key(key(KeyCode::F(6)));
        assert!(app.status.starts_with("compiled "), "{name}: {}", app.status);
    }
}
