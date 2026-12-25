--!strict
-- The Studio half of the deploy preflight (docs/ARCHITECTURE.md "Deploy preflight"). Run in Studio (MCP execute_luau,
-- Edit data model) after tools/Preflight.sh, before a playtest that counts, a commit or a cloud save. Read-only.
-- Checks the scripts against the build they claim (Shared/BuildInfo's count and fingerprint, which tools/Stamp.sh
-- takes from disk), disabled, duplicated, misplaced and stray scripts, and the place content the game needs. Compare
-- its fingerprint with the one tools/Preflight.sh prints: equal means Studio runs exactly what's on disk.
local function hash(source: string): number
	local s = source:gsub("\r", ""):gsub("\n+$", "")
	local x = 0
	for i = 1, #s do
		x = (x * 31 + s:byte(i)) % 1000000007
	end
	return x
end
local fails: { string } = {}
local function fail(text: string)
	table.insert(fails, text)
end
local roots: { [string]: Instance? } = {
	Server = game:GetService("ServerScriptService"):FindFirstChild("Server"),
	Client = (game:GetService("StarterPlayer") :: any).StarterPlayerScripts:FindFirstChild("Client"),
	Shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared"),
}
local lines: { string } = {}
local claimedCount, claimedFingerprint, id
for prefix, root in roots do
	if not root then
		fail("missing synced folder " .. prefix)
		continue
	end
	for _, item in root:GetDescendants() do
		local seen: { [string]: boolean } = {}
		for _, child in item:GetChildren() do
			if seen[child.Name] then
				fail("duplicate name " .. child:GetFullName())
			end
			seen[child.Name] = true
		end
		if item:IsA("LuaSourceContainer") then
			local parts, at = {}, item
			while at ~= root do
				table.insert(parts, 1, at.Name)
				at = at.Parent :: Instance
			end
			local path = prefix .. "/" .. table.concat(parts, "/")
			if item:IsA("BaseScript") and not item.Enabled then
				fail("disabled " .. path)
			end
			if item:IsA("Script") and not item:IsA("LocalScript") and prefix ~= "Server" then
				fail("server Script outside Server: " .. path)
			end
			local source = (item :: any).Source :: string
			if path == "Shared/BuildInfo" then
				claimedCount = tonumber(source:match("count = (%d+)"))
				claimedFingerprint = tonumber(source:match("fingerprint = (%d+)"))
				id = source:match('id = "([^"]+)"')
			else
				table.insert(lines, ("%s=%s=%d"):format(path, item.ClassName, hash(source)))
			end
		end
	end
end
table.sort(lines)
local fingerprint = hash(table.concat(lines, "\n"))
if not id then
	fail("no Shared/BuildInfo: a stale copy from before 2026-12-21, or never stamped")
elseif claimedCount ~= #lines or claimedFingerprint ~= fingerprint then
	fail(
		("scripts don't match their BuildInfo (%d/%d scripts, fingerprint %d, stamped %s): stale or mixed copy"):format(
			#lines,
			claimedCount or -1,
			fingerprint,
			tostring(claimedFingerprint)
		)
	)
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
			fail("stray script " .. item:GetFullName())
		end
	end
end
-- Place content the game needs (parts and models only live in the place file, not in git)
local tables = workspace:FindFirstChild("Tables")
local built = 12 -- Config.Lodge.Built
if not tables then
	fail("workspace.Tables missing")
else
	local count = 0
	for _, t in tables:GetChildren() do
		count += 1
		if not t:FindFirstChild("Felt") or not t:FindFirstChild("Seats") or not t:GetAttribute("Mode") then
			fail(t.Name .. " is missing Felt, Seats or its Mode")
		end
	end
	if count ~= built then
		fail(("%d tables, expected %d"):format(count, built))
	end
end
local rooftop = workspace:FindFirstChild("Rooftop")
if not rooftop or #rooftop:GetDescendants() < 900 then
	fail("workspace.Rooftop missing or incomplete")
end
if not workspace:FindFirstChildWhichIsA("SpawnLocation") then
	fail("no SpawnLocation")
end
-- Lighting.Technology (Future) can't be read from here: check it by eye in Properties
local head = ("build %s: %d scripts, fingerprint %d"):format(tostring(id), #lines, fingerprint)
if #fails == 0 then
	return "PREFLIGHT (Studio) PASS, " .. head
end
return ("!!!!!!!! PREFLIGHT (Studio) FAIL: %d problem(s) !!!!!!!!\n%s\n%s\nDo not playtest for a commit or save this place."):format(
	#fails,
	head,
	table.concat(fails, "\n")
)
