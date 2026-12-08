//! Boot images: a dictionary the VM can start from.
//!
//! Format (all numbers little-endian u32):
//!
//! ```text
//! "FLTIMG01"  magic, 8 bytes
//! origin      address of the first dictionary byte (DICT_START)
//! entry       execution token of QUIT
//! here        dictionary pointer: the image holds origin..here
//! latest      newest word
//! bytes       here - origin bytes of dictionary
//! ```
//!
//! `lib/xcomp.fth` writes this format from Forth (the kernel image);
//! `SAVE-IMAGE` writes it from a running system.

use crate::{CELL, DICT_START, Fault, VAR_HERE, VAR_LATEST, VAR_STATE, Vm};

/// The first 8 bytes of an image.
pub const IMAGE_MAGIC: &[u8; 8] = b"FLTIMG01";
const HEADER: usize = 8 + 4 * 4;

/// Why an image cannot be loaded.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ImageError {
    NotAnImage,
    WrongOrigin(u32),
    TooBig,
    Truncated,
    /// The image lacks a word the VM needs (`LIT`, `EXIT`).
    Missing(&'static str),
}

impl std::fmt::Display for ImageError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            ImageError::NotAnImage => write!(f, "not a Forthlet image"),
            ImageError::WrongOrigin(o) => write!(f, "image origin {o:#x} is not {DICT_START:#x}"),
            ImageError::TooBig => write!(f, "image does not fit in memory"),
            ImageError::Truncated => write!(f, "image is truncated"),
            ImageError::Missing(w) => write!(f, "image has no {w}"),
        }
    }
}

fn u32_at(b: &[u8], i: usize) -> u32 {
    u32::from_le_bytes(b[i..i + 4].try_into().unwrap())
}

impl Vm {
    /// The running system as an image that starts at `QUIT`.
    pub fn save_image(&self) -> Result<Vec<u8>, Fault> {
        let here = self.here();
        let entry = self.quit_body.map(|q| q - CELL).unwrap_or(0);
        let mut out = Vec::with_capacity(HEADER + (here - DICT_START) as usize);
        out.extend_from_slice(IMAGE_MAGIC);
        for v in [DICT_START, entry, here, self.fetch(VAR_LATEST)?] {
            out.extend_from_slice(&v.to_le_bytes());
        }
        out.extend_from_slice(self.bytes(DICT_START, here - DICT_START)?);
        Ok(out)
    }

    /// Replace the dictionary with `image` and point `ip` at its `QUIT`.
    pub fn load_image(&mut self, image: &[u8]) -> Result<(), ImageError> {
        if image.len() < HEADER || &image[..8] != IMAGE_MAGIC {
            return Err(ImageError::NotAnImage);
        }
        let origin = u32_at(image, 8);
        let entry = u32_at(image, 12);
        let here = u32_at(image, 16);
        let latest = u32_at(image, 20);
        if origin != DICT_START {
            return Err(ImageError::WrongOrigin(origin));
        }
        let len = here.checked_sub(origin).ok_or(ImageError::Truncated)? as usize;
        if image.len() < HEADER + len {
            return Err(ImageError::Truncated);
        }
        if here >= self.s0 - crate::STACK_BYTES {
            return Err(ImageError::TooBig);
        }
        let start = origin as usize;
        self.mem[start..start + len].copy_from_slice(&image[HEADER..HEADER + len]);
        let set = |vm: &mut Vm, a, v| vm.store(a, v).map_err(|_| ImageError::TooBig);
        set(self, VAR_HERE, here)?;
        set(self, VAR_LATEST, latest)?;
        set(self, VAR_STATE, 0)?;
        let find = |vm: &Vm, w: &'static str| {
            vm.find(w.as_bytes())
                .ok()
                .flatten()
                .map(|(xt, _)| xt)
                .ok_or(ImageError::Missing(w))
        };
        self.xt_lit = find(self, "LIT")?;
        self.xt_exit = find(self, "EXIT")?;
        self.dsp = self.s0;
        self.rsp = self.r0;
        self.quit_body = Some(entry + CELL);
        self.ip = entry + CELL;
        Ok(())
    }
}
