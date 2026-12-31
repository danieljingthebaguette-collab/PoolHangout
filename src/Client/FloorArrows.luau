--!strict
-- Chevrons on the floor leading to the nearest open table, on this screen only, for a player who has been away from
-- every table for Theme.FloorArrows.AfterSeconds. They march slowly from the player's feet toward the table, in the
-- mint of its mode or the 2v2 blue like its sign, and go the moment the player joins one, opens the top-down view, or
-- gets close enough to see its prompt. OpenTable chooses the table and works out the places.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Intro = require(script.Parent.Intro)
local OpenTable = require(script.Parent.OpenTable)
local Settings = require(script.Parent.Settings)

local FloorArrows = {}

local look = Theme.FloorArrows

-- Its two arms, and what they were last given, so only what changes is set
type Chevron = { arms: { Part }, shown: boolean, color: Color3?, transparency: number }

local folder: Folder? = nil
local chevrons: { Chevron } = {}
local atTable, inView = false, false
-- When this player was last at a table (or still in the opening)
local awaySince = os.clock()
-- The table they lead to now, and when to choose again
local target: { number: number, x: number, z: number, color: Color3 }? = nil
local nextPick = 0
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

-- The height the player stands at now, where the looks for the floor start
local rayFrom = 0
local floors = OpenTable.floors(
	look.FloorCell,
	look.FloorSeconds,
	look.LevelSlack,
	function(x: number, z: number): number?
		local hit = workspace:Raycast(Vector3.new(x, rayFrom, z), Vector3.new(0, -look.Reach, 0), rayParams)
		return if hit then hit.Position.Y else nil
	end
)

local function newChevron(): Chevron
	local arms = {}
	for i = 1, 2 do
		local arm = Instance.new("Part")
		arm.Name = "Chevron"
		arm.Anchored = true
		arm.CanCollide = false
		arm.CanTouch = false
		arm.CanQuery = false
		arm.CastShadow = false
		arm.Material = Enum.Material.SmoothPlastic
		arm.Size = Vector3.new(look.Width, look.Thickness, look.Length)
		arms[i] = arm
	end
	return { arms = arms, shown = false, color = nil, transparency = -1 }
end

local function hideFrom(first: number)
	for i = first, #chevrons do
		local chevron = chevrons[i]
		if chevron.shown then
			chevron.shown = false
			for _, arm in chevron.arms do
				arm.Parent = nil
			end
		end
	end
end

-- The table to lead to from here, from the display-only attributes TableService keeps on each
local function choose(from: Vector3)
	local tables = workspace:FindFirstChild("Tables")
	local infos: { OpenTable.TableInfo } = {}
	local colors: { [number]: Color3 } = {}
	for _, model in (if tables then tables:GetChildren() else {}) do
		local felt = model:FindFirstChild("Felt")
		local number = tonumber(string.match(model.Name, "%d+"))
		if not (number and felt and felt:IsA("BasePart")) then
			continue
		end
		local mode = if model:GetAttribute("Mode") == "2v2" then "2v2" else "1v1"
		colors[number] = look.Colors[mode]
		table.insert(infos, {
			number = number,
			status = tostring(model:GetAttribute("Status") or "open"),
			joined = tonumber(model:GetAttribute("Joined")) or 0,
			seats = tonumber(model:GetAttribute("Seats")) or (if mode == "2v2" then 4 else 2),
			x = felt.Position.X,
			z = felt.Position.Z,
		})
	end
	local best = OpenTable.nearest(infos, from.X, from.Z, if target then target.number else nil, look.KeepMargin)
	target = if best then { number = best.number, x = best.x, z = best.z, color = colors[best.number] } else nil
end

local function update()
	local now = os.clock()
	if atTable or Intro.active() then
		awaySince = now
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if inView or now - awaySince < look.AfterSeconds or not (root and root:IsA("BasePart")) then
		target = nil
		nextPick = 0
		hideFrom(1)
		return
	end
	local from = root.Position
	if now >= nextPick then
		nextPick = now + look.PickSeconds
		choose(from)
		-- What the arrows may lie on: the floor, and the tables, so one over a table is left out
		local solid: { Instance } = {}
		for _, name in { "Lodge", "Rooftop", "Baseplate", "Tables" } do
			local item = workspace:FindFirstChild(name)
			if item then
				table.insert(solid, item)
			end
		end
		rayParams.FilterDescendantsInstances = solid
	end
	local to = target
	if not to then
		hideFrom(1)
		return
	end
	local march = if Settings.get().shotCamera == "reduced" then 0.5 else now / look.MarchSeconds % 1
	local ahead = Vector3.new(to.x - from.X, 0, to.z - from.Z)
	local used = 0
	rayFrom = from.Y
	for _, spot in OpenTable.path(from.X, from.Z, to.x, to.z, march, look) do
		local floor = floors.at(spot.x, spot.z, from.Y, now)
		-- Left out over a table, a sofa or a step: anything much higher or lower than the floor underfoot
		if not floor or math.abs(from.Y - look.RootHeight - floor) > look.LevelSlack then
			continue
		end
		used += 1
		local chevron = chevrons[used] or newChevron()
		chevrons[used] = chevron
		local tip = Vector3.new(spot.x, floor + look.Lift, spot.z)
		local facing = CFrame.lookAt(tip, tip + ahead)
		local transparency = 1 - (1 - look.Transparency) * spot.shown
		for i, arm in chevron.arms do
			-- Each arm runs back and out from the tip, the second a hair higher so they never share a face
			local turn = if i == 1 then 45 else -45
			arm.CFrame = facing
				* CFrame.new(0, (i - 1) * look.Lift / 4, 0)
				* CFrame.Angles(0, math.rad(turn), 0)
				* CFrame.new(0, 0, look.Length / 2)
			if chevron.color ~= to.color then
				arm.Color = to.color
			end
			if chevron.transparency ~= transparency then
				arm.Transparency = transparency
			end
			if not chevron.shown then
				arm.Parent = folder
			end
		end
		chevron.color, chevron.transparency, chevron.shown = to.color, transparency, true
	end
	hideFrom(used + 1)
end

-- Hud calls these: joining or leaving a table, and the top-down view opening or closing
function FloorArrows.setAtTable(at: boolean)
	atTable = at
end

function FloorArrows.setHidden(hidden: boolean)
	inView = hidden
end

function FloorArrows.start()
	local made = Instance.new("Folder")
	made.Name = "FloorArrows"
	made.Parent = workspace
	folder = made
	awaySince = os.clock()
	RunService.RenderStepped:Connect(update)
end

return FloorArrows
