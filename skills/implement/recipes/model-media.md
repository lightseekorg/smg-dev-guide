---
recipe: model-media
verified: c75b44dee16c6b1d7c1f070be1494e96923ec12b
level: draft
watch:
  - crates/multimodal/src/registry/
  - crates/multimodal/examples/bellwether_dump.rs
  - crates/multimodal/benches/
  - model_gateway/src/routers/grpc/regular/stages/transcription/
exemplars:
  - b19a624f   # a family with image, audio and video: its registry file and the gateway's capability, plan and process changes
  - 2358af82   # refactor(grpc): make transcription a first-class pipeline endpoint (the family table)
  - f121580a   # test(multimodal): give the dump example a transparency policy
---

# Add a model family to the media pipeline

A model that takes images, video or audio needs a family in the media crate (`crates/multimodal/`, package `llm-multimodal`): which keys of the processor config it reads, how many placeholder positions one media item costs (the count rule) and how the placeholder expands in the prompt. The gateway must give the engine the tensors and the counts the engine's own processor would give, so the family is finished only when parity rows hold it against that processor. This recipe is the model-level walk; the processor itself is @multimodal-feature.md. Steps 1, 2, 4 and 5 follow merged families; step 3 is marked.

Not this recipe: writing a processor, its golden and the gateway's capability rows (@multimodal-feature.md); the text side (@model-symphony.md); recording reference rows (@model-conformance.md).

## Inputs

| Input | Example | Used in |
|---|---|---|
| processor config of the checkpoint at a pinned revision | `preprocessor_config.json`, a nested section of `processor_config.json` | steps 1, 2 |
| placeholder token and its id | the image or audio anchor the chat template writes | step 2 |
| the reference | the engine's own processor for the family, run on CPU | step 4 |
| modalities and routes | image, video, audio chat, transcription | steps 2, 3 |

## Steps

### 1. Does a family that stands match?

File: `crates/multimodal/src/registry/mod.rs` — Do: read the registered specs and what each `matches` on (`ModelMetadata`: the model id and fields of the config). A checkpoint a registered family matches, with the same config keys and the same count rule, needs no file: go to step 4 and let the parity rows decide.
Verify: `cargo test -p llm-multimodal registry`
Trap: a family that matches by a loose id pattern claims a checkpoint whose processor differs; the request succeeds with wrong tensors.

### 2. Family file

File: `crates/multimodal/src/registry/<family>.rs` — Do: a `ModelProcessorSpec`: `name`, `matches`, `placeholder_token` and `placeholder_token_id`, `modality_limits`, `vision_processor` or `audio_processor` (each reads its keys from the checkpoint's config, never a constant copied from one checkpoint; the processor counts the positions a media item costs), and `prompt_replacements`, which expands one placeholder into that many positions. Register it in `crates/multimodal/src/registry/mod.rs`. A new processor: @multimodal-feature.md, steps 1 to 5. The shared readers of an image config are in `crates/multimodal/src/vision/preprocessor_config.rs` (`PreProcessorConfig`: `size` as a shortest edge or as a height and a width, `crop_size`, `do_resize`, `do_center_crop`, `image_mean`, `image_std`, `rescale_factor`); a family reads a key through them before it adds a reader of its own. The count rule (`calculate_num_tokens`) has a second caller: before any image of a request is decoded, the gRPC router asks it for the count the image's size gives and holds that count to the engine's encoder budget (`check_image_size_feature_budget` in `model_gateway/src/routers/grpc/multimodal/encoder_budget.rs`).
Verify: `cargo test -p llm-multimodal registry::<family>`
Trap: a count one position off the engine's misaligns every embedding with no error. Hold the count against the reference for several sizes, not one. A changed count also moves requests across the encoder budget, in both directions: an image the gateway passed may now be refused, and the reverse. A change that alters a count names that first.

### 3. Transcription family (an audio model with a transcription route)

File: `crates/multimodal/src/registry/<family>.rs` — Do: a `TranscriptionFamily` beside the spec: `name`, `is_identifier`, `sanitize_prompt`, `assistant_prefill`, `parse_transcript`, and `supports_streaming` / `supports_timestamps` where they differ from the defaults. File: `crates/multimodal/src/registry/transcription.rs` — Do: a row in `FAMILIES`; the first match wins. The route resolves the family in `model_gateway/src/routers/grpc/regular/stages/transcription/mod.rs` (`resolve_family`) and needs no change.
Verify: `cargo test -p llm-multimodal transcription`
Trap: a family with a spec and no `FAMILIES` row serves audio chat and rejects a transcription request as not supported. Not walked for a second family yet: one family stands in the table at the verified commit, and this step is written from it; it is completed after the next merged one.

### 4. Parity against the reference

File: `crates/multimodal/examples/bellwether_dump.rs` — Do: give the example the family's `--processor` name, then dump what SMG produces for the image corpus of the conformance repository and compare it, line by line, with the lines recorded there for the reference: `rgb_sha256`, `u8_sha256`, `bf16_sha256` and `f32_sha256` must be equal for every image.

```
cargo run -p llm-multimodal --example bellwether_dump -- \
  --list images.txt --out smg.jsonl --processor <family> --config preprocessor_config.json \
  --transparency composite_over_white
```

A parity fix inside a family that stands needs no corpus: its pin is a unit case in the tests module of the processor's file. Run the reference's image processor class for the family offline on seeded pictures (the bytes the crate's test helper `lcg_rgb_image` gives, written again in the reference script), print the shape, the count and the SHA-256 of the tensor as little-endian 32-bit floats, and hold that digest and that count in the case. The files of such a fix are in the media crate: the processor's file, the shared config readers and the family file.

```
cargo test -p llm-multimodal --lib -- <case name>
```

Verify: `cargo test -p llm-multimodal --example bellwether_dump`, and no line of the dump differs from its recorded line; for a unit case, the case fails on the tree before the fix and passes after it.
Trap: the reference lines composite transparency over white; a dump with another policy differs on every image with an alpha channel and on no other. A before-and-after run in two checkouts that share one cargo target directory can run the other checkout's test binary: give each its own target, or run the before step last. An audio family has no dump at the verified commit: its mel rows and counts are pinned by a golden (@multimodal-feature.md, step 5) until the conformance repository records them.

### 5. Bench rows

File: `crates/multimodal/benches/image_preprocess.rs` (an audio family: `crates/multimodal/benches/audio_preprocess.rs`) — Do: a bench function for the family's processor at its usual sizes, added to the file's `criterion_group!`, so a later change to the family is measured.
Verify: `cargo bench -p llm-multimodal --bench image_preprocess -- <family>` prints the family's rows.
Trap: a bench that builds the processor inside the measured closure measures the config parse, not the preprocessing.

### 6. Gate

The gateway side and the e2e lane are steps 6 to 9 of @multimodal-feature.md; then `smg:contribute`.

## Rules

- The reference is the engine's own processor on CPU, never a second implementation written for the test.
- Parity is bitwise on what goes on the wire: the pixel tensor in the dtype the gateway sends, and the count of placeholder positions. A tolerance hides the one-position error.
- Every value the processor uses comes from the checkpoint's config; two checkpoints of one family may differ in a key.
- One family file per family; a checkpoint that differs by config keys alone is not a new family.
