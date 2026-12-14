--!strict
-- Falling snow on this screen (the Christmas season, Client/Season): three layers of flakes round the camera, so
-- the snow has depth wherever you look. Each layer is a ParticleEmitter on an invisible part that follows the
-- camera; the flakes it lets go stay where they are in the world, so they drift past as you move. Near flakes fill a
-- box round you; mid and far ones start on the faces of bigger boxes, so they're always some way off (Theme.Winter.
-- Snowfall). A gust now and then lifts snow off the deck's west railing. Fewer flakes at lower graphics levels.
-- While a table's view is on (`setTableView`), all snowfall stops and clears, so nothing speckles the felt.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserSettings_ = UserSettings()

local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)

local Snowfall = {}

type Layer = {
	part: Part,
	emitter: ParticleEmitter,
	lift: number,
	rate: number,
}

local folder: Folder? = nil
local layers: { [string]: Layer } = {}
local connections: { RBXScriptConnection } = {}
local tableView = false

-- The graphics level's share of the flakes
local function qualityScale(): number
	local scale = Theme.Winter.Snowfall.QualityScale
	local ok, level = pcall(function()
		return (UserSettings_:GetService("UserGameSettings") :: any).SavedQualityLevel.Value :: number
	end)
	if not ok or level == 0 then
		return scale[3] -- Automatic: Roblox thins particles itself as it drops quality
	end
	if level <= 3 then
		return scale[1]
	elseif level <= 6 then
		return scale[2]
	end
	return scale[3]
end

local function applyRates()
	local scale = qualityScale()
	for _, layer in layers do
		-- Over the table no snow falls at all, and what was falling goes: a flake seen from above is the size of a
		-- ball and reads as dust on the felt (the art director, 2026-12-13)
		layer.emitter.Rate = if tableView then 0 else layer.rate * scale
		if tableView then
			layer.emitter:Clear()
		end
	end
end

local function makeLayer(parent: Instance, name: string, spec: any): Layer
	local look = Theme.Winter.Snowfall
	local part = Instance.new("Part")
	part.Name = "Snow" .. name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = spec.Box
	part.Parent = parent
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = look.Texture
	emitter.Color = ColorSequence.new(look.Color)
	emitter.LightInfluence = look.LightInfluence
	emitter.LightEmission = look.LightEmission
	emitter.Brightness = look.Brightness
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = if spec.Surface
		then Enum.ParticleEmitterShapeStyle.Surface
		else Enum.ParticleEmitterShapeStyle.Volume
	emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.SpreadAngle = Vector2.new(spec.Spread, spec.Spread)
	emitter.Speed = NumberRange.new(spec.Speed[1], spec.Speed[2])
	emitter.Lifetime = NumberRange.new(spec.Life[1], spec.Life[2])
	emitter.Acceleration = look.Wind
	emitter.Drag = look.Drag
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-40, 40)
	local small, big = spec.Size[1], spec.Size[2]
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, (small + big) / 2, (big - small) / 2),
		NumberSequenceKeypoint.new(1, (small + big) / 2, (big - small) / 2),
	})
	-- Each flake fades in and out, so none pops into view
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, 0.15, 0.1),
		NumberSequenceKeypoint.new(0.85, 0.2, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Orientation = Enum.ParticleOrientation.FacingCamera
	emitter.LockedToPart = false
	emitter.Parent = part
	return { part = part, emitter = emitter, lift = spec.Lift, rate = spec.Rate }
end

-- Starts the snow. Safe to call more than once
function Snowfall.start()
	if folder then
		return
	end
	local look = Theme.Winter.Snowfall
	local made = Instance.new("Folder")
	made.Name = "Snowfall"
	made.Parent = workspace
	folder = made
	for _, name in { "Near", "Mid", "Far" } do
		layers[name] = makeLayer(made, name, (look :: any)[name])
	end
	applyRates()
	table.insert(
		connections,
		RunService.RenderStepped:Connect(function()
			local camera = workspace.CurrentCamera
			if not camera then
				return
			end
			local at = camera.CFrame.Position
			for _, layer in layers do
				layer.part.CFrame = CFrame.new(at + Vector3.new(0, layer.lift, 0))
			end
		end)
	)
	-- Gusts off the west railing: a thin sheet of snow lifted over the edge now and then
	if workspace:FindFirstChild("Rooftop") then
		local deck = CityLayout.deck()
		local edge = Instance.new("Part")
		edge.Name = "SnowGust"
		edge.Anchored = true
		edge.CanCollide = false
		edge.CanQuery = false
		edge.CanTouch = false
		edge.Transparency = 1
		edge.Size = Vector3.new(1, 1, deck.maxZ - deck.minZ - 8)
		edge.CFrame = CFrame.new(deck.minX + 1.5, Config.Lodge.FloorTop + 0.5, (deck.minZ + deck.maxZ) / 2)
		edge.Parent = made
		local gust = Instance.new("ParticleEmitter")
		gust.Texture = look.Texture
		gust.Color = ColorSequence.new(look.Color)
		gust.LightInfluence = look.LightInfluence
		gust.Shape = Enum.ParticleEmitterShape.Box
		gust.EmissionDirection = Enum.NormalId.Left
		gust.SpreadAngle = Vector2.new(20, 35)
		gust.Speed = NumberRange.new(5, 9)
		gust.Lifetime = NumberRange.new(2.5, 4)
		gust.Acceleration = Vector3.new(-2, 0.8, 0)
		gust.Drag = 0.6
		gust.Size = NumberSequence.new(0.18, 0.08)
		gust.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		})
		gust.Rate = 0
		gust.Parent = edge
		local mine = made
		task.spawn(function()
			local rng = Random.new()
			while folder == mine do
				task.wait(rng:NextNumber(5, 11))
				if folder ~= mine then
					break
				end
				gust:Emit(math.floor(look.EdgeRate * rng:NextNumber(2, 4) * qualityScale()))
			end
		end)
	end
	-- The graphics level can change at any time
	local ok, gameSettings = pcall(function()
		return UserSettings_:GetService("UserGameSettings")
	end)
	if ok and gameSettings then
		table.insert(
			connections,
			(gameSettings :: any):GetPropertyChangedSignal("SavedQualityLevel"):Connect(applyRates)
		)
	end
end

-- While a table's view is on, no snow falls
function Snowfall.setTableView(on: boolean)
	tableView = on
	applyRates()
end

-- Stops the snow and takes every part and emitter away
function Snowfall.stop()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	table.clear(layers)
	if folder then
		folder:Destroy()
		folder = nil
	end
end

return Snowfall
