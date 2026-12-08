//! `forthlet`: run Forthlet's Forth from the terminal.
//!
//! Step-2 stub: parses the command line, checks that the files exist and
//! that the boot source is embedded, prints the banner, runs the (empty)
//! VM and exits. Steps 3-4 make it a real REPL.

use std::process::ExitCode;

use forthlet_vm::{Status, Vm};
use reva_embedded::embedded;
use reva_version::version;

const USAGE: &str = "usage: forthlet [options] [file ...]

  -e, --eval TEXT    evaluate TEXT after the files (repeatable)
      --max-steps N  stop after N VM steps (0: no limit)
  -V, --version      print the version and exit
  -h, --help         print this help and exit";

#[derive(Debug, Default)]
struct Args {
    files: Vec<String>,
    evals: Vec<String>,
    max_steps: u64,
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
    println!("{}", version::BANNER);
    let mut vm = Vm {
        max_steps: args.max_steps,
        ..Vm::default()
    };
    match vm.run() {
        Status::Halted => ExitCode::SUCCESS,
        Status::StepLimit => {
            eprintln!("*** step limit");
            ExitCode::from(124)
        }
    }
}
