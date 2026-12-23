# Transcript: step 043-checker-from-registry

- session: `aa3c652a-6ebe-49ae-a0d6-5757bd3d981c`
- log lines: 22479–22846 (368 lines)
- log sha256: `55e767c43335186d03542ff15a542637f677de44d57991201fdfb565ff851b6e` (the log's first 22846 lines)
- commits: 0c14463ff3edf5ca6e7f5daf6671e1079064c429
- tokens: 60 input, 33033 output, 8100028 cache read, 1303371 cache write

Prompts and replies only. Tool calls, tool results, thinking and metadata are
omitted; the full log is kept outside the repository (`agentrail sessions path`).

---

**Assistant** · 2026-12-23T01:20:36.772Z

Step 042 is done and pushed: [`docs/self-hosting-roadmap.md`](https://github.com/sw-vibe-coding/forthlet/blob/main/docs/self-hosting-roadmap.md). Its recommendation is to replace Rust with Forth before rewriting the compiler in Tuplet.

**Measured today:**
- The VM is 1,592 lines of Rust with 75 primitives.
- Booting from `kernel.img` takes 0.01 s. Loading the compiler (`INCLUDE tuplet.fth`) takes 1.66 M VM steps (0.03 s), and compiling `apl.flt` 21.6 M (0.15 s).
- The dictionary has 263 words at boot and 952 once Tuplet is loaded.

**The COR24 lesson.** sw-cor24-forth's middle stage (`forth-on-forthish`) wrote `WORD`, `FIND` and `NUMBER` in Forth, but its assembly didn't shrink. The streaming boot still needed the native versions to read the Forth ones. Forthlet already boots from a prebuilt image, so each word moved to Forth can be deleted from Rust in the same step.

**Phase A: Rust to Forth**
1. Retire the Rust-built stage-A kernel. The image must then rebuild itself byte for byte, which turns "the Forth builds itself" into a test.
2. `WORD`, `NUMBER`, `FIND`, then `:`, `;` and `CREATE` in Forth, with the slowdown measured. A Rust `FIND` can stay as an optional accelerator if it's worse than 5 times.
3. Fewer primitives: the stack and logic words rebuilt from `SP@` and `NAND`, aiming for about 35. `*` and `/MOD` stay native for speed.
4. A prebuilt `tuplet.img`, so a slower compiler never slows start-up.
5. Alias expansion and pasted-block detection move from Rust and JS into Forth.
6. A VM generated from Forth is deferred until a second host is live.

**Phase B: the compiler in Tuplet.** This needs language gaps closed first. Two were hit for real:
- a `gen` block that runs at compile time (`gen now`), hit while writing `apl.flt`;
- calling a macro in the file that defines it, hit in step 040's tests.

The port then starts with `tokens` and `demos`, and is done when the compiler compiles itself to the same output twice.

The doc ends with three proposed sagas and step slugs. `self-hosting.md`, `new-forth-design.md` and the README now link to it.

I'll begin step 043 (`checker-from-registry`) when you say go.

---

**User** · 2026-12-23T01:35:52.770Z

go

---

**Assistant** · 2026-12-23T03:09:04.858Z

The registry already records each name's shape (inputs, outputs, cells), so the checker will read the source rows and ask it. Checking how the lexer tokenizes the rows the checker has to read:

Assignment, set and call rows are all plain token kinds: names, numbers, `⟵`, and tuple brackets. Before writing the checker, I'm checking what in `macros.fth` matched the old word names:

`macros.fth` only matched an unrelated `#OMAX`. Writing `src/checker.fth`:

The regexes failed because each `qr//` carries its own flags, so I'm rewriting the whole file instead:

Loading the file faults, so I'm reading it back to see what the edits did:

Line 104 has a literal `$1` where `: CELLS-OF` belongs, left by the replacement. Fixing it:

The shell (zsh) didn't split my file list, so I'm spelling the files out:

The arity lines match the old expected text exactly, and the call lines now name the verb and its inputs. Updating the test suite:

`check_command` is defined below these lines, so I'll delete the old checks here and add the new ones after the helper definitions:

Next: delete the old canned words and byte fixtures, point the `tuple-arity` demo at the new check, and load the checker with Tuplet.

I'm updating `docs/implementation.md` and `demo.sh` to describe the registry-driven checks:

Now removing the canned words from `runtime.fth` and loading the checker with Tuplet:

The ASCII check failed: the checker's comments use glyphs, and `src/*.fth` must stay ASCII. I'm rewriting those comments in ASCII, and re-wrapping the `tuplet.fth` comment.

The comments are ASCII now. I'm rebuilding so the binary embeds the new `tuplet.fth`, then checking `CHECK-FLT` from a normal session and running the full suite:
