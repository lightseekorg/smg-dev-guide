# Checklist: Grand Central (stages, presets, the policy spec)

- [ ] A stage's `name()` answers the name it is entered under, and its `needs()` declares every fact it reads (`crates/grand_central/src/engine/framework.rs`). A fact left undeclared may arrive empty, with no error.
- [ ] A scorer or a picker allocates nothing per decision. `crates/grand_central/tests/allocation_pins.rs` pins every preset's decision at zero.
- [ ] A decision waits on no lock of the engine's own beyond those that section 5.6 of `crates/grand_central/docs/design.md` lists. A stage that keeps state takes a short lock of its own, such as one shard of the session table.
- [ ] A filter or a scorer that draws opens its own stream with `Draw::for_stage`. The seed's own stream is the picker's.
- [ ] `FILTERS`, `SCORERS` and `PICKERS`, the catalog of `StageRegistry::builtin()` and the stage tables of the crate's README and `crates/grand_central/docs/stages.md` name the same stages in one order.
- [ ] A spec field is never ignored. A bad value is refused by its path (`SpecError::BadField`). What the build cannot run yet is checked in shape and refused as not in this build (`SpecError::NotInBuild`).
- [ ] A change to a spec type or to a field's doc comment comes with `crates/grand_central/policyspec.schema.json` regenerated (`the_committed_schema_matches_the_spec_types`).
- [ ] Every fenced `yaml` block of a page is a whole spec that validates, or stands under the mark of a refused one. A block a page gains moves that page's count in `crates/grand_central/tests/readme.rs`.
- [ ] What became built left every list of what is not built. There are four: the README's "Not built yet", `crates/grand_central/REFERENCE.md`, the table "Reserved fields" of `crates/grand_central/docs/policy-spec.md`, and `NOT_IN_BUILD` in the crate's corpus test and in the gateway's.
- [ ] A preset that stands for a gateway policy still replays its recorded sheet (`crates/grand_central/tests/classic_rows.rs`, features `in-process` and `worker-host`). A new preset's name is a `--policy` value of the gateway too.
- [ ] Gateway side: the map in `model_gateway/src/config/policy_document.rs` carries every routing setting, with no `..`. Every flag under the routing headings has its row in `ROUTING_FLAGS` (`model_gateway/tests/unit/cli/configure/tests.rs`).
- [ ] The crate takes no dependency on the gateway (the head of `crates/grand_central/src/lib.rs`). The gateway maps its own types onto the crate's: `RoutingSettings`, `PlaceRequest`.
- [ ] The placement fronts `select_single`, `select_single_of` and `select_pair` (`model_gateway/src/routers/common/placement.rs`) each read the registry's engine once. With none started, a front calls its classic function, which is handed nothing that the engine alone reads (`the_engine_reads_the_output_limit_a_single_request_states`).
- [ ] Code behind a Cargo feature builds in every set CI builds: the features of the test line, `discovery`, `operator` alone, and `worker-host` without the controller (`scripts/ci_rust_tests.sh`).
- [ ] Unit tests stand under `crates/grand_central/tests/unit/`. Each file there is named by a pointer of its source file, or by a `mod` line of a file so named. None stands under `src`.

| Anti-pattern | Consequence | Look for |
|---|---|---|
| A stage reads a fact it does not declare | The host may hand it none, and every request is placed as an empty one | A read of `facts.` with no matching flag in `needs()` |
| A field the build cannot run is read and dropped | A spec validates and does something else | A field with no check and no `Deferred::note` in `validate.rs` |
| A `Vec` or a `String` made inside a scorer's or a picker's pass | An allocation per decision | `collect`, `to_string` or `format!` in `score` or `pick` |
| The schema edited by hand | It drifts from the types, and the schema test fails | A schema diff with no change of a spec type or of a doc comment |
| A fragment of a spec fenced as `yaml` | The pages test reads it as a whole spec and fails | A `yaml` block with no `apiVersion` |
| A test file under `tests/unit` that nothing names | Its cases run nowhere | A new file with no pointer and no `mod` line |
| `..` in the gateway's map of routing settings | A new setting has no place in the spec, and nothing fails | `..` where `policy_document.rs` takes a policy, a mode or the sticky override apart |
| `#[inline(never)]` taken off `classic_single` or `classic_pair` | The compiler may inline the classic placement into its front, no longer compiled as it was before the engine | The attribute's line in a diff of `placement.rs` |
