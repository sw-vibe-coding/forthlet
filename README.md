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

Start an interactive Forthlet session:

```bash
./scripts/repl.sh
```

The same test script also runs the current lexer fixtures:

- `fixtures/lex-power.fth` builds the Power source as bytes and runs `LEX`.
- `fixtures/lex-bad.fth` verifies deterministic malformed-character output.
- `fixtures/parse-power.fth` verifies the MVP Power registry dump.
- `fixtures/parse-bad-signature.fth` verifies malformed signature rejection.
- `fixtures/run-power-2-8.fth` verifies `Power(2, 8)` and stack cleanup.
- `fixtures/run-power-3-4.fth` verifies `Power(3, 4)` and stack cleanup.
- `fixtures/run-power-5-0-precondition.fth` verifies the precondition error.
- `fixtures/run-power-arity-error.fth` verifies arity mismatch output.
- `fixtures/run-power-unknown-word.fth` verifies unknown-word output.
- `fixtures/repl-power-session.fth` verifies a pasted Power session keeps
  working after an error.
