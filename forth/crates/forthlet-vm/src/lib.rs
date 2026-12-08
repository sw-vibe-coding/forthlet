//! Forthlet's Forth VM.
//!
//! COR24-inspired register model (see `docs/new-forth-design.md` §3):
//! `ip`, `w`, `dsp`, `rsp`, and a cached `tos`, over one flat byte memory.
//! Cells are 32 bits and code is token threaded.
//!
//! This is the step-2 stub: it holds the machine state and a step limit
//! but has no primitives yet, so [`Vm::run`] halts at once. Step 3 adds
//! the primitive set, ported from reva-fork's word code.

/// Bytes per cell.
pub const CELL: u32 = 4;

/// Default memory size in bytes.
pub const DEFAULT_MEMORY: usize = 1 << 20;

/// Why [`Vm::run`] returned.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Status {
    /// The program executed `BYE`, or there is nothing to run.
    Halted,
    /// The step limit was reached.
    StepLimit,
}

/// The machine state.
#[derive(Debug, Clone)]
pub struct Vm {
    /// Flat byte memory; every address Forth sees is an offset into it.
    pub mem: Vec<u8>,
    /// Instruction pointer: next cell of threaded code.
    pub ip: u32,
    /// Current word's code field address.
    pub w: u32,
    /// Data stack pointer (grows down).
    pub dsp: u32,
    /// Return stack pointer (grows down).
    pub rsp: u32,
    /// Top of the data stack, cached.
    pub tos: u32,
    /// Steps executed so far.
    pub steps: u64,
    /// Stop after this many steps (0: no limit).
    pub max_steps: u64,
}

impl Default for Vm {
    fn default() -> Self {
        Self::new(DEFAULT_MEMORY)
    }
}

impl Vm {
    /// A machine with `size` bytes of memory. The return stack sits at
    /// the top of memory and the data stack 64 KiB below it.
    pub fn new(size: usize) -> Self {
        let top = size as u32;
        Self {
            mem: vec![0; size],
            ip: 0,
            w: 0,
            dsp: top - 0x1_0000,
            rsp: top,
            tos: 0,
            steps: 0,
            max_steps: 0,
        }
    }

    /// Run until halted or out of steps. The stub has no code to run.
    pub fn run(&mut self) -> Status {
        if self.max_steps != 0 && self.steps >= self.max_steps {
            return Status::StepLimit;
        }
        Status::Halted
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn new_vm_has_stacks_inside_memory() {
        let vm = Vm::new(DEFAULT_MEMORY);
        assert_eq!(vm.mem.len(), DEFAULT_MEMORY);
        assert!((vm.dsp as usize) < DEFAULT_MEMORY);
        assert_eq!(vm.rsp as usize, DEFAULT_MEMORY);
    }

    #[test]
    fn stub_run_halts() {
        assert_eq!(Vm::default().run(), Status::Halted);
    }

    #[test]
    fn step_limit_is_reported() {
        let mut vm = Vm {
            max_steps: 1,
            steps: 1,
            ..Vm::default()
        };
        assert_eq!(vm.run(), Status::StepLimit);
    }
}
