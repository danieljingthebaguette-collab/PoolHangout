#!/usr/bin/env bash
# Writes sourcemap.json like tools/Sourcemap.luau does, without Lune (for a PC where Windows Smart App Control blocks
# lune.exe): the place's scripts as Script Sync mirrors src/ into Studio, so luau-lsp can follow instance requires.
# Run from anywhere: bash tools/Sourcemap.sh
set -euo pipefail
cd "$(dirname "$0")/.."

# One node: a folder with its children, or a script whose file name sets its class (CLAUDE.md)
node() {
	local path="$1" name="$2"
	if [ -d "$path" ]; then
		printf '{"name":"%s","className":"Folder","children":[' "$name"
		local first=1 child
		while IFS= read -r child; do
			local out
			out=$(node "$path/$child" "$child") || continue
			[ -n "$out" ] || continue
			[ $first = 1 ] || printf ','
			first=0
			printf '%s' "$out"
		done < <(ls -1 "$path" | LC_ALL=C sort)
		printf ']}'
		return
	fi
	local class base
	case "$name" in
	*.server.luau) class=Script base=${name%.server.luau} ;;
	*.local.luau) class=LocalScript base=${name%.local.luau} ;;
	*.luau) class=ModuleScript base=${name%.luau} ;;
	*) return 1 ;;
	esac
	printf '{"name":"%s","className":"%s","filePaths":["%s"]}' "$base" "$class" "$path"
}

holder() {
	printf '{"name":"%s","className":"%s","children":[%s]}' "$1" "$1" "$2"
}

{
	printf '{"name":"Game","className":"DataModel","children":['
	holder ReplicatedStorage "$(node src/Shared Shared)"
	printf ','
	holder ServerScriptService "$(node src/Server Server)"
	printf ','
	holder StarterPlayer "$(holder StarterPlayerScripts "$(node src/Client Client)")"
	printf ']}'
} >sourcemap.json
