---
recipe: model-releases
verified: c75b44dee16c6b1d7c1f070be1494e96923ec12b
level: draft
watch:
  - crates/symphony/src/formats/groups.json
  - crates/multimodal/src/registry/
  - .github/versions/bellwether.ref
exemplars: []   # a reading recipe: it changes no file of SMG; its output is the list the other model recipes start from
---

# Find the models the engine released lately

SMG serves what its engines serve, so the list of models to add comes from the engine's own records, not from news. This recipe reads six public sources of the vLLM repository and of the Hugging Face Hub, each with one command, and ends with a list of checkpoints, each with a pinned revision and a note on whether its files can be read. It changes no file; hold the list against `crates/symphony/src/formats/groups.json` and `crates/multimodal/src/registry/` to see what SMG lacks. The commands use the public REST API through `gh api` (any HTTP client works on the same paths) and need no write scope.

Not this recipe: adding what the list names (@model-conformance.md, @model-symphony.md, @model-media.md).

## Inputs

| Input | Example | Used in |
|---|---|---|
| the last engine release SMG was held against | a tag such as `v0.31.0` | steps 1 to 3 |
| the engine repository | `vllm-project/vllm` | steps 1 to 5 |
| a checkpoint id from the sources | `org/Name` | step 6 |

## Steps

### 1. Release notes: the new models of each release

File: the engine's releases — Do: list the tags newer than the last one held, then read the section on new models of each body.

```
gh api 'repos/vllm-project/vllm/releases?per_page=20' --jq '.[] | [.tag_name, .published_at, .prerelease] | @tsv'
gh api repos/vllm-project/vllm/releases/tags/<tag> --jq .body | sed -n '/^## New models/,/^## /p'
```

Verify: the first command prints the held tag and every newer one; the second prints at least the section's heading for a release that added a model.
Trap: a release candidate's notes are folded into the final's; read the final when both exist. The section names families; the checkpoint ids come from steps 2 and 6.

### 2. Registries: what the engine can load and read

File: the engine's model registry and its two reader registries (reasoning and tool calls) — Do: compare each file at the held tag with `main`; an added line is a model class or a reader the engine gained.

```
for f in vllm/model_executor/models/registry.py vllm/reasoning/__init__.py vllm/tool_parsers/__init__.py; do
  for ref in <tag> main; do
    gh api "repos/vllm-project/vllm/contents/$f?ref=$ref" -H 'Accept: application/vnd.github.raw' > "$(basename "$(dirname "$f")")-$ref.py"
  done
done
diff models-<tag>.py models-main.py; diff reasoning-<tag>.py reasoning-main.py; diff tool_parsers-<tag>.py tool_parsers-main.py

# the conformance repository builds its list of checkpoints from the same registries; in its checkout,
# against an engine checkout: exits 1 when the fresh list differs from the committed one
bellwether models --registry-only --vllm-src <engine checkout> --check
```

Verify: each `diff` exits 0 or prints added registry lines; an HTTP 404 means the file moved: find it with the tree listing of the tag.
Trap: a reader registered under a new name may be an alias of an old reader; read what the name points to before treating it as a new format.

### 3. Main since the last release

File: the engine's commit history — Do: list the first line of every commit since the release's date and keep those about models, readers and processors.

```
gh api 'repos/vllm-project/vllm/commits?sha=main&since=<release date>T00:00:00Z&per_page=100' --paginate \
  --jq '.[] | [.commit.committer.date[0:10], (.commit.message | split("\n")[0])] | @tsv' \
  | grep -i -E '\[(model|recipe)\]|parser|reasoning|processor'
```

Verify: the newest line carries today's or yesterday's date and the oldest is not older than the release.
Trap: without `--paginate` the list stops at one page and reads as a quiet month.

### 4. The recipes folder

File: the engine's serving recipes (a README, a manifest and one folder per organisation with a file per model) — Do: list the organisations, then a folder, and the commits that touched the recipes since the release; a new file names a checkpoint, the flags the engine serves it with and often the readers it needs.

```
gh api 'repos/vllm-project/vllm/contents/recipes/models?ref=main' --jq '.[].name'
gh api 'repos/vllm-project/vllm/commits?path=recipes&since=<release date>T00:00:00Z&per_page=100' --jq '.[] | [.commit.committer.date[0:10], (.commit.message | split("\n")[0])] | @tsv'
```

Verify: the first command prints file names; the second prints the additions since the release.
Trap: a recipe may pin an engine image built from a branch; a model served only by such an image is not in a release yet (step 5).

### 5. Open changes that add a model

File: the engine's open pull requests — Do: search the titles; an open change shows a model before its release, and its files show the reader and the renderer it brings.

```
gh api -X GET search/issues -f q='repo:vllm-project/vllm is:pr is:open in:title model' -f per_page=50 --jq '.items[] | [.number, .title] | @tsv'
gh api repos/vllm-project/vllm/pulls/<number>/files --paginate --jq '.[].filename'
```

Verify: the first command prints numbered titles; the second prints the paths of one change.
Trap: an open change can still alter its format before it merges. Build against it only as a draft and re-read it at its merge.

### 6. The hub record of a checkpoint

File: the checkpoint's record on the Hugging Face Hub — Do: read its commit, whether it is gated, and its file list; pin the commit and fetch the small files at it.

```
curl -s https://huggingface.co/api/models/<org/Name> | jq '{sha, gated, private, lastModified, files: [.siblings[].rfilename]}'
for f in chat_template.jinja tokenizer_config.json config.json generation_config.json preprocessor_config.json processor_config.json; do
  curl -sL -o "$f" -w "%{http_code} $f\n" "https://huggingface.co/<org/Name>/resolve/<sha>/$f"
done
```

Verify: `sha` is a 40-character commit and each file a checkpoint has answers 200; a missing file answers 404 and is simply not part of the checkpoint.
Trap: 401 on a file means the checkpoint is gated: it gets no row until its terms are accepted. The file URL answers with a redirect, so a fetch that does not follow it (no `-L`) saves the redirect and prints 307. A file fetched from the default branch instead of the pinned commit changes under the recorded rows.

### 7. Gate

Nothing to build. The result is the list: checkpoint, pinned revision, gated or not, the sources that name it, and what SMG holds for it today (@model-symphony.md, step 1).

## Rules

- Every entry of the list carries the source and the date it was read; the sources move daily.
- Engine source is read to learn a format, and is not copied into SMG or into a pull request.
- A model named by one source alone is checked against a second before work starts on it.
