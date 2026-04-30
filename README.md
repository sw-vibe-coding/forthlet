# Forthlet

Forthlet is a Tuplet implementation hosted by `../sw-cor24-forth` and
implemented in Forth.

## Smoke Test

Run the current Forthlet harness:

```bash
./scripts/test.sh
```

Run a specific Forth fixture through the harness:

```bash
./scripts/run-fixture.sh fixtures/smoke.fth
```

The smoke fixture loads `forthlet.fth` into the COR24 Forth kernel and
prints the initial Forthlet banner and prompt.

Edit and run the Power source file:

```bash
$EDITOR examples/power.flt
./scripts/run-flt.sh examples/power.flt "Power(2, 8)"
./scripts/run-flt.sh examples/power.flt "Power(5, 0)"
```

`examples/power.flt` is the actual three-line 2D glyph source. `run-flt.sh`
validates that 2D source shape, lowers it to the temporary
Forth byte buffer needed by the current COR24 Forth harness, runs it, and
prints clean output.

Start an interactive Forthlet session:

```bash
./scripts/repl.sh
```

The same test script also runs the current lexer fixtures:

- `examples/power.flt` is the editable Power demo source.
- `fixtures/lex-power.fth` builds the Power source as bytes and runs `LEX`.
- `fixtures/lex-bad.fth` verifies deterministic malformed-character output.
- `fixtures/parse-power.fth` verifies the MVP Power registry dump.
- `fixtures/parse-bad-signature.fth` verifies malformed signature rejection.
- `fixtures/registry-mul.fth` verifies the primitive multiply registry entry.
- `fixtures/run-power-2-8.fth` verifies `Power(2, 8)` and stack cleanup.
- `fixtures/run-power-3-4.fth` verifies `Power(3, 4)` and stack cleanup.
- `fixtures/run-power-5-0-precondition.fth` verifies the precondition error.
- `fixtures/run-power-arity-error.fth` verifies arity mismatch output.
- `fixtures/run-power-unknown-word.fth` verifies unknown-word output.
- `fixtures/repl-power-session.fth` verifies a pasted Power session keeps
  working after an error.
