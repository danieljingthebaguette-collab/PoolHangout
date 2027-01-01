--!strict
-- A flat ring on the floor round the feet of everyone playing at a table, in their side's color (side A red, side B
-- blue), on every screen, so Red and Blue read in 3D across the room as they do on the top bar. From each table's turn
-- messages: rings while its game is on, none once it ends. A ring follows its character and hides while that
-- character stands over a table (the shot pose), so it never lands on the felt.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Seat = require(ReplicatedStorage.Shared.Seat)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Effects = require(script.Parent.Effects)

local FeetRings = {}

type Ring = { part: Part, seat: Seat.Seat }

-- Each table's rings, by who sits there
local rings: { [Model]: { [Seat.Seat]: Ring } } = {}
local folder: Folder? = nil
-- True while this screen is in the top-down view (the Reduced shot camera included): the rings are for 3D, and from
-- above an arc under the top bar read as a glitch (U31)
local hidden = false
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local function newRing(color: Color3): Part
	local look = Theme.Effects
	local part = Instance.new("Part")
	part.Name = "FeetRing"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	local inside = look.FeetRingDiameter - 2 * look.FeetRingThickness
	part.Size = Vector3.new(inside, 0.001, inside)
	Effects.ringOn(part, look.FeetRingPixels, look.FeetRingThickness * look.FeetRingPixels, look.FeetRingTransparency)
	part.Parent = folder
	return part
end

local function clearTable(tableModel: Model)
	local byPlayer = rings[tableModel]
	if not byPlayer then
		return
	end
	for _, ring in byPlayer do
		ring.part:Destroy()
	end
	rings[tableModel] = nil
end

-- What the rays may land on: the lodge's floor and the tables, so a ring sits on the floor and a character over a table
-- is found standing over it
local function refreshRayTargets()
	local targets: { Instance } = {}
	for _, name in { "Lodge", "Rooftop", "Tables" } do
		local item = workspace:FindFirstChild(name)
		if item then
			table.insert(targets, item)
		end
	end
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate then
		table.insert(targets, baseplate)
	end
	rayParams.FilterDescendantsInstances = targets
end

local function place()
	local tables = workspace:FindFirstChild("Tables")
	for _, byPlayer in rings do
		for _, ring in byPlayer do
			local character = Seat.character(ring.seat)
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local hit = if root and root:IsA("BasePart")
				then workspace:Raycast(root.Position, Vector3.new(0, -Theme.Effects.FeetRingReach, 0), rayParams)
				else nil
			local onTable = hit ~= nil and tables ~= nil and hit.Instance:IsDescendantOf(tables)
			if hit and not onTable and not hidden then
				ring.part.CFrame = CFrame.new(hit.Position + Vector3.new(0, Theme.Effects.FeetRingLift, 0))
				ring.part.Parent = folder
			else
				ring.part.Parent = nil
			end
		end
	end
end

function FeetRings.setHidden(inView: boolean)
	hidden = inView
end

function FeetRings.start()
	local made = Instance.new("Folder")
	made.Name = "FeetRings"
	made.Parent = workspace
	folder = made
	refreshRayTargets()
	workspace.ChildAdded:Connect(refreshRayTargets)
	Remotes.TurnStarted.OnClientEvent:Connect(
		function(
			model: Model?,
			shooter: Instance?,
			_: boolean?,
			seats: { Seat.Seat | false }?,
			_onEight: boolean?,
			_groups: any,
			_down: any,
			_clockEndsAt: number?,
			waitingUntil: number?
		)
			if not model then
				return
			end
			if not (seats and (shooter or waitingUntil)) then
				clearTable(model)
				return
			end
			local byPlayer: { [Seat.Seat]: Ring } = rings[model] or {}
			rings[model] = byPlayer
			local wanted: { [Seat.Seat]: Color3 } = {}
			for index, occupant in seats :: { Seat.Seat | false } do
				if occupant ~= false then
					-- Seats alternate sides: odd seats are side A (Red), even side B (Blue)
					wanted[occupant :: Seat.Seat] = if index % 2 == 1
						then Theme.Kit.Colors.Red
						else Theme.Kit.Colors.Blue
				end
			end
			for occupant, ring in byPlayer do
				if not wanted[occupant] or ring.part.Color ~= wanted[occupant] then
					ring.part:Destroy()
					byPlayer[occupant] = nil
				end
			end
			for occupant, color in wanted do
				if not byPlayer[occupant] then
					byPlayer[occupant] = { part = newRing(color), seat = occupant }
				end
			end
		end
	)
	RunService.RenderStepped:Connect(place)
end

return FeetRings
