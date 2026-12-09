//! # forthlet-host — the host side of Forthlet's Forth
//!
//! What a host (the CLI, the web module, the desktop app) and the VM agree
//! on, with no VM inside: the [`host::Host`] traits and a buffer host, host
//! calls ([`hostcall`]), the virtual file system ([`vfs`]), the sources
//! compiled into the binary ([`embedded`]: `lib/`), this build's
//! [`version`], and character encodings ([`charset`]).  The parts are
//! their own crates (components host-base, vfs, host); this facade keeps
//! their old paths, and forthlet-vm re-exports them again.

pub mod host;
pub mod vfs;

pub use forthlet_charset::charset;
pub use forthlet_embedded::embedded;
pub use forthlet_hostcall::hostcall;
pub use forthlet_version::version;
pub use host::{BufferHost, Host};
