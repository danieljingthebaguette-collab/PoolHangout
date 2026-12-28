--!strict
-- The premium environment on this screen (Config.Environment.Look, Theme.Premium; 2026-12-27, waiting on Daniel's OK):
-- textured materials and warmer colours on the deck, the court, the furniture and the tables, turned legs, aprons and
-- contact shadows on every table, a shadowed light over each table, the planters' trees and bushes rebuilt as leaf
-- clusters (Client/PremiumProps), slimmer railing posts and a frosted canopy light at the lobby. Like the Christmas
-- dressing (Client/Season), the place itself never changes: every part restyled here remembers what it was, everything
-- added lives in Workspace.PremiumLook on this screen only, and "Standard" puts the place back exactly as stored.
--
-- Looks only. Nothing here changes the felt's size or place, the cushions' faces, the pockets' openings, a ball or a
-- seat: the physics never reads a model (docs/MODELS.md), and every part added is anchored with no collision, query
-- or touch. The table lights' housings hide in the top-down view and the shot camera (Client/TopDownView), so nothing
-- hangs between the camera and the felt.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local PremiumProps = require(script.Parent.PremiumProps)

local PremiumLook = {}

local look = Theme.Premium
local tableLook = look.Table

type Saved = { [string]: any }

local active = false
local started = false
-- Each restyled part's properties before, to put back
local saved: { [Instance]: Saved } = {}
local connections: { RBXScriptConnection } = {}
-- Effects added inside the place's own parts (a fire table's fire), to take away again
local effects: { Instance } = {}
local folder: Folder? = nil
-- The folder being filled while the look is on (set before the first part is dressed)
local building: Folder? = nil
-- The place's parts that have their premium stand-ins already, and the foliage built, for the season's snow
local dressed: { [string]: boolean } = {}
local foliage: { { Part } } = {}
local seasonSnow: Folder? = nil

-- The look this screen should wear
function PremiumLook.wanted(): boolean
	local chosen = workspace:GetAttribute("Environment")
	if chosen == "Premium" or chosen == "Standard" then
		return chosen == "Premium"
	end
	return Config.Environment.Look == "Premium"
end

function PremiumLook.isOn(): boolean
	return active
end

-- The parts that hang over the tables, for the top-down view to hide (nil while the look is off)
function PremiumLook.overhead(): Instance?
	return if folder then folder:FindFirstChild("Overhead") else nil
end

-- The light to lay over a season's (Client/Season remembers and puts it back): target name → properties
function PremiumLook.light(season: string): { [string]: { [string]: any } }?
	if not PremiumLook.wanted() then
		return nil
	end
	return (look.Light :: any)[season]
end

-- Restyling --------------------------------------------------------------------------------------------------------

local function remember(part: Instance, keys: { string })
	local before = saved[part]
	if not before then
		before = {}
		saved[part] = before
	end
	for _, key in keys do
		if before[key] == nil then
			before[key] = (part :: any)[key]
		end
	end
end

-- A material and a colour (or one of several, picked by the part's place so neighbours differ)
local function paint(part: BasePart, rule: { [string]: any })
	local keys = { "Material", "Color" }
	if part:IsA("UnionOperation") then
		table.insert(keys, "UsePartColor")
	end
	remember(part, keys)
	if rule.Material then
		part.Material = rule.Material
	end
	local color = rule.Color
	if rule.Colors then
		local at = part.Position
		local pick = math.floor(math.abs(at.X * 7.31 + at.Z * 3.17)) % #rule.Colors
		color = rule.Colors[1 + pick]
	end
	if color then
		part.Color = color
		if part:IsA("UnionOperation") then
			part.UsePartColor = true
		end
	end
	if rule.Transparency then
		remember(part, { "Transparency" })
		part.Transparency = rule.Transparency
	end
	if rule.Width then
		-- Slimmer, about the same middle: the deck's posts (their guard stays where it was)
		remember(part, { "Size" })
		part.Size = Vector3.new(rule.Width, part.Size.Y, rule.Width)
	end
	if rule.Reflectance then
		remember(part, { "Reflectance" })
		part.Reflectance = rule.Reflectance
	end
	if rule.Light and not part:FindFirstChild("PremiumLight") then
		local light = Instance.new("SurfaceLight")
		light.Name = "PremiumLight"
		for key, value in rule.Light do
			(light :: any)[key] = value
		end
		light.Parent = part
		table.insert(effects, light)
	end
	if rule.Fire and not part:FindFirstChild("PremiumFire") then
		local fire = Instance.new("Fire")
		fire.Name = "PremiumFire"
		for key, value in rule.Fire do
			(fire :: any)[key] = value
		end
		fire.Parent = part
		table.insert(effects, fire)
	end
end

local function hide(part: BasePart)
	remember(part, { "Transparency" })
	part.Transparency = 1
end

-- One part of a table, by its name
local function restyleTablePart(part: Instance)
	if not part:IsA("BasePart") or part.Parent == nil or not (part.Parent :: Instance):IsA("Model") then
		return
	end
	local name = part.Name
	if name == "Felt" then
		paint(part, tableLook.Felt)
	elseif name == "Cushion" then
		paint(part, tableLook.Cushion)
	elseif name == "Rail" then
		paint(part, tableLook.Rail)
	elseif name == "Plank" then
		paint(part, { Material = tableLook.Rail.Material, Colors = tableLook.Planks })
	elseif name == "Body" or name == "ApronTrim" then
		paint(part, tableLook.Body)
	elseif name == "CornerPlate" then
		paint(part, tableLook.Corner)
	elseif name == "SidePocket" then
		paint(part, { Color = tableLook.SidePocket })
	elseif name == "Diamond" then
		paint(part, { Color = tableLook.Diamond })
		remember(part, { "Size", "CFrame" })
		-- Thinner, with its foot where it was (sizing keeps the centre, so lower it by half the difference)
		local drop = (part.Size.Y - tableLook.DiamondThickness) / 2
		part.Size = Vector3.new(tableLook.DiamondSize, tableLook.DiamondThickness, tableLook.DiamondSize)
		part.CFrame = part.CFrame * CFrame.new(0, -drop, 0)
	elseif name == "Leg" or name == "LegFoot" or name == "FloorShadow" then
		-- Turned legs and soft shadows stand in for them; the legs keep colliding
		hide(part)
	end
end

-- The planters' greenery: each faceted leaf block gives way to rounded foliage, the trunk gets a root flare and
-- branches out to its canopy, and the box a coping. Built into the folder this look is filling
local FOLIAGE: { [string]: boolean } = { Bush = true, BushTop = true, Canopy = true }
local function dressGreen(part: BasePart)
	local into = building
	if not into then
		return
	end
	-- A part that streams out and back in comes back as stored: hide it again, but build its stand-in only once (by
	-- name and place, since streaming can hand back a new instance)
	if FOLIAGE[part.Name] then
		hide(part)
	end
	local key = part.Name .. tostring(part.Position)
	if dressed[key] then
		return
	end
	dressed[key] = true
	local planter = part.Parent :: Instance
	local group: Instance = into:FindFirstChild("Green") or Instance.new("Folder")
	group.Name = "Green"
	group.Parent = into
	if FOLIAGE[part.Name] then
		-- The builder's lighter clumps: bush tops, and a canopy's upper clumps
		local light = part.Name == "BushTop" or (part.Name == "Canopy" and part.Position.Y > look.Props.Leaf.UpperCanopy)
		local balls = PremiumProps.foliage(group, part.Position, part.Size, PremiumProps.seedAt(part.Position), light)
		table.insert(foliage, balls)
	elseif part.Name == "Trunk" then
		local bark = look.Props.Bark
		local length = part.Size.X
		local bottom = part.Position - Vector3.new(0, length / 2, 0)
		local top = part.Position + Vector3.new(0, length / 2, 0)
		local flare = PremiumProps.rod(group, "Trunk", bottom, bottom + Vector3.new(0, 0.5, 0),
			part.Size.Y * bark.Flare, bark.Color, bark.Material)
		flare.CastShadow = true
		local clumps: { Vector3 } = {}
		for _, other in planter:GetChildren() do
			if other.Name == "Canopy" and other:IsA("BasePart") then
				table.insert(clumps, other.Position)
			end
		end
		PremiumProps.branches(group, top, clumps, PremiumProps.seedAt(top))
	elseif part.Name == "Box" then
		local planterLook = look.Props.Planter
		local over = planterLook.CopingOver * 2
		-- A frame round the box's top, open over the soil: four strips
		local soil = planter:FindFirstChild("Soil")
		local innerX = if soil and soil:IsA("BasePart") then soil.Size.X else part.Size.X - 0.6
		local innerZ = if soil and soil:IsA("BasePart") then soil.Size.Z else part.Size.Z - 0.6
		local outerX, outerZ = part.Size.X + over, part.Size.Z + over
		local y = part.Size.Y / 2 + planterLook.CopingHeight / 2
		local stripX, stripZ = (outerX - innerX) / 2, (outerZ - innerZ) / 2
		for _, side in { -1, 1 } do
			local alongX = PremiumProps.part(group, "Coping",
				part.CFrame * CFrame.new(0, y, side * (innerZ / 2 + stripZ / 2)),
				Vector3.new(outerX, planterLook.CopingHeight, stripZ), planterLook.Coping.Color,
				planterLook.Coping.Material)
			local alongZ = PremiumProps.part(group, "Coping",
				part.CFrame * CFrame.new(side * (innerX / 2 + stripX / 2), y, 0),
				Vector3.new(stripX, planterLook.CopingHeight, innerZ), planterLook.Coping.Color,
				planterLook.Coping.Material)
			alongX.CastShadow = true
			alongZ.CastShadow = true
		end
	end
end

local function restyleRooftopPart(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	-- The model directly under Workspace.Rooftop that holds it
	local at: Instance? = part.Parent
	while at and at.Parent and at.Parent.Name ~= "Rooftop" do
		at = at.Parent
	end
	if not at then
		return
	end
	local rules = (look.Parts :: any)[at.Name]
	local rule = rules and rules[part.Name]
	if rule then
		paint(part, rule)
	end
	if at.Name == "Green" then
		dressGreen(part)
	end
end

-- Dressing ---------------------------------------------------------------------------------------------------------

local WOOD = Enum.Material.Wood

local function newPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = material or Enum.Material.SmoothPlastic
	p.Color = color
	p.Size = size
	p.CFrame = cframe
	p.Parent = parent
	return p
end

-- A vertical cylinder in felt space: its centre's x and z, its bottom and top
local function post(
	parent: Instance,
	felt: CFrame,
	name: string,
	x: number,
	z: number,
	bottom: number,
	top: number,
	diameter: number,
	color: Color3,
	material: Enum.Material?
): Part
	local p = newPart(
		parent,
		name,
		Vector3.new(top - bottom, diameter, diameter),
		felt * CFrame.new(x, (bottom + top) / 2, z) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- The floor's height under a point, in world studs, past the table and anything added here
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Include
local function floorUnder(at: Vector3): number?
	local rooftop = workspace:FindFirstChild("Rooftop")
	if not rooftop then
		return nil
	end
	floorParams.FilterDescendantsInstances = { rooftop }
	local hit = workspace:Raycast(at, Vector3.new(0, -20, 0), floorParams)
	return if hit then hit.Position.Y else nil
end

-- Legs, apron, castings, side-pocket shields and the contact shadow round one table
local function dressTable(model: Model, into: Instance)
	local feltPart = model:FindFirstChild("Felt")
	if not feltPart or not feltPart:IsA("BasePart") then
		return
	end
	local felt = feltPart.CFrame
	local top = feltPart.Size.Y / 2
	local group = Instance.new("Model")
	group.Name = model.Name
	-- The table's outline and the rails' foot, read from its own rails, so it fits whatever TableBuilder made
	local halfX, halfZ, railFoot = feltPart.Size.X / 2, feltPart.Size.Z / 2, -top
	local legs: { BasePart } = {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			if part.Name == "Rail" then
				local rel = felt:ToObjectSpace(part.CFrame)
				halfX = math.max(halfX, math.abs(rel.X) + part.Size.X / 2)
				halfZ = math.max(halfZ, math.abs(rel.Z) + part.Size.Z / 2)
				railFoot = math.min(railFoot, rel.Y - part.Size.Y / 2)
			elseif part.Name == "Leg" then
				table.insert(legs, part)
			end
		end
	end
	local floorY = floorUnder(felt.Position + Vector3.new(halfX + 1.5, 0, 0))
	local floor = if floorY then floorY - felt.Position.Y else -top - 2.18
	local wood, brass = tableLook.ApronColor, tableLook.Brass

	-- The apron: boards under the rails, set in a little, with a lighter bead along their foot
	local apron = tableLook.Apron
	local apronTop, apronBottom = railFoot, railFoot - apron.Depth
	local ax, az = halfX - apron.Inset - apron.Thickness / 2, halfZ - apron.Inset - apron.Thickness / 2
	for _, side in { -1, 1 } do
		local h = apronTop - apronBottom
		local mid = apronBottom + h / 2
		local t = apron.Thickness
		newPart(group, "Apron", Vector3.new(ax * 2, h, t), felt * CFrame.new(0, mid, side * az), wood, WOOD)
		newPart(group, "Apron", Vector3.new(t, h, az * 2), felt * CFrame.new(side * ax, mid, 0), wood, WOOD)
		local bz, bx = az + apron.BeadOut, ax + apron.BeadOut
		newPart(
			group,
			"Bead",
			Vector3.new(bx * 2 + apron.Thickness, apron.Bead, apron.Thickness),
			felt * CFrame.new(0, apronBottom + apron.Bead / 2, side * bz),
			tableLook.BeadColor,
			Enum.Material.Wood
		)
		newPart(
			group,
			"Bead",
			Vector3.new(apron.Thickness, apron.Bead, bz * 2 + apron.Thickness),
			felt * CFrame.new(side * bx, apronBottom + apron.Bead / 2, 0),
			tableLook.BeadColor,
			Enum.Material.Wood
		)
	end

	-- Turned legs where the block legs stand, from the apron's foot to the floor
	local leg = tableLook.Leg
	for _, blockLeg in legs do
		local rel = felt:PointToObjectSpace(blockLeg.Position)
		local x, z = rel.X, rel.Z
		local y = apronBottom + 0.02
		local blockBottom = y - leg.BlockHeight
		local blockAt = felt * CFrame.new(x, (y + blockBottom) / 2, z)
		newPart(group, "LegBlock", Vector3.new(leg.Block, y - blockBottom, leg.Block), blockAt, wood, WOOD)
		local collarBottom = blockBottom - leg.CollarHeight
		post(group, felt, "LegCollar", x, z, collarBottom, blockBottom, leg.Collar, brass.Color, brass.Material)
		local footTop = floor + leg.FootHeight
		local bulbAt = collarBottom - (collarBottom - footTop) * leg.BulbShare
		post(group, felt, "LegColumn", x, z, bulbAt, collarBottom, leg.Column, wood, WOOD)
		local bulb = newPart(group, "LegBulb", Vector3.one * leg.Bulb, felt * CFrame.new(x, bulbAt, z), wood, WOOD)
		bulb.Shape = Enum.PartType.Ball
		post(group, felt, "LegNeck", x, z, footTop, bulbAt, leg.Neck, wood, WOOD)
		post(group, felt, "LegFoot", x, z, floor, footTop, leg.Foot, wood, WOOD)
		local ringBottom = footTop - leg.RingHeight
		post(group, felt, "LegRing", x, z, ringBottom, footTop, leg.Foot + 0.02, brass.Color, brass.Material)
	end

	-- Brass castings round each corner block's outer corner
	local cast = tableLook.Casting
	for _, part in model:GetChildren() do
		if cast.Enabled and part:IsA("BasePart") and part.Name == "CornerPlate" then
			local rel = felt:ToObjectSpace(part.CFrame)
			local sx, sz = if rel.X > 0 then 1 else -1, if rel.Z > 0 then 1 else -1
			local w, d, h = part.Size.X, part.Size.Z, part.Size.Y
			local plateTop = rel.Y + h / 2 + cast.Raise
			local outerX, outerZ = rel.X + sx * w / 2, rel.Z + sz * d / 2
			-- On top, an L along the two outer edges
			newPart(
				group,
				"Casting",
				Vector3.new(w, cast.Thickness, cast.Width),
				felt * CFrame.new(rel.X, plateTop, outerZ - sz * cast.Width / 2),
				brass.Color,
				brass.Material
			)
			newPart(
				group,
				"Casting",
				Vector3.new(cast.Width, cast.Thickness, d - cast.Width),
				felt * CFrame.new(outerX - sx * cast.Width / 2, plateTop, rel.Z - sz * cast.Width / 2),
				brass.Color,
				brass.Material
			)
			-- Down the outer corner's edge, one strip on each face (whole brass faces read as a cardboard cube)
			local faceY = rel.Y + cast.Raise / 2
			local faceH, thick, wide = h + cast.Raise, cast.Thickness, cast.Width
			local onX = felt * CFrame.new(outerX - sx * wide / 2, faceY, outerZ + sz * thick / 2)
			local onZ = felt * CFrame.new(outerX + sx * thick / 2, faceY, outerZ - sz * wide / 2)
			newPart(group, "Casting", Vector3.new(wide, faceH, thick), onX, brass.Color, brass.Material)
			newPart(group, "Casting", Vector3.new(thick, faceH, wide), onZ, brass.Color, brass.Material)
		end
	end
	-- The contact shadow: soft layers on the floor, darkest under the middle
	for _, layer in tableLook.Shadow do
		local sx, sz = (halfX - layer.Inset) * 2, (halfZ - layer.Inset) * 2
		local shadow = newPart(
			group,
			"Shadow",
			Vector3.new(sx, 0.02, sz),
			felt * CFrame.new(0, floor + tableLook.ShadowRaise + 0.01, 0),
			tableLook.ShadowColor
		)
		shadow.Transparency = layer.Transparency
		shadow.CastShadow = false
	end
	for _, part in group:GetDescendants() do
		if part:IsA("BasePart") and part.Name ~= "Shadow" then
			part.CastShadow = true
		end
	end
	group.Parent = into
end

-- The canopy's columns, girders and a purlin over each row of tables; returns the purlins' underside, which the
-- fixtures hang from. Off by default (Theme.Premium.Canopy): seen from the opening's last frame it caged the tables
local function buildCanopy(overhead: Instance, tables: { Model }): number
	local canopy = look.Canopy
	local floorY = floorUnder(Vector3.new(canopy.ColumnsX[1], 30, canopy.ColumnsZ[1])) or 0.12
	local beamBottom = floorY + canopy.Height
	local minX, maxX = canopy.ColumnsX[1], canopy.ColumnsX[#canopy.ColumnsX]
	local minZ, maxZ = canopy.ColumnsZ[1], canopy.ColumnsZ[#canopy.ColumnsZ]
	local girder, purlin = canopy.Girder, canopy.Purlin
	local girderTop = beamBottom + purlin.Y + girder.Y
	for _, x in canopy.ColumnsX do
		for _, z in canopy.ColumnsZ do
			local column = newPart(
				overhead,
				"Column",
				Vector3.new(canopy.ColumnSize, girderTop - floorY, canopy.ColumnSize),
				CFrame.new(x, (floorY + girderTop) / 2, z),
				canopy.Color,
				canopy.Material
			)
			column.CanCollide = true
		end
		newPart(
			overhead,
			"Girder",
			Vector3.new(girder.X, girder.Y, maxZ - minZ + canopy.ColumnSize),
			CFrame.new(x, beamBottom + purlin.Y + girder.Y / 2, (minZ + maxZ) / 2),
			canopy.Color,
			canopy.Material
		)
	end
	local rows: { [number]: boolean } = {}
	for _, model in tables do
		local felt = model:FindFirstChild("Felt")
		if felt and felt:IsA("BasePart") then
			rows[math.floor(felt.Position.Z * 10 + 0.5) / 10] = true
		end
	end
	for z in rows do
		newPart(
			overhead,
			"Purlin",
			Vector3.new(maxX - minX + girder.X, purlin.Y, purlin.X),
			CFrame.new((minX + maxX) / 2, beamBottom + purlin.Y / 2, z),
			canopy.Color,
			canopy.Material
		)
	end
	return beamBottom
end

-- The canopy, if it's on, and a light over each table: in a fixture hung from the canopy, or from an unseen emitter
-- with the sky over the tables left open (the rooftop's own choice, 2026-12-12)
local function buildOverhead(into: Instance, tables: { Model })
	local canopy, fixture = look.Canopy, look.Fixture
	local overhead = Instance.new("Model")
	overhead.Name = "Overhead"
	local beamBottom = 0
	if canopy.Enabled then
		beamBottom = buildCanopy(overhead, tables)
	end
	for _, model in tables do
		local felt = model:FindFirstChild("Felt")
		if not felt or not felt:IsA("BasePart") then
			continue
		end
		local foot = felt.Position.Y + felt.Size.Y / 2 + fixture.Above
		local at = Vector3.new(felt.Position.X, foot + fixture.Height / 2, felt.Position.Z)
		local housing = newPart(
			overhead,
			"Fixture",
			Vector3.new(fixture.Length, fixture.Height, fixture.Width),
			CFrame.new(at),
			fixture.Color,
			Enum.Material.Metal
		)
		housing.CastShadow = false
		local light = Instance.new("SurfaceLight")
		light.Face = Enum.NormalId.Bottom
		light.Brightness = fixture.Light.Brightness
		light.Range = fixture.Light.Range
		light.Angle = fixture.Light.Angle
		light.Color = fixture.Light.Color
		light.Shadows = fixture.Light.Shadows
		light.Parent = housing
		if not canopy.Enabled then
			housing.Transparency = 1
			continue
		end
		local diffuser = newPart(
			overhead,
			"Diffuser",
			Vector3.new(fixture.Length - 0.3, 0.04, fixture.Width - 0.2),
			CFrame.new(at.X, foot - 0.01, at.Z),
			fixture.Diffuser,
			Enum.Material.Neon
		)
		diffuser.Transparency = fixture.DiffuserTransparency
		diffuser.CastShadow = false
		for _, side in { -1, 1 } do
			local x = at.X + side * (fixture.Length / 2 - fixture.RodInset)
			local rodBottom = foot + fixture.Height
			newPart(
				overhead,
				"Rod",
				Vector3.new(fixture.Rod, beamBottom - rodBottom, fixture.Rod),
				CFrame.new(x, (beamBottom + rodBottom) / 2, at.Z),
				canopy.Color,
				canopy.Material
			).CastShadow = false
		end
	end
	overhead.Parent = into
end

-- Starting and stopping --------------------------------------------------------------------------------------------

-- The deck's own bare table lights give way to this look's, which shine down from over each table with shadows
-- One of the deck's own bare table lights, turned off (this look's lights replace them)
local function quietDeckLight(item: Instance)
	if not item:IsA("Light") then
		return
	end
	local at: Instance? = item.Parent
	while at and at.Name ~= "TableLights" do
		at = at.Parent
	end
	if at and at.Parent and at.Parent.Name == "Rooftop" then
		remember(item, { "Enabled" })
		item.Enabled = false
	end
end

local function apply()
	if active then
		return
	end
	active = true
	local tables = workspace:FindFirstChild("Tables")
	local rooftop = workspace:FindFirstChild("Rooftop")
	local into = Instance.new("Folder")
	into.Name = "PremiumLook"
	building = into
	local models: { Model } = {}
	if tables then
		for _, model in tables:GetChildren() do
			if model:IsA("Model") then
				table.insert(models, model)
				for _, part in model:GetChildren() do
					restyleTablePart(part)
				end
				dressTable(model, into)
			end
		end
		-- Parts that stream in, or a table the physics test mode rebuilds, get the look too
		table.insert(
			connections,
			tables.DescendantAdded:Connect(function(item: Instance)
				if active then
					restyleTablePart(item)
				end
			end)
		)
	end
	if rooftop then
		for _, part in rooftop:GetDescendants() do
			restyleRooftopPart(part)
			quietDeckLight(part)
		end
		-- Streamed in later too: the table lights' anchors arrive after the folder that holds them
		table.insert(
			connections,
			rooftop.DescendantAdded:Connect(function(item: Instance)
				if active then
					restyleRooftopPart(item)
					quietDeckLight(item)
				end
			end)
		)
	end
	buildOverhead(into, models)
	into.Parent = workspace
	folder = into
end

local function clear()
	if not active then
		return
	end
	active = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for part, values in saved do
		if part.Parent then
			for key, value in values do
				(part :: any)[key] = value
			end
		end
	end
	table.clear(saved)
	for _, effect in effects do
		effect:Destroy()
	end
	table.clear(effects)
	table.clear(dressed)
	table.clear(foliage)
	seasonSnow = nil
	building = nil
	if folder then
		folder:Destroy()
		folder = nil
	end
end

-- The season this screen wears now (Client/Season, nil while it changes): Christmas rests snow on the foliage
function PremiumLook.setSeason(season: string?)
	if seasonSnow then
		seasonSnow:Destroy()
		seasonSnow = nil
	end
	if season ~= "Christmas" or not folder then
		return
	end
	local snow = Instance.new("Folder")
	snow.Name = "SeasonSnow"
	for _, balls in foliage do
		PremiumProps.snowOn(snow, balls, Theme.Winter.Snow)
	end
	snow.Parent = folder
	seasonSnow = snow
end

-- Wears the look Workspace or Config asks for, and follows the server's switch. `relight` lets Client/Season lay the
-- light over its own again after a switch
function PremiumLook.start(relight: () -> ())
	if started then
		return
	end
	started = true
	if PremiumLook.wanted() then
		apply()
	end
	workspace:GetAttributeChangedSignal("Environment"):Connect(function()
		if PremiumLook.wanted() then
			apply()
		else
			clear()
		end
		relight()
	end)
end

return PremiumLook
