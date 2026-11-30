---
recipe: discovery-feature
verified: 176ce3ae88f7f857441853c7dc2e087e3277b5c0
level: anchors
watch:
  - crates/service_discovery/
  - crates/worker/src/workflow/create_worker.rs
  - crates/worker/src/workflow/discover_metadata.rs
  - model_gateway/tests/discovery/
exemplars: []   # no label-pipeline feature since 2026-08-20; provider additions are in discovery-provider.md
---

# Flow new worker metadata through discovery

Providers under `crates/service_discovery/src/` (`kubernetes.rs`, `consul.rs`, `file.rs`, `slurm.rs`, each a Cargo feature of the crate) emit `DiscoveredWorker`s (`provider.rs`, with labels and a `fingerprint()`); one reconciler (`reconciler.rs`: `DesiredState::from_workers`, `compute_actions`, `reconcile`) diffs them against the workers it owns (labels `smg.ai/discovery-provider`, `smg.ai/discovery-id`, `smg.ai/discovery-spec-hash`). Its host's job queue takes what a pass finds: `Job::AddWorker` / `Job::RemoveWorker` in the gateway, which is the host (`model_gateway/src/discovery_host.rs`). Downstream, in `crates/worker/src/workflow/`, `DiscoverMetadataStep` probes the backend and `CreateLocalWorkerStep` merges config labels over probe labels, resolves the model id and builds the `ModelCard`. New metadata is a label; nothing else.

Not this recipe: a new provider (@discovery-provider.md); a discovery config knob end to end (@config-plumbing.md).

## Inputs

| Input | Example | Used in |
|---|---|---|
| source | pod annotation, Consul meta, manifest field | step 2 |
| label key | `my_key` | steps 2–3 |
| consumer | `create_worker.rs`, a policy, a router | step 3 |
| config override | `WorkerSpec.labels` from config wins over the probe | step 3 |

## Steps

### 1. Config

File: `crates/service_discovery/src/config.rs` — Do: a field on the provider's settings struct, a variant's payload of `DiscoveryConfig`, per @config-plumbing.md (the gateway's `config/types.rs` re-exports these types). Mirror it on the runtime struct the provider reads (`ServiceDiscoveryConfig` in `crates/service_discovery/src/kubernetes.rs` for K8s, the provider's own config otherwise) and thread it through `RuntimeDiscoveryConfig::from_config` (`crates/service_discovery/src/runtime.rs`). Typed enum, not `String`.
Verify: `cargo check -p smg`
Trap: the CLI (`to_server_config` in `cli/configure.rs`) and the Python binding both convert through `RuntimeDiscoveryConfig::from_config` and nowhere else; a knob left out of it never reaches the provider.

### 2. Stamp the label in the provider

File: `crates/service_discovery/src/kubernetes.rs` (or the provider you extend) — Do: read the value in `PodInfo::from_pod(pod, Some(config))` into a `PodInfo` field; in `compute_desired_state()` insert it into the `DiscoveredWorker`'s labels (`labels.insert("my_key".to_string(), value)`). The reconciler needs nothing: `DesiredState::from_workers` and `compute_actions` compare `fingerprint()`s, so a changed label re-registers the worker on the next pass.
Verify: `cargo test -p smg-service-discovery --features kubernetes` (the feature of the provider you extend)
Trap: a provider-specific check in `reconciler.rs` breaks the other providers; the `smg.ai/discovery-` prefix is the reconciler's.

### 3. Consume

File: `crates/worker/src/workflow/create_worker.rs` — Do: read the merged labels in `CreateLocalWorkerStep` (`labels.get("my_key")`); the `served_model_name` / `model_id` path is the template.
Verify: `cargo check -p smg`
Trap: a field on `WorkerSpec` bypasses the pipeline; a `ModelCard` write after `build_model_card()` races with routing.

### 4. Bindings

@bindings-update.md for the config field.
Verify: `cd bindings/python && pytest -q tests/test_cli_parity.py tests/test_router_args_parity.py`

### 5. Tests

File: `crates/service_discovery/tests/unit/kubernetes/tests.rs` — Do: a `test_compute_desired_state_*` case that the label is stamped (multi-port pods, IPv6 brackets, unready and terminating pods excluded are the existing ones). File: `model_gateway/tests/discovery/k8s_discovery_test.rs` — Do: a case through the scripted fake API server (`start_service_discovery_on`, behind the crate's `test-util` feature) asserting the label reaches the model card; config override wins over the probe; missing metadata degrades gracefully.
Verify: `cargo test -p smg-service-discovery --features kubernetes && cargo test -p smg --test discovery_tests`; real cluster `SMG_KIND_E2E=1 pytest e2e_test/discovery/kind -m kind`

### 6. Gate

Run `smg:contribute`.

## Rules

- Discovery is level-triggered (a reconcile pass, no per-event handler); make a change idempotent across passes.
- `PodType` (`kubernetes.rs`): `Regular` (`--selector`), `Prefill`, `Decode`, `Encode`; `RoutingMode::discovery_roles()` (`model_gateway/src/config/types.rs`) says which worker types a mode admits, as the crate's `Roles`. Mesh peers come from `--router-selector`, not a `PodType`.
- gRPC runtime detection lives in `crates/worker/src/workflow/detect_runtime.rs`; an unidentified OpenAI-compatible HTTP backend registers as `generic`.
- `--model-alias alias=canonical` adds client-facing aliases; `resolve_model_id()` ignores them.
