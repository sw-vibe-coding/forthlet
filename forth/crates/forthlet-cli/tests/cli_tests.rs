use std::process::Command;

fn forthlet(args: &[&str]) -> std::process::Output {
    Command::new(env!("CARGO_BIN_EXE_forthlet"))
        .args(args)
        .output()
        .expect("run forthlet")
}

#[test]
fn starts_and_exits_cleanly() {
    let out = forthlet(&[]);
    assert!(out.status.success());
    assert!(out.stdout.is_empty());
}

#[test]
fn evaluates_forth() {
    let out = forthlet(&["-e", ": SQ DUP * ; 7 SQ . 2 3 + ."]);
    assert!(out.status.success());
    assert_eq!(String::from_utf8_lossy(&out.stdout), "49 5 ");
}

#[test]
fn reports_unknown_words() {
    let out = forthlet(&["-e", "NOSUCH"]);
    assert!(out.status.success());
    assert_eq!(String::from_utf8_lossy(&out.stdout), "NOSUCH ?\n");
}

#[test]
fn step_limit_exits_124() {
    let src = ": BEGIN HERE @ ; IMMEDIATE
               : AGAIN ['] BRANCH , HERE @ - , ; IMMEDIATE
               : F BEGIN AGAIN ; F";
    let out = forthlet(&["--max-steps", "1000", "-e", src]);
    assert_eq!(out.status.code(), Some(124));
}

#[test]
fn version_names_forthlet() {
    let out = forthlet(&["-V"]);
    assert!(out.status.success());
    assert!(String::from_utf8_lossy(&out.stdout).starts_with("forthlet "));
}

#[test]
fn missing_file_fails() {
    let out = forthlet(&["no-such-file.fth"]);
    assert_eq!(out.status.code(), Some(1));
}

#[test]
fn unknown_option_fails() {
    let out = forthlet(&["--bogus"]);
    assert_eq!(out.status.code(), Some(2));
}

/// Run forthlet with `input` piped to standard input.
fn piped(input: &str) -> String {
    use std::io::Write;
    let mut child = Command::new(env!("CARGO_BIN_EXE_forthlet"))
        .stdin(std::process::Stdio::piped())
        .stdout(std::process::Stdio::piped())
        .spawn()
        .expect("run forthlet");
    child.stdin.take().unwrap().write_all(input.as_bytes()).unwrap();
    let out = child.wait_with_output().unwrap();
    assert!(out.status.success());
    String::from_utf8_lossy(&out.stdout).into_owned()
}

const POWER: &str = include_str!("../../../../examples/power.flt");

#[test]
fn a_pasted_2d_definition_compiles_at_the_prompt() {
    let out = piped(&format!("{POWER}Power(2, 10)\n2 3 + .\n"));
    assert_eq!(out, "compiled Power\n1024 \n5 ");
}

#[test]
fn a_one_row_definition_compiles_from_one_line() {
    let out = piped("     ▪ Sq ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠  ⟵ forth ⟦ DUP * ⟧\nSq(12)\n");
    assert_eq!(out, "compiled Sq\n144 \n");
}

#[test]
fn an_unclosed_rail_at_end_of_input_is_perr_rail() {
    let open = POWER.trim_end().strip_suffix('╰').unwrap();
    let out = piped(open);
    assert!(out.starts_with("PERR RAIL "), "{out}");
    assert!(!out.contains("compiled"), "{out}");
}

#[test]
fn raw_flt_input_is_still_forth() {
    // FLT{ ... }FLT is Forth reading its own raw lines: rows pass through.
    let out = piped(&format!("INCLUDE tuplet.fth\nFLT{{\n{POWER}Power(2, 3)\n}}FLT\nFLT-SRC TUPLET\n"));
    assert_eq!(out.trim(), "8");
}

#[cfg(unix)]
#[test]
fn host_calls_need_allow() {
    let src = r#"S" echo hi; exit 3" RUN . TYPE"#;
    let denied = forthlet(&["-e", src]);
    assert_eq!(
        String::from_utf8_lossy(&denied.stdout),
        "-1 host call proc.run not allowed: start forthlet with --allow exec"
    );
    let allowed = forthlet(&["--allow", "exec", "-e", src]);
    assert_eq!(String::from_utf8_lossy(&allowed.stdout), "3 hi\n");
    let dir = forthlet(&["--allow", "fs", "-e", r#"S" ../../../images" DIR . LINES ."#]);
    let out = String::from_utf8_lossy(&dir.stdout).to_string();
    assert!(out.starts_with("0 ") && out.trim() != "0 0", "{out}");
}

#[test]
fn written_files_need_allow_fs() {
    let dir = std::env::temp_dir().join(format!("forthlet-w-{}", std::process::id()));
    std::fs::create_dir_all(&dir).unwrap();
    let path = dir.join("w.txt").display().to_string();
    let src = format!(r#"S" {path}" W/O CREATE-FILE DROP CLOSE-FILE DROP"#);
    let out = forthlet(&["-e", &src]);
    assert!(String::from_utf8_lossy(&out.stderr).contains("--allow fs"));
    assert!(!std::path::Path::new(&path).exists());
    forthlet(&["--allow", "fs", "-e", &src]);
    assert!(std::path::Path::new(&path).exists());
    std::fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn bad_allow_is_a_usage_error() {
    assert_eq!(forthlet(&["--allow", "disk"]).status.code(), Some(2));
}
