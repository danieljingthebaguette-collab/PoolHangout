#!/usr/bin/env bash
# The only way to put scripts into the shared place (docs/COLLABORATION.md "Deploying"). It refuses unless:
#   - you're the deployment owner (tools/DEPLOY_OWNER is your git user.name)
#   - tools/Preflight.sh passes: not main, not behind GitHub, no file rolled back to an older commit, BuildInfo current
#   - every commit is pushed, and the only uncommitted files under src/ are the known ones (Daniel's three, BuildInfo)
#   - Studio's scripts, saved a few minutes ago with tools/SyncStudio.luau (or a place file), hold nothing that isn't
#     in git or a backup (tools/StudioDiff): a deploy can't overwrite anyone's Studio work
#   - `rojo build` gives exactly src/ (the project's mappings and script types are right)
# Then it snapshots src/ and, with --serve, starts `rojo serve` for the Rojo plugin to connect to.
#   bash tools/Deploy.sh <studio.txt or place.rbxl>            check only (the dry run)
#   bash tools/Deploy.sh <studio.txt or place.rbxl> --serve    check, then serve
# Read-only on src/. Rojo is one-way (disk to Studio) and the project ignores Studio-only instances.
set -uo pipefail
cd "$(dirname "$0")/.."
studio="${1:-}"
serve="${2:-}"
fails=0
fail() { echo "FAIL  $*"; fails=$((fails + 1)); }
ok() { echo "ok    $*"; }

# Only the main checkout deploys: the parallel worker worktrees (docs/PARALLEL_DEVELOPMENT.md) never do
if [ "$(git rev-parse --git-dir)" != "$(git rev-parse --git-common-dir)" ] || [ -f .no-deploy ]; then
	echo "DEPLOY REFUSED: this is a worker worktree ($(pwd)). Only the lead's main checkout deploys."
	exit 1
fi
me=$(git config user.name || true)
owner=$(grep -v '^#' tools/DEPLOY_OWNER | head -1 | tr -d '\r')
[ "$me" = "$owner" ] && ok "deployment owner: $owner" || fail "the deployment owner is '$owner', you're '$me' (tools/DEPLOY_OWNER)"

bash tools/Preflight.sh > /tmp/deploy-preflight.txt 2>&1 && ok "tools/Preflight.sh passed" || {
	grep -E '^(FAIL|WARN)' /tmp/deploy-preflight.txt
	fail "tools/Preflight.sh"
}
branch=$(git rev-parse --abbrev-ref HEAD)
ahead=$(git rev-list --count "origin/$branch..HEAD" 2>/dev/null || echo 1)
[ "$ahead" = 0 ] && ok "every commit is on GitHub" || fail "$ahead commit(s) not pushed: push first, so the other computer can get this build"
known='src/Client/Cue.luau|src/Client/Intro.luau|src/Client/ShotController.luau|src/Shared/BuildInfo.luau'
other=$(git status --porcelain -- src | awk '{print $2}' | grep -Ev "^($known)$" || true)
[ -z "$other" ] && ok "no unexpected uncommitted files under src/" || fail "uncommitted under src/: $(echo $other) (commit them first)"

if [ -z "$studio" ] || [ ! -f "$studio" ]; then
	fail "give Studio's scripts: tools/SyncStudio.luau's printout saved to a file, or a place file (File > Save to File As)"
else
	age=$(perl -e 'print time - (stat shift)[9]' "$studio")
	[ $age -le 900 ] && ok "Studio's list is $((age / 60)) min old" || fail "$studio is $((age / 60)) min old: save a fresh one (someone may have changed Studio since)"
	search=()
	[ -d ../PoolHangout-Validation ] && search=(--search ../PoolHangout-Validation)
	if lune run tools/StudioDiff "$studio" "${search[@]}" > /tmp/deploy-diff.txt 2>&1; then
		ok "$(head -1 /tmp/deploy-diff.txt | sed 's/.* against src\/: //')"
	else
		cat /tmp/deploy-diff.txt
		fail "tools/StudioDiff refused: capture Studio's new work into git first (COLLABORATION.md \"Studio edits\")"
	fi
fi

built=$(mktemp -d)/build.rbxl
if rojo build default.project.json -o "$built" > /dev/null 2>&1 && lune run tools/StudioDiff "$built" > /tmp/deploy-build.txt 2>&1 &&
	grep -q "create 0, update or remove 0" /tmp/deploy-build.txt; then
	ok "rojo build gives exactly src/"
else
	cat /tmp/deploy-build.txt 2>/dev/null
	fail "rojo build doesn't match src/ (default.project.json, or rokit install)"
fi

if [ $fails -gt 0 ]; then
	echo "DEPLOY REFUSED: $fails problem(s). Nothing was changed."
	exit 1
fi
bash tools/Snapshot.sh | tail -1
read -r count fp < <(perl tools/fingerprint.pl)
echo "DEPLOY CHECKS PASS: after connecting, tools/StudioPreflight.luau must show $count scripts, fingerprint $fp"
if [ "$serve" = "--serve" ]; then
	echo "Starting rojo serve. In Studio: Plugins > Rojo > Connect. Read the patch: it must only create or update the"
	echo "scripts listed above, and remove nothing. Anything else: Abort, and stop this with Ctrl+C."
	exec rojo serve default.project.json
fi
echo "Dry run only: add --serve to start Rojo."
