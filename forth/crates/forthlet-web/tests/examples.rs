//! The live demo's examples (`pages/examples/*.fth`) run through the same
//! boot and run path as the browser, and must print `NAME.out` exactly.
//! `BLESS=1 cargo test -p forthlet-web` rewrites the `.out` files.

use std::path::{Path, PathBuf};

use forthlet_web::{boot, run};

fn examples_dir() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../../pages/examples")
}

/// Boot, feed `src`, run to the end of input; the output.
fn session(src: &[u8]) -> String {
    let mut vm = boot().expect("boot");
    vm.feed(src);
    vm.close_input();
    let mut out = Vec::new();
    loop {
        let (code, text) = run(&mut vm, 1_000_000);
        out.extend_from_slice(&text);
        match code {
            2 => continue,
            0 => break,
            // A parked host call (status 4): answered as the browser's worker
            // does (pages/forthlet-worker.js) for every service but net.get,
            // which it fetches; no example here asks for it.
            4 => {
                let req = vm.take_host_request().unwrap_or_default();
                let service = req.split(' ').next().unwrap_or_default().to_string();
                vm.answer_host(3, format!("no host service {service} in the browser").into_bytes());
            }
            c => panic!("status {c}: {}", String::from_utf8_lossy(&out)),
        }
    }
    String::from_utf8(out).expect("UTF-8 output")
}

#[test]
fn examples_print_their_expected_output() {
    let dir = examples_dir();
    let mut names: Vec<_> = std::fs::read_dir(&dir)
        .expect("pages/examples")
        .filter_map(|e| e.ok().map(|e| e.path()))
        .filter(|p| p.extension().is_some_and(|x| x == "fth"))
        .collect();
    names.sort();
    assert!(names.len() >= 7, "too few examples");
    let bless = std::env::var_os("BLESS").is_some();
    let mut failures = Vec::new();
    for fth in &names {
        let got = session(&std::fs::read(fth).unwrap());
        let out = fth.with_extension("out");
        if bless {
            std::fs::write(&out, &got).unwrap();
            continue;
        }
        let want = std::fs::read_to_string(&out).unwrap_or_default();
        if got != want {
            failures.push(format!("{}\n--- want\n{want}--- got\n{got}", fth.display()));
        }
    }
    assert!(failures.is_empty(), "{}", failures.join("\n"));
}

#[test]
fn manifest_lists_every_example() {
    let dir = examples_dir();
    let manifest = std::fs::read_to_string(dir.join("../examples.json")).expect("examples.json");
    for e in std::fs::read_dir(&dir).unwrap() {
        let name = e.unwrap().file_name().into_string().unwrap();
        if name.ends_with(".fth") {
            assert!(
                manifest.contains(&format!("\"{name}\"")),
                "{name} not in examples.json"
            );
        }
    }
}

#[test]
fn interrupt_returns_to_quit() {
    let mut vm = boot().expect("boot");
    vm.feed(b": SPIN BEGIN 0 UNTIL ; SPIN\n");
    let (code, _) = run(&mut vm, 5_000_000);
    assert_eq!(code, 2, "SPIN never ends");
    assert!(vm.interrupt());
    vm.feed(b"6 7 * .\n");
    vm.close_input();
    let (code, out) = run(&mut vm, 1_000_000);
    assert_eq!(code, 0);
    assert_eq!(String::from_utf8(out).unwrap(), "interrupted\n42 ");
}
