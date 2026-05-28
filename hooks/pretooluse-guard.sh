#!/usr/bin/env bash
# hooks/pretooluse-guard.sh — superteam TDD-discipline enforcement (PreToolUse)
#
# Registered in .claude-plugin/plugin.json under hooks.PreToolUse (matcher "Bash").
# Fires before every Bash tool call — INCLUDING calls made by teammate/subagents
# (the stdin payload carries agent_id / agent_type). This is what lets the gate
# reach an implementer teammate's `git commit`.
#
# Reads the PreToolUse event JSON on stdin:
#   { "tool_name": "Bash",
#     "tool_input": { "command": "..." },
#     "cwd": "/abs/path",
#     "agent_type": "main" | "superteam-implementer" | ... }
#
# Decision protocol (Claude Code plugin hooks):
#   - exit 0 with NO stdout  → allow (silent)
#   - exit 0 with deny JSON   → block the tool call, reason shown to the agent:
#       {"hookSpecificOutput":{"hookEventName":"PreToolUse",
#         "permissionDecision":"deny","permissionDecisionReason":"..."}}
#
# Two rules, enforced ONLY in superteam context (see _in_superteam_context):
#   1. Hook-bypass deny — never allow --no-verify / --no-gpg-sign / gpgsign=false.
#   2. RED-before-GREEN — block a behavioral `git commit` unless a failing/RED
#      test exists for the branch. The commit that INTRODUCES the test is allowed.
#
# Zero-dep: bash + jq + git. Fails OPEN on its own internal errors so a bug here
# can never wedge the user's workflow — except the deny decisions themselves.

set -uo pipefail

# ── read event ────────────────────────────────────────────────────────────────
input="$(cat 2>/dev/null || true)"
[ -n "$input" ] || exit 0

command -v jq >/dev/null 2>&1 || exit 0   # no jq → cannot parse → fail open

_get() { jq -r "$1 // empty" <<<"$input" 2>/dev/null; }

tool="$(_get '.tool_name')"
[ "$tool" = "Bash" ] || exit 0            # only gate Bash

cmd="$(_get '.tool_input.command')"
[ -n "$cmd" ] || exit 0

cwd="$(_get '.cwd')"
agent_type="$(_get '.agent_type')"
[ -n "$cwd" ] || cwd="${CLAUDE_PROJECT_DIR:-$PWD}"

# ── deny helper ─────────────────────────────────────────────────────────────────
deny() {
  jq -nc --arg r "$1" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}'
  exit 0
}

# ── scope: only enforce in superteam context ────────────────────────────────────
# Enforce when EITHER the calling agent is a superteam teammate OR the project is
# a superteam project (.superteam/ marker present). Otherwise no-op so the plugin
# never blocks a user's ordinary commits in unrelated repos.
_in_superteam_context() {
  case "$agent_type" in
    superteam-*) return 0 ;;
  esac
  [ -d "$cwd/.superteam" ] && return 0
  [ -n "${CLAUDE_PROJECT_DIR:-}" ] && [ -d "$CLAUDE_PROJECT_DIR/.superteam" ] && return 0
  return 1
}

_in_superteam_context || exit 0

# ── rule 1: hook-bypass is forbidden (always, in superteam context) ─────────────
if printf '%s' "$cmd" | grep -Eq -- '(--no-verify|--no-gpg-sign|gpgsign[[:space:]]*=[[:space:]]*false)'; then
  deny "superteam discipline: hook bypass is forbidden (--no-verify / --no-gpg-sign / gpgsign=false). Fix the underlying hook failure instead of skipping it."
fi

# ── rule 2: RED-before-GREEN gate on behavioral git commits ─────────────────────
# Only consider actual `git commit` invocations.
printf '%s' "$cmd" | grep -Eq '(^|[;&|[:space:]])git[[:space:]]+(-[^[:space:]]+[[:space:]]+)*commit([[:space:]]|$)' || exit 0

# A merge/revert commit is not a behavioral change authored here — allow.
if printf '%s' "$cmd" | grep -Eq -- '--amend' && ! printf '%s' "$cmd" | grep -Eq -- '-m'; then
  # `--amend` with no new message (editor) — let it through; it edits existing history.
  exit 0
fi

# Best-effort: allow non-behavioral commit types by message prefix (test/docs/chore/ci/style).
# This both (a) lets the RED test commit through and (b) avoids false-blocking docs/chore.
_subject="$(printf '%s' "$cmd" | grep -oE -- "-m[[:space:]]+['\"][^'\"]*" | head -1 | sed -E "s/^-m[[:space:]]+['\"]//")"
case "$_subject" in
  test:*|tests:*|docs:*|doc:*|chore:*|ci:*|style:*|build:*) exit 0 ;;
esac

# Must be inside a git work tree to reason about RED state.
git -C "$cwd" rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

# Test-path heuristic: a file that looks like a test.
_TEST_RE='(^|/)(tests?|__tests__|specs?)/|\.(test|spec)\.[A-Za-z0-9]+$|(^|/)test_[^/]+\.py$|_test\.(go|py|rb|ts|tsx|js|jsx)$'

# (a) The current commit's staged set introduces a test → this IS the RED commit.
staged="$(git -C "$cwd" diff --cached --name-only 2>/dev/null || true)"
if printf '%s\n' "$staged" | grep -Eq "$_TEST_RE"; then
  exit 0
fi

# (b) The branch already carries a test change vs its merge-base with main → GREEN ok.
base=""
for ref in main origin/main master origin/master; do
  base="$(git -C "$cwd" merge-base HEAD "$ref" 2>/dev/null || true)"
  [ -n "$base" ] && break
done
if [ -n "$base" ]; then
  branch_files="$(git -C "$cwd" diff --name-only "$base"...HEAD 2>/dev/null || true)"
  if printf '%s\n' "$branch_files" | grep -Eq "$_TEST_RE"; then
    exit 0
  fi
  # No test anywhere on the branch and none staged → hard block.
  deny "superteam discipline (RED-before-GREEN): no failing test recorded for this ticket. Write the failing test first and commit it as 'test: ...', then make it pass. (No test file is staged, and none exists on this branch vs its base.)"
fi

# Base could not be determined (detached/unusual repo) — fail open rather than
# false-block legitimate work. The no-verify ban above still always applies.
exit 0
