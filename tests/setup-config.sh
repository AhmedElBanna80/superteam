#!/usr/bin/env bash
# tests/setup-config.sh
# CI: verifies that commands/setup.md contains logic to persist
# multiplexer + model choices to ~/.claude/superteam/config.json (F6).
set -euo pipefail

PASS=0
FAIL=0
SETUP_FILE="$(cd "$(dirname "$0")/../commands" && pwd)/setup.md"

check_contains() {
  local label="$1"
  local pattern="$2"
  if grep -q "$pattern" "$SETUP_FILE"; then
    echo "  ok  $label"
    PASS=$((PASS + 1))
  else
    echo "FAIL $label  (pattern not found: $pattern)"
    FAIL=$((FAIL + 1))
  fi
}

echo "=== setup-config: verifying ~/.claude/superteam/config.json persistence in commands/setup.md ==="

check_contains "references config.json path" '\.claude/superteam/config\.json'
check_contains "writes multiplexer choice"   'MULTIPLEXER\|multiplexer'
check_contains "writes model overrides"      'MODEL_\|model.*override\|model.*choice\|per.*agent.*model\|per-agent model'
check_contains "config write step exists"    'config\.json'

echo ""
echo "Results: $PASS checks passing, $FAIL checks failing"

if [ "$FAIL" -gt 0 ]; then
  echo "FAILED"
  exit 1
else
  echo "PASSED"
  exit 0
fi
