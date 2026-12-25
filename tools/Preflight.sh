#!/usr/bin/env bash
# The disk half of the deploy preflight (docs/ARCHITECTURE.md "Deploy preflight"). Run before deploying scripts to
# Studio, playtesting for a commit, or saving the place to the cloud; then run tools/StudioPreflight.luau in Studio.
# Read-only except `git fetch`. Exits 1 on any FAIL. It detects problems; it doesn't stop anyone overwriting anything.
set -uo pipefail
cd "$(dirname "$0")/.."
fails=0
fail() { echo "FAIL  $*"; fails=$((fails + 1)); }
warn() { echo "WARN  $*"; }
ok() { echo "ok    $*"; }

branch=$(git rev-parse --abbrev-ref HEAD)
[ "$branch" = "main" ] && fail "on main: work on a dev branch" || ok "branch $branch"
if git fetch -q origin 2>/dev/null; then
	read -r ahead behind < <(git rev-list --left-right --count "HEAD...origin/$branch" 2>/dev/null || echo "0 0")
	[ "${behind:-0}" -gt 0 ] && fail "$behind commit(s) behind origin/$branch: git pull before deploying" || ok "not behind origin/$branch"
	[ "${ahead:-0}" -gt 0 ] && warn "$ahead commit(s) not pushed"
else
	warn "git fetch failed: can't tell whether this checkout is behind GitHub"
fi

# Uncommitted changes: Daniel's three files are expected (CLAUDE.md); anything else is listed for you to account for
known='src/Client/Cue.luau|src/Client/Intro.luau|src/Client/ShotController.luau|src/Shared/BuildInfo.luau'
other=$(git status --porcelain | awk '{print $2}' | grep -Ev "^($known)$" || true)
deleted=$(git status --porcelain -- src | grep -c '^ D' || true)
[ "$deleted" != "0" ] && fail "$deleted file(s) deleted under src/: a stale overwrite? (git status)"
[ -n "$other" ] && warn "uncommitted besides Daniel's files: $(echo $other | tr '\n' ' ')" || ok "no unexpected uncommitted files"

for d in Server Client Shared; do
	[ -d "src/$d/$d" ] && fail "nested src/$d/$d (Sync with Directory picked the wrong folder)"
done
if bash tools/Stamp.sh --verify >/dev/null 2>&1; then ok "BuildInfo matches src/"; else fail "BuildInfo is stale: bash tools/Stamp.sh"; fi
read -r count fp < <(perl tools/fingerprint.pl)
echo "      Studio must show: $count scripts, fingerprint $fp (tools/StudioPreflight.luau)"
[ $fails -eq 0 ] && echo "PREFLIGHT (disk) PASS" || echo "PREFLIGHT (disk) FAIL: $fails problem(s)"
exit $((fails > 0))
