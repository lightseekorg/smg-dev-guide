---
recipe: unit-test
verified: c75b44dee16c6b1d7c1f070be1494e96923ec12b
level: draft
watch:
  - scripts/check_unit_test_layout.py
  - CONTRIBUTING.md
  - model_gateway/tests/unit/MOVING.md
exemplars:
  - 2b3bb607   # ci: the layout rule as one script the hook set runs
  - 165f8bb0   # test: a whole crate's unit tests moved under tests/unit
  - 55276ce9   # test: one gateway file's unit tests moved, its pointer left behind
---

# Add a unit test where the package keeps its tests

Where a unit test goes depends on its package (`CONTRIBUTING.md`, "Where a module's tests live").
A package that holds a `tests/unit` folder keeps no unit test under `src`. The source file keeps three pointer lines, and the tests stand in a file under `tests/unit`.
A package without the folder keeps its tests in `#[cfg(test)] mod tests` at the bottom of the file they test.
The pre-commit hook `unit-test-layout` (`scripts/check_unit_test_layout.py`) checks the rule.

Not this recipe:
- A test program of a package: a file of its `tests` folder, such as `crates/grand_central/tests/readme.rs`.
- An end-to-end test or a CI lane: @e2e-lane.md.
- The move of a whole package under the layout: read 165f8bb0 and the rule at the head of the hook's script.

## Inputs

| Input | Example | Used in |
|---|---|---|
| Package | `crates/grand_central` holds the folder, `model_gateway` is in mid-move, `crates/tokenizer` holds none | step 1 |
| Source file | `crates/grand_central/src/stages/pickers.rs` | steps 2, 3 |
| Test file | `crates/grand_central/tests/unit/stages/pickers/tests.rs` | steps 2, 3 |
| Case | a name that says what holds, such as `a_temperature_of_zero_picks_as_the_best_picker_does` | step 2 |

## Steps

### 1. Read the package's layout

File: the package's `tests/unit` folder — Do: look for it. With the folder the rule binds: steps 2 and 3. With a `MOVING.md` in it the package is in mid-move: step 4. Without the folder: step 5.

Verify: `ls model_gateway/tests/unit/MOVING.md` → the gateway is in mid-move while this file stands.

### 2. Add a case to a module that has tests

File: the file that the source file's pointer names — Do: read the source file's pointer, most often its last three lines: `#[cfg(test)]`, `#[path = "..."]` and `mod tests;`. Add the case to the file the path names. A path that ends in `tests/mod.rs` names a folder with one file a topic. There the case goes into its topic's file, and a new topic is a new file with its `mod` line in `tests/mod.rs`.

Verify: `cargo test -p <package> --lib <case name>` → `running 1 test` and the case's `ok`. A name that matches no case passes too, with `running 0 tests`. A file of a binary takes `--bin <name>` in place of `--lib`: `crates/gateway_perf/src/main.rs` keeps its cases in `tests/unit/main/tests.rs`, and `cargo test -p gateway-perf --bin gateway-perf <case name>` runs one.

Trap: a file under `tests/unit` that no pointer and no `mod` line names is compiled by nobody. Its cases run nowhere, and the test run stays green. The hook faults it.

### 3. Give a module its first tests

File: the source file, then `tests/unit/<the source file's path under src, without .rs>/tests.rs` — Do: three lines at the first level of the source file: `#[cfg(test)]`, `#[path = "..."]` with the path from the source file's own folder, and `mod tests;`. `crates/grand_central/src/stages/pickers.rs` writes `../../tests/unit/stages/pickers/tests.rs`. For a `mod.rs` or a `lib.rs` the place is the folder's. So `crates/grand_central/src/plugins/wit/mod.rs` points at `tests/unit/plugins/wit/tests.rs`. The test file begins with `use super::*;`, as an inline module would.

Verify: `python3 scripts/check_unit_test_layout.py` → no line, exit code 0. Each fault is one line. Then run a case of the new file as in step 2.

Trap: the hook faults a test module inside an inline module. Make the inline module a file of its own, and put the pointer at that file's first level.

### 4. In a package in mid-move

File: `model_gateway/tests/unit/MOVING.md` — Do: this file marks the gateway as in mid-move. A file whose tests have moved follows steps 2 and 3. A file whose tests have not moved yet may still hold them under `src`, and a new case for it goes where its tests stand today.

Verify: `cargo test -p smg --lib <case name>` → the gateway's unit tests run with its library: both of its binaries set `test = false`.

Trap: the last change of the move deletes `MOVING.md`. Once nothing under `src` waits to move, the hook reports the file itself as a fault.

### 5. In a package without the folder

File: the source file — Do: the case goes into `#[cfg(test)] mod tests` at the bottom of the file it tests. When the tests outgrow the file, the whole module moves out of line under one name: `<file>.rs` declares `#[cfg(test)] mod tests;` once, and the tests live in `<file>/tests.rs`. Past about 1,500 lines, and once the tests fall into named topics, that file becomes `<file>/tests/mod.rs` with one file a topic. Such a move is `git mv` plus the `mod` and `use` lines, never a test body change (`CONTRIBUTING.md`).

Verify: `cargo test -p <package> <case name>`

Trap: a new `tests/unit` folder puts the whole package under the rule. Every case still under its `src` then becomes a fault, unless a `MOVING.md` in the folder says the package is in mid-move.

### 6. Gate

Run `smg:contribute`. Its `hooks` row runs the layout hook over every file, and CI's `pre-commit` job runs it too.

## Rules

- In a package that holds the folder, no case and no test module's body stands under `src`. Every file under `tests/unit` is named by a pointer or by a `mod` line of a named file.
- A pointer may name a file of the package's `tests` folder outside `tests/unit` only where a test program of the package loads the same file.
- A gate is a test gate only where it cannot hold without `test`: the plain `cfg(test)`, or an `all` with such a member. An `any` with another member, or a `not`, gates product code too, so such a module is no test module to the hook.
- `tests/unit/main.rs` is a fault: cargo reads that file as a test program of its own.
- The tests under `tests/unit` are still unit tests of the target their source file is built into: a library's run with `--lib`, a binary's with `--bin <name>`. A case behind a Cargo feature, or of a binary that requires one, runs only in a build with that feature.
- CI runs the Grand Central library once more under `discovery`, for the cases behind that feature (`scripts/ci_rust_tests.sh`).
- The rule in the guide's words, with the counts at the pin: `skills/craft/structure.md`, "Where code and tests go".
