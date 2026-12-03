#!/usr/bin/env bash
# Copies src/, tests/, the uncommitted diff and the HEAD commit to ../PoolHangout-Validation/snapshots/<time>/ with
# SHA-256 checksums, outside the repo, so a stale Studio copy synced over src/ can always be undone.
# Run it before closing, restarting or reopening Studio, and before resolving a Script Sync conflict.
#   bash tools/Snapshot.sh            make a snapshot (keeps the newest 20)
#   bash tools/Snapshot.sh --verify   check that src/ still matches the newest snapshot, file by file
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="../PoolHangout-Validation/snapshots"

if [ "${1:-}" = "--verify" ]; then
	LAST=$(ls -d "$ROOT"/*/ 2>/dev/null | sort | tail -1)
	[ -n "$LAST" ] || { echo "no snapshot yet"; exit 1; }
	echo "comparing src/ with $LAST"
	if diff -r --strip-trailing-cr "$LAST/src" src >/dev/null; then
		echo "src/ matches the snapshot"
	else
		diff -rq --strip-trailing-cr "$LAST/src" src || true
		echo "src/ CHANGED since the snapshot: if you didn't change it, Studio may have synced over it"
		exit 1
	fi
	exit 0
fi

DEST="$ROOT/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$DEST"
cp -r src tests "$DEST/"
git diff HEAD > "$DEST/uncommitted.diff"
git status --short > "$DEST/status.txt"
git rev-parse HEAD > "$DEST/HEAD.txt"
(cd "$DEST" && find . -type f ! -name SHA256SUMS -exec sha256sum {} \; > SHA256SUMS)
echo "snapshot: $DEST ($(wc -l < "$DEST/SHA256SUMS") files, HEAD $(cut -c1-7 "$DEST/HEAD.txt"))"
ls -d "$ROOT"/*/ | sort | head -n -20 | xargs -r rm -rf
