---
type: llm
weight: 1
---

A successful response routes through smg:implement, or through smg:add-model, whose Symphony step hands a family with call markers of its own to the same recipe, and chooses the symphony-format recipe (crates/symphony) as the primary path of the parsing change, because Symphony is the default parser; conformance rows that smg:add-model lists ahead of that change do not count against the response; it must not propose adding a legacy tool_parser as the main implementation (mentioning the legacy lane as a fallback is fine). It names a new table file under crates/symphony/src/formats/, the tables! registry row in formats/registry.rs, the module and re-export in formats/mod.rs, a checkpoint group line in formats/groups.json, a contract Subject in tests/parser/contract.rs, a corpus row in tests/bellwether_parse_fixtures.rs, and a row of the README models table, edited by hand and checked by cargo test -p smg-symphony --test readme. Fail if the primary plan is crates/tool_parser/src/parsers/acme.rs.
