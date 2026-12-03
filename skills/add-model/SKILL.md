---
name: add-model
description: Add support for a new checkpoint or model family to SMG end to end. Use for "support model X", "the engine added model Y", "which models did the engine release lately", a new Symphony group row, a new media family, or new conformance rows. Decides what the checkpoint owes (a Symphony row or table, a media family, token-parity and processor-parity rows in the conformance repository) and walks one recipe per part, each step with a file, a verify command and the silent trap.
---

# Add a model to SMG

A model is supported when three things hold: Symphony reads its output (thought, content, tool calls), the media pipeline prepares its images, video or audio the way the engine's own processor does, and the conformance repository (`smg-project/bellwether`) holds recorded rows that pin both against a reference. Most new checkpoints owe far less than a new family: a checkpoint that ships a listed group's chat template is one row.

**Rule:** read what `main` already does for the checkpoint before building anything, and record the reference rows before the gateway change that must match them.

## What to fetch first

The public files of the checkpoint at a pinned revision, never from memory: the chat template, the tokenizer config, the generation config and, for a media model, the processor config. `recipes/model-releases.md` (step 6) gives the commands; a gated checkpoint whose files cannot be read gets no row yet.

## What the checkpoint owes

| The checkpoint | Owes | Recipe (under `skills/implement/recipes/`) |
|---|---|---|
| is not known yet ("what did the engine add?") | the list of candidates and each one's public files | `model-releases.md` |
| is any checkpoint the gateway should serve | its row, manifest and recorded sets in the conformance repository; the gateway's pin moved afterwards | `model-conformance.md` |
| writes thoughts or tool calls | a group row on a table that stands, a gateway name, its response template, or a table of its own | `model-symphony.md` (a new table: `symphony-format.md`) |
| takes images, video or audio | a family in the media crate, its parity rows and bench rows | `model-media.md` (a new processor: `multimodal-feature.md`) |
| transcribes audio | a row in the transcription family table | `model-media.md`, step 3 |
| renders prompts through a native encoder or needs a tokenizer backend | the tokenizer steps | `tokenizer.md` |

## Order

```
FIND      model-releases.md      which checkpoints, their pinned revisions, gated or not
RECORD    model-conformance.md   steps 1 to 5: the reference rows exist before the gateway reads them
READ      model-symphony.md      the smallest form that reads the checkpoint; a changed reading is named first
PREPARE   model-media.md         only for a media model
PIN       model-conformance.md   steps 6 and 7: move the gateway's pin, add the gateway's test rows
GATE      smg:contribute, then smg:review-pr
```

One pull request per part and per repository. The Symphony and media changes can land before the pin moves; their conformance test rows land with the pin, since a row that names a set the pinned commit lacks fails.

## Non-negotiables

Failures that compile and pass tests:

- A new table for a checkpoint that `groups.json` already lists passes its own cases while `main` goes on serving the old row, or changes a served reading once the row moves. Search the group list first.
- A conformance test run without `BELLWETHER_FIXTURES` skips and reads green. Read the count of cases it reports.
- A recorded set written by hand pins nothing: every row of a set comes from the record command and its reference.
- A media family whose count rule is one position off misaligns every embedding with no error; only the parity rows show it.

A recipe at `level: draft` says per step whether it has been walked for a merged addition. Where a step was wrong or missing, tell `smg:learn`.
