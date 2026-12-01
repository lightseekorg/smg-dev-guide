---
recipe: grand-central-stage
verified: c75b44dee16c6b1d7c1f070be1494e96923ec12b
level: draft
watch:
  - crates/grand_central/src/stages/
  - crates/grand_central/src/policies/
  - crates/grand_central/src/document/spec/stages.rs
  - crates/grand_central/src/document/spec/presets.rs
  - crates/grand_central/src/document/spec/validate/profile.rs
  - crates/grand_central/docs/stages.md
  - crates/grand_central/docs/presets.md
exemplars:
  - 12ab5a5c   # feat: build the best-with-temperature picker, a name the spec reserved
  - fd675fdd   # feat: a stage parameter, with the gateway flag that writes it
  - d7e9c429   # feat: serve the bucket scorer in the stock controller
---

# Add a stock stage or a preset to Grand Central

Grand Central (`crates/grand_central`, package `smg-grand-central`) places a request when the gateway runs with `--grand-central on`.
A profile of a policy spec names its *stages*: filters, weighted scorers and one picker.
`StageRegistry::builtin()` (`crates/grand_central/src/stages/registry.rs`) is the stock catalog, where the validator resolves each name once.
A *preset* is a whole policy spec under a name (`PolicySpec::preset`), made of one policy's `profile()` in `crates/grand_central/src/policies/`.

Not this recipe:
- A host's own stage in its own binary, a WebAssembly component or a gRPC plugin: `crates/grand_central/docs/extending.md`.
- A field of the spec outside a stage's parameters, such as a binding's match or a plan: @policy-spec-field.md.
- A classic gateway policy, the `--grand-central off` path: @routing-policy.md.

## Inputs

| Input | Example | Used in |
|---|---|---|
| Kind | filter, scorer or picker | steps 1-3 |
| Name | `best-with-temperature`: kebab-case, and one namespace covers the three kinds | steps 2, 3, 5 |
| Start | a new name, or a name the spec reserves and refuses as not in this build (12ab5a5c) | step 2 |
| Parameters | none, or a record such as `BestWithTemperatureParams` | steps 2-4 |
| Preset name | `least_load`, only for a new named policy | step 7 |

## Steps

A preset made of stages the catalog holds already skips steps 1 to 6.

### 1. Write the stage

File: `crates/grand_central/src/stages/pickers.rs` (or `filters.rs`, `scorers.rs`) — Do: a type that implements `Picker`, `Filter` or `Scorer` (`crates/grand_central/src/engine/framework.rs`). Its `name()` answers the name of step 2, and its `needs()` declares what it reads. A stage written for one policy stands in that policy's file under `crates/grand_central/src/policies/` instead. A stage that keeps state hears what became of its decisions through `Lifecycle` (`crates/grand_central/src/stages/lifecycle.rs`). Export the type in `crates/grand_central/src/stages/mod.rs`.

Verify: `cargo check -p smg-grand-central`

Trap: a stage that reads a fact its `needs()` does not declare may be handed none of it: an empty affinity column, no block hashes, a prompt size of zero. No error says so.

### 2. Name it in the spec

File: `crates/grand_central/src/document/spec.rs` — Do: a new name joins `FILTERS`, `SCORERS` or `PICKERS`. Their order is the catalog's and the pages'. A picker with parameters also joins `TYPED_PICKERS`.

File: `crates/grand_central/src/document/spec/stages.rs` — Do: a stage with parameters gets a record (`deny_unknown_fields`, `non_exhaustive`, a doc comment on every field) and its variant in `ScoreStage`, `FilterStage` or `PickStage`. For a reserved name the record stands already: bring its doc comments up to what the stage now does.

Verify: `cargo test -p smg-grand-central --lib document::spec::`

Trap: a field's doc comment is its description in the published schema. Write it for the author of a spec.

### 3. Enter it in the catalog and build it

File: `crates/grand_central/src/stages/registry.rs` — Do: an entry in `StageRegistry::builtin()`, in the spec's order. A filter, or a picker that a spec may name bare, is entered by its factory. A picker that requires its parameters is `Build::Typed`, and every scorer is typed already through `SCORERS`.

File: `crates/grand_central/src/document/spec/validate/profile.rs` — Do: build a typed stage from its record in `scorer_of`, `filter_of` or `picker_of`, and refuse a bad value by the path of its field. For a reserved name this is the whole step: its arm answers `Resolved::Built` where it answered `Resolved::NotInBuild`.

Verify: `cargo test -p smg-grand-central --lib stages::registry::` and `cargo test -p smg-grand-central --lib document::spec::`

Trap: a stage whose `name()` answers another name than its entry is refused in every spec that names it (`misnamed`).

### 4. Regenerate the schema

File: `crates/grand_central/policyspec.schema.json` — Do: never by hand. `SMG_POLICY_SCHEMA_WRITE=1 cargo test -p smg-grand-central --test document schema::` writes the file from the spec's types.

Verify: `cargo test -p smg-grand-central --test document schema::` → `the_committed_schema_matches_the_spec_types` passes.

### 5. Write the stage on the pages

File: `crates/grand_central/README.md`, `crates/grand_central/docs/stages.md` — Do: a row in the kind's table on both pages, between its `begin` and `end` marks, in the catalog's order. The stages page also gets the stage's own section. A stage with parameters gets its place in the row "Stock stages that take parameters" of `crates/grand_central/docs/extending.md`. A name that leaves the reserved ones comes off the README's "Not built yet" list and off the list in `crates/grand_central/REFERENCE.md`.

Verify: `cargo test -p smg-grand-central --test readme` → the tables name every stage of the catalog, no other, in its order.

Trap: the same test holds each page to bounds of prose (`SENTENCE_WORDS`, `PARAGRAPH_WORDS`, `ITEM_WORDS`, `CELL_WORDS`) and to its count of `yaml` blocks, such as `STAGES_DOCUMENTS`. A fragment of a spec is fenced as text.

### 6. Test it

File: `crates/grand_central/tests/unit/stages/pickers/tests.rs`, `crates/grand_central/tests/unit/document/spec/tests.rs` — Do: the stage's own cases, then the spec's: an entry that names the stage validates, and a bad parameter is refused at its path. A filter, a scorer and a policy's stage each have a test file of their own. The crate keeps no unit test under `src`: @unit-test.md.

Verify: `cargo test -p smg-grand-central --lib stages::` (`policies::` for a stage in a policy's file), `cargo test -p smg-grand-central --lib document::spec::` and `cargo test -p smg-grand-central --test allocation_pins`

Trap: a scorer or a picker allocates nothing per decision (the head of `crates/grand_central/src/lib.rs`). A `Vec` built inside the pass compiles. `allocation_pins.rs` pins the decisions it lists at zero, every preset's among them.

### 7. A preset, for a new named policy

File: `crates/grand_central/src/policies/<name>.rs`, `crates/grand_central/src/policies/mod.rs`, `crates/grand_central/src/document/spec/presets.rs` — Do: a `profile()` in a file of `policies` that starts with the three filters of `standard_filters`, and the file's `pub mod` line in `mod.rs`. Then the name in `PRESETS` and its arm in `PolicySpec::preset`.

File: `crates/grand_central/src/document/routing_settings.rs`, `crates/grand_central/src/document/routing_settings/translation.rs` — Do: a preset stands for the gateway policy of its name. Give that policy its variant in `PolicySettings` with its arms in `PolicySettings::name` and `PolicySettings::of_label`, and its arm in `write_policy`, which writes its settings into the preset's stages. `of_label` gives a worker's `policy` label the defaults the gateway's registry builds that policy with. The gateway's classic policy of that name is @routing-policy.md. The map from its configuration onto the variant is step 6 of @policy-spec-field.md.

File: `crates/grand_central/README.md`, `crates/grand_central/docs/presets.md` — Do: both pages name the presets in the order of `PRESETS`. The README gets a row in its preset table. The presets' page gets a row in its table of scorers and pickers, and the whole spec under its `preset` mark with no `generation` line. That spec raises `PRESETS_DOCUMENTS` in `crates/grand_central/tests/readme.rs` by one.

Verify: `cargo test -p smg-grand-central --test readme`, `cargo test -p smg-grand-central --test allocation_pins`, `cargo test -p smg-grand-central --lib document::routing_settings::` and `cargo test -p smg --lib cli::configure`

Trap: the gateway reads every name of `PRESETS` as a `--policy` value (`each_policy_name_on_a_bare_command_line_is_its_preset`). A preset with no gateway policy of its name fails the gateway's tests, not the crate's.

### 8. Gate

Run `smg:contribute`. CI tests the crate with its `client`, `controller`, `kubernetes` and `worker-host` features on, and lints a build with the `operator` feature alone (`scripts/ci_rust_tests.sh`).

## Rules

- An unknown field is refused by name, never ignored. A field this build cannot honour yet is checked in shape, then refused by name as not in this build. So a spec written against the published schema validates the day its stage lands.
- No decision reads the catalog: the validator resolves every name once, when a spec becomes an engine.
- A filter or a scorer that draws opens its own stream with `Draw::for_stage(facts.seed, self.name())`. The seed's own stream is the picker's: a stage that drew from it would read the picker's values.
- A preset that stands for a gateway policy is held to it by recorded sheets. `crates/grand_central/tests/classic_rows.rs` replays `crates/grand_central/tests/classic/sheets/` and fails on a row it decides differently. The replay needs the `in-process` and `worker-host` features.
- The gateway lists every routing flag with what the policy spec makes of it (`ROUTING_FLAGS`, `model_gateway/tests/unit/cli/configure/tests.rs`). A flag listed as `deferred` moves to `lands` in the change that builds its stage (fd675fdd).
- Two lists name the corpus items that this build still refuses, each with the validator's words: `NOT_IN_BUILD` in `crates/grand_central/tests/document/corpus.rs` and in the gateway's test file above. Both fail once an item validates or the words change, and both pin the count of the corpus's items.
- The engine's benchmarks gate a pull request that touches `crates/grand_central/src/` (`.github/workflows/benchmark-grand-central-engine.yml`).
- CI runs each gateway integration shard a second time with Grand Central placing the requests, so a stage must hold under the gateway's own tests.
