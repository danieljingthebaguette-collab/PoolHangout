--!strict
-- Builds the lodge's tables from Config, with src/Server/TableBuilder.luau, which the physics test mode also runs live
-- for its pocket sliders. Which tables, where and in which mode come from Shared/TableLayout (the built spots of
-- Config.Lodge). A table that's missing is made first: a Model with a Felt at its spot and its Mode, which sets its
-- seats; one standing somewhere else is moved to its spot, its Balls with it. tools/BuildArena.luau builds the room.
--
-- Not synced to Studio. Run it in Studio's command bar in edit mode, or have Claude run it through the MCP's
-- execute_luau. Save the place afterwards.
-- Undo: from the command bar the whole run is one undo step (Ctrl+Z), and a run that fails is undone at once, so it's
-- all or nothing. When something else already has a recording open (the MCP does), this script leaves that recording
-- alone: a failed run then removes the tables it made, puts back the Mode it changed, and TableBuilder puts the failed
-- table back as it was, at its old spot; tables rebuilt before the failure stay rebuilt.

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- Copies, so this run gets Config and the builder as they are on disk now, not ones Studio required before an edit
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):Clone()) :: any
local TableBuilder = require(ServerScriptService:WaitForChild("Server"):WaitForChild("TableBuilder"):Clone()) :: any

-- The layout itself is pure and reads its own Config; its numbers are the same file's as the copy above
local TableLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TableLayout")) :: any

-- Where each table's felt centre sits, and its Mode
local TABLES = {}
for _, slot in TableLayout.slots() do
	if slot.built then
		local position = Vector3.new(slot.x, Config.Lodge.FeltCentreY, slot.z)
		table.insert(TABLES, { name = slot.name, mode = slot.mode, position = position })
	end
end

-- Step 2b's table look (Theme.Table.Prototype) goes only on these tables until Daniel approves it; then every table
-- gets it and this goes. (The physics test mode's pocket sliders rebuild Table1 in today's look until then.)
local PROTOTYPE: { [string]: boolean } = { Table1 = true }

local tables = workspace:WaitForChild("Tables")
-- Ours only if it starts here; a recording someone else holds is never finished or cancelled by this script
local recording = ChangeHistoryService:TryBeginRecording("Rebuild tables")
local made: { Model } = {} -- tables this run created, removed again if it fails
local modeBefore: { [Model]: any } = {}
local movedFrom: { [Model]: Vector3 } = {} -- tables this run moved, and the felt's spot before, until each builds

-- Moves a table's felt to `position`, its runtime balls with it (the builder rebuilds everything else around the felt)
local function move(model: Model, position: Vector3)
	local felt = model:FindFirstChild("Felt") :: BasePart
	local offset = position - felt.Position
	felt.Position = position
	local balls = model:FindFirstChild("Balls")
	if balls then
		for _, ball in balls:GetChildren() do
			if ball:IsA("BasePart") then
				ball.CFrame += offset
			end
		end
	end
end

local ok, problem = pcall(function()
	for _, spec in TABLES do
		local tableModel = tables:FindFirstChild(spec.name) :: Model?
		if not tableModel then
			local model = Instance.new("Model")
			model.Name = spec.name
			local felt = Instance.new("Part")
			felt.Name = "Felt"
			felt.Anchored = true
			-- The builder keeps the felt's top where it is: 0.4 thick like Table1's, so both tops sit at the same height
			felt.Size = Vector3.new(Config.Table.Length, 0.4, Config.Table.Width)
			felt.Position = spec.position
			felt.Parent = model
			model.Parent = tables
			table.insert(made, model)
			tableModel = model
		end
		local built = tableModel :: Model
		if modeBefore[built] == nil then
			modeBefore[built] = built:GetAttribute("Mode") or false
		end
		built:SetAttribute("Mode", spec.mode)
		local felt = built:FindFirstChild("Felt") :: BasePart?
		if felt and (felt.Position - spec.position).Magnitude > 1e-3 then
			movedFrom[built] = felt.Position
			move(built, spec.position)
		end
		local count = TableBuilder.build(built, Config.Table, if PROTOTYPE[spec.name] then "prototype" else nil)
		modeBefore[built] = nil -- built: its new Mode stays
		movedFrom[built] = nil -- and so does its new spot
		print(`Rebuilt {spec.name} ({spec.mode}) with {count} parts.`)
	end
end)

if not ok then
	for _, model in made do
		pcall(function()
			model:Destroy()
		end)
	end
	for model, mode in modeBefore do
		if model.Parent then
			model:SetAttribute("Mode", if mode == false then nil else mode)
		end
	end
	for model, position in movedFrom do
		if model.Parent then
			pcall(move, model, position)
		end
	end
end
if recording then
	ChangeHistoryService:FinishRecording(
		recording,
		if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel
	)
elseif ok then
	print("Another recording was open, so this run isn't its own undo step.")
end
if not ok then
	error(`Table rebuild failed; nothing half-built was left: {problem}`, 0)
end
print("Save the place.")
