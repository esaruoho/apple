#!/usr/bin/env bash
# The indexes must rebuild in a fresh clone with no convey repo, and match what is committed.
# Card: features/auto-regen-indexes.feature
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
# Borrow the objects and check out only what the generators read: the full repo is huge.
git clone -q --shared --no-checkout "$REPO" "$T/clone"; mkdir "$T/home"; cd "$T/clone"
exporters=$(git ls-tree -d --name-only HEAD | grep -e '-exporter$' || true)
git sparse-checkout set wiki bin scripts/workflows dictionaries $exporters
git checkout -q
HOME="$T/home" python3 bin/wiki-index.py >/dev/null
HOME="$T/home" python3 bin/gen-skill-indexes.py >/dev/null
if git diff --quiet; then echo "ok: a fresh clone rebuilds the same indexes"
else echo "FAIL: a fresh clone rebuilds different indexes"; git diff --stat; exit 1; fi
