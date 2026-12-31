--!strict
-- Checks that Studio's synced scripts are exactly the ones on disk, so nobody plays or tests against stale code.
--
-- 1. In Studio, run tools/SyncStudio.luau through the MCP's execute_luau (or paste it into the command bar) and save
--    what it prints to a file, one "Prefix/Path=Class=hash" line per script.
-- 2. lune run tools/SyncCheck <that file>
--
-- It prints every script that's missing from Studio, extra in Studio, duplicated, of the wrong script type, or with
-- different source, and exits 1 if there's any. Hashes ignore CR and trailing newlines, like SyncStudio's.
-- With no file it prints the disk's own manifest, for keeping beside a backup.
local fs = require("@lune/fs")
local process = require("@lune/process")

local function hash(source: string): number
	local s = source:gsub("\r", ""):gsub("\n+$", "")
	local x = 0
	for i = 1, #s do
		x = (x * 31 + s:byte(i)) % 1000000007
	end
	return x
end

local disk: { [string]: string } = {}
local order: { string } = {}
local nested: { string } = {}

local function walk(dir: string, prefix: string, depth: number)
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			-- Script Sync pointed at the wrong parent folder makes src/Shared/Shared and the like
			if name == "Server" or name == "Client" or name == "Shared" then
				table.insert(nested, path)
			end
			walk(path, prefix .. name .. "/", depth + 1)
		elseif name:match("%.luau$") then
			local class = if name:match("%.server%.luau$")
				then "Script"
				elseif name:match("%.local%.luau$") then "LocalScript"
				else "ModuleScript"
			local short = name:gsub("%.server%.luau$", ""):gsub("%.local%.luau$", ""):gsub("%.luau$", "")
			local key = prefix .. short
			disk[key] = class .. "=" .. hash(fs.readFile(path))
			table.insert(order, key)
		end
	end
end

walk("src/Server", "Server/", 0)
walk("src/Client", "Client/", 0)
walk("src/Shared", "Shared/", 0)
table.sort(order)

local problems = 0
for _, path in nested do
	print("NESTED folder on disk: " .. path)
	problems += 1
end

local studioFile = process.args[1]
if not studioFile then
	for _, key in order do
		print(key .. "=" .. disk[key])
	end
	print(("-- %d scripts on disk, %d nested folders"):format(#order, #nested))
	process.exit(if problems == 0 then 0 else 1)
end

local studio: { [string]: string } = {}
local count = 0
for line in fs.readFile(studioFile):gmatch("[^\r\n]+") do
	local key, value = line:match("^([%w_/]+)=(%a+=%d+)$")
	if key and value then
		count += 1
		if studio[key] then
			print("DUPLICATE in Studio: " .. key)
			problems += 1
		end
		studio[key] = value
		local want = disk[key]
		if want == nil then
			print("EXTRA in Studio: " .. key)
			problems += 1
		elseif want ~= value then
			local wantClass, haveClass = want:match("^%a+"), value:match("^%a+")
			print(
				if wantClass ~= haveClass
					then ("WRONG TYPE: %s is a %s in Studio, %s on disk"):format(
						key,
						haveClass :: string,
						wantClass :: string
					)
					else "DIFFERENT source: " .. key
			)
			problems += 1
		end
	elseif line:match("^STRAY ") or line:match("^ODD ") then
		print(line)
		problems += 1
	end
end
for _, key in order do
	if studio[key] == nil then
		print("MISSING in Studio: " .. key)
		problems += 1
	end
end
print(("disk %d, Studio %d, problems %d"):format(#order, count, problems))
process.exit(if problems == 0 then 0 else 1)
