#!/usr/bin/env bash
# Builds one Luau chunk that runs spec files inside Roblox Studio (an Edit execute_luau), for when Lune can't run on
# this PC (Windows Smart App Control blocks the unsigned lune.exe). The specs test pure modules that Script Sync
# already mirrors into ReplicatedStorage.Shared, so each `require("../src/Shared/X/Y")` is pointed at
# ReplicatedStorage.Shared.X.Y; `@lune/process` becomes a stub with no environment. Same test/check harness and
# summary line as tests/run.luau. Check Studio matches disk first (tools/SyncCheck.ps1).
# Run it in a Play session's Server execute_luau, not Edit: the Edit command bar keeps the first copy of a module it
# ever required, so after an edit it tests stale code (found 2026-12-09).
#
#   bash tools/StudioTests.sh > chunk.luau              every spec
#   bash tools/StudioTests.sh shotcamera flow > ...      only specs whose name contains a word
#   bash tools/StudioTests.sh --sync [words]            writes the chunk to src/Server/StudioTestRun.luau, which Script Sync
#     carries into Studio; in a Play server, `return require(game.ServerScriptService.Server.StudioTestRun)` runs it.
#     The file is git-excluded and test-only: delete it after the run (bash tools/StudioTests.sh --clean), before
#     lint and the type check, and never save the place with it in.
#   bash tools/StudioTests.sh --native                 writes tools/NativeCheck.luau as src/Shared/StudioNativeCheck.luau (also
#     git-excluded); require it in a Play server (native) and a client (bytecode): its three fingerprints must match
#     NativeCheck's recorded ones. --clean removes both files.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=src/Server/StudioTestRun.luau
NATIVE=src/Shared/StudioNativeCheck.luau
if [ "${1:-}" = "--clean" ]; then rm -f "$OUT" "$NATIVE"; echo "removed $OUT and $NATIVE"; exit 0; fi
if [ "${1:-}" = "--native" ]; then
	grep -qx "$NATIVE" .git/info/exclude 2>/dev/null || echo "$NATIVE" >> .git/info/exclude
	{
		echo "--!nocheck"
		echo "-- test-only copy of tools/NativeCheck.luau (git-excluded): bash tools/StudioTests.sh --clean after the run"
		echo "local out = {}"
		sed -e 's|require("../src/Shared/\(.*\)")|require(script.Parent.\1)|; s|script.Parent.Physics/|script.Parent.Physics.|; s|^print(|table.insert(out, |' -e 1d tools/NativeCheck.luau
		echo 'return table.concat(out, "\n")'
	} > "$NATIVE"
	echo "wrote $NATIVE: require it in a Play server and a client, then bash tools/StudioTests.sh --clean"
	exit 0
fi
if [ "${1:-}" = "--sync" ]; then
	shift
	grep -qx "$OUT" .git/info/exclude 2>/dev/null || echo "$OUT" >> .git/info/exclude
	{ echo "--!nocheck"; echo "-- selene: allow(unused_variable, shadowing, global_usage)"; bash "$0" "$@"; } > "$OUT"
	echo "wrote $OUT ($(wc -c < "$OUT") bytes): require it in a Play server, then bash tools/StudioTests.sh --clean"
	exit 0
fi

cat <<'LUA'
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local realRequire = require
local function specRequire(path)
	if path == "@lune/process" then
		return { env = {}, args = {}, cwd = "" }
	end
	local rel = string.match(path, "^%.%./src/Shared/(.+)$")
	local node = Shared
	if not rel then
		-- Pure server modules (like Server/TestStore), when run in a Play server
		rel = string.match(path, "^%.%./src/Server/(.+)$")
		node = game:GetService("ServerScriptService"):WaitForChild("Server")
	end
	assert(rel, "unsupported require in a spec: " .. path)
	for part in string.gmatch(rel, "[^/]+") do
		node = node:WaitForChild(part)
	end
	return realRequire(node)
end
local function label(message) return if message then message .. ": " else "" end
local check = {}
function check.truthy(value, message) if not value then error(label(message) .. "expected a truthy value, got " .. tostring(value), 2) end end
function check.equal(actual, expected, message) if actual ~= expected then error(label(message) .. "expected " .. tostring(expected) .. ", got " .. tostring(actual), 2) end end
function check.near(actual, expected, tolerance, message) if math.abs(actual - expected) > tolerance then error(label(message) .. ("expected %s ± %s, got %s"):format(tostring(expected), tostring(tolerance), tostring(actual)), 2) end end
function check.errors(fn, message) if pcall(fn) then error(label(message) .. "expected an error, but none was raised", 2) end end
local specs = {}
LUA

shopt -s nullglob
for spec in tests/*.spec.luau; do
	name=$(basename "$spec" .spec.luau)
	if [ "$#" -gt 0 ]; then
		keep=0
		for word in "$@"; do
			case "$name" in *"$word"*) keep=1 ;; esac
		done
		[ "$keep" = 1 ] || continue
	fi
	echo "specs[#specs + 1] = { name = \"$name\", load = function(require)"
	# Type-only lines and the strict marker are fine inside a function; nothing else needs changing
	tr -d '\r' < "$spec"
	echo ""
	echo "end }"
done

cat <<'LUA'
local passed, failed, lines = 0, 0, {}
local started = os.clock()
for _, spec in specs do
	local ok, body = pcall(spec.load, specRequire)
	if not ok then
		failed += 1
		table.insert(lines, ("FAIL %s (loading): %s"):format(spec.name, tostring(body)))
		continue
	end
	local tests = {}
	body(function(name, fn) table.insert(tests, { name = name, fn = fn }) end, check)
	for _, t in tests do
		local good, problem = pcall(t.fn)
		if good then
			passed += 1
		else
			failed += 1
			table.insert(lines, ("FAIL %s > %s\n    %s"):format(spec.name, t.name, tostring(problem)))
		end
		task.wait()
	end
end
table.insert(lines, ("%d passed, %d failed (%d files, %.2f s, in Studio)"):format(passed, failed, #specs, os.clock() - started))
return table.concat(lines, "\n")
LUA
