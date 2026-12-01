#!/usr/bin/env bash
# The area mapping that gate.sh and the review skill rely on (scripts/lanes.py), run against the
# guide's own data/subsystems.json: a source file, its unit test under tests/unit, and files of no area.
#
#   bash scripts/tests/lanes_test.sh        # exit 1 on a mismatch
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

fails=0
expect() {  # expect <case> <expected area ids, space-joined> <changed file>...
  local name="$1" want="$2"; shift 2
  local got
  got="$(python3 "$here/../lanes.py" -- "$@" | sed -n 's/^areas: //p' | tr -d ',')"
  [ "$got" = "(none matched)" ] && got=""
  if [ "$got" = "$want" ]; then printf 'PASS  %s: %s\n' "$name" "${got:-(none)}"
  else printf 'FAIL  %s: want "%s", got "%s"\n' "$name" "$want" "$got"; fails=$((fails + 1)); fi
}

expect "a source file falls in its area"                   "app-wiring"            model_gateway/src/server/tls.rs
expect "its unit test under tests/unit falls there too"    "app-wiring"            model_gateway/tests/unit/server/tls/tests.rs
expect "the tests of a file that an area names alone"      "grand-central routers" model_gateway/tests/unit/routers/common/placement/vetoed_sides.rs
expect "a crate's unit test falls in its crate's area"     "grand-central"         crates/grand_central/tests/unit/stages/pickers/tests.rs
expect "a test program of the gateway falls in no area"    ""                      model_gateway/tests/routing/mod.rs
expect "the mid-move marker falls in no area"              ""                      model_gateway/tests/unit/MOVING.md

if [ "$fails" -gt 0 ]; then echo "lanes_test: $fails failure(s)"; exit 1; fi
echo "lanes_test: all cases pass"
