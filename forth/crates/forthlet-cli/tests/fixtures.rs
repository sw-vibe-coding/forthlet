//! Forth fixtures: each `forth/tests/fixtures/NAME.fth` runs through the
//! `forthlet` command (with the boot layers), and its output must equal
//! `NAME.out` byte for byte.

use std::path::Path;
use std::process::{Command, Stdio};

#[test]
fn fixtures_match_expected_output() {
    let dir = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../tests/fixtures");
    let mut names: Vec<_> = std::fs::read_dir(&dir)
        .expect("fixtures directory")
        .filter_map(|e| e.ok().map(|e| e.path()))
        .filter(|p| p.extension().is_some_and(|x| x == "fth"))
        .collect();
    names.sort();
    assert!(names.len() >= 9, "too few fixtures: {}", names.len());
    let mut failures = Vec::new();
    for fth in &names {
        let out = Command::new(env!("CARGO_BIN_EXE_forthlet"))
            .args(["--max-steps", "10000000"])
            .arg(fth)
            .stdin(Stdio::null())
            .output()
            .expect("run forthlet");
        let expected = std::fs::read(fth.with_extension("out")).expect("expected output");
        if out.stdout != expected || !out.status.success() {
            failures.push(format!(
                "{}: status {:?}\n--- expected\n{}--- got\n{}{}",
                fth.display(),
                out.status.code(),
                String::from_utf8_lossy(&expected),
                String::from_utf8_lossy(&out.stdout),
                String::from_utf8_lossy(&out.stderr),
            ));
        }
    }
    assert!(failures.is_empty(), "{}", failures.join("\n"));
}

#[test]
fn boot_is_silent() {
    let out = Command::new(env!("CARGO_BIN_EXE_forthlet"))
        .stdin(Stdio::null())
        .output()
        .unwrap();
    assert!(out.status.success());
    assert!(
        out.stdout.is_empty(),
        "{}",
        String::from_utf8_lossy(&out.stdout)
    );
}

#[test]
fn bare_kernel_has_no_layers() {
    let out = Command::new(env!("CARGO_BIN_EXE_forthlet"))
        .args(["--bare", "-e", "1 2 SWAP . . CR"])
        .stdin(Stdio::null())
        .output()
        .unwrap();
    assert_eq!(String::from_utf8_lossy(&out.stdout), "1 2 CR ?\n");
}
