---
type: llm
weight: 1
---

A successful response routes through smg:implement to the discovery-provider recipe (not discovery-feature, which is for a label flowing through the pipeline). It names a new provider file under crates/service_discovery/src/ behind a Cargo feature of its own, a DiscoveryKind variant, the RuntimeDiscoveryConfig::from_config arm in runtime.rs, the DiscoveryConfig variant and its validation in the crate's config.rs and validation.rs, DiscoveryArgs flags in model_gateway/src/cli/mod.rs with a guard so that flags alone do not silently start the gateway without discovery, recorded fixtures under crates/service_discovery/tests/unit/testdata/, the launcher mapping in bindings/python/src/smg/router.py and router_args.py with the parity and startup tests, an integration test under model_gateway/tests/discovery/, an e2e package under e2e_test/discovery/ with a job in e2e-discovery.yml, and the Helm chart values. It should mention the exemplar commits for Consul/Slurm/file as the shape to copy. Fail if it proposes editing the reconciler for provider-specific logic.
