---
recipe: model-conformance
verified: c75b44dee16c6b1d7c1f070be1494e96923ec12b
level: draft
watch:
  - .github/versions/bellwether.ref
  - .github/workflows/bellwether-fixtures.yml
  - crates/tokenizer/tests/bellwether_fixtures.rs
  - model_gateway/tests/bellwether_render_parity.rs
  - crates/symphony/tests/bellwether_parse_fixtures.rs
  - crates/multimodal/examples/bellwether_dump.rs
exemplars:
  - 9fb4f93b   # ci(fixtures): move the reference pin and list ten render differences
---

# Record a model's reference rows and point the gateway at them

The conformance repository (`smg-project/bellwether`) records, for each checkpoint at a pinned Hugging Face revision, what the checkpoint's own chat template and tokenizer produce: rendered prompts with their token ids, and outputs with the message they parse to. SMG's tests read those rows at the one commit `.github/versions/bellwether.ref` names. Adding a model is therefore two changes in order: the rows there (steps 1 to 5), then the pin and the test rows here (steps 6 and 7). Steps 1 to 5 and 8 are written from that repository's guides and its `bellwether` command at the pinned commit and have not been walked by this guide for a merged addition; step 6 follows the exemplar.

Not this recipe: making the gateway pass the rows (@model-symphony.md, @tokenizer.md, @model-media.md).

## Inputs

| Input | Example | Used in |
|---|---|---|
| checkpoint id and the 40-character revision | from the hub record (@model-releases.md, step 6) | step 1 |
| a checkout of the conformance repository with its environment | `uv sync --extra dev` there | steps 1 to 5 |
| the family's own turn forms | a native call syntax the common sets do not write | step 4 |
| the merged commit there | the new value of the pin | step 6 |

## Steps

### 1. Model row

File: the model list of the conformance repository — Do: one row, tab separated: model, revision, downloads, day, tier. Add it with the repository's own tool, which keeps the list sorted and leaves out a checkpoint whose files the hub does not open:

```
ROWS="$(cat rows.tsv)" python scripts/add_model_rows.py fixtures/models.tsv
```

Verify: the tool's summary counts the row as added; a row left out is listed with its reason.
Trap: a branch name in the revision column moves under the recorded rows. Write the commit hash.

### 2. Manifest

File: the checkpoint's manifest (one folder per checkpoint under the fixture root) — Do: write it with the command; it groups checkpoints by the inputs their reference reads (template, tokenizer files, the fields of the configs) and fetches those files at the pinned revision. It reads those inputs for every checkpoint of the list, not for the new row alone; where the whole list is out of reach, run the second form in a scratch fixture root whose list holds the one new row, and copy the manifest it writes into the tree.

```
bellwether manifests
bellwether manifests --fixtures <scratch root>
```

Verify: the command leaves one new manifest for the new row and changes no other; a second run changes nothing.
Trap: a manifest typed by hand carries digests of files nobody fetched. A run over the one row cannot see the other checkpoints: it is right only when the input digests of the new manifest equal those of no manifest in the tree. Where they equal another's, the checkpoint belongs to that group and the whole list is run.

### 3. Recorded sets

File: the checkpoint's render and parse sets — Do: record each kind with the reference oracle. The render reference is the checkpoint's template through the tokenizer library; the parse reference is the round trip, where the template writes a stated message as the last turn and that text must parse back to the message. Both run on CPU from the files of step 2; no engine is needed. Two things stop a first run. The command reads every set of the kind before it picks the ones to record, and the whole corpus is large: on a machine with little memory, point it at a corpus root that holds only the sets being recorded (the last form below). And with the hub offline the reference stops at an optional config file the cache has never asked for: ask the hub once, at the pinned revision, for each such file the checkpoint lacks (the processor config, the preprocessor config, the template in its JSON form), so that the cache records the file as absent (the first form below, one file a call).

```
hf download <org/Name> processor_config.json --revision <revision>
bellwether record --model <org/Name> --kind render --oracle reference
bellwether record --model <org/Name> --kind parse  --oracle reference
bellwether record --model <org/Name> --kind parse  --oracle reference --corpus <small corpus root> --set <name>
```

Verify: the command exits 0 and its summary lists every common set; a case the reference refuses is printed and left out.
Trap: never write or edit a recorded line by hand, not even to fix one field: a row that no reference produced pins nothing. A parse case the round trip refuses needs a recorded engine answer and is not replaced by a guess.

### 4. A set of its own for a family form

File: a corpus set for the family (the corpus root holds one folder per kind) — Do: when the family writes a form the common sets never produce (its own call syntax, a turn shape of its own), add hand-written cases as a set of the family, then record it with `--set <name>` as in step 3. What is written by hand is the request or the stated message; what is recorded is what the template writes for it. The set is one file in the checkpoint's own folder (its slug) under the kind's folder of the corpus root, one case a line: a name, the request and notes, and for a parse case the stated message.
Verify: the recorded set holds one line per corpus case, and step 3's commands leave every other set untouched.
Trap: a text copied from a model's answer is data for a case, never the expected row. A case name is unique within a kind: a name that a shared set already uses is refused.

### 5. Inventory and that repository's gate

File: the inventory of the conformance repository — Do: regenerate it, never edit it.

```
bellwether count --readme INVENTORY.md && bellwether count --readme INVENTORY.md --check
uv run ruff check . && uv run ruff format --check . && uv run pytest -q
```

Verify: the `--check` form exits 0 and the second line, that repository's gate before a push (lint, format check, tests), passes; the checks of its test workflow pass before the pull request there opens.
Trap: an inventory that lags the sets fails that repository's CI on the next unrelated change.

### 6. Move the gateway's pin

File: `.github/versions/bellwether.ref` — Do: after the change of steps 1 to 5 is merged there, write its 40-character commit here, in a pull request of its own. `.github/workflows/bellwether-fixtures.yml` checks out that commit and runs every test that reads it; rows that differ on the new commit are fixed or listed in the same change, as the exemplar does.
Verify: the `Bellwether Fixtures` workflow of the pull request is green.
Trap: the pin is one commit for every test. Moving it brings every other model's new rows with it; read the whole report, not the new model's lines alone.

### 7. The gateway's test rows

File: `crates/symphony/tests/bellwether_parse_fixtures.rs` — Do: the slug's row (@model-symphony.md, step 6). Token parity (`crates/tokenizer/tests/bellwether_fixtures.rs`: the token ids of each recorded render line and the incremental decode of each parse line) and render parity (`model_gateway/tests/bellwether_render_parity.rs`) read every checkpoint of the pinned tree and need no row. Locally, unpack the plain tree in the conformance checkout and point the tests at it:

```
bellwether unpack --plain --out fixtures-plain
BELLWETHER_FIXTURES=$PWD/fixtures-plain cargo test -p llm-tokenizer -p smg -p smg-symphony --test 'bellwether_*' -- --nocapture
```

Verify: the run reports the new checkpoint's cases as read, with no difference.
Trap: without `BELLWETHER_FIXTURES` every one of these tests skips and passes.

### 8. Bitwise rows of a media processor

File: `crates/multimodal/examples/bellwether_dump.rs` — Do: for a media family, the reference lines (the digests of the decoded image, the patches and the pixel tensors the engine's processor gives on CPU) live in the conformance repository beside its image corpus; SMG's lines come from the dump example (@model-media.md, step 4). The media commands of the conformance tool (`bellwether images check`, the same for its video and audio corpus, and `bellwether derive`) hold each committed set against the files it names and the derived picture classes against their plan; none runs a processor. Until a command there records a family's lines, the bitwise pin of a family is a unit case of the media crate that holds the digest of the reference tensor (@model-media.md, step 4).
Verify: `cargo test -p llm-multimodal --example bellwether_dump`
Trap: not walked yet. At the pinned commit no command of the conformance repository records a new family's processor lines, and no addition has written such a row; this step gets its record command after the first merged addition.

### 9. Gate

`smg:contribute` for the gateway change; the conformance repository's own checks for the change there.

## Rules

- Rows first, pin second, test rows with the pin: a test row for a set the pinned commit lacks fails.
- The reference is the checkpoint's own template, tokenizer and processor at a pinned revision. Nothing recorded comes from SMG.
- A difference the gateway cannot close yet is listed by name in the test, with its reason, never hidden by dropping the case.
