--!strict
-- Run in Studio (MCP execute_luau, Edit data model, or the command bar). Prints one "Prefix/Path=Class=hash" line per
-- synced script, "STRAY <name>" for any script outside the three synced folders and "ODD <name> (<class>)" for
-- anything inside them that isn't a script or a folder, for tools/SyncCheck.luau and tools/StudioDiff.luau to compare
-- with disk. Read-only: it changes nothing in the place.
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
	Client = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
		and (game:GetService("StarterPlayer") :: any).StarterPlayerScripts:FindFirstChild("Client"),
	Shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared"),
}

local lines: { string } = {}
for prefix, root in roots do
	if not root then
		table.insert(lines, "STRAY missing synced folder " .. prefix)
		continue
	end
	for _, item in root:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			local parts: { string } = {}
			local at: Instance = item
			while at ~= root do
				table.insert(parts, 1, at.Name)
				at = at.Parent :: Instance
			end
			table.insert(
				lines,
				("%s/%s=%s=%d"):format(prefix, table.concat(parts, "/"), item.ClassName, hash((item :: any).Source))
			)
		elseif not item:IsA("Folder") then
			-- Not a script or a folder inside a synced folder: a deploy tool could delete it (tools/StudioDiff refuses)
			table.insert(lines, ("ODD %s (%s)"):format(item:GetFullName(), item.ClassName))
		end
	end
end

local function inRoots(item: Instance): boolean
	for _, root in roots do
		if root and item:IsDescendantOf(root) then
			return true
		end
	end
	return false
end
for _, service in
	{
		game:GetService("ServerScriptService"),
		game:GetService("ReplicatedStorage"),
		game:GetService("StarterPlayer"),
		game:GetService("ServerStorage"),
		game:GetService("ReplicatedFirst"),
		game:GetService("StarterGui"),
		workspace,
	} :: { Instance }
do
	for _, item in service:GetDescendants() do
		if item:IsA("LuaSourceContainer") and not inRoots(item) then
			table.insert(lines, "STRAY " .. item:GetFullName())
		end
	end
end

table.sort(lines)
return table.concat(lines, "\n")
