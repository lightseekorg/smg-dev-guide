---
recipe: config-plumbing
verified: c75b44dee16c6b1d7c1f070be1494e96923ec12b
level: anchors
watch:
  - model_gateway/src/config/
  - model_gateway/src/cli/
  - model_gateway/src/server.rs
  - bindings/python/src/lib.rs
  - bindings/python/src/smg/router_args.py
  - bindings/python/tests/
exemplars:
  - 0e08a253   # feat: --max-connections
  - 9411f19f   # feat: --admin-port / --admin-host
  - c6db769e   # feat: PD readiness thresholds
  - 3766d720   # feat: media fetch timeouts (also reaches grpc_servicer)
---

# Add a config field or CLI flag

`RouterConfig` (`model_gateway/src/config/types.rs`) is assembled through the hand-written `RouterConfigBuilder` (`config/builder.rs`) in `CliArgs::to_router_config` (`model_gateway/src/cli/configure.rs`); `to_server_config`, beside it, returns a `ServerConfig` literal that carries the whole `RouterConfig` nested. The flags themselves are in `model_gateway/src/cli/mod.rs`. `RouterConfigBuilder::build()` runs `ConfigValidator` (`config/validation.rs`) for the CLI and the Python bindings alike. Python rebuilds the chain in `bindings/python/src/lib.rs` and exposes it in `router_args.py`.

Not this recipe: a provider `RoutingMode` variant (@provider-api.md); a discovery provider's config (@discovery-provider.md); a flag the engine servicer owns (@engine-servicer.md).

## Inputs

| Input | Example | Used in |
|---|---|---|
| name and type | `max_connections: Option<u32>` | steps 1–6 |
| flag group | `ServingArgs` (listener), `WorkerArgs`, `RoutingArgs`, `DiscoveryArgs`, `ModelArgs`, `IntegrationArgs` | step 3 |
| default and the disabling zero | `None`; `0` disables | steps 1, 3 |
| invariants | range, cross-field | step 5 |
| who reads it | a module or a listener, through `RouterConfig` (the listener settings live there); or `server::startup`, off a server-only `ServerConfig` field | step 4 |
| launcher and chart twins | `--max-connections` in `router_args.py`, Helm value | step 6 |

## Steps

### 1. Field

File: `model_gateway/src/config/types.rs` — Do: add `#[serde(default, skip_serializing_if = "Option::is_none")] pub <field>: Option<T>` (a non-`Option` field with a non-zero default takes `#[serde(default = "default_<field>")]` and a `fn default_<field>()` the `Default` impl reuses, cf. `default_job_queue_capacity`); add it to the `Default` impl.
File: `model_gateway/src/config/redacted.rs` — Do: name the field once in the view `GET /config` answers: in `PLAIN` when it carries no credential, else among the fields the view rewrites. A key becomes its fingerprint there, and a URL loses its credentials.
Verify: `cargo build`, then `cargo test -p smg --lib config::redacted` → `every_serialized_field_is_classified` passes.
Trap: without `#[serde(default)]` already-serialized configs stop deserializing; the backward-compat tests in `types.rs` `mod tests` catch it.

### 2. Builder setter

File: `model_gateway/src/config/builder.rs` — Do: add `pub fn <field>(mut self, v: Option<T>) -> Self` beside the existing setters (cf. `RouterConfigBuilder::health_check_port`; `maybe_api_key` for an `Option<impl Into<String>>`). The builder is hand-written: `.field(..)` does not exist until you write it.
Verify: `cargo build`

### 3. CLI flag

File: `model_gateway/src/cli/mod.rs` — Do: add the `#[arg(long, value_parser = ..., help_heading = "...")]` field to the flattened group it belongs to (`CliArgs` flattens `RoutingArgs`, `WorkerArgs`, `DiscoveryArgs`, `ServingArgs`, `ModelArgs`, `IntegrationArgs`; the value is read as `self.serving.<field>`). Shared value parsers live in `model_gateway/src/cli/value.rs`; a flag-specific one may stay in `cli/mod.rs`. A rename keeps the old spelling with `visible_alias` (cf. `--cache-match-threshold`, test `alias_flags_parse_identically_to_canonical`).
Verify: `cargo build`
Trap: no `value_parser` → an invalid value is accepted and crashes at runtime instead of parse time.

### 4. Wire both paths

File: `model_gateway/src/cli/configure.rs` — Do: add `.<field>(self.<group>.<field>)` to the builder chain in `to_router_config`. A setting that a policy spec reads is chained in `routing_part` instead: a start builds on that part, and `--print-policy-spec` converts it alone. A `RouterConfig` field needs nothing in `to_server_config`: it rides nested. That holds for a listener setting too (`host`, `port`, the probe port, the body limit, the request timeout): `ServerConfig` reads those through `router_config` and holds no second copy. A server-only setting that `server::startup` reads (logging, the shutdown grace, the metrics endpoint) is a field on `pub struct ServerConfig` (`server.rs`): give it a default in `ServerConfig::minimal` and a value in every full literal, `to_server_config` and `bindings/python/src/lib.rs` (`Router::start`).
Verify: a `<field>_flows_into_router_config` (or `_both_configs`) test in `cli/mod.rs` `mod tests` built on `cli_args_from(&[..])` (cf. `health_check_port_flows_into_the_router_config`); `cargo test -p smg --lib flows_into`. For a flag under the `Routing Policy` or `PD Disaggregation` heading, run `cargo test -p smg --lib cli::configure` too: `every_routing_flag_lands_is_refused_by_name_or_is_kept_with_its_reason` fails while the flag has no row in `ROUTING_FLAGS`.
Trap: a listener setting copied onto `ServerConfig` is a second copy that drifts: the validator checks the one on `RouterConfig` and the listener binds the other. The doc comment of `router_config` in `server.rs` tells of the fault that removed the copies.

### 5. Validation

File: `model_gateway/src/config/validation.rs` — Do: add the check to the matching `ConfigValidator::validate_*` (`validate_server_settings`, `validate_policy`, `validate_discovery`, `validate_compatibility`, …) returning `ConfigError::InvalidValue { field, value, reason }`.
Verify: `cargo test -p smg validation`
Trap: an invariant only in the clap `value_parser` is bypassed by Python callers, who reach the builder directly.

### 6. Python launcher

File: `bindings/python/src/lib.rs` — Do: append the parameter last in the `#[pyo3(signature = (...))]` of `Router::new` (positional callers keep their binding), store it on the pyclass, add `.<field>(..)` to the builder chain in `to_router_config`. File: `bindings/python/src/smg/router_args.py` — Do: add a keyword-only field at its alphabetical place after the `_: dataclasses.KW_ONLY` marker (never at the tail; the positional prefix `worker_urls`, `host`, `port` is frozen) and one argparse option with the same name, default and second spelling. Full procedure: @bindings-update.md.
Verify: `make python-dev && cd bindings/python && pytest -q tests` — `tests/test_cli_parity.py` fails on a flag without a launcher option, `tests/test_router_args_parity.py` on a constructor parameter the launcher never sets, `tests/test_arg_parser.py` on field order, `tests/test_helm_chart_args.py` on a chart argument that drifted.
Trap: a missing builder call in `lib.rs` compiles; Python launches silently run the Rust default.

### 7. Twins outside the gateway

File: `deploy/helm/smg/` — Do: expose a chart-facing flag in the chart (pinned by `test_helm_chart_args.py`). File: `grpc_servicer/` and `bindings/python/src/servicer.rs` — Do: when the engine servicer mirrors the flag (timeouts, media limits), add it there too (@engine-servicer.md).
Verify: `cd bindings/python && pytest -q tests/test_helm_chart_args.py tests/test_servicer_args.py`

### 8. Tests

File: `model_gateway/src/config/types.rs` `mod tests` — Do: a `serde_json` round-trip with and without the field (cf. `test_health_check_port_serde_roundtrip_and_backward_compat`). File: `model_gateway/tests/` — Do: a `*_startup_test.rs` for a listener-level setting. Update full struct literals of a changed struct: `DiscoveryConfig` is an enum whose `Kubernetes(..)` literal appears in `cli/configure.rs` (`discovery_config`) and `bindings/python/src/lib.rs`; `ServerConfig` has the full literals of step 4, and a test starts from `ServerConfig::minimal`; `RouterConfig` test literals are `..Default::default()` spreads.
Verify: `cargo test -p smg`

### 9. Gate

Run `smg:contribute`.

## Rules

- The Go SDK (`bindings/golang/`) carries no `RouterConfig` surface; skip it.
- A rename keeps the field's name and adds the new spelling as a `visible_alias` (step 3; `--cache-match-threshold` beside `--cache-threshold`). A removed flag goes outright, with a test that a launch line still carrying it is refused at parse time as an unknown argument, not accepted and ignored (`removed_kv_index_flags_are_refused_at_parse_time` in `cli/mod.rs`: `--kv-index`, `--kv-indexer-ttl-secs` and `--kv-indexer-max-entries`). A setting that does nothing beside another is a start-up warning, not a refusal (`dp_minimum_tokens_scheduler_scope_warning` in `config/validation.rs`, logged by `server::startup`).
- Parse at the boundary, store typed; a `String` re-parsed on every request is a smell.
- `--help` is grouped by `help_heading`; a flag without one lands in the unsorted tail.
- A flag under the `Routing Policy` or `PD Disaggregation` heading gets a row in `ROUTING_FLAGS` (`model_gateway/tests/unit/cli/configure/tests.rs`) with what a policy spec makes of it. The map in `model_gateway/src/config/policy_document.rs` carries its field: @policy-spec-field.md, step 6.
