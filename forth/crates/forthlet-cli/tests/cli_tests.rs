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
    assert!(String::from_utf8_lossy(&out.stdout).starts_with("Forthlet Forth "));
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
