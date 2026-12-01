# Checklist: worker lifecycle and the label pipeline

- [ ] New discovered metadata is a typed field of `DiscoveredWorker` (`crates/service_discovery/src/provider.rs`), and `build_worker_spec` writes it onto the `WorkerSpec`. It does not ride in `compat_labels`, which move no fingerprint.
- [ ] `fingerprint()` hashes a new field that is the worker's configuration, so a changed value re-registers the worker in place. It sets aside by name only what is not configuration: identity and provider compatibility.
- [ ] Model-id resolution chain not bypassed; no `ModelCard` mutation after `build_model_card`.
- [ ] A discovery change works for every provider sharing the reconciler (`kubernetes.rs`, `consul.rs`, `file.rs`, `slurm.rs`) or is scoped to one on purpose; `crates/service_discovery/src/reconciler.rs` stays provider-neutral.
- [ ] A new provider follows the whole shape (its Cargo feature, `DiscoveryKind`, `RuntimeDiscoveryConfig::from_config`, config variant + validation, recorded fixtures under `crates/service_discovery/tests/unit/testdata/`, launcher mapping, parity and startup tests, an e2e package, the `e2e-discovery.yml` job).
- [ ] A new worker label is read in `crates/worker/src/identity/builder.rs` and re-applied by `workflow/steps/local/update_worker_properties.rs`.
- [ ] ZMQ: the handshake is never awaited on a request or probe path (`spawn_zmq_connect_driver` + `WorkerConnected`); misconfiguration is rejected at registration (`crates/worker/src/workflow/create_worker.rs`, the gateway's `check_local_worker.rs`); `update_worker_properties` preserves the backend client.
- [ ] Workflow engine (`crates/workflow`): a step returning `StepResult::Skip` does not persist its context writes; completion signals go out inside the tracker lock.

| Anti-pattern | Consequence | Look for |
|---|---|---|
| `_override` field on `WorkerSpec` | parallel data path around the label pipeline | new fields in `crates/worker/src/worker.rs` |
| `ModelCard` mutated after `build_model_card()` | stale routing data, races | field writes after the build in `crates/worker/src/workflow/create_worker.rs` |
| Provider-specific checks in the reconciler | breaks the other providers | provider names in `crates/service_discovery/src/reconciler.rs` |
| Handshake awaited inline | request or probe blocks for the connect timeout | `connect_handshake` reached from a request path |
