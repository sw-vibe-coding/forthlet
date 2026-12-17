//! Forth fixtures: each `forth/tests/fixtures/NAME.fth` runs through the
//! `forthlet` command (with the boot layers), and its output must equal
//! `NAME.out` byte for byte.

use std::path::Path;
use std::process::{Command, Stdio};

#[test]
fn fixtures_match_expected_output() {
    run_fixtures(&[]);
}

#[test]
fn fixtures_match_on_the_stage_a_kernel() {
    run_fixtures(&["--stage-a"]);
}

fn run_fixtures(boot: &[&str]) {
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
            .args(boot)
            .arg(fth)
            .stdin(Stdio::null())
            .output()
            .expect("run forthlet");
        let expected = std::fs::read(fth.with_extension("out")).expect("expected output");
        if out.stdout != expected || !out.status.success() {
            failures.push(format!(
                "{} {boot:?}: status {:?}\n--- expected\n{}--- got\n{}{}",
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

/// The cross-compiler on `boot`'s kernel: the image it builds.
fn xcomp(boot: &[&str], tag: &str) -> Vec<u8> {
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../..");
    let out = std::env::temp_dir().join(format!("forthlet-xcomp-{}-{tag}.img", std::process::id()));
    let status = Command::new(env!("CARGO_BIN_EXE_forthlet"))
        .current_dir(&root)
        .args(["--allow", "fs"])
        .args(boot)
        .arg("lib/xcomp.fth")
        .args(["-e", "XC-COMPILE INCLUDE lib/kernel.fth"])
        .args(["-e", &format!("XC-SAVE {}", out.display()), "-e", "BYE"])
        .stdin(Stdio::null())
        .status()
        .expect("run forthlet");
    assert!(status.success());
    let img = std::fs::read(&out).expect("xcomp wrote an image");
    let _ = std::fs::remove_file(&out);
    img
}

#[test]
fn checked_in_kernel_image_is_current() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../..");
    let checked_in = std::fs::read(root.join("lib/kernel.img")).expect("lib/kernel.img");
    assert!(
        xcomp(&["--stage-a"], "a") == checked_in,
        "lib/kernel.img is stale: run scripts/build-kernel.sh"
    );
}

#[test]
fn kernel_image_rebuilds_itself() {
    let from_image = xcomp(&[], "self");
    let from_stage_a = xcomp(&["--stage-a"], "a2");
    assert!(
        from_image == from_stage_a,
        "image and stage-A builds differ"
    );
}
