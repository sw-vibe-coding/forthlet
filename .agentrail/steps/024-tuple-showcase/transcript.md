# Transcript: step 024-tuple-showcase

- session: `aa3c652a-6ebe-49ae-a0d6-5757bd3d981c`
- log lines: 9552–10075 (524 lines)
- log sha256: `e8170d32fa52323b6acc31e78c9a685f131fc64bb5b278399bfa8694d825525f` (the log's first 10075 lines)
- commits: add11531797bd777f8463efab844019523f094ed
- tokens: 90 input, 38719 output, 8980476 cache read, 1422713 cache write

Prompts and replies only. Tool calls, tool results, thinking and metadata are
omitted; the full log is kept outside the repository (`agentrail sessions path`).

---

**Assistant** · 2026-12-14T20:07:03.513Z

Step 23 is done: Forth now has a tuple word set, `forth/lib/core/tuples.fth`, which loads at boot. All tests pass, including a new fixture that covers every word and the error cases. Step 23 is committed, recorded in agentrail and pushed.

- **Shapes:** `TUPLE: Point x y ;` declares a shape and makes field words, so `3 4 Point.x` gives 3. A field word just copies the field from where it sits on the stack, so it costs nothing at run time.
- **Whole tuples:** `NDUP`, `NDROP`, `NSWAP` and `NOVER` take a count n and act on whole tuples of n cells.
- **Boxes:** `BOX` copies a tuple into memory and returns one address, for storing or nesting. `UNBOX` puts the cells back on the stack.
  - `UNBOX` rejects an address that isn't a box: `error: UNBOX: not a tuple box`.
  - `UNBOX-AS` also checks the shape: `error: wrong shape: the box is Point, expected Rect`.
- **Counted tuples:** `[T 1 2 3 T]` leaves the cells and their count. They nest, and `.T` prints one as `( 1 2 3 )`.
- **Checked words:** `2 1 CHECKED ADD` wraps an existing word in a stack-depth check. Wrong depths give `…ADD needs 2, got 1` or `…BAD left 2, expected 1`, the same wording as the inline-Forth check.
- **Docs:** `docs/tuples-in-forth.md` shows each idiom with an example from the fixture, and compares tuples kept on the stack with boxed ones.

One knock-on change: the demo's `WORDS` example lists the new words, so I regenerated its expected output.

**Using curl from the CLI.** Your snippet is gforth-style: it loads the C library libcurl and calls it directly. Forthlet's VM has no way to call C libraries, and adding one would break the two other places it runs, the browser and COR24. The way that fits is a single new primitive that asks the host program to do the work:

- **The Forth word:** something like `HTTP-GET ( url u -- addr u ior )`. To Forth it is just a word that returns the response text and a status code.
- **In the CLI:** the Rust side does the request, either with a pure-Rust HTTP library such as `ureq` (in keeping with your Rust-tools preference) or by running the `curl` program. It writes the reply into Forth memory, the same way file writes are handed between the VM and the host today.
- **In the browser:** the same word would use the browser's `fetch`, so Forth code runs unchanged in the CLI and the demo. COR24 would report the word as unsupported.
- **Your example becomes:** `S" https://dloh.org" HTTP-GET ?DUP IF ." error " . ELSE TYPE THEN`.

The repo already has a `forthlet-hostcall` crate carried over from reva, but nothing uses it yet, so this could build on it. I'd make it its own step instead of folding it into the tuple steps.

Next is step 24, the tuple showcase. Say "go", or tell me to add the HTTP step to the plan first.

---

**User** · 2026-12-14T20:11:33.238Z

go, but add 2D syntax demos for fetching web content and making host calls, like dir or ls -- how can we run Forthlet as a desktop app with access to the host (exec process, run a command, open a file, write a file)?

---

**Assistant** · 2026-12-14T20:32:09.991Z

Step 24 is big, so I'll look at what the parser already handles before starting. First, recording the host-calls request as its own step.

The lexer needs four changes:
- `.` inside names, for `a.x`;
- `+` inside names, for `V+`;
- the `÷` glyph;
- `÷₂` as one token.

Reading `LGLYPH` and `LTOK`.

Making the parser changes.

`SLOTS` now uses tuple-variable words that are defined further down the file. Moving that section above it.

Now the compiler side: `SLOT-TEXT` gives a slot's name (`a.x`), used for slot lookup, the lowered signature comment and the registry entry.

`÷₂` gives two cells, but `+ASSIGN` counts one cell per expression. Adding a counter for those extra cells.

Now the lexer changes in `forthlet.fth`, which has to stay ASCII-only for COR24.

Next, call rows like `V+(coord₂, coord₂)` need to splice in a tuple variable's values. Checking how call arguments are parsed.

Call rows will splice a tuple variable's values from its last `name ⟵ v , w` row, so `V+(coord₂)` passes 2 cells and the arity check rejects it.

Now the example `examples/vectors.flt`. I'll write it, then check the rail columns line up with a script.

Two problems. `−` is an operator glyph, so `V−` isn't a name (I'll call it `Vsub`). And DivMod₂'s anchor row is one column off.

Adding the wrong-on-purpose example and the fixtures.

The fixture output matches by hand: Tuplet's V+ and the hand-written Forth agree, and both errors read as expected. Wiring these into `test.sh`, then checking how the README's SVG renderer is run.

Rendering the README images with the project's `.venv` Python, the way the script's usage line says.

Now the README section: the plain-Forth vs Tuplet comparison and the checker errors.

Now the browser demo page, modelled on the inline-Forth page.

Rebuilding the web demo, and checking whether the other tuple sketches (`tuple-operators.flt`, `plot-splicing.flt`) compile now.

Those three are still design sketches. Their picker labels say steps 23–24, which is now wrong, so I'm pointing them at later work.

One old fixture expected `÷` to be an unsupported glyph. It's supported now, so the test needs a glyph that still isn't.

`run-flt.sh` also runs the file's own call rows, so these two checks repeat the fixture. Removing them.

The page's expected output is right. Running the full Rust test suite once more to confirm.

All tests pass. Committing, completing step 24, pushing, and publishing the demo.
