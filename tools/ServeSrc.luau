--!strict
-- Serves src/ read-only on http://localhost (port 80) so tools/StudioDeploy.luau, run in Studio through the MCP, can
-- bring Studio's scripts up to disk without Script Sync (docs/ARCHITECTURE.md "Deploying scripts without Script Sync").
-- Run: lune run tools/ServeSrc <absolute path to src> [port]. It never writes anything.
local fs = require("@lune/fs")
local net = require("@lune/net")
local serde = require("@lune/serde")
local process = require("@lune/process")
-- Worker worktrees (docs/PARALLEL_DEVELOPMENT.md) never deploy: they carry a .no-deploy marker
if fs.isFile(".no-deploy") or fs.isFile((process.args[1] or ".") .. "/../.no-deploy") then
	print("REFUSED: this is a worker worktree. Only the lead deploys (docs/PARALLEL_DEVELOPMENT.md).")
	process.exit(1)
end
local root = process.args[1]
local files = {}
local function walk(dir, rel)
	for _, name in fs.readDir(dir) do
		local full = dir .. "/" .. name
		local r = if rel == "" then name else rel .. "/" .. name
		if fs.isDir(full) then
			table.insert(files, { path = r, class = "Folder" })
			walk(full, r)
		elseif name:match("%.luau$") then
			local class, base = "ModuleScript", name:gsub("%.luau$", "")
			if base:match("%.server$") then
				class, base = "Script", base:gsub("%.server$", "")
			elseif base:match("%.local$") then
				class, base = "LocalScript", base:gsub("%.local$", "")
			end
			local src = fs.readFile(full):gsub("\r", "")
			table.insert(
				files,
				{ path = (if rel == "" then "" else rel .. "/") .. base, class = class, file = full, source = src }
			)
		end
	end
end
local byPath = {}
-- Read from disk on every manifest request, so edits since the server started are served
local function scan()
	files, byPath = {}, {}
	for _, top in { "Server", "Client", "Shared" } do
		table.insert(files, { path = top, class = "Folder" })
		walk(root .. "/" .. top, top)
	end
	for _, f in files do
		byPath[f.path] = f
	end
end
scan()
print(#files .. " entries")
net.serve(tonumber(process.args[2]) or 34999, function(req)
	if req.path == "/manifest" then
		scan()
		local list = {}
		for _, f in files do
			table.insert(list, { path = f.path, class = f.class })
		end
		return { status = 200, body = serde.encode("json", list) }
	elseif req.path == "/file" then
		local f = byPath[req.query.path or ""]
		if f and f.source then
			return { status = 200, body = f.source }
		end
		return { status = 404, body = "no" }
	end
	return { status = 404, body = "no" }
end)
