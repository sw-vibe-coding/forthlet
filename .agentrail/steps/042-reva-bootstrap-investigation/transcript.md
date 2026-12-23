# Transcript: step 042-reva-bootstrap-investigation

- session: `aa3c652a-6ebe-49ae-a0d6-5757bd3d981c`
- log lines: 22270–22478 (209 lines)
- log sha256: `3a56d7c92b6969d3ac66deeb8d28f4dccdf548476b2407342fed3d53fe4d9b31` (the log's first 22478 lines)
- commits: 920c3770388f22b714b1931456348b530c085554
- tokens: 38 input, 18026 output, 4826701 cache read, 38608 cache write

Prompts and replies only. Tool calls, tool results, thinking and metadata are
omitted; the full log is kept outside the repository (`agentrail sessions path`).

---

**Assistant** · 2026-12-22T20:28:52.730Z

Step 041 is done and pushed. Every `demo.sh` example now runs through Forth only, and approx really computes. All 179 checks pass.

- **The four notation demos are parsed by Forth.** The new `src/demos.fth` parses flow arrows, approx, tuple operators and splicing a tuple into a `plot` call. It reads each example row by row and prints its trace from what it actually parsed. Errors come out as `PERR KIND row:col`.
- **Approx computes.** It checks |a−b|·100 ≤ p·|b| and takes that branch. Three new fixtures give answers the old fixed-offset code couldn't: `100 ≈ 104 ± 5%` takes the then branch, `100 ≈ 94 ± 5%` the else branch, and a malformed predicate gives `APPROX 0`.
- **The old shortcuts are gone.**
  - `FCHK`, `APPCHK` and `APPIF` parse the fixture text instead of reading a byte at a fixed offset.
  - `parse-flt-demo.sh` was 230 lines of awk with canned output; it's now a thin wrapper over the Forth code.
  - `check-flt-shape.sh` used to grep for fixed fragments; now it runs the Forth parsers.

**Test changes:**
- The expected error outputs in `scripts/test.sh` now include `row:col` and the trace lines printed before the error.
- I replaced one test. It swapped an approx example's two branches and expected an error, but that layout is valid. The new test puts `else` where the then-branch belongs, which is a real error.
- The flow and tuple-operator demos still treat a missing or out-of-order form as an error, because each example is a tour of its forms in a set order.

**Word list.** `docs/Forthlet-WORDS.txt` went in as its own commit, `b9cb556`:
- On GitHub: https://github.com/sw-vibe-coding/forthlet/blob/main/docs/Forthlet-WORDS.txt
- Raw text: https://raw.githubusercontent.com/sw-vibe-coding/forthlet/main/docs/Forthlet-WORDS.txt

I'll begin step 042 (`reva-bootstrap-investigation`, a report and roadmap only, no code) when you say go.

---

**User** · 2026-12-22T20:35:07.720Z

go

---

**Assistant** · 2026-12-23T00:19:50.889Z

I'm still measuring for the roadmap. So far: Tuplet loads in under 3 million VM steps (0.03 s), and the dictionary grows from 263 to 952 words. One more measurement, then I'll write the doc.

I have the measurements. Writing `docs/self-hosting-roadmap.md`:

Correcting two references in the draft that point at the wrong steps:

Docs-only change, so the test suite is unaffected. Committing, closing step 042, and pushing:
