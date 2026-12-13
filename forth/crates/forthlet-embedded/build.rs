//! Embed the Forth library tree `forth/lib/` (feature `embed-lib`, on by
//! default) so every host, including the browser, can load the same Forth
//! source. Adapted from reva-fork's reva-embedded build script (see
//! forth/PROVENANCE.md); the help index was dropped.
use std::fmt::Write as _;
use std::path::{Path, PathBuf};

fn walk(dir: &Path, rel: &str, out: &mut Vec<(String, PathBuf)>) {
    let Ok(entries) = std::fs::read_dir(dir) else {
        return;
    };
    for e in entries.flatten() {
        let name = e.file_name().to_string_lossy().into_owned();
        let r = if rel.is_empty() {
            name.clone()
        } else {
            format!("{rel}/{name}")
        };
        let p = e.path();
        if p.is_dir() {
            walk(&p, &r, out);
        } else if p.is_file() {
            out.push((r, p));
        }
    }
}

fn main() {
    let lib = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../lib");
    println!("cargo:rerun-if-changed={}", lib.display());
    let mut files = Vec::new();
    if std::env::var_os("CARGO_FEATURE_EMBED_LIB").is_some() {
        walk(&lib, "", &mut files);
        // The Tuplet front end, from the repository root, as lib/tuplet/:
        // lib/tuplet.fth loads it (forthlet --stages, the browser).
        let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
        for (rel, path) in [
            ("tuplet/forthlet.fth", root.join("forthlet.fth")),
            ("tuplet/host.fth", root.join("host/new.fth")),
        ] {
            println!("cargo:rerun-if-changed={}", path.display());
            if path.is_file() {
                files.push((rel.to_string(), path));
            }
        }
        // The example sources, so the browser can compile them (FLT tuplet/power.flt).
        println!("cargo:rerun-if-changed={}", root.join("examples").display());
        walk(&root.join("examples"), "tuplet", &mut files);
        files.retain(|(r, _)| !r.starts_with("tuplet/") || r.ends_with(".fth") || r.ends_with(".flt"));
        let src = root.join("src");
        println!("cargo:rerun-if-changed={}", src.display());
        walk(&src, "tuplet", &mut files);
    }
    // Every embedded file, so an edit to one (not only adding or removing
    // one, which is all a directory's change tracks) rebuilds.
    for (_, path) in &files {
        println!("cargo:rerun-if-changed={}", path.display());
    }
    files.sort();
    let mut src = String::from("pub static LIB_FILES: &[(&str, &[u8])] = &[\n");
    for (rel, path) in &files {
        let abs = path.canonicalize().unwrap_or_else(|_| path.clone());
        writeln!(
            src,
            "    ({rel:?}, include_bytes!({:?})),",
            abs.display().to_string()
        )
        .unwrap();
    }
    src.push_str("];\n");
    let out = PathBuf::from(std::env::var_os("OUT_DIR").unwrap()).join("lib_files.rs");
    std::fs::write(out, src).unwrap();
}
