--!strict
-- Run in Studio's command bar or through the MCP (Edit data model) before every cloud save and after opening the
-- place: says whether the scripts in this Studio are exactly the build in Shared/BuildInfo (tools/Stamp.sh), by
-- comparing one fingerprint of every script's source, so a stale copy is caught even when nothing is missing
-- (2026-12-22: 72 scripts arrived, about 30 of them older versions under the right names). Read-only.
-- On "MISMATCH", run tools/SyncStudio.luau and tools/SyncCheck.ps1 for the file-by-file list (docs/ACCEPTANCE.md).
local function hash(source: string): number
	local s = source:gsub("\r", ""):gsub("\n+$", "")
	local x = 0
	for i = 1, #s do
		x = (x * 31 + s:byte(i)) % 1000000007
	end
	return x
end

local roots: { [string]: Instance? } = {
	Server = game:GetService("ServerScriptService"):FindFirstChild("Server"),
	Client = (game:GetService("StarterPlayer") :: any).StarterPlayerScripts:FindFirstChild("Client"),
	Shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared"),
}

local lines: { string } = {}
local disabled: { string } = {}
for prefix, root in roots do
	if not root then
		return `MISMATCH: the synced folder {prefix} is missing`
	end
	for _, item in root:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			local parts: { string } = {}
			local at: Instance = item
			while at ~= root do
				table.insert(parts, 1, at.Name)
				at = at.Parent :: Instance
			end
			local path = `{prefix}/{table.concat(parts, "/")}`
			if item:IsA("BaseScript") and not item.Enabled then
				table.insert(disabled, path)
			end
			if path ~= "Shared/BuildInfo" then
				table.insert(lines, ("%s=%s=%d"):format(path, item.ClassName, hash((item :: any).Source)))
			end
		end
	end
end
table.sort(lines)
local count, fingerprint = #lines, hash(table.concat(lines, "\n"))

local infoModule = (roots.Shared :: Instance):FindFirstChild("BuildInfo")
if not infoModule or not infoModule:IsA("ModuleScript") then
	return `MISMATCH: no Shared/BuildInfo; Studio has {count} scripts, fingerprint {fingerprint}`
end
-- Read from its text, not require: Studio's edit mode can hand back a cached older copy of a module
local text = (infoModule :: any).Source :: string
local info = {
	id = text:match('id = "([^"]*)"') or "?",
	count = tonumber(text:match("count = (%d+)")),
	fingerprint = tonumber(text:match("fingerprint = (%d+)")),
}
local problems: { string } = {}
if info.count ~= count then
	table.insert(problems, `{count} scripts, build has {info.count}`)
end
if info.fingerprint ~= fingerprint then
	table.insert(problems, `fingerprint {fingerprint}, build has {info.fingerprint}`)
end
if #disabled > 0 then
	table.insert(problems, `disabled: {table.concat(disabled, ", ")}`)
end
if #problems > 0 then
	return `MISMATCH with build {info.id}: {table.concat(problems, "; ")}`
end
return `MATCH: build {info.id}, {count} scripts, fingerprint {fingerprint}`
