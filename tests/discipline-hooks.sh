#!/usr/bin/env bash
# tests/discipline-hooks.sh — TDD suite for hooks/pretooluse-guard.sh
# Run: bash tests/discipline-hooks.sh
#
# The hook reads a PreToolUse event JSON on stdin and either:
#   - prints nothing (allow), or
#   - prints deny JSON with permissionDecision=="deny" (block).
# Tests build synthetic events and synthetic git repos to exercise both rules.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOK="${SCRIPT_DIR}/../hooks/pretooluse-guard.sh"

pass=0
fail=0

assert_allow() {  # label, output
  local label="$1" out="$2"
  if [[ -z "$out" ]] || ! grep -q '"permissionDecision":"deny"' <<<"$out"; then
    echo "  PASS: $label"; ((pass++))
  else
    echo "  FAIL: $label (expected allow, got deny)"; echo "    $out"; ((fail++))
  fi
}

assert_deny() {  # label, output, expected-reason-substr
  local label="$1" out="$2" needle="${3:-}"
  if grep -q '"permissionDecision":"deny"' <<<"$out"; then
    if [[ -z "$needle" || "$out" == *"$needle"* ]]; then
      echo "  PASS: $label"; ((pass++))
    else
      echo "  FAIL: $label (denied, but reason missing '$needle')"; echo "    $out"; ((fail++))
    fi
  else
    echo "  FAIL: $label (expected deny, got allow)"; echo "    $out"; ((fail++))
  fi
}

# Build a PreToolUse event JSON.  event <command> <cwd> <agent_type>
event() {
  jq -nc --arg c "$1" --arg cwd "$2" --arg at "${3:-main}" \
    '{tool_name:"Bash", tool_input:{command:$c}, cwd:$cwd, agent_type:$at}'
}

run() { bash "$HOOK"; }   # reads stdin

# A scratch superteam git repo for RED-gate tests.
make_repo() {
  local dir; dir="$(mktemp -d)"
  git -C "$dir" init -q
  git -C "$dir" config user.email t@t.t
  git -C "$dir" config user.name t
  git -C "$dir" config commit.gpgsign false
  mkdir -p "$dir/.superteam/specs"           # superteam-context marker
  echo "code" > "$dir/app.js"
  git -C "$dir" add -A
  git -C "$dir" commit -q -m "chore: init"
  git -C "$dir" branch -M main
  git -C "$dir" checkout -q -b feat/issue-1-x
  echo "$dir"
}

echo ""
echo "▶ prerequisite: hook exists & jq available"
if [[ -f "$HOOK" ]]; then echo "  PASS: hook exists"; ((pass++)) || true; else echo "  FAIL: hook missing"; ((fail++)) || true; echo "Results: $pass passed, $fail failed"; exit 1; fi
command -v jq >/dev/null || { echo "  SKIP: jq not installed"; exit 0; }

# ── T1: non-Bash tools are ignored ──────────────────────────────────────────────
echo ""; echo "▶ T1: non-Bash tool → allow"
out=$(jq -nc '{tool_name:"Write",tool_input:{file_path:"x"},cwd:"/tmp",agent_type:"main"}' | run)
assert_allow "Write tool ignored" "$out"

# ── T2: hook-bypass deny (superteam context) ────────────────────────────────────
echo ""; echo "▶ T2: --no-verify / --no-gpg-sign denied in superteam context"
repo=$(make_repo)
out=$(event 'git commit --no-verify -m "feat: x"' "$repo" "superteam-implementer" | run)
assert_deny "--no-verify denied" "$out" "hook bypass is forbidden"
out=$(event 'git commit --no-gpg-sign -m "feat: x"' "$repo" "main" | run)
assert_deny "--no-gpg-sign denied" "$out" "hook bypass"
out=$(event 'git -c commit.gpgsign=false commit -m "feat: x"' "$repo" "main" | run)
assert_deny "gpgsign=false denied" "$out" "hook bypass"

# ── T3: non-superteam context → no-op (never blocks user commits) ───────────────
echo ""; echo "▶ T3: outside superteam context → allow (non-invasive)"
plain="$(mktemp -d)"; git -C "$plain" init -q
out=$(event 'git commit --no-verify -m "feat: x"' "$plain" "main" | run)
assert_allow "no .superteam + main agent → not enforced" "$out"

# ── T4: RED-before-GREEN — behavioral commit with no test on branch → deny ──────
echo ""; echo "▶ T4: behavioral commit, no test anywhere → deny"
repo=$(make_repo)
echo "more" >> "$repo/app.js"; git -C "$repo" add -A
out=$(event 'git commit -m "feat: add feature"' "$repo" "superteam-implementer" | run)
assert_deny "feat commit without test denied" "$out" "RED-before-GREEN"

# ── T5: the RED test commit itself is allowed (staged test file) ────────────────
echo ""; echo "▶ T5: commit that introduces a test → allow"
repo=$(make_repo)
mkdir -p "$repo/tests"; echo "test" > "$repo/tests/app.test.js"; git -C "$repo" add -A
out=$(event 'git commit -m "test: add failing test"' "$repo" "superteam-implementer" | run)
assert_allow "staged test file (test: commit) allowed" "$out"
# even if mislabeled as feat:, a staged test file still counts as the RED commit
out=$(event 'git commit -m "feat: oops mislabeled"' "$repo" "superteam-implementer" | run)
assert_allow "staged test file allowed regardless of message" "$out"

# ── T6: GREEN commit allowed once a test exists on the branch ───────────────────
echo ""; echo "▶ T6: behavioral commit allowed after a test exists on branch"
repo=$(make_repo)
mkdir -p "$repo/tests"; echo "t" > "$repo/tests/app.test.js"; git -C "$repo" add -A
git -C "$repo" commit -q -m "test: red"
echo "impl" >> "$repo/app.js"; git -C "$repo" add -A
out=$(event 'git commit -m "feat: make it pass"' "$repo" "superteam-implementer" | run)
assert_allow "feat commit allowed when branch has a test" "$out"

# ── T7: non-behavioral commit types bypass the RED gate ─────────────────────────
echo ""; echo "▶ T7: docs/chore commits not gated"
repo=$(make_repo)
echo "x" >> "$repo/app.js"; git -C "$repo" add -A
out=$(event 'git commit -m "docs: update readme"' "$repo" "superteam-implementer" | run)
assert_allow "docs: commit not gated" "$out"

# ── T8: non-commit git commands not gated ───────────────────────────────────────
echo ""; echo "▶ T8: git status / non-commit commands → allow"
repo=$(make_repo)
out=$(event 'git status' "$repo" "superteam-implementer" | run)
assert_allow "git status allowed" "$out"

# ── T9: deny output is valid JSON with the documented shape ─────────────────────
echo ""; echo "▶ T9: deny payload shape is correct"
repo=$(make_repo)
out=$(event 'git commit --no-verify -m "feat: x"' "$repo" "superteam-implementer" | run)
shape=$(jq -r '.hookSpecificOutput.hookEventName + "/" + .hookSpecificOutput.permissionDecision' <<<"$out" 2>/dev/null)
if [[ "$shape" == "PreToolUse/deny" ]]; then echo "  PASS: deny JSON shape"; ((pass++)) || true; else echo "  FAIL: deny JSON shape ($shape)"; ((fail++)) || true; fi

echo ""
echo "════════════════════════════════════════════"
echo "Results: $pass passed, $fail failed"
echo "════════════════════════════════════════════"
[[ $fail -eq 0 ]]
