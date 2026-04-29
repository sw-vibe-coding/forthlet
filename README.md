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
