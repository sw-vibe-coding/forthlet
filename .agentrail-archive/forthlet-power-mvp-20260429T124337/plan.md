# Forthlet Plan

## Milestone 1: Power MVP

The first milestone is complete when Forthlet can parse a mint operation
for `Power`, register it, and run good and bad calls through the Forth
application.

Required outputs:

- `Power(2, 8)` -> `256`
- `Power(3, 4)` -> `81`
- `Power(5, 0)` -> `error: precondition failed: e > 0`

## Saga Steps

### 1. `scaffold-forthlet-docs`

Create the initial architecture, product, design, plan, and status
documents. Initialize agentrail and add the first implementation steps.

### 2. `forthlet-forth-harness`

Create the minimal project harness:

- `forthlet.fth` entry point
- script to run Forthlet on `../sw-cor24-forth`
- one smoke fixture
- documented command for running tests

Acceptance:

- the harness starts and prints a known banner or prompt
- the test command is repeatable

### 3. `forthlet-lexer-power`

Implement the ASCII lexer subset needed by the `Power` source.

Acceptance:

- token dump for the `Power` fixture is deterministic
- malformed bytes or unexpected punctuation produce a deterministic error

### 4. `forthlet-parse-power-mint`

Parse the `Power` mint form and record a registry entry.

Acceptance:

- `Power` is recorded as a verb with arity `2 -> 1`
- input names `n`, `e` and output name `p` are retained
- parser rejects a malformed signature

### 5. `forthlet-run-power`

Install and execute the MVP `Power` behavior from the parsed mint.

Acceptance:

- `Power(2, 8)` prints `256`
- `Power(3, 4)` prints `81`
- stack state is clean after each successful run

### 6. `forthlet-power-errors`

Add required bad-output behavior.

Acceptance:

- `Power(5, 0)` prints `error: precondition failed: e > 0`
- `Power(2)` reports arity mismatch
- `Powr(2, 8)` reports unknown word

### 7. `forthlet-repl-session`

Make the scripted path available as an interactive Tuplet REPL.

Acceptance:

- a user can paste the `Power` definition
- subsequent calls run in the same session
- errors restore the prompt without corrupting the registry

### 8. `forthlet-registry-syntax-plan`

Replace the MVP `Power` body special case with the first general registry
mechanism for minted syntax and primitive verbs.

Acceptance:

- at least one operator or control form is represented as registry data
- the design docs are updated with the concrete representation

## Scope Rules

- Keep all semantic implementation in Forth.
- Do not add a shadow interpreter in another language.
- Prefer narrow tested slices over broad untested parser work.
- Use `reg-rs` baselines where practical.
- Update `docs/status.md` at the end of each step.
