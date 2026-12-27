#!/usr/bin/env bash
# The indexes must rebuild in a fresh clone with no convey repo, and match what is committed.
# Card: features/auto-regen-indexes.feature
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
git clone -q --depth 1 "file://$REPO" "$T/clone"; mkdir "$T/home"; cd "$T/clone"
HOME="$T/home" python3 bin/wiki-index.py >/dev/null
HOME="$T/home" python3 bin/gen-skill-indexes.py >/dev/null
if git diff --quiet; then echo "ok: a fresh clone rebuilds the same indexes"
else echo "FAIL: a fresh clone rebuilds different indexes"; git diff --stat; exit 1; fi
