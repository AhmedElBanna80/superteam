#!/usr/bin/env bash
# lib/event-log.sh — lightweight event logger for superteam observability.
#
# Usage:
#   bash ${CLAUDE_PLUGIN_ROOT}/lib/event-log.sh <event-type> [key=val ...]
#
# Supported event types:
#   ticket_created   impl_started   impl_completed
#   spec_review_completed   code_review_completed
#   rework_triggered   pr_opened   pr_merged
#
# Output: appends a single NDJSON line to $REPO_ROOT/.superteam/events.ndjson
#
# Each line format:
#   {"ts":"<ISO8601>","event":"<type>","key":"val",...}
#
# Environment:
#   REPO_ROOT  — override repo root (default: git rev-parse --show-toplevel)

set -euo pipefail

# ── Resolve repo root ─────────────────────────────────────────────────────────

if [[ -z "${REPO_ROOT:-}" ]]; then
  REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || echo ".")"
fi

# ── log_event <event-type> [key=val ...] ─────────────────────────────────────

log_event() {
  local event_type="$1"
  shift

  # ISO 8601 timestamp
  local ts
  ts="$(date -u +"%Y-%m-%dT%H:%M:%SZ" 2>/dev/null || date -u +"%Y-%m-%dT%H:%M:%SZ")"

  # Build JSON object
  local json='{"ts":"'"$ts"'","event":"'"$event_type"'"'

  # Append key=val pairs as JSON fields
  for pair in "$@"; do
    local key="${pair%%=*}"
    local val="${pair#*=}"
    # Escape backslashes and double-quotes in val
    val="${val//\\/\\\\}"
    val="${val//\"/\\\"}"
    json="${json},\"${key}\":\"${val}\""
  done

  json="${json}}"

  # Ensure output directory exists
  local out_dir="$REPO_ROOT/.superteam"
  mkdir -p "$out_dir"

  # Append to events.ndjson
  printf '%s\n' "$json" >> "$out_dir/events.ndjson"
}

# ── Main: when called as a script, delegate to log_event ─────────────────────

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  if [[ $# -lt 1 ]]; then
    echo "Usage: $(basename "$0") <event-type> [key=val ...]" >&2
    echo "" >&2
    echo "Event types: ticket_created impl_started impl_completed" >&2
    echo "             spec_review_completed code_review_completed" >&2
    echo "             rework_triggered pr_opened pr_merged" >&2
    exit 1
  fi

  log_event "$@"
fi
