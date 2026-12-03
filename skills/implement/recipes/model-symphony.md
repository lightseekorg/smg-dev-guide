---
recipe: model-symphony
verified: c75b44dee16c6b1d7c1f070be1494e96923ec12b
level: draft
watch:
  - crates/symphony/src/formats/groups.json
  - crates/symphony/src/formats/registry.rs
  - crates/symphony/tests/
  - crates/response_template/src/
  - model_gateway/src/routers/grpc/utils/aliases.rs
  - model_gateway/tests/catalogue/marker_tokens_test.rs
exemplars:
  - c290e747   # feat(symphony): checkpoints with a group's template read with its table (rows under `also`)
  - 96bed148   # fix(symphony): two more checkpoints published under other names read with their groups' tables
  - abe7d296   # feat(symphony): eight groups whose templates are a bare chat frame read on the plain table
---

# Make Symphony read a new checkpoint

Symphony picks a table by the checkpoint's repository name through `crates/symphony/src/formats/groups.json`. Most new checkpoints need no new table: one that ships the chat template of a listed group joins that group's row, and one whose markers equal a table that stands gets a row of its own on it. This recipe finds the smallest of four forms that reads the checkpoint and walks the rows every form owes. Steps 1 to 3, 6 and 7 follow merged additions; steps 4 and 5 are marked.

Not this recipe: the table itself, when the checkpoint needs one of its own (@symphony-format.md, then come back for steps 3 to 8); the media side (@model-media.md); recording the rows the tests read (@model-conformance.md).

## Inputs

| Input | Example | Used in |
|---|---|---|
| checkpoint id and pinned revision | `org/Name` at a 40-character commit | steps 1, 3 |
| its chat template and tokenizer config | fetched at that revision (@model-releases.md, step 6) | steps 2, 5 |
| the nearest listed group | the row whose `model` or `also` holds a sibling checkpoint | steps 1, 2 |
| legacy parser names operators pass for the family | `--tool-call-parser <name>` | step 4 |
| recorded slug | the checkpoint's folder name in the conformance repository | step 6 |

## Steps

### 1. Read what main does for the checkpoint today

File: `crates/symphony/src/formats/groups.json` — Do: search the repository name, with and without its organisation, in the `model` and `also` fields. Then search the slug list of `crates/symphony/tests/bellwether_parse_fixtures.rs` and the names in `model_gateway/src/routers/grpc/utils/aliases.rs`. A checkpoint with no row resolves to no table, so a new row adds a reading; a checkpoint with a row is served today.
Verify: `cargo test -p smg-symphony registry` passes on the untouched tree and the search prints the row, or nothing.
Trap: a table built for a checkpoint that already has a row compiles and passes its own cases while the gateway still serves the old row. Moving the row is a changed reading (see Rules).

### 2. Pick the form

| What holds | Form | Next |
|---|---|---|
| the chat template is byte for byte the template of a listed group's checkpoint | the repository name joins that row's `also` | step 3 |
| the template differs, and its turn opener, thought pair, call markers, argument form and the text behind a thought's close equal a table that stands | a group row of its own on that table | step 3 |
| operators already pass a legacy parser name for the family | the name answers to the table | step 4, beside step 3 |
| the tokenizer config carries a `response_template` | the checkpoint reads through its template, when the lowering accepts it | step 5 |
| none of these | a table of its own | @symphony-format.md |

Verify: for the first row, the two templates give one SHA-256; for the second, every marker the template writes for a tool call in the history is found in the table's builder under `crates/symphony/src/formats/`.
Trap: an equal template name or family name proves nothing; compare bytes. A template that differs is read line by line before it shares a table.

### 3. Group row

File: `crates/symphony/src/formats/groups.json` — Do: for a listed group's template, add the repository name without its organisation to the row's `also`. For a new group, one row with `model`, `also`, `table`, `opener` (the turn opener the template writes, or null) and `after` (the text the template writes behind a thought's close, or null), at its place in the slug order the file keeps. File: `crates/symphony/src/formats/registry.rs` — Do: for an `also` entry, one pair, the full id and the table, in the test `a_checkpoint_a_group_lists_under_also_resolves_to_the_groups_table`; for a row of its own on a table that stands, one pair, the full id and the listed checkpoint it reads like, in `a_checkpoint_recorded_like_a_group_reads_like_that_group`.
Verify: `cargo test -p smg-symphony --lib <the test that holds the pair>` fails with the pair alone (`None` against the table) and passes with the row.
Trap: the lookup matches the repository name exactly, so a quantized or renamed checkpoint needs its own `also` entry. A test filter that matches nothing reads green: read the passed count.

### 4. Gateway names

File: `model_gateway/src/routers/grpc/utils/aliases.rs` — Do: when the family has a legacy parser name, pair it with the table in `ALIASES`; a name that must answer to no table stays in `UNANSWERED` with its reason.
Verify: `cargo test -p smg aliases`
Trap: an alias changes what a worker label selects for every checkpoint that carries the name. Not walked for a group-row addition yet; the pairing follows step 6 of @symphony-format.md.

### 5. Response template of the checkpoint

File: `crates/response_template/tests/to_symphony.rs` — Do: a case that loads the checkpoint's `response_template` with `load_response_template` and lowers it with `to_symphony::compile`. The lowering returns a table or names the constructs it refuses; an accepted template reads through `model_gateway/src/routers/grpc/regular/symphony/template.rs` with no table file, a refused one means a table of its own.
Verify: `cargo test -p smg-response-template --features symphony --test to_symphony`
Trap: a template that loads is not a template that lowers; read the refused constructs before choosing a form. Walked up to the lowering check only; the rows an accepted template owes are added here after the first merged addition of this form.

### 6. Conformance test rows

File: `crates/symphony/tests/bellwether_parse_fixtures.rs` — Do: a row for the recorded slug with its `GenerationPrompt`, and a `MEASURED_OPENERS` entry when the template writes its own opener. The recorded sets come from the conformance repository at the commit `.github/versions/bellwether.ref` names (@model-conformance.md, steps 6 and 7). File: `model_gateway/tests/catalogue/marker_tokens_test.rs` — Do: when the production code of two or more files spells the family's marker tokens (the tokenizer's renderer, a format table, the placeholder of the media registry), a `Family` row in `FAMILIES` that names the markers and those files, so that a later edit of one copy fails by name.
Verify: `BELLWETHER_FIXTURES=<plain tree> cargo test -p smg-symphony --test bellwether_parse_fixtures -- --nocapture` reports the slug's cases; `cargo test -p smg --test catalogue_tests marker` passes with the new row.
Trap: without `BELLWETHER_FIXTURES` the test skips and passes. A row for a slug the pinned commit lacks fails in CI: the row lands with the pin move. The marker test reads production code alone: a file that spells a marker only in a comment or in its test module is not listed, and a family whose markers one file alone spells has no row.

### 7. README and docs rows

File: `crates/symphony/README.md` — Do: edit the models table by hand, between its two markers: for an `also` entry, the `also` column of the group's row; for a new group, one row with the day the primary's Hugging Face repository was created, the slug and its link, the primary's id, the other names, the table as its other rows name it, the count of recorded parse cases, the status and what SMG takes for it today, placed newest first and then by slug. A group with a table and no recorded set reads `awaiting fixtures` with a dash for the count. `crates/symphony/tests/readme.rs` reads the table and holds it to the registry. `crates/symphony/docs/tables.md` changes only with a new table.
Verify: `cargo test -p smg-symphony --test readme` (a table that differs from the registry fails)

### 8. Gate

`cargo fmt -p smg-symphony -- --check`, `cargo clippy -p smg-symphony --all-targets -- -D warnings`, `cargo test -p smg-symphony`, then `smg:contribute`.

## Rules

- A changed reading is named first. A listed checkpoint moved to another table, or an alias that changes what a label selects, changes what a served checkpoint reads: the pull request's description opens with the readings that change, and the change waits for a maintainer's word on them.
- A gated checkpoint, whose files the hub answers with 401, gets no row until its files can be read.
- One table per syntax. A family that differs from a table that stands by its markers is a table of its own (the last row of step 2), never a group row: a group row hands in no markers. Its function calls that table's builder with the markers handed in and does not copy the table.
- Do not add a legacy parser for a model Symphony reads.
