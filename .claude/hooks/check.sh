#!/bin/bash
# Stop hook: if any .luau file in src/ or tests/, or anything that decides how they're checked, changed since the last
# full pass, run selene, the Luau type check and the Lune tests. Quiet on pass. On a failure, or when a check can't
# run, it exits 2, so Claude sees why and keeps working on it.
# Runs from $CLAUDE_PROJECT_DIR, or else the repo this script lives in; it fails loudly rather than check nothing, and
# only a run where every check ran and passed is remembered.
fail() {
	printf '%s\n' "$1" >&2
	exit 2
}
root="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." 2>/dev/null && pwd)}"
cd "$root" 2>/dev/null && [ -d src ] && [ -d tests ] ||
	fail "check.sh: no project at \"$root\" (set CLAUDE_PROJECT_DIR); nothing was checked."
for tool in selene luau-lsp lune; do
	command -v "$tool" >/dev/null 2>&1 || fail "check.sh: $tool isn't installed or isn't on PATH; nothing was checked."
done

# A hash tool: shasum is only under core_perl in Git Bash, so fall back to sha1sum or sha256sum
hash=$(command -v shasum || command -v sha1sum || command -v sha256sum) ||
	fail "check.sh: no shasum, sha1sum or sha256sum on PATH; nothing was checked."

# What a pass covers: the code and tests, the checkers' settings and versions, and this script
stamp="${TMPDIR:-/tmp}/poolhangout-checked"
version=$(luau-lsp --version 2>/dev/null) && [ -n "$version" ] || fail "check.sh: luau-lsp --version failed; nothing was checked."
now=$( {
	find src tests -name '*.luau' -type f -print0 | sort -z | xargs -0 "$hash"
	"$hash" selene.toml stylua.toml rokit.toml tools/Sourcemap.luau .claude/hooks/check.sh 2>&1
	echo "luau-lsp $version"
} | "$hash")
[ "$now" = "$(cat "$stamp" 2>/dev/null)" ] && exit 0
out=$(selene src 2>&1) || fail "$(printf 'selene src failed:\n%s' "$out")"

# The type check needs Roblox's type definitions for this luau-lsp version (downloaded once, not in git) and a
# sourcemap of the scripts (tools/Sourcemap.luau). Without the definitions it can't run, and that isn't a pass.
defs=".luau-lsp/globalTypes-$version.d.luau"
[ -f "$defs" ] || curl -fsSL --create-dirs -o "$defs" \
	"https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/$version/scripts/globalTypes.d.luau"
[ -s "$defs" ] || fail "check.sh: no Roblox type definitions for luau-lsp $version (offline?): the type check didn't run, so this isn't a pass."
# Lune can be installed but unable to run (Windows Smart App Control blocks the unsigned lune.exe on this PC since
# 2026-12-09). Then the sourcemap comes from tools/Sourcemap.sh, and the tests have to run in Studio instead
# (tools/StudioTests.sh), so this run checks lint and types only and is never remembered as a full pass.
lune_runs=1
lune --version >/dev/null 2>&1 || lune_runs=0
if [ $lune_runs = 1 ]; then
	out=$(lune run tools/Sourcemap 2>&1) || fail "$(printf 'lune run tools/Sourcemap failed:\n%s' "$out")"
else
	out=$(bash tools/Sourcemap.sh 2>&1) || fail "$(printf 'tools/Sourcemap.sh failed:\n%s' "$out")"
fi
out=$(luau-lsp analyze --sourcemap sourcemap.json --definitions "@roblox=$defs" src 2>&1) ||
	fail "$(printf 'luau-lsp type check failed:\n%s' "$(grep -v '^\[' <<<"$out" | awk '!seen[$0]++')")"

if [ $lune_runs = 0 ]; then
	printf '%s\n' "check.sh: lint and types pass; Lune can't run here, so the tests did not run. Run them in Studio (bash tools/StudioTests.sh) before saying they pass." >&2
	exit 0
fi
out=$(lune run tests/run 2>&1) || fail "$(printf 'lune run tests/run failed:\n%s' "$out")"
# Only a full pass is remembered, so a failed or partial check runs again next time
echo "$now" >"$stamp"
exit 0
