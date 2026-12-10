--!strict
-- Your balls, on your screen only: a thin soft-green ring flat on the felt round each ball your side is trying to sink,
-- your group's once you have one, then the 8 once it's cleared (EightBall.isYours). Nothing on an open table, for the
-- cue ball, or for anyone not playing. Each ring follows its ball, hides as it drops, and all of them go when the game
-- ends or you leave. Hud decides which balls from each turn's message; this only draws them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TableSpace = require(ReplicatedStorage.Shared.TableSpace)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Effects = require(script.Parent.Effects)

-- Canvas pixels a ball radius, so the line stays sharp from any view
local PIXELS = 50
-- A ball whose center is lower than this many radii above the felt is dropping into a pocket
local SINKING = 0.99

local OwnBalls = {}

type Ring = { part: Part, connections: { RBXScriptConnection } }

-- The rings showing now, by ball part, and the table they're on
local rings: { [BasePart]: Ring } = {}
local shownTable: Model? = nil

local function remove(ball: BasePart)
	local ring = rings[ball]
	if ring then
		for _, connection in ring.connections do
			connection:Disconnect()
		end
		ring.part:Destroy()
		rings[ball] = nil
	end
end

local function add(felt: BasePart, ball: BasePart)
	local look = Theme.Effects
	local r = ball.Size.X / 2
	local line = look.OwnRingThickness * r
	-- The part is the ring's inside, since the stroke draws outside it
	local inside = look.OwnRingDiameter * r - 2 * line
	local part = Instance.new("Part")
	part.Name = ball.Name .. "Yours"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Theme.Colors.OwnRing
	part.Size = Vector3.new(inside, 0.001, inside)
	local stroke = Effects.ringOn(part, PIXELS / r, look.OwnRingThickness * PIXELS, look.OwnRingTransparency)
	local function follow()
		local x, y = TableSpace.toTable(felt, ball.Position)
		part.CFrame = TableSpace.toWorld(felt, x, y, look.OwnRingHeight * r)
		local height = felt.CFrame:PointToObjectSpace(ball.Position).Y - felt.Size.Y / 2
		stroke.Enabled = ball.Transparency ~= 1 and height >= r * SINKING
	end
	follow()
	part.Parent = felt
	rings[ball] = {
		part = part,
		connections = {
			ball:GetPropertyChangedSignal("CFrame"):Connect(follow),
			ball:GetPropertyChangedSignal("Transparency"):Connect(follow),
			ball.Destroying:Connect(function()
				remove(ball)
			end),
		},
	}
end

-- Rings round exactly these balls (ids) on `tableModel`, and no others anywhere
function OwnBalls.show(tableModel: Model, ids: { [number]: boolean })
	local felt = tableModel:FindFirstChild("Felt")
	local folder = tableModel:FindFirstChild("Balls")
	if shownTable ~= tableModel then
		OwnBalls.clear()
	end
	if not (felt and felt:IsA("BasePart") and folder) then
		return
	end
	shownTable = tableModel
	local wanted: { [BasePart]: boolean } = {}
	for id in ids do
		local ball = folder:FindFirstChild(`Ball{id}`)
		if ball and ball:IsA("BasePart") then
			wanted[ball] = true
			if not rings[ball] then
				add(felt, ball)
			end
		end
	end
	for ball in rings do
		if not wanted[ball] then
			remove(ball)
		end
	end
end

-- No rings anywhere: the game ended, you left, or you're only watching
function OwnBalls.clear()
	for ball in rings do
		remove(ball)
	end
	shownTable = nil
end

return OwnBalls
