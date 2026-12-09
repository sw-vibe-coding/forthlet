//! # forthlet-macros — boilerplate as macros, for the Forthlet crates
//!
//! `machine_trait!`: methods of forthlet-core's `Machine` written once in
//! another crate (docs/design.md 3.12).  `words!`: a family's part of the
//! gate dispatch table (forthlet-words).  The crates using these two depend on
//! forthlet-core, which they name.  `ext_trait!`: methods of any type defined
//! in another crate (forthlet-x86-types' `Cpu`, for the executor).

mod ext_trait;
mod machine_trait;
mod words;
