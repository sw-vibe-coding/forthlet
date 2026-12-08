//! `forthlet`: run Forthlet's Forth from the terminal.
//!
//! Boots the kernel, interprets the files, then each `-e` text, then
//! standard input (with ` ok` prompts at a terminal). End of input ends
//! the session, as does `BYE`.

use std::io::{BufRead, IsTerminal, Write};
use std::process::ExitCode;

use forthlet_vm::{Status, Vm};
use reva_embedded::embedded;
use reva_version::version;

const USAGE: &str = "usage: forthlet [options] [file ...]

  -e, --eval TEXT    evaluate TEXT after the files (repeatable)
      --bare         skip lib/boot.fth: primitives only
      --max-steps N  stop after N VM steps (0: no limit)
  -V, --version      print the version and exit
  -h, --help         print this help and exit";

#[derive(Debug, Default)]
struct Args {
    files: Vec<String>,
    evals: Vec<String>,
    max_steps: u64,
    bare: bool,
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
    if let Err(f) = vm.boot() {
        eprintln!("forthlet: boot failed: {f}");
        return ExitCode::from(1);
    }
    vm.include = resolve;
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
        let _ = stdout.flush();
        match status {
            Status::Halted => return ExitCode::SUCCESS,
            Status::StepLimit => {
                eprintln!("*** step limit ({} steps)", args.max_steps);
                return ExitCode::from(124);
            }
            Status::Fault(f) => {
                eprintln!("*** {f}");
                return ExitCode::from(1);
            }
            Status::NeedInput => {
                vm.prompt = interactive;
                let mut line = String::new();
                match stdin.read_line(&mut line) {
                    Ok(0) | Err(_) => vm.close_input(),
                    Ok(_) => vm.feed(line.as_bytes()),
                }
            }
        }
    }
}

/// `INCLUDE`'s files: the embedded `forth/lib/` tree first, then the
/// file system.
fn resolve(name: &str) -> Option<Vec<u8>> {
    let embedded_path = format!("{}/{name}", embedded::LIB_ROOT);
    embedded::lib_file(&embedded_path)
        .map(<[u8]>::to_vec)
        .or_else(|| std::fs::read(name).ok())
}
