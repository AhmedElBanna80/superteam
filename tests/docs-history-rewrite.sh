#!/usr/bin/env bash
# tests/docs-history-rewrite.sh
# Verify that README.md contains the "History rewrites & branch cleanup" section.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DOC_FILE="$REPO_ROOT/README.md"
SECTION_HEADING="History rewrites & branch cleanup"

if grep -qF "$SECTION_HEADING" "$DOC_FILE"; then
  echo "PASS: '$SECTION_HEADING' found in $DOC_FILE"
  exit 0
else
  echo "FAIL: '$SECTION_HEADING' not found in $DOC_FILE"
  exit 1
fi
