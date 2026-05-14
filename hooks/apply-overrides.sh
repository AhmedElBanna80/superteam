#!/usr/bin/env bash
# hooks/apply-overrides.sh
# Superteam model-override hook.
#
# Reads per-agent model choices from ~/.claude/superteam/config.json
# (key: models.<agent-name>) and rewrites the `model:` frontmatter line
# in each superteam-*.md agent file in the plugin cache (or user-scope).
#
# Idempotent — safe to run on every session start.
# Silently exits 0 when config.json is absent (nothing to override).
#
# Environment overrides (for testing):
#   SUPERTEAM_CONFIG_DIR  — directory containing config.json
#                           (default: ~/.claude/superteam)
#   SUPERTEAM_AGENT_BASE  — directory containing superteam-*.md files
#                           (default: auto-detected plugin cache or ~/.claude/agents)
#
# Usage (register in .claude-plugin/plugin.json under hooks.SessionStart, or
# call from hooks/session-start.sh):
#   bash hooks/apply-overrides.sh

set -euo pipefail

# ── resolve config dir ────────────────────────────────────────────────────
CONFIG_DIR="${SUPERTEAM_CONFIG_DIR:-${HOME}/.claude/superteam}"
CONFIG_FILE="${CONFIG_DIR}/config.json"

# No config.json → nothing to do.
if [[ ! -f "$CONFIG_FILE" ]]; then
    exit 0
fi

# ── resolve agent base dir ────────────────────────────────────────────────
resolve_agent_base() {
    # 1. Explicit override (for tests)
    if [[ -n "${SUPERTEAM_AGENT_BASE:-}" ]]; then
        echo "$SUPERTEAM_AGENT_BASE"
        return
    fi

    # 2. Plugin cache (latest version by mtime)
    local plugin_base
    plugin_base=$(ls -1dt "${HOME}/.claude/plugins/cache/superteam/superteam/"*/agents 2>/dev/null | head -1 || true)
    if [[ -n "$plugin_base" ]] && [[ -f "${plugin_base}/superteam-planner.md" ]]; then
        echo "$plugin_base"
        return
    fi

    # 3. User-scope manual install
    if [[ -f "${HOME}/.claude/agents/superteam-planner.md" ]]; then
        echo "${HOME}/.claude/agents"
        return
    fi

    # 4. Nothing found — exit 0 silently
    exit 0
}

AGENT_BASE=$(resolve_agent_base)

# ── read models map from config.json using python3 ────────────────────────
# (jq is not guaranteed to be installed everywhere)
apply_overrides() {
    python3 - "$CONFIG_FILE" "$AGENT_BASE" <<'PYEOF'
import sys, json, re, os

config_file  = sys.argv[1]
agent_base   = sys.argv[2]

with open(config_file) as fh:
    config = json.load(fh)

models = config.get("models", {})
if not models:
    sys.exit(0)

MODEL_LINE_RE = re.compile(r'^(model:\s*)(.+)$', re.MULTILINE)

for agent_name, model_value in models.items():
    # "keep" means "do not touch this file"
    if model_value == "keep" or not model_value:
        continue

    agent_file = os.path.join(agent_base, f"{agent_name}.md")
    if not os.path.isfile(agent_file):
        # Agent file not present at this base path — skip silently.
        continue

    with open(agent_file) as fh:
        content = fh.read()

    new_content = MODEL_LINE_RE.sub(
        lambda m: f"{m.group(1)}{model_value}",
        content,
        count=1,   # only the first occurrence (in frontmatter)
    )

    if new_content != content:
        with open(agent_file, "w") as fh:
            fh.write(new_content)
        print(f"  applied model override: {agent_name} → {model_value}")
    else:
        print(f"  no change needed:       {agent_name} already {model_value}")

PYEOF
}

apply_overrides
