---
recipe: policy-spec-field
verified: c75b44dee16c6b1d7c1f070be1494e96923ec12b
level: draft
watch:
  - crates/grand_central/src/document/spec.rs
  - crates/grand_central/src/document/spec/validate.rs
  - crates/grand_central/src/document/routing_settings.rs
  - crates/grand_central/policyspec.schema.json
  - crates/grand_central/docs/policy-spec.md
  - model_gateway/src/config/policy_document.rs
exemplars:
  - 7b5e5d52   # feat: match a binding on the prompt's size, a reserved field built
  - b32b79b0   # feat: match a binding on a header, a tenant or a priority band
  - 78319d02   # feat: let a binding name a shadow beside its canary
---

# Add or build a field of the policy spec

A *policy spec* is the one versioned document Grand Central decides under: `PolicySpec` in `crates/grand_central/src/document/spec.rs`.
Its top-level fields are `apiVersion`, `generation`, the view, the index, the signals, the plugins, the profiles, the plans, the bindings and the explain rate (`crates/grand_central/docs/policy-spec.md`).
The validator (`crates/grand_central/src/document/spec/validate.rs`) makes an engine of a spec and names what it refuses by its path.
Most changes build a field the spec reserves already: it reads, its shape is checked, and it is refused as not in this build.

Not this recipe:
- A stage, a stage's parameter or a preset: @grand-central-stage.md.
- A gateway flag or a `RouterConfig` field: @config-plumbing.md. Step 6 here says how its value lands in a spec.
- The parameters of a stage a host registers: its factory's own type reads them (`crates/grand_central/docs/extending.md`).

## Inputs

| Input | Example | Used in |
|---|---|---|
| Section | a binding's `match`, the `view`, `plans.pd-pair`, a `sessions` rule | steps 1, 2 |
| Field | `match.prompt_tokens`, spelled as the schema spells it | steps 1-5 |
| Start | a new field, or a reserved one that is refused as not in this build (7b5e5d52) | steps 1, 2 |
| Built form | what the engine reads at a decision, such as `RequestMatch` | step 3 |
| Gateway setting | none, or the routing flag whose value the field carries | step 6 |

## Steps

### 1. Put the field on its type

File: `crates/grand_central/src/document/spec.rs` — Do: the field on its record, with a doc comment written for the author of a spec. Each record below `PolicySpec` carries `deny_unknown_fields` and `non_exhaustive`, and an optional field is skipped while it is unset (`skip_serializing_if`). A reserved field stands already: bring its doc comment up to what the build now does.

Verify: `cargo check -p smg-grand-central`

Trap: a top-level field of `PolicySpec` does not compile until the canonical form names it. `lineless()` in `crates/grand_central/src/document/spec/digest.rs` takes every field or leaves it out by name.

### 2. Check it in the validator

File: `crates/grand_central/src/document/spec/validate.rs` — Do: check the field's shape where its section is checked (`check_view`, `check_matcher`, `check_sessions`, `check_binding`), and refuse a bad value by its path with `At::bad`. Note what this build cannot run yet with `Deferred::note`: it answers `SpecError::NotInBuild` under the field's path. To build a reserved field, take its note away. Then note each thing the build still lacks beside the field, by that thing's own path, as `note_beside_request_match` does.

Verify: `cargo test -p smg-grand-central --lib document::spec::`

Trap: a shape error outranks a note. `Deferred` keeps the first thing the build lacks until the whole spec's shape is read.

### 3. Hand the engine its built form

File: `crates/grand_central/src/engine/framework/request_match.rs` (the file of the part that reads the field) — Do: the validator turns the field into the form the engine reads, and a decision reads that form alone. For a binding's match, `check_matcher` answers a `RequestMatch` and `Engine::match_requests` takes the list. A fact the host must feed for the field gets its flag in `Needs`, which a host reads at apply and never per request.

Verify: `cargo test -p smg-grand-central --lib engine::framework::`

Trap: a host may leave out a fact that no flag of `Needs` declares. A stage that read the prompt's size undeclared would place every request as an empty one, with no error (the doc comment of `prompt_size`).

### 4. Regenerate the schema

File: `crates/grand_central/policyspec.schema.json` — Do: never by hand. `SMG_POLICY_SCHEMA_WRITE=1 cargo test -p smg-grand-central --test document schema::` writes the file from the spec's types, doc comments included.

Verify: `cargo test -p smg-grand-central --test document schema::` → `the_committed_schema_matches_the_spec_types` passes.

### 5. Write it on the pages

File: `crates/grand_central/docs/policy-spec.md` — Do: the field in its section, and a whole spec that states it in a fenced `yaml` block. A spec the validator refuses stands under the mark `<!-- refused -->`, and the fenced text after it ends with the validator's words. A reserved field that is built leaves the table "Reserved fields". It also leaves the "Not built yet" list of `crates/grand_central/README.md` and the list in `crates/grand_central/REFERENCE.md`. What is still refused beside it is written there instead.

Verify: `cargo test -p smg-grand-central --test readme`

Trap: the test counts each page's `yaml` blocks: `PAGE_DOCUMENTS` for this page and `REFUSALS` for the refused ones. A block the page gains moves the count in `crates/grand_central/tests/readme.rs` in the same change (7b5e5d52).

### 6. A field that a gateway setting writes

File: `crates/grand_central/src/document/routing_settings.rs`, `crates/grand_central/src/document/routing_settings/translation.rs` — Do: `RoutingSettings` holds a gateway's routing settings in the one form the crate reads, and `policy_document` converts them into a spec. Give the setting its field there, under the name the gateway's configuration gives it, and write where it lands.

File: `model_gateway/src/config/policy_document.rs` — Do: map the gateway's configuration onto that field. The map takes each policy, each mode and the sticky override apart field by field, with no `..`. So a setting added to one of them does not build until the map carries it.

Verify: `cargo test -p smg-grand-central --lib document::routing_settings::`, `cargo test -p smg --lib config::policy_document` and `cargo test -p smg --lib cli::configure`. Then `smg --print-policy-spec` with the routing flags prints the spec they mean.

Trap: the gateway lists every flag under the `Routing Policy` and `PD Disaggregation` headings in `ROUTING_FLAGS` (`model_gateway/tests/unit/cli/configure/tests.rs`), each with what the spec makes of it: `lands`, `deferred`, `refused` or `kept`. A flag left out fails `every_routing_flag_lands_is_refused_by_name_or_is_kept_with_its_reason`.

### 7. Test it

File: `crates/grand_central/tests/unit/document/spec/tests.rs` — Do: the field's bad shapes are refused at their paths (`bad_field`), and a spec that states it validates. Each thing still refused is named by its path and words (`not_in_build`). The engine's cases stand under `crates/grand_central/tests/unit/engine/`, beside the part that reads the built form. The layout: @unit-test.md.

Verify: `cargo test -p smg-grand-central --lib document::spec::`, `cargo test -p smg-grand-central --lib engine::framework::` and `cargo test -p smg-grand-central --test document`

Trap: two lists name the corpus items this build still refuses, each with the validator's words: `NOT_IN_BUILD` in `crates/grand_central/tests/document/corpus.rs` and in the gateway's test file of step 6. Both fail once an item validates or the words change.

### 8. Gate

Run `smg:contribute`. The gateway's command line tests read the crate's corpus and presets, so run `cargo test -p smg --lib cli::configure` even where the diff touches the crate alone.

## Rules

- An unknown field is refused by name, never ignored. The one exception is the parameters of a stage a host registers.
- A field this build cannot honour yet is checked in shape like every other, then refused by name as not in this build. So a spec written against the published schema validates the day its part lands.
- A spec has an `apiVersion` and no `kind`: its forms are a file and the API.
- A host states each request's tenant or priority band by its catalog (`StageRegistry::stating_tenants`, `stating_priorities`). Over any other catalog the validator refuses `match.tenant` and `match.priority` as not in this build (b32b79b0).
- `--policy-spec` runs a spec from a file in place of the one the routing flags mean, and the flags it replaces are refused beside it by name. `--print-policy-spec` prints the spec the flags mean and exits.
- CI runs each gateway integration shard a second time with Grand Central placing the requests (`SMG_TEST_GRAND_CENTRAL=on`).
