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

# A rollback: a changed file whose contents are exactly an older commit's version of it. Every stale-copy overwrite
# so far (2026-12-12, -13, -21, -22, -25, -26) looked like this: Studio's old scripts written back over disk by Script
# Sync. New work never matches an old commit byte for byte, so this doesn't fire on real edits. BuildInfo is skipped
# (Stamp.sh rewrites it); Daniel's files only warn, since he may revert his own work on purpose.
rolled=0
while IFS= read -r f; do
	[ -f "$f" ] && [ "$f" != "src/Shared/BuildInfo.luau" ] || continue
	cur=$(git hash-object --path="$f" "$f" 2>/dev/null)
	[ "$cur" = "$(git rev-parse -q --verify "HEAD:$f" 2>/dev/null)" ] && continue
	from=$(git log --format='%h' --raw --no-abbrev -- "$f" | awk -v b="$cur" '/^[0-9a-f]+$/ {c = substr($1, 1, 7)} $4 == b {print c; exit}')
	[ -z "$from" ] && continue
	if echo "$f" | grep -Eq "^($known)$"; then
		warn "$f is exactly its version from commit $from (an older copy written back?)"
	else
		fail "$f is exactly its version from commit $from: a stale copy overwrote it (git diff $f; restore with git checkout HEAD -- $f)"
		rolled=$((rolled + 1))
	fi
done < <(git diff --name-only HEAD -- src 2>/dev/null)
[ $rolled -eq 0 ] && ok "no file rolled back to an older commit's version"

for d in Server Client Shared; do
	[ -d "src/$d/$d" ] && fail "nested src/$d/$d (Sync with Directory picked the wrong folder)"
done
if bash tools/Stamp.sh --verify >/dev/null 2>&1; then ok "BuildInfo matches src/"; else fail "BuildInfo is stale: bash tools/Stamp.sh"; fi
read -r count fp < <(perl tools/fingerprint.pl)
echo "      Studio must show: $count scripts, fingerprint $fp (tools/StudioPreflight.luau)"
[ $fails -eq 0 ] && echo "PREFLIGHT (disk) PASS" || echo "PREFLIGHT (disk) FAIL: $fails problem(s)"
exit $((fails > 0))
