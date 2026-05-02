# Forthlet Product Requirements

## Purpose

Forthlet exists to make Tuplet run as a Forth application. The user should
be able to start a standalone Tuplet REPL, mint a definition using the
Tuplet mint operator, and call that definition immediately. The first
milestone is intentionally narrow: parse a mint operation for the canonical
`Power` example, install it, and run it with good and bad outputs.

## Product Goals

1. Provide a standalone Tuplet REPL hosted by `../sw-cor24-forth`.
2. Implement the Tuplet core in Forth only.
3. Preserve the Tuplet idea of a small kernel extended by user minting.
4. Demonstrate the model with the `Power` function.
5. Produce deterministic command output suitable for `reg-rs` baselines.

## Non-Goals For The MVP

- No implementation in C, OCaml, Pascal, Python, Rust, or another host.
- No web UI.
- No DiscoveryOne 3D/facet source model.
- No general type system beyond recording optional type tags.
- No modules, namespaces, packages, or separate compilation.
- No Unicode-only dependency; ASCII/editor aliases must remain possible.
- No full minted syntax macro system before the `Power` vertical slice
  works.

## MVP User Story

A user edits the canonical 2D Tuplet definition in `examples/power.flt`.
That source uses BLACK SMALL SQUARE for minting, tuple brackets for the
input and output tuples, the long mapping operator for the signature, the
long left arrow for body assignment, and a branch rail for the initializer
and multiply branch.

Then the user calls it:

```
Power(2, 8)
```

The REPL prints:

```
256
```

Other required calls:

```
Power(3, 4)
```

prints:

```
81
```

and:

```
Power(5, 0)
```

prints an error and exits the current evaluation cleanly:

```
error: precondition failed: e > 0
```

## Functional Requirements

### REPL

- Start from a single command or script.
- Accept one-line calls and multi-line mint definitions.
- Preserve definitions across inputs in the same session.
- Print successful scalar results as decimal integers.
- Print deterministic errors for bad input.

### Parser

- Recognize the canonical 2D Power source as a minted verb definition.
- Parse input tuple fields and output tuple fields.
- Parse integer literal calls such as `Power(2, 8)`.
- Parse the MVP body forms: result initializer, `iff`, `loop`, and
  multiply branch.
- Reject malformed calls with clear diagnostics.

### Runtime

- Install `Power` as a callable Forth-backed Tuplet verb.
- Evaluate positive integer exponents by repeated multiplication.
- Enforce the MVP precondition for non-positive exponents.
- Keep the data stack balanced after successful and failed calls.

### Tests

- Provide fixtures for good and bad outputs.
- Include a golden-output path that can be run without manual REPL typing.
- Keep tests on the Forth application boundary.

## Acceptance Criteria

The MVP is accepted when:

1. `Power` source parses from a fixture.
2. The parser records `Power` as a minted verb with two inputs and one
   output.
3. `Power(2, 8)` prints `256`.
4. `Power(3, 4)` prints `81`.
5. `Power(5, 0)` prints `error: precondition failed: e > 0`.
6. At least one malformed input produces a deterministic parser or checker
   error.
7. All acceptance cases are captured in repeatable tests.
8. The implementation path remains Forth-only.

## Future Requirements

After the MVP, Forthlet should generalize:

- registry-driven minted syntax
- user-defined infix and mixfix templates
- tuple variables and multi-output verbs
- named field diagnostics
- Unicode aliases for mint and arrows
- richer REPL inspection commands such as `words`, `see`, and registry dumps
- lowering or direct execution for more Tuplet examples from the reference
  repositories
