//! `forthlet`: run Forthlet's Forth from the terminal.
//!
//! Boots the kernel, interprets the files, then each `-e` text, then
//! standard input (with ` ok` prompts at a terminal). End of input ends
//! the session, as does `BYE`.

use std::io::{BufRead, IsTerminal, Write};
use std::process::ExitCode;

mod glyphs;
mod rows;
mod tui;

use forthlet_embedded::embedded;
use forthlet_hostcalls::{host_fn, Caps};
use forthlet_version::version;
use forthlet_vm::{Status, Vm};

const USAGE: &str = "usage: forthlet [options] [file ...]

  -e, --eval TEXT    evaluate TEXT after the files (repeatable)
      --bare         skip lib/boot.fth: primitives only
      --image FILE   boot from a kernel image (default: the embedded lib/kernel.img)
      --stage-a      boot the Rust-built kernel instead of an image
      --max-steps N  stop after N VM steps (0: no limit)
      --glyphs       list the glyph aliases (:mint is ▪, :Z is ℤ, ...) and exit
      --expand       copy standard input to standard output with aliases expanded
      --stages FILE  show a .flt file's stages (source, lowered Forth, compiled) and exit
      --no-glyphs    do not expand aliases in lines typed at the REPL
      --tui [FILE]   the 2D editor over a REPL, one VM (FILE: a .flt to edit)
      --allow LIST   grant host calls: net, fs, exec, env, or all (comma-separated;
                     nothing by default; fs also covers writing files)
  -V, --version      print the version and exit
  -h, --help         print this help and exit";

#[derive(Debug, Default)]
struct Args {
    files: Vec<String>,
    evals: Vec<String>,
    max_steps: u64,
    bare: bool,
    image: Option<String>,
    stage_a: bool,
    no_glyphs: bool,
    tui: bool,
    caps: Caps,
}

fn parse(mut it: impl Iterator<Item = String>) -> Result<Option<Args>, String> {
    let mut a = Args::default();
    while let Some(arg) = it.next() {
        match arg.as_str() {
            "-h" | "--help" => {
                println!("{USAGE}");
                return Ok(None);
            }
            "-V" | "--version" => {
                for line in version::lines() {
                    println!("{line}");
                }
                return Ok(None);
            }
            "--bare" => a.bare = true,
            "--stage-a" => a.stage_a = true,
            "--no-glyphs" => a.no_glyphs = true,
            "--tui" => a.tui = true,
            "--allow" => a.caps.allow(&it.next().ok_or("--allow needs LIST")?)?,
            "--glyphs" => {
                print!("{}", glyphs::listing());
                return Ok(None);
            }
            "--expand" => {
                let mut text = String::new();
                std::io::Read::read_to_string(&mut std::io::stdin(), &mut text)
                    .map_err(|e| format!("--expand: {e}"))?;
                print!("{}", glyphs::expand(&text));
                return Ok(None);
            }
            "--stages" => {
                let f = it.next().ok_or("--stages needs FILE")?;
                if f.contains(char::is_whitespace) {
                    return Err(format!("--stages: the path cannot contain a blank: {f}"));
                }
                a.evals.push("INCLUDE tuplet.fth".into());
                a.evals.push(format!("FLT {f} STAGES"));
                a.evals.push("BYE".into());
            }
            "--image" => a.image = Some(it.next().ok_or("--image needs FILE")?),
            "-e" | "--eval" => a.evals.push(it.next().ok_or("-e needs TEXT")?),
            "--max-steps" => {
                let n = it.next().ok_or("--max-steps needs N")?;
                a.max_steps = n.parse().map_err(|_| format!("bad step count: {n}"))?;
            }
            s if s.starts_with('-') => return Err(format!("unknown option: {s}")),
            _ => a.files.push(arg),
        }
    }
    Ok(Some(a))
}

fn main() -> ExitCode {
    let args = match parse(std::env::args().skip(1)) {
        Ok(Some(a)) => a,
        Ok(None) => return ExitCode::SUCCESS,
        Err(e) => {
            eprintln!("forthlet: {e}\n{USAGE}");
            return ExitCode::from(2);
        }
    };
    if args.tui {
        if args.files.len() > 1 {
            eprintln!("forthlet: --tui takes one FILE to edit\n{USAGE}");
            return ExitCode::from(2);
        }
        return match tui::run(args.files.first().cloned(), &args.evals, args.caps) {
            Ok(()) => ExitCode::SUCCESS,
            Err(e) => {
                eprintln!("forthlet: {e}");
                ExitCode::from(1)
            }
        };
    }
    for f in &args.files {
        if !std::path::Path::new(f).is_file() {
            eprintln!("forthlet: no such file: {f}");
            return ExitCode::from(1);
        }
    }
    if embedded::lib_file(embedded::BOOT_PATH).is_none() {
        eprintln!(
            "forthlet: boot source not embedded: {}",
            embedded::BOOT_PATH
        );
        return ExitCode::from(1);
    }
    let mut vm = Vm::default();
    if let Err(e) = boot(&mut vm, &args) {
        eprintln!("forthlet: boot failed: {e}");
        return ExitCode::from(1);
    }
    vm.include = resolve;
    vm.host = Some(host_fn(args.caps));
    if !args.bare {
        vm.feed(b"INCLUDE boot.fth\n");
    }
    for f in &args.files {
        match std::fs::read(f) {
            Ok(mut src) => {
                src.push(b'\n');
                vm.feed(&src);
            }
            Err(e) => {
                eprintln!("forthlet: {f}: {e}");
                return ExitCode::from(1);
            }
        }
    }
    for e in &args.evals {
        vm.feed(e.as_bytes());
        vm.feed(b"\n");
    }
    let stdin = std::io::stdin();
    let interactive = stdin.is_terminal();
    if interactive {
        println!("{}", version::BANNER);
    }
    let mut stdin = stdin.lock();
    let mut stdout = std::io::stdout();
    let mut used: u64 = 0;
    let mut rows = rows::Rows::default();
    loop {
        let budget = match args.max_steps {
            0 => 0,
            n if used >= n => 1,
            n => n - used,
        };
        let before = vm.steps;
        let status = vm.run(budget);
        used += vm.steps - before;
        let _ = stdout.write_all(&vm.take_output());
        for (name, data) in vm.take_written_files() {
            if !args.caps.fs {
                eprintln!("forthlet: not writing {name}: start forthlet with --allow fs");
            } else if let Err(e) = std::fs::write(&name, &data) {
                eprintln!("forthlet: {name}: {e}");
            }
        }
        let _ = stdout.flush();
        match status {
            Status::Halted => return ExitCode::from((vm.exit_code & 0xFF) as u8),
            Status::StepLimit => {
                eprintln!("*** step limit ({} steps)", args.max_steps);
                return ExitCode::from(124);
            }
            Status::Fault(f) => {
                eprintln!("*** {f}");
                return ExitCode::from(1);
            }
            // The CLI answers HOST calls in process (defer_host is never
            // set), so nothing parks here.
            Status::HostCall => unreachable!("the CLI never defers host calls"),
            Status::NeedInput => {
                vm.prompt = interactive;
                if interactive && rows.open() {
                    // The continuation prompt: a 2D block is still open.
                    let _ = stdout.write_all("\u{2026} ".as_bytes());
                    let _ = stdout.flush();
                }
                let mut line = String::new();
                match stdin.read_line(&mut line) {
                    Ok(0) | Err(_) => match rows.finish() {
                        Some(block) => {
                            tuplet(&mut vm);
                            vm.feed(rows::compile_text(&block).as_bytes());
                        }
                        None => vm.close_input(),
                    },
                    Ok(_) => {
                        // At a terminal, `:mint` and friends become glyphs (on
                        // every line, a block's rows too).
                        if interactive && !args.no_glyphs {
                            line = glyphs::expand(&line);
                        }
                        let text = line.trim_end_matches('\n').trim_end_matches('\r');
                        match rows.push(text) {
                            rows::Line::Forth(_) => vm.feed(line.as_bytes()),
                            rows::Line::More => {}
                            rows::Line::Block(block) => {
                                tuplet(&mut vm);
                                vm.feed(rows::compile_text(&block).as_bytes());
                            }
                            rows::Line::Call(call) => {
                                tuplet(&mut vm);
                                vm.feed(rows::call_text(&call).as_bytes());
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Start the VM from a kernel image or, with `--stage-a` (or when no image
/// is embedded), from the kernel the Rust code builds.
fn boot(vm: &mut Vm, args: &Args) -> Result<(), String> {
    *vm = boot_vm(args.image.as_deref(), args.stage_a)?;
    Ok(())
}

/// A booted VM (see [`boot`]); the TUI's session starts from one too.
pub(crate) fn boot_vm(image: Option<&str>, stage_a: bool) -> Result<Vm, String> {
    let mut vm = Vm::default();
    let image = match image {
        Some(f) => Some(std::fs::read(f).map_err(|e| format!("{f}: {e}"))?),
        None if stage_a => None,
        None => embedded::lib_file(KERNEL_IMAGE).map(<[u8]>::to_vec),
    };
    match image {
        Some(img) => vm.load_image(&img).map_err(|e| e.to_string())?,
        None => vm.boot().map(|_| ()).map_err(|f| f.to_string())?,
    }
    Ok(vm)
}

/// The checked-in kernel image, built by `scripts/build-kernel.sh`.
const KERNEL_IMAGE: &str = "/forthlet/lib/kernel.img";

/// `INCLUDE`'s files: the embedded `forth/lib/` tree first, then the
/// file system.
pub(crate) fn resolve(name: &str) -> Option<Vec<u8>> {
    let embedded_path = format!("{}/{name}", embedded::LIB_ROOT);
    embedded::lib_file(&embedded_path)
        .map(<[u8]>::to_vec)
        .or_else(|| std::fs::read(name).ok())
}

/// Load the Tuplet front end (lib/tuplet.fth) before the first 2D row or
/// call typed at the prompt, unless it is loaded already.
fn tuplet(vm: &mut Vm) {
    if matches!(vm.find(b"TUPLET-ROWS"), Ok(None)) {
        vm.feed(b"INCLUDE tuplet.fth\n");
    }
}
