--!strict
-- What a deploy would change in Studio, and whether anything it overwrites is work that exists nowhere else
-- (docs/COLLABORATION.md "Deploying"). Read-only, except --export.
--
--   lune run tools/StudioDiff <studio> [--search <dir>]... [--export <dir>] [--disk <place>]
--
-- <studio> is what Studio holds: a tools/SyncStudio.luau printout saved to a .txt file (MCP or the command bar), or a
-- place file (.rbxl/.rbxlx: File → Save to File As..., or a downloaded version). The disk side is src/, or with
-- --disk a place file (a `rojo build`, to prove Rojo builds exactly src/).
--
-- Every script Studio holds that differs from disk is looked up by its source in every commit of git history and in
-- each --search folder (like ../PoolHangout-Validation, the snapshots and recoveries):
--   stale      an older commit's or a backup's copy: safe to overwrite
--   NEW WORK   in no commit and no backup: someone wrote it in Studio. The deploy is refused until it's captured into
--              git (--export writes these scripts out of a place file; see "Studio edits" in COLLABORATION.md)
-- Anything inside a synced folder that isn't a script or a folder also refuses: Rojo could delete it.
-- Exit 0: safe to deploy. Exit 1: refused, with the reasons.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox") :: any

local function hash(source: string): number
	local s = source:gsub("\r", ""):gsub("\n+$", "")
	local x = 0
	for i = 1, #s do
		x = (x * 31 + s:byte(i)) % 1000000007
	end
	return x
end

local EXT = { Script = ".server.luau", LocalScript = ".local.luau", ModuleScript = ".luau" }

type Entry = { class: string, hash: number, source: string? }
type Tree = { scripts: { [string]: Entry }, odd: { string }, strays: { string } }

-- Scripts in the three synced folders of a place file, by "Prefix/Path"
local function fromPlace(file: string): Tree
	local place = roblox.deserializePlace(fs.readFile(file))
	local roots = {
		Server = place:GetService("ServerScriptService"):FindFirstChild("Server"),
		Client = place:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
			and place:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("Client"),
		Shared = place:GetService("ReplicatedStorage"):FindFirstChild("Shared"),
	}
	local tree: Tree = { scripts = {}, odd = {}, strays = {} }
	for prefix, root in roots do
		if not root then
			table.insert(tree.odd, "missing synced folder " .. prefix)
			continue
		end
		for _, item in root:GetDescendants() do
			local parts, at = {}, item
			while at ~= root do
				table.insert(parts, 1, at.Name)
				at = at.Parent
			end
			local path = prefix .. "/" .. table.concat(parts, "/")
			if EXT[item.ClassName] then
				local source = item.Source :: string
				tree.scripts[path] = { class = item.ClassName, hash = hash(source), source = source }
			elseif item.ClassName ~= "Folder" then
				table.insert(tree.odd, ("%s (%s)"):format(path, item.ClassName))
			end
		end
	end
	return tree
end

-- A tools/SyncStudio.luau printout: "Prefix/Path=Class=hash" lines, and "STRAY ..." lines
local function fromDump(file: string): Tree
	local tree: Tree = { scripts = {}, odd = {}, strays = {} }
	for line in fs.readFile(file):gmatch("[^\r\n]+") do
		local path, class, h = line:match("^%s*([%w_/%.%-]+)=(%a+)=(%d+)%s*$")
		if path then
			tree.scripts[path] = { class = class :: string, hash = tonumber(h) :: number }
		elseif line:match("^%s*ODD ") or line:match("^%s*STRAY missing") then
			table.insert(tree.odd, (line:gsub("^%s*ODD ", ""):gsub("^%s*", "")))
		elseif line:match("^%s*STRAY") then
			-- a script outside the three synced folders: no deploy touches it, but someone should look
			table.insert(tree.strays, (line:gsub("^%s*STRAY ", "")))
		end
	end
	return tree
end

-- src/ on disk, named like Studio
local function fromSrc(): Tree
	local tree: Tree = { scripts = {}, odd = {}, strays = {} }
	local function walk(dir: string, path: string)
		for _, name in fs.readDir(dir) do
			local full = dir .. "/" .. name
			if fs.isDir(full) then
				walk(full, path .. "/" .. name)
			elseif name:match("%.luau$") then
				local class, base = "ModuleScript", name:gsub("%.luau$", "")
				if base:match("%.server$") then
					class, base = "Script", base:gsub("%.server$", "")
				elseif base:match("%.local$") then
					class, base = "LocalScript", base:gsub("%.local$", "")
				end
				local source = fs.readFile(full)
				tree.scripts[path .. "/" .. base] = { class = class, hash = hash(source), source = source }
			end
		end
	end
	for _, prefix in { "Server", "Client", "Shared" } do
		walk("src/" .. prefix, prefix)
	end
	return tree
end

local function load(file: string): Tree
	if file:match("%.rbxlx?$") then
		return fromPlace(file)
	end
	return fromDump(file)
end

local args = process.args
local studioFile = args[1]
if not studioFile or studioFile:sub(1, 2) == "--" then
	print("usage: lune run tools/StudioDiff <SyncStudio printout or place file> [--search dir]... [--export dir] [--disk place]")
	process.exit(1)
end
local searchDirs, exportDir, diskFile = {}, nil :: string?, nil :: string?
local i = 2
while i <= #args do
	if args[i] == "--search" then
		table.insert(searchDirs, args[i + 1])
	elseif args[i] == "--export" then
		exportDir = args[i + 1]
	elseif args[i] == "--disk" then
		diskFile = args[i + 1]
	end
	i += 2
end

local studio = load(studioFile)
local disk = if diskFile then load(diskFile) else fromSrc()

-- Every .luau under the search folders, by hash (only when something needs looking up)
local backups: { [number]: string }? = nil
local function backupOf(h: number): string?
	if not backups then
		local found: { [number]: string } = {}
		local function walk(dir: string)
			for _, name in fs.readDir(dir) do
				local full = dir .. "/" .. name
				if fs.isDir(full) then
					walk(full)
				elseif name:match("%.luau$") then
					local fileHash = hash(fs.readFile(full))
					found[fileHash] = found[fileHash] or full
				end
			end
		end
		for _, dir in searchDirs do
			if fs.isDir(dir) then
				walk(dir)
			end
		end
		backups = found
	end
	return (backups :: { [number]: string })[h]
end

-- The newest commit (any branch) whose copy of this script has this source
local function commitOf(path: string, class: string, h: number): string?
	for _, ext in { EXT[class], ".luau", ".local.luau", ".server.luau" } do
		local file = "src/" .. path .. ext
		local log = process.exec("git", { "log", "--all", "--format=%h %cs", "--", file })
		if log.ok then
			for line in log.stdout:gmatch("[^\n]+") do
				local sha = line:match("^(%S+)")
				local show = process.exec("git", { "show", sha .. ":" .. file })
				if show.ok and hash(show.stdout) == h then
					return line
				end
			end
		end
	end
	return nil
end

local function whereFrom(path: string, entry: Entry): string?
	local c = commitOf(path, entry.class, entry.hash)
	if c then
		return "commit " .. c
	end
	local b = backupOf(entry.hash)
	return if b then "backup " .. b else nil
end

local created, same, refused, notes = {}, 0, {}, {}
local stale = {}
local newWork: { string } = {}
local paths = {}
for path in disk.scripts do
	table.insert(paths, path)
end
for path in studio.scripts do
	if not disk.scripts[path] then
		table.insert(paths, path)
	end
end
table.sort(paths)

for _, path in paths do
	local d, s = disk.scripts[path], studio.scripts[path]
	if d and not s then
		table.insert(created, path)
	elseif d and s and d.class ~= s.class then
		table.insert(refused, ("%s is a %s in Studio but a %s on disk"):format(path, s.class, d.class))
	elseif d and s and d.hash == s.hash then
		same += 1
	elseif s then
		-- differs from disk, or only in Studio: is Studio's copy someone's new work?
		local from = whereFrom(path, s)
		local what = if d then "update" else "only in Studio (Rojo leaves it; remove it by hand)"
		if from then
			table.insert(stale, ("%s: %s, Studio has the %s"):format(path, what, from))
		else
			table.insert(newWork, path)
			table.insert(refused, ("NEW WORK %s: %s, and Studio's copy is in no commit or backup"):format(path, what))
		end
	end
end
for _, stray in studio.strays do
	table.insert(notes, "warning: a script outside the synced folders (no deploy touches it): " .. stray)
end
for _, odd in studio.odd do
	table.insert(refused, "not a script: " .. odd .. " (inside a synced folder, Rojo could delete it)")
end

if exportDir and #newWork > 0 then
	for _, path in newWork do
		local s = studio.scripts[path]
		if s.source then
			local file = exportDir .. "/" .. path .. EXT[s.class]
			local dir = file:match("^(.*)/[^/]+$") :: string
			fs.writeDir(dir)
			fs.writeFile(file, s.source)
			table.insert(notes, "exported " .. file)
		else
			table.insert(notes, "can't export " .. path .. " from a printout: save the place to a file and pass that")
		end
	end
end

print(
	("Studio %s against %s: unchanged %d, create %d, update or remove %d (stale %d, new work %d)"):format(
		studioFile,
		diskFile or "src/",
		same,
		#created,
		#stale + #newWork,
		#stale,
		#newWork
	)
)
for _, path in created do
	print("  create " .. path)
end
for _, line in stale do
	print("  stale  " .. line)
end
for _, line in notes do
	print("  " .. line)
end
if #refused > 0 then
	print(("REFUSED: %d problem(s). Don't deploy:"):format(#refused))
	for _, line in refused do
		print("  " .. line)
	end
	process.exit(1)
end
print("SAFE TO DEPLOY: nothing Studio holds would be lost")
