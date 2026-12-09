//! File words over host-neutral buffers.
//!
//! The VM never touches a file system. `OPEN-FILE` reads a whole file
//! through the host's `include` resolver; files opened with
//! `CREATE-FILE` collect what is written, and `CLOSE-FILE` hands them to
//! the host through [`Vm::take_written_files`]. Files written in a session
//! stay readable by `OPEN-FILE` (before the host's copy), so a program can
//! read back what it wrote. That keeps the VM the
//! same in the terminal and in the browser.

use crate::{Fault, Vm};

/// File access methods (`R/O`, `W/O`, `R/W`).
pub const FAM_RO: u32 = 0;
pub const FAM_WO: u32 = 1;
pub const FAM_RW: u32 = 2;

/// `ior` for a failed file operation.
pub const IOR_FAIL: u32 = u32::MAX;

#[derive(Debug, Clone)]
pub(crate) struct OpenFile {
    name: String,
    data: Vec<u8>,
    pos: usize,
    writing: bool,
}

impl Vm {
    fn add_file(&mut self, f: OpenFile) -> u32 {
        match self.files.iter().position(Option::is_none) {
            Some(i) => {
                self.files[i] = Some(f);
                i as u32 + 1
            }
            None => {
                self.files.push(Some(f));
                self.files.len() as u32
            }
        }
    }

    fn file(&mut self, id: u32) -> Option<&mut OpenFile> {
        self.files.get_mut(id.checked_sub(1)? as usize)?.as_mut()
    }

    /// `OPEN-FILE` ( name fam -- fileid ior ): 0 and `IOR_FAIL` if absent.
    pub(crate) fn open_file(&mut self, name: String, fam: u32) -> (u32, u32) {
        match self
            .saved
            .get(&name)
            .cloned()
            .or_else(|| (self.include)(&name))
        {
            Some(data) => {
                let writing = fam != FAM_RO;
                let id = self.add_file(OpenFile {
                    name,
                    data,
                    pos: 0,
                    writing,
                });
                (id, 0)
            }
            None => (0, IOR_FAIL),
        }
    }

    /// `CREATE-FILE` ( name -- fileid ior ): an empty file for writing.
    pub(crate) fn create_file(&mut self, name: String) -> (u32, u32) {
        let id = self.add_file(OpenFile {
            name,
            data: Vec::new(),
            pos: 0,
            writing: true,
        });
        (id, 0)
    }

    /// `READ-FILE`: up to `n` bytes into memory at `a`; returns the count.
    pub(crate) fn read_file(&mut self, a: u32, n: u32, id: u32) -> Result<(u32, u32), Fault> {
        let Some(f) = self.file(id) else {
            return Ok((0, IOR_FAIL));
        };
        let end = (f.pos + n as usize).min(f.data.len());
        let chunk = f.data[f.pos..end].to_vec();
        f.pos = end;
        for (i, b) in chunk.iter().enumerate() {
            self.cstore(a + i as u32, *b)?;
        }
        Ok((chunk.len() as u32, 0))
    }

    /// `WRITE-FILE`: append `n` bytes from memory at `a`.
    pub(crate) fn write_file(&mut self, a: u32, n: u32, id: u32) -> Result<u32, Fault> {
        let bytes = self.bytes(a, n)?.to_vec();
        match self.file(id) {
            Some(f) if f.writing => {
                f.data.extend_from_slice(&bytes);
                Ok(0)
            }
            _ => Ok(IOR_FAIL),
        }
    }

    /// `CLOSE-FILE`: a file that was written goes to the host.
    pub(crate) fn close_file(&mut self, id: u32) -> u32 {
        let Some(slot) = id
            .checked_sub(1)
            .and_then(|i| self.files.get_mut(i as usize))
        else {
            return IOR_FAIL;
        };
        match slot.take() {
            Some(f) => {
                if f.writing {
                    self.keep_written(f.name, f.data);
                }
                0
            }
            None => IOR_FAIL,
        }
    }

    /// A file written in this session: `OPEN-FILE` reads it from now on,
    /// and the host gets it from [`Vm::take_written_files`].
    pub(crate) fn keep_written(&mut self, name: String, data: Vec<u8>) {
        self.saved.insert(name.clone(), data.clone());
        self.written.push((name, data));
    }

    /// Files closed after writing (and saved images) since the last
    /// call: (name, contents). The host stores them.
    pub fn take_written_files(&mut self) -> Vec<(String, Vec<u8>)> {
        std::mem::take(&mut self.written)
    }
}
