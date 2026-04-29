# Forthlet Status

## Current State

Planning initialized. The repository currently contains process docs and
the first Forthlet architecture/product/design/plan/status documents.

No Forthlet runtime code has been implemented yet.

## Research Summary

Important findings:

- `../sw-cor24-forth` is present and is the required implementation
  substrate.
- The older Tuplet prototype exists at
  `~/github/sw-vibe-coding/tuplet` and includes useful parser and Forth
  lowering notes.
- DiscoveryOne exists at `~/github/sw-vibe-coding/DiscoveryOne` and
  confirms the mint operator and `Power` example as central language
  concepts.
- `tuplet-rs` exists at `~/github/sw-vibe-coding/tuplet-rs` and provides a
  current CLI-oriented spec, but its Rust implementation is not suitable
  for this repo's Forth-only requirement.
- The exact reference paths in `docs/research.txt` for
  `sw-cor24-tuplet` and `~/github/vibe-coding/...` were stale or absent.

## MVP Target

The first milestone is `Power`:

- parse a mint operation for `Power`
- register it as a two-input, one-output verb
- run `Power(2, 8)` -> `256`
- run `Power(3, 4)` -> `81`
- reject `Power(5, 0)` with
  `error: precondition failed: e > 0`

## Next Step

Implement `forthlet-forth-harness`: a minimal Forth application entry point
and a repeatable script or fixture path that proves the Forthlet process can
start on `../sw-cor24-forth`.

## Open Questions

- Which `sw-cor24-forth` variant should be the primary host for Forthlet:
  root `forth.s`, `forth-on-forthish`, `forth-in-forth`, or
  `forth-from-forth`?
- Should the first harness load source by UART input, by concatenating Forth
  files, or through an existing demo script?
- What is the best Forth memory layout for token records on COR24 cells?
- Should `Power(5, 0)` fail for zero as the current Tuplet spec says, or
  should zero exponent be allowed later as mathematically conventional?

## Done

- Read current repository docs.
- Inspected available Tuplet, DiscoveryOne, tuplet-rs, and sw-cor24-forth
  references.
- Created initial planning docs.
