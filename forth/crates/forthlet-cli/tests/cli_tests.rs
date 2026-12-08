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
