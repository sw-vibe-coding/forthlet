//! # forthlet-stdfs — the real file system, for the Forth file words on the command line.
//!
//! Paths are resolved against the process's working directory (which
//! `chdir` changes).  The virtual install prefix `/forthlet/` maps to
//! forthlet-hostpath's `install_root`; below it, `lib/` falls back to the copy compiled into
//! the core when the file is not on disk, so an installed `forthlet` binary
//! runs `needs` without a checkout.

pub mod dirs;
pub mod files;
pub mod meta;
pub mod stdfs;
