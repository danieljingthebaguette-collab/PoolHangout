#!/usr/bin/env bash
# A release-candidate dry run (docs/RELEASE.md "Release candidate", step 2, item 5): checks one commit exactly as it
# would ship, in a throwaway worktree, so nobody's uncommitted work (Daniel's Cue, Intro and ShotController) can leak
# into the stamp or the tests.
#   bash tools/RC.sh              the commit dev-shubhan points at
#   bash tools/RC.sh <commit>     any commit, branch or tag
# It makes ../PoolHangout-RC, detached at that commit, runs the steps below one at a time, prints one line per step,
# and removes the worktree again, also when a step fails or the run is stopped. It never touches any other tree,
# never commits or pushes, and never reaches Studio. Exits 1 if any step failed.
# With RC_PRODUCTION=1 (tools/RCProd.sh), the throwaway copy gets the production flag set before the first step:
# Config.Debug.PhysicsTestLive true → false, the one flag that always flips for launch (RELEASE.md "Release
# candidate" step 2). The release profile runs too (`tests/run release RELEASE`), and the gate accepts that one line,
# and nothing else, as the only difference from the commit. No working config anywhere is touched.
set -uo pipefail
PRODUCTION="${RC_PRODUCTION:-0}"

ROOT=$(cd "$(dirname "$0")/.." && pwd)
RC="$(dirname "$ROOT")/PoolHangout-RC"
COMMIT="${1:-dev-shubhan}"
# tools/NativeCheck's six fingerprints, in the order it prints them (docs/PARALLEL_DEVELOPMENT.md)
EXPECTED="829713278 1768186774 1656673147 1356624346 440575062 592203427"

SHA=$(git -C "$ROOT" rev-parse --verify --quiet "$COMMIT^{commit}") || {
	echo "RC: no commit called $COMMIT"
	exit 1
}
if [ -e "$RC" ]; then
	# Never delete what this run didn't make
	echo "RC: $RC already exists: remove it (git worktree remove $RC) and run again"
	exit 1
fi

LOGS=$(mktemp -d)
made=0
cleanup() {
	cd "$ROOT" || true
	if [ "$made" = 1 ]; then
		git -C "$ROOT" worktree remove --force "$RC" >/dev/null 2>&1 || rm -rf "$RC"
		git -C "$ROOT" worktree prune >/dev/null 2>&1
	fi
	rm -rf "$LOGS"
}
trap cleanup EXIT
trap 'exit 130' INT TERM

git -C "$ROOT" worktree add --detach "$RC" "$SHA" >"$LOGS/worktree.log" 2>&1 || {
	echo "RC: couldn't make the worktree:"
	cat "$LOGS/worktree.log"
	exit 1
}
made=1
# luau-lsp's Roblox definitions aren't in git: the copy from this tree
if [ -d "$ROOT/.luau-lsp" ]; then
	cp -r "$ROOT/.luau-lsp" "$RC/.luau-lsp"
fi
cd "$RC" || exit 1

echo "RC dry run of $(git rev-parse --short HEAD) ($COMMIT) in $RC$(if [ "$PRODUCTION" = 1 ]; then echo ", production flags"; fi)"
if [ "$PRODUCTION" = 1 ]; then
	# Exactly one line must match, or the flag moved and this script needs updating
	if [ "$(grep -c 'PhysicsTestLive = true,' src/Shared/Config.luau)" != 1 ]; then
		echo "RC: Config.luau hasn't exactly one 'PhysicsTestLive = true,' line to flip"
		exit 1
	fi
	perl -i -pe 's/PhysicsTestLive = true,/PhysicsTestLive = false,/' src/Shared/Config.luau
	echo "      production flags: $(git diff -U0 -- src/Shared/Config.luau | grep -E '^[-+]\s' | tr -d '\r' | sed 's/\s\+/ /g' | tr '\n' ' ')"
	export RC_PRODUCTION=1
fi
failed=0
n=0
# step <name> <command...>: runs it with its output in a log, prints PASS or FAIL and the log's last lines on a failure
step() {
	local name="$1"
	shift
	n=$((n + 1))
	local log="$LOGS/step$n.log"
	local start=$SECONDS
	if "$@" >"$log" 2>&1; then
		echo "PASS  $n. $name ($((SECONDS - start)) s)$(summary "$name" "$log")"
	else
		failed=1
		echo "FAIL  $n. $name ($((SECONDS - start)) s)$(summary "$name" "$log")"
		[ "$name" = releasegate ] || tail -n 15 "$log" | sed "s/^/        /"
	fi
}
# A short note from a step's log for its line
summary() {
	case "$1" in
	Stamp*) grep -o 'id = "[^"]*"' "$2" | head -1 | sed 's/^/: /' ;;
	tests*) grep -E '^[0-9]+ passed' "$2" | tail -1 | sed 's/^/: /' ;;
	NativeCheck*) echo ": $(fingerprints "$2")" ;;
	releasegate*) grep -E '^[0-9]+ BLOCK' "$2" | tail -1 | sed 's/^/: /' ;;
	esac
}
fingerprints() {
	grep -o 'fingerprint [0-9]*' "$1" | awk '{print $2}' | tr '\n' ' ' | sed 's/ $//'
}
nativecheck() {
	lune run tools/NativeCheck || return 1
}
compare() {
	local got
	got=$(fingerprints "$1")
	[ "$got" = "$EXPECTED" ] || {
		echo "fingerprints $got, expected $EXPECTED"
		return 1
	}
}
typecheck() {
	bash tools/Sourcemap.sh &&
		luau-lsp analyze --sourcemap sourcemap.json --definitions "@roblox=.luau-lsp/globalTypes-1.70.1.d.luau" src
}

step "Stamp.sh" bash tools/Stamp.sh
step "Stamp.sh --verify" bash tools/Stamp.sh --verify
step "selene src" selene src
step "Sourcemap + luau-lsp" typecheck
step "tests/run" lune run tests/run
step "NativeCheck" nativecheck
# The fingerprints compared as a step of their own, so a changed one is named
n=$((n + 1))
if compare "$LOGS/step$((n - 1)).log" >"$LOGS/step$n.log" 2>&1; then
	echo "PASS  $n. NativeCheck fingerprints match"
else
	failed=1
	echo "FAIL  $n. NativeCheck fingerprints: $(cat "$LOGS/step$n.log")"
fi
if [ "$PRODUCTION" = 1 ]; then
	step "release profile (tests/run release RELEASE)" lune run tests/run release RELEASE
fi
step "releasegate" lune run tests/releasegate
grep -E "^BLOCK" "$LOGS/step$n.log" | cut -c1-120 | sed 's/^/        /'

if [ "$failed" = 1 ]; then
	echo "RC: NOT READY"
	exit 1
fi
echo "RC: every step passed"
