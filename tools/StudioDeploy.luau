--!strict
-- Run in Studio (MCP execute_luau, Edit data model) while tools/ServeSrc serves src/ on localhost. Brings Studio's
-- three synced folders up to disk: creates missing folders and scripts, rewrites scripts whose source differs, and
-- checks each one after writing. With DRY_RUN it only reports. It never deletes: scripts in Studio but not on disk, a
-- wrong class or a duplicate name are reported for a person to decide. Needs "localhost" in the Assistant's HTTP
-- allowlist (Start Page > Background agents > Permissions). Follow it with tools/SyncStudio + SyncCheck.
local DRY_RUN = false
local http = game:GetService("HttpService")
local function hash(source: string): number
	local s = source:gsub("\r", ""):gsub("\n+$", "")
	local x = 0
	for i = 1, #s do
		x = (x * 31 + s:byte(i)) % 1000000007
	end
	return x
end
local roots: { [string]: Instance } = {
	Server = game:GetService("ServerScriptService"):FindFirstChild("Server") :: Instance,
	Client = (game:GetService("StarterPlayer") :: any).StarterPlayerScripts:FindFirstChild("Client"),
	Shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared") :: Instance,
}
local list = http:JSONDecode(http:GetAsync("http://localhost/manifest"))
local want: { [string]: boolean } = {}
local created, updated, same, problems = 0, 0, 0, {}
for _, e in list do
	want[e.path] = true
	local parts = string.split(e.path, "/")
	if #parts == 1 then
		continue
	end
	local parent: Instance? = roots[parts[1]]
	for i = 2, #parts - 1 do
		parent = parent and parent:FindFirstChild(parts[i])
	end
	local name = parts[#parts]
	if not parent then
		table.insert(problems, "no parent for " .. e.path)
		continue
	end
	local matches = {}
	for _, child in parent:GetChildren() do
		if child.Name == name then
			table.insert(matches, child)
		end
	end
	if #matches > 1 then
		table.insert(problems, "duplicate " .. e.path)
		continue
	end
	local inst: Instance? = matches[1]
	if inst and inst.ClassName ~= e.class then
		table.insert(problems, ("wrong class %s: %s, disk %s"):format(e.path, inst.ClassName, e.class))
		continue
	end
	if e.class == "Folder" then
		if not inst then
			created += 1
			if not DRY_RUN then
				local folder = Instance.new("Folder")
				folder.Name = name
				folder.Parent = parent
			end
		end
		continue
	end
	local source = http:GetAsync("http://localhost/file?path=" .. http:UrlEncode(e.path))
	if not inst then
		created += 1
		if not DRY_RUN then
			local script = Instance.new(e.class) :: any
			script.Name = name
			script.Source = source
			script.Parent = parent
			inst = script
		end
	elseif hash((inst :: any).Source) ~= hash(source) then
		updated += 1
		if not DRY_RUN then
			(inst :: any).Source = source
		end
	else
		same += 1
	end
	if not DRY_RUN and inst and hash((inst :: any).Source) ~= hash(source) then
		table.insert(problems, "still differs " .. e.path)
	end
	task.wait()
end
for prefix, root in roots do
	for _, item in root:GetDescendants() do
		local parts, at = {}, item
		while at ~= root do
			table.insert(parts, 1, at.Name)
			at = at.Parent :: Instance
		end
		local path = prefix .. "/" .. table.concat(parts, "/")
		if not want[path] then
			table.insert(problems, "in Studio, not on disk: " .. path)
		end
	end
end
return ("%screated %d, updated %d, unchanged %d, problems %d\n%s"):format(
	if DRY_RUN then "DRY RUN: would have " else "",
	created,
	updated,
	same,
	#problems,
	table.concat(problems, "\n")
)
