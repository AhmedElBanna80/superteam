#!/usr/bin/env bash
# tests/teardown.sh — TDD test suite for lib/teardown-dispatch.sh
# Usage: bash tests/teardown.sh
# Exit code 0 = all pass, non-zero = failures.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
LIB="$REPO_ROOT/lib/teardown-dispatch.sh"
FIXTURES="$SCRIPT_DIR/teardown/fixtures"

PASS=0
FAIL=0
ERRORS=()

# ── helpers ────────────────────────────────────────────────────────────────────
assert_equals() {
  local description="$1" expected="$2" actual="$3"
  if [[ "$actual" == "$expected" ]]; then
    echo "  ✓ $description"
    ((PASS++)) || true
  else
    echo "  ✗ $description"
    echo "      expected: $expected"
    echo "      actual  : $actual"
    ((FAIL++)) || true
    ERRORS+=("FAIL: $description — expected '$expected', got '$actual'")
  fi
}

assert_contains() {
  local description="$1" needle="$2" haystack="$3"
  if echo "$haystack" | grep -qF "$needle"; then
    echo "  ✓ $description"
    ((PASS++)) || true
  else
    echo "  ✗ $description"
    echo "      expected to contain: $needle"
    echo "      actual: $haystack"
    ((FAIL++)) || true
    ERRORS+=("FAIL: $description — '$needle' not found in output")
  fi
}

assert_not_contains() {
  local description="$1" needle="$2" haystack="$3"
  if ! echo "$haystack" | grep -qF "$needle"; then
    echo "  ✓ $description"
    ((PASS++)) || true
  else
    echo "  ✗ $description"
    echo "      expected NOT to contain: $needle"
    echo "      actual: $haystack"
    ((FAIL++)) || true
    ERRORS+=("FAIL: $description — '$needle' unexpectedly found in output")
  fi
}

# ── require lib exists ─────────────────────────────────────────────────────────
echo ""
echo "▶ prerequisite: lib/teardown-dispatch.sh exists"
if [[ ! -f "$LIB" ]]; then
  echo "  ✗ lib/teardown-dispatch.sh not found — all tests will fail"
  ((FAIL++)) || true
  ERRORS+=("FAIL: lib/teardown-dispatch.sh missing")
  # Skip remaining tests — no point running them
  echo ""
  echo "Results: $PASS passed, $FAIL failed"
  exit "$FAIL"
fi
echo "  ✓ lib/teardown-dispatch.sh exists"
((PASS++)) || true

# Source the lib (functions only — no side effects on source)
# shellcheck source=/dev/null
source "$LIB"

# ── T1: read_multiplexer reads config file ─────────────────────────────────────
echo ""
echo "▶ T1: read_multiplexer reads multiplexer from config"

result=$(SUPERTEAM_CONFIG="$FIXTURES/config-cmux.json" read_multiplexer)
assert_equals "cmux config → cmux" "cmux" "$result"

result=$(SUPERTEAM_CONFIG="$FIXTURES/config-tmux.json" read_multiplexer)
assert_equals "tmux config → tmux" "tmux" "$result"

result=$(SUPERTEAM_CONFIG="$FIXTURES/config-iterm2.json" read_multiplexer)
assert_equals "iterm2 config → iterm2" "iterm2" "$result"

result=$(SUPERTEAM_CONFIG="$FIXTURES/config-none.json" read_multiplexer)
assert_equals "none config → none" "none" "$result"

# ── T2: read_multiplexer falls back when config missing ────────────────────────
echo ""
echo "▶ T2: read_multiplexer fallback when config missing"

result=$(SUPERTEAM_CONFIG="/tmp/superteam-no-such-file-$$.json" read_multiplexer)
assert_equals "missing config → none (safe default)" "none" "$result"

# ── T3: get_teardown_commands returns correct commands per multiplexer ──────────
echo ""
echo "▶ T3: get_teardown_commands returns correct dispatch commands"

cmux_out=$(get_teardown_commands "cmux")
assert_contains "cmux → uses cmux close-surface" "cmux close-surface" "$cmux_out"
assert_contains "cmux → lists surfaces first" "cmux list-pane-surfaces" "$cmux_out"

tmux_out=$(get_teardown_commands "tmux")
assert_contains "tmux → uses tmux kill-pane" "tmux kill-pane" "$tmux_out"

iterm2_out=$(get_teardown_commands "iterm2")
assert_contains "iterm2 → uses osascript/AppleScript" "osascript" "$iterm2_out"

none_out=$(get_teardown_commands "none")
assert_contains "none → prints in-process message" "in-process" "$none_out"

# ── T4: lead pane is excluded (skip-lead logic) ────────────────────────────────
echo ""
echo "▶ T4: lead pane skip logic"

# The skip-lead guard string must appear in cmux and tmux dispatch blocks
assert_contains "cmux dispatch skips lead pane" "lead" "$cmux_out"
assert_contains "tmux dispatch skips lead pane" "lead" "$tmux_out"

# ── T5: teardown_dispatch wires read_multiplexer + get_teardown_commands ───────
echo ""
echo "▶ T5: teardown_dispatch selects correct path end-to-end"

cmux_dispatch=$(SUPERTEAM_CONFIG="$FIXTURES/config-cmux.json" teardown_dispatch)
assert_contains "e2e cmux dispatch contains close-surface" "cmux close-surface" "$cmux_dispatch"

tmux_dispatch=$(SUPERTEAM_CONFIG="$FIXTURES/config-tmux.json" teardown_dispatch)
assert_contains "e2e tmux dispatch contains kill-pane" "tmux kill-pane" "$tmux_dispatch"

iterm2_dispatch=$(SUPERTEAM_CONFIG="$FIXTURES/config-iterm2.json" teardown_dispatch)
assert_contains "e2e iterm2 dispatch contains osascript" "osascript" "$iterm2_dispatch"

# ── T6: teardown command file exists ──────────────────────────────────────────
echo ""
echo "▶ T6: commands/teardown.md exists and is well-formed"

TEARDOWN_CMD="$REPO_ROOT/commands/teardown.md"
if [[ ! -f "$TEARDOWN_CMD" ]]; then
  echo "  ✗ commands/teardown.md not found"
  ((FAIL++)) || true
  ERRORS+=("FAIL: commands/teardown.md missing")
else
  echo "  ✓ commands/teardown.md exists"
  ((PASS++)) || true

  content=$(cat "$TEARDOWN_CMD")
  assert_contains "teardown.md references config.json" "config.json" "$content"
  assert_contains "teardown.md references cmux" "cmux" "$content"
  assert_contains "teardown.md references tmux" "tmux" "$content"
  assert_contains "teardown.md references iTerm2" "iTerm2" "$content"
  assert_contains "teardown.md references AppleScript" "AppleScript" "$content"
  assert_contains "teardown.md mentions skipping lead" "lead" "$content"
fi

# ── summary ───────────────────────────────────────────────────────────────────
echo ""
echo "════════════════════════════════════════════"
echo "Results: $PASS passed, $FAIL failed"
if [[ ${#ERRORS[@]} -gt 0 ]]; then
  echo ""
  echo "Failures:"
  for e in "${ERRORS[@]}"; do
    echo "  • $e"
  done
fi
echo "════════════════════════════════════════════"

[[ $FAIL -eq 0 ]]
