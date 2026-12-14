#!/usr/bin/env bash
# Remind the operator about provisioned RAG or retained serverless vectors.
#
# Wired to the Stop hook in .claude/settings.json. Stop fires after every
# assistant turn, so this must be cheap:
#   * throttled -- the real check runs at most once per THROTTLE_SECONDS
#   * async in the hook config -- it never blocks the turn ending
#   * always exits 0 -- a cost reminder must never break the session
#
# A provisioned tier can bill without a corpus. A serverless corpus can
# retain billable vector storage even when the chatbot receives no traffic.
# For project-wide verification use docs/costs.md.
#
# Run directly with --force to check now, ignoring the throttle.

set -uo pipefail

THROTTLE_SECONDS="${RAG_COST_CHECK_THROTTLE:-1800}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MARKER="$ROOT/.claude/.rag-tier-last-check"

mtime() {
  stat -f %m "$1" 2>/dev/null || stat -c %Y "$1" 2>/dev/null || echo 0
}

if [ "${1:-}" != "--force" ] && [ -f "$MARKER" ]; then
  age=$(( $(date +%s) - $(mtime "$MARKER") ))
  [ "$age" -lt "$THROTTLE_SECONDS" ] && exit 0
fi
mkdir -p "$ROOT/.claude" && touch "$MARKER"

status="$(cd "$ROOT" && uv run python scripts/rag_corpus.py status 2>/dev/null)" || exit 0

mode="$(printf '%s\n' "$status" | awk '/^Mode *:/ {print $3; exit}')"
location="$(printf '%s\n' "$status" | awk '/^Location *:/ {print $3; exit}')"

case "$mode" in
  serverless)
    printf '%s\n' "$status" | grep -q '^Corpus *: projects/' || exit 0
    message="The serverless RAG corpus in $location retains vector storage that can accrue charges while idle."
    ;;
  basic|scaled|enterprise|spanner)
    message="The RAG Engine $mode tier in $location can accrue charges even without a corpus."
    ;;
  *) exit 0 ;;
esac

python3 - "$message" <<'PYTHON'
import json, sys
print(json.dumps({"systemMessage": sys.argv[1] + " See docs/costs.md to verify project costs."}))
PYTHON
