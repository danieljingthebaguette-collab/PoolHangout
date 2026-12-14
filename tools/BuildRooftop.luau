--!strict
-- Builds the rooftop lounge into Workspace.Rooftop: the deck the players walk on, on top of a skyscraper at sunset
-- (2026-12-12, Shubhan's brief; waiting on Daniel's OK of the look). The tables keep their places (Config.Lodge's grid,
-- tools/BuildTable.luau); the deck is built round TableLayout.room() through Shared/CityLayout.deck().
--
--   West: the sunset terrace by the spawn pad, with daybeds and coin binoculars at the rail.
--   North: the elevator lobby (a dark metal core with brass doors and a canopy) facing the spawn, then lounges.
--   South: a long lounge under a slatted pergola, and more seating.
--   East: the bar (sodas, milkshakes and coffee; no alcohol) under its canopy, facing the tables and the sunset.
--   Round the edge: a glass railing on dark posts with a brass handrail, a warm strip under it, and an invisible wall
--   in the glass's own plane up to Config.Rooftop.RailGuardHeight, so nobody jumps off. The glass and the wall never
--   take a ray, so a player's camera can look over the edge. Server/RooftopGuard puts anyone who still gets off back.
--   Over each table: one warm light with no fixture, so the sky over the tables stays open (Config.Rooftop).
--
-- The tower below the deck and the city round it are drawn on each screen (Client/City, Client/CityLife), never here.
-- Lighting: sets the place's Lighting to Theme.Sunset, the sky's clouds and the wind.
--
-- The lodge is kept, not deleted: the first build moves Workspace.Lodge and the Baseplate into
-- ServerStorage.RetiredLodge, with the old Lighting values and the spawn's old place saved as its attributes.
-- RESTORE = true below puts the lodge, its lighting and the spawn back and moves the rooftop to
-- ServerStorage.RetiredRooftop. Running it again rebuilds the deck the same way. Everything is staged and checked
-- before the place changes, and a failure puts back what it moved. Save the place afterwards.
--
-- Not synced to Studio. Run it in Studio's command bar in edit mode, or through the MCP's execute_luau.

local RESTORE = false

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- A fresh copy of Shared, so this run reads Config and Theme as they are on disk now, not as an earlier run cached them
local shared = ReplicatedStorage:WaitForChild("Shared"):Clone()
local Config = require(shared:WaitForChild("Config") :: ModuleScript) :: any
local Theme = require(shared:WaitForChild("Theme") :: ModuleScript) :: any
local TableLayout = require(shared:WaitForChild("TableLayout") :: ModuleScript) :: any
local CityLayout = require(shared:WaitForChild("CityLayout") :: ModuleScript) :: any

local roof = Config.Rooftop
local look = Theme.Rooftop
local FLOOR = Config.Lodge.FloorTop
local deck = CityLayout.deck()
local room = TableLayout.room()

local LIGHTING_KEYS = {
	"ClockTime",
	"GeographicLatitude",
	"Brightness",
	"Ambient",
	"OutdoorAmbient",
	"EnvironmentDiffuseScale",
	"EnvironmentSpecularScale",
	"ExposureCompensation",
	"ShadowSoftness",
	"ColorShift_Top",
}

-- The spawn pad's paint, saved before the rug covers it, so RESTORE and a failed build can put it back
local function padPaint(pad: SpawnLocation): { color: Color3, material: string, decal: number? }
	local decal = pad:FindFirstChildOfClass("Decal")
	return { color = pad.Color, material = pad.Material.Name, decal = if decal then decal.Transparency else nil }
end
local function setPadPaint(pad: SpawnLocation, color: Color3, material: string, decal: number?)
	pad.Color = color
	pad.Material = (Enum.Material :: any)[material]
	local sticker = pad:FindFirstChildOfClass("Decal")
	if sticker and decal then
		sticker.Transparency = decal
	end
end

local function retired(): Folder
	local folder = ServerStorage:FindFirstChild("RetiredLodge")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "RetiredLodge"
		folder.Parent = ServerStorage
	end
	return folder :: Folder
end

if RESTORE then
	local folder = ServerStorage:FindFirstChild("RetiredLodge")
	assert(folder, "No ServerStorage.RetiredLodge to restore from")
	for _, name in { "Lodge", "Baseplate" } do
		local item = folder:FindFirstChild(name)
		if item then
			item.Parent = workspace
		end
	end
	for _, key in LIGHTING_KEYS do
		local value = folder:GetAttribute("Lighting" .. key)
		if value ~= nil then
			(Lighting :: any)[key] = value
		end
	end
	local sky = Lighting:FindFirstChildOfClass("Sky")
	local sunSize = folder:GetAttribute("SkySunAngularSize")
	if sky and typeof(sunSize) == "number" then
		sky.SunAngularSize = sunSize
	end
	local stars = folder:GetAttribute("SkyStarCount")
	if sky and typeof(stars) == "number" then
		sky.StarCount = stars
	end
	local moon = folder:GetAttribute("SkyMoonAngularSize")
	if sky and typeof(moon) == "number" then
		sky.MoonAngularSize = moon
	end
	local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
	local spawnFrame = folder:GetAttribute("SpawnCFrame")
	if spawn and typeof(spawnFrame) == "CFrame" then
		spawn.CFrame = spawnFrame
	end
	local spawnColor, spawnMaterial = folder:GetAttribute("SpawnColor"), folder:GetAttribute("SpawnMaterial")
	if spawn and typeof(spawnColor) == "Color3" and typeof(spawnMaterial) == "string" then
		local decal = folder:GetAttribute("SpawnDecalTransparency")
		setPadPaint(spawn, spawnColor, spawnMaterial, if typeof(decal) == "number" then decal else nil)
	end
	local rooftop = workspace:FindFirstChild("Rooftop")
	if rooftop then
		local old = ServerStorage:FindFirstChild("RetiredRooftop")
		if old then
			old.Parent = nil
		end
		rooftop.Name = "RetiredRooftop"
		rooftop.Parent = ServerStorage
	end
	print("Restored the lodge, its lighting and the spawn; the rooftop is in ServerStorage.RetiredRooftop. Save the place.")
	return
end

-- Parts --------------------------------------------------------------------------------------------------------------

local count = 0
local function block(
	parent: Instance,
	name: string,
	cframe: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	collide: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = collide ~= false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = material or Enum.Material.SmoothPlastic
	p.Color = color
	p.Size = size
	p.CFrame = cframe
	p.Parent = parent
	count += 1
	return p
end
-- A box by its footprint's centre and its bottom
local function box(
	parent: Instance,
	name: string,
	x: number,
	bottom: number,
	z: number,
	w: number,
	h: number,
	d: number,
	color: Color3,
	material: Enum.Material?,
	collide: boolean?
): Part
	return block(parent, name, CFrame.new(x, bottom + h / 2, z), Vector3.new(w, h, d), color, material, collide)
end
local function ball(parent: Instance, name: string, at: Vector3, size: number, color: Color3, material: Enum.Material?): Part
	local p = block(parent, name, CFrame.new(at), Vector3.one * size, color, material, false)
	p.Shape = Enum.PartType.Ball
	p.CastShadow = true
	return p
end
-- A faceted clump of leaves: a block turned off every axis, so its faces catch the light differently, like low-poly
-- foliage (STYLE: Materials). `seed` picks the turn, so no two clumps match.
local function clump(parent: Instance, name: string, at: Vector3, size: Vector3, color: Color3, seed: number): Part
	local turn = CFrame.Angles(math.rad(12 + (seed * 17) % 24), math.rad((seed * 53) % 360), math.rad(-10 + (seed * 29) % 22))
	local p = block(parent, name, CFrame.new(at) * turn, size, color, Enum.Material.SmoothPlastic, false)
	p.CastShadow = true
	return p
end
local function cylinder(
	parent: Instance,
	name: string,
	x: number,
	bottom: number,
	z: number,
	diameter: number,
	h: number,
	color: Color3,
	material: Enum.Material?,
	collide: boolean?
): Part
	local p = block(
		parent,
		name,
		CFrame.new(x, bottom + h / 2, z) * CFrame.Angles(0, 0, math.rad(90)),
		Vector3.new(h, diameter, diameter),
		color,
		material,
		collide
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end
local function glow(parent: Instance, brightness: number, range: number, color: Color3)
	local light = Instance.new("PointLight")
	light.Brightness = brightness
	light.Range = range
	light.Color = color
	light.Shadows = false
	light.Parent = parent
end
local function group(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

-- Props must keep out of the table area (the old room east of the spawn area): this records each prop's footprint
local props: { { name: string, minX: number, maxX: number, minZ: number, maxZ: number } } = {}
local function claim(name: string, x: number, z: number, w: number, d: number)
	table.insert(props, { name = name, minX = x - w / 2, maxX = x + w / 2, minZ = z - d / 2, maxZ = z + d / 2 })
end

-- Furniture ----------------------------------------------------------------------------------------------------------

-- A planter with soil, a few bushes and, if `tree`, a tree with a layered canopy
local function planter(parent: Instance, x: number, z: number, w: number, d: number, tree: boolean, seed: number)
	local model = group(parent, "Planter")
	claim("planter", x, z, w, d)
	box(model, "Box", x, FLOOR, z, w, 2.2, d, look.Stone, Enum.Material.SmoothPlastic)
	box(model, "Soil", x, FLOOR + 2.1, z, w - 0.6, 0.2, d - 0.6, look.Soil, Enum.Material.SmoothPlastic, false)
	-- Faceted bushes: a darker clump with a smaller, lighter one on top
	local dark, light = look.Leaf[1], look.Leaf[2]
	local bushes = math.max(2, math.floor(math.max(w, d) / 3))
	for n = 1, bushes do
		local t = (n - 0.5) / bushes
		local bx = if w >= d then x - w / 2 + t * w else x + ((n % 2) - 0.5) * (w * 0.3)
		local bz = if w >= d then z + ((n % 2) - 0.5) * (d * 0.3) else z - d / 2 + t * d
		local s = 1.5 + ((n + seed) % 3) * 0.35
		clump(model, "Bush", Vector3.new(bx, FLOOR + 2.2 + s * 0.3, bz), Vector3.new(s, s * 0.7, s), dark, n + seed)
		clump(model, "BushTop", Vector3.new(bx, FLOOR + 2.2 + s * 0.7, bz), Vector3.new(s * 0.6, s * 0.45, s * 0.6), light, n + seed + 5)
	end
	if tree then
		cylinder(model, "Trunk", x, FLOOR + 2.2, z, 0.6, 7, look.Trunk, Enum.Material.SmoothPlastic, false)
		-- The canopy: wide dark clumps low down, lighter ones on top
		for k, spec in { { 0, 9.3, 0, 4.6, dark }, { 1.3, 10.4, 0.7, 3.4, dark }, { -1.1, 11, -0.8, 3.2, light }, { 0.2, 12.1, 0.2, 2.6, light } } do
			local s = spec[4] :: number
			clump(
				model,
				"Canopy",
				Vector3.new(x + spec[1] :: number, FLOOR + spec[2] :: number, z + spec[3] :: number),
				Vector3.new(s, s * 0.7, s),
				spec[5] :: Color3,
				k * 3 + seed
			)
		end
	end
end

-- A sofa facing `facing` (a unit vector on the floor), `w` studs long
local function sofa(parent: Instance, x: number, z: number, w: number, facing: Vector3)
	local model = group(parent, "Sofa")
	local frame = CFrame.lookAt(Vector3.new(x, FLOOR, z), Vector3.new(x, FLOOR, z) + facing)
	local function piece(name: string, offset: Vector3, size: Vector3, color: Color3, material: Enum.Material)
		block(model, name, frame * CFrame.new(offset), size, color, material)
	end
	local footW = if math.abs(facing.X) > 0.5 then 2.8 else w
	local footD = if math.abs(facing.X) > 0.5 then w else 2.8
	claim("sofa", x, z, footW, footD)
	piece("Base", Vector3.new(0, 0.6, 0), Vector3.new(w, 1.2, 2.8), look.Metal, Enum.Material.SmoothPlastic)
	piece("Seat", Vector3.new(0, 1.45, -0.1), Vector3.new(w - 0.4, 0.5, 2.4), look.Fabric, Enum.Material.SmoothPlastic)
	piece("Back", Vector3.new(0, 2.3, 1.1), Vector3.new(w - 0.4, 1.8, 0.5), look.Fabric, Enum.Material.SmoothPlastic)
	piece("ArmL", Vector3.new(-w / 2 + 0.2, 1.6, 0), Vector3.new(0.4, 0.8, 2.8), look.Metal, Enum.Material.SmoothPlastic)
	piece("ArmR", Vector3.new(w / 2 - 0.2, 1.6, 0), Vector3.new(0.4, 0.8, 2.8), look.Metal, Enum.Material.SmoothPlastic)
	for k = -1, 1, 2 do
		piece("Cushion", Vector3.new(k * w * 0.28, 2.1, 0.6), Vector3.new(1.4, 1.2, 0.4), look.FabricAccent, Enum.Material.SmoothPlastic)
	end
end

-- A low table with a fire bowl in the middle: a stone top, a brass rim and flames that glow
local function fireTable(parent: Instance, x: number, z: number, w: number, d: number)
	local model = group(parent, "FireTable")
	claim("fire table", x, z, w, d)
	box(model, "Base", x, FLOOR, z, w, 1.6, d, look.Metal, Enum.Material.SmoothPlastic)
	box(model, "Top", x, FLOOR + 1.6, z, w + 0.2, 0.3, d + 0.2, look.Stone, Enum.Material.SmoothPlastic)
	box(model, "Rim", x, FLOOR + 1.9, z, w * 0.5, 0.15, d * 0.4, look.Brass, Enum.Material.SmoothPlastic, false)
	local flame = box(model, "Flame", x, FLOOR + 2.05, z, w * 0.42, 0.5, d * 0.3, look.Fire, Enum.Material.Neon, false)
	flame.Transparency = 0.25
	glow(flame, 1.4, 10, look.Fire)
end

-- An armchair facing `facing`
local function armchair(parent: Instance, x: number, z: number, facing: Vector3)
	local model = group(parent, "Armchair")
	claim("armchair", x, z, 3, 3)
	local frame = CFrame.lookAt(Vector3.new(x, FLOOR, z), Vector3.new(x, FLOOR, z) + facing)
	block(model, "Base", frame * CFrame.new(0, 0.6, 0), Vector3.new(2.8, 1.2, 2.8), look.Metal, Enum.Material.SmoothPlastic)
	block(model, "Seat", frame * CFrame.new(0, 1.45, -0.1), Vector3.new(2.4, 0.5, 2.4), look.Fabric, Enum.Material.SmoothPlastic)
	block(model, "Back", frame * CFrame.new(0, 2.3, 1.1), Vector3.new(2.4, 1.8, 0.5), look.Fabric, Enum.Material.SmoothPlastic)
end

-- A daybed facing out over the rail
local function daybed(parent: Instance, x: number, z: number, facing: Vector3)
	local model = group(parent, "Daybed")
	claim("daybed", x, z, 5, 5)
	local frame = CFrame.lookAt(Vector3.new(x, FLOOR, z), Vector3.new(x, FLOOR, z) + facing)
	block(model, "Frame", frame * CFrame.new(0, 0.5, 0), Vector3.new(3.4, 1, 6), Theme.Rooftop.DeckDark, Enum.Material.SmoothPlastic)
	block(model, "Mattress", frame * CFrame.new(0, 1.3, 0.2), Vector3.new(3.1, 0.6, 5.4), look.Fabric, Enum.Material.SmoothPlastic)
	block(
		model,
		"Backrest",
		frame * CFrame.new(0, 1.9, 2.4) * CFrame.Angles(math.rad(-25), 0, 0),
		Vector3.new(3.1, 0.6, 1.8),
		look.Fabric,
		Enum.Material.SmoothPlastic
	)
	block(model, "Pillow", frame * CFrame.new(0, 1.9, 1.6), Vector3.new(1.8, 0.5, 0.8), look.FabricAccent, Enum.Material.SmoothPlastic)
end

-- Coin binoculars on a post at the rail, looking out
local function binoculars(parent: Instance, x: number, z: number, facing: Vector3)
	local model = group(parent, "Binoculars")
	claim("binoculars", x, z, 1.6, 1.6)
	cylinder(model, "Post", x, FLOOR, z, 0.5, 3.4, look.Metal, Enum.Material.SmoothPlastic)
	local head = CFrame.lookAt(Vector3.new(x, FLOOR + 3.9, z), Vector3.new(x, FLOOR + 3.9, z) + facing)
	block(model, "Head", head, Vector3.new(1.5, 0.9, 1.1), look.Brass, Enum.Material.SmoothPlastic)
	for side = -1, 1, 2 do
		block(model, "Lens", head * CFrame.new(side * 0.4, 0, -0.65), Vector3.new(0.45, 0.45, 0.3), look.Metal, Enum.Material.SmoothPlastic)
	end
end

-- A globe lamp on a slim post
local function lampPost(parent: Instance, x: number, z: number)
	local model = group(parent, "LampPost")
	claim("lamp", x, z, 1, 1)
	cylinder(model, "Post", x, FLOOR, z, 0.35, 7, look.Metal, Enum.Material.SmoothPlastic)
	local globe = ball(model, "Globe", Vector3.new(x, FLOOR + 7.5, z), 1.1, look.Glow, Enum.Material.Neon)
	globe.CastShadow = false
	glow(globe, look.StringLightBrightness, look.StringLightRange, look.Glow)
end

-- Build ---------------------------------------------------------------------------------------------------------------

local stage = Instance.new("Folder")
stage.Name = "Rooftop"
local floorModel = group(stage, "Deck")
local edgeModel = group(stage, "Edge")
local lobbyModel = group(stage, "Lobby")
local barModel = group(stage, "Bar")
local loungeModel = group(stage, "Lounge")
local greenModel = group(stage, "Green")
local lightsModel = group(stage, "TableLights")

local deckW, deckD = deck.maxX - deck.minX, deck.maxZ - deck.minZ
local cx, cz = (deck.minX + deck.maxX) / 2, (deck.minZ + deck.maxZ) / 2

-- The deck: painted planks in three warm tones over a dark base that shows through as the seams, warm stone where the
-- tables stand. The base stops 0.1 under the floor and the planks fill that last 0.1, so the walking height is unchanged.
local PLANK_H, SEAM = 0.1, 0.14
-- The spawn pad, painted as the rug, stands this far above the planks, and its trim on top of it, so neither shares a
-- plane with what's under it
local RUG_TOP, RUG_TRIM = FLOOR + 0.12, 0.08
local paveW, paveD = room.maxX - room.dividerX, room.maxZ - room.minZ
local paveX = (room.dividerX + room.maxX) / 2
-- Planks run east-west. Rows beside the court stop at its edges; the others break once, at a staggered butt joint.
local plankW = look.PlankWidth
local rows = math.floor(deckD / plankW)
local rowW = deckD / rows
local function plank(x1: number, x2: number, z: number, row: number, piece: number)
	if x2 - x1 > 0.5 then
		local tone = look.DeckPlanks[1 + (row * 2 + piece) % #look.DeckPlanks]
		box(floorModel, "Plank", (x1 + x2) / 2, FLOOR - PLANK_H, z, x2 - x1 - SEAM, PLANK_H, rowW - SEAM, tone)
	end
end
for row = 0, rows - 1 do
	local z = deck.minZ + (row + 0.5) * rowW
	if z + rowW / 2 > room.minZ and z - rowW / 2 < room.maxZ then
		plank(deck.minX, room.dividerX, z, row, 0)
		plank(room.maxX, deck.maxX, z, row, 1)
	else
		local joint = deck.minX + deckW * (0.3 + 0.4 * ((row * 7) % 5) / 4)
		plank(deck.minX, joint, z, row, 0)
		plank(joint, deck.maxX, z, row, 1)
	end
end
-- The court where the tables stand: stone tiles 6 studs square over a grout-coloured bed, with brass inlay tiles round
-- its edge, every top at the same height. Nothing lies on top of anything else, so no two surfaces share a plane and
-- nothing flickers from across the deck
local COURT_TOP, INLAY = FLOOR + 0.02, 0.3
local function slab(name: string, x1: number, x2: number, z1: number, z2: number, bottom: number, top: number, color: Color3)
	if x2 - x1 > 0.01 and z2 - z1 > 0.01 then
		box(floorModel, name, (x1 + x2) / 2, bottom, (z1 + z2) / 2, x2 - x1, top - bottom, z2 - z1, color)
	end
end
-- The dark base under the planks, round the court (it shows through as their seams)
slab("Decking", deck.minX, room.dividerX, deck.minZ, deck.maxZ, FLOOR - 2, FLOOR - PLANK_H, look.DeckSeam)
slab("Decking", room.maxX, deck.maxX, deck.minZ, deck.maxZ, FLOOR - 2, FLOOR - PLANK_H, look.DeckSeam)
slab("Decking", room.dividerX, room.maxX, deck.minZ, room.minZ, FLOOR - 2, FLOOR - PLANK_H, look.DeckSeam)
slab("Decking", room.dividerX, room.maxX, room.maxZ, deck.maxZ, FLOOR - 2, FLOOR - PLANK_H, look.DeckSeam)
slab("CourtBed", room.dividerX, room.maxX, room.minZ, room.maxZ, FLOOR - 2, FLOOR - PLANK_H, look.PaverJoint)
local xs, zs = { room.dividerX + INLAY }, { room.minZ + INLAY }
for x = room.dividerX + 6, room.maxX - 3, 6 do
	table.insert(xs, x)
end
table.insert(xs, room.maxX - INLAY)
for z = room.minZ + 6, room.maxZ - 3, 6 do
	table.insert(zs, z)
end
table.insert(zs, room.maxZ - INLAY)
for i = 1, #xs - 1 do
	for j = 1, #zs - 1 do
		slab("Paver", xs[i] + SEAM / 2, xs[i + 1] - SEAM / 2, zs[j] + SEAM / 2, zs[j + 1] - SEAM / 2, FLOOR - PLANK_H, COURT_TOP, look.Paver)
	end
end
slab("Inlay", room.dividerX, room.maxX, room.minZ, room.minZ + INLAY, FLOOR - PLANK_H, COURT_TOP, look.Brass)
slab("Inlay", room.dividerX, room.maxX, room.maxZ - INLAY, room.maxZ, FLOOR - PLANK_H, COURT_TOP, look.Brass)
slab("Inlay", room.dividerX, room.dividerX + INLAY, room.minZ + INLAY, room.maxZ - INLAY, FLOOR - PLANK_H, COURT_TOP, look.Brass)
slab("Inlay", room.maxX - INLAY, room.maxX, room.minZ + INLAY, room.maxZ - INLAY, FLOOR - PLANK_H, COURT_TOP, look.Brass)

-- The edge: fascia, a warm strip, posts, glass, the handrail and the guard wall
local inset = 0.6
local railMinX, railMaxX = deck.minX + inset, deck.maxX - inset
local railMinZ, railMaxZ = deck.minZ + inset, deck.maxZ - inset
box(edgeModel, "FasciaN", cx, FLOOR - 3, deck.minZ - 0.3, deckW + 1.2, 3, 0.6, look.Metal, Enum.Material.SmoothPlastic)
box(edgeModel, "FasciaS", cx, FLOOR - 3, deck.maxZ + 0.3, deckW + 1.2, 3, 0.6, look.Metal, Enum.Material.SmoothPlastic)
box(edgeModel, "FasciaW", deck.minX - 0.3, FLOOR - 3, cz, 0.6, 3, deckD, look.Metal, Enum.Material.SmoothPlastic)
box(edgeModel, "FasciaE", deck.maxX + 0.3, FLOOR - 3, cz, 0.6, 3, deckD, look.Metal, Enum.Material.SmoothPlastic)
for _, strip in {
	{ cx, deck.minZ - 0.65, deckW + 1.2, 0.1 },
	{ cx, deck.maxZ + 0.65, deckW + 1.2, 0.1 },
	{ deck.minX - 0.65, cz, 0.1, deckD + 1.2 },
	{ deck.maxX + 0.65, cz, 0.1, deckD + 1.2 },
} do
	local p = box(edgeModel, "Strip", strip[1], FLOOR - 0.9, strip[2], strip[3], 0.3, strip[4], look.Glow, Enum.Material.Neon, false)
	p.Transparency = 1 - look.StripBrightness
	p.CastShadow = false
end
-- One side of the railing from (x1, z1) to (x2, z2)
local function railing(x1: number, z1: number, x2: number, z2: number)
	local from, to = Vector3.new(x1, FLOOR, z1), Vector3.new(x2, FLOOR, z2)
	local length = (to - from).Magnitude
	local along = (to - from).Unit
	local posts = math.max(1, math.floor(length / 8 + 0.5))
	local step = length / posts
	for k = 0, posts do
		local at = from + along * (k * step)
		box(edgeModel, "Post", at.X, FLOOR, at.Z, 0.35, roof.RailHeight, 0.35, look.Metal, Enum.Material.SmoothPlastic)
		if k < posts then
			local mid = at + along * (step / 2) + Vector3.new(0, 0.3 + (roof.RailHeight - 0.6) / 2, 0)
			local pane = block(
				edgeModel,
				"Glass",
				CFrame.lookAt(mid, mid + along),
				Vector3.new(0.15, roof.RailHeight - 0.6, step - 0.4),
				look.Glass,
				Enum.Material.Glass
			)
			pane.Transparency = look.GlassTransparency
			pane.Reflectance = 0
			pane.CanQuery = false
			pane.CastShadow = false
		end
	end
	local mid = (from + to) / 2
	block(
		edgeModel,
		"Handrail",
		CFrame.lookAt(Vector3.new(mid.X, FLOOR + roof.RailHeight + 0.15, mid.Z), Vector3.new(to.X, FLOOR + roof.RailHeight + 0.15, to.Z)),
		Vector3.new(look.HandrailSize.X, look.HandrailSize.Y, length + 0.4),
		look.Handrail,
		Enum.Material.SmoothPlastic
	)
	local guard = block(
		edgeModel,
		"Guard",
		CFrame.lookAt(Vector3.new(mid.X, FLOOR + roof.RailGuardHeight / 2, mid.Z), Vector3.new(to.X, FLOOR + roof.RailGuardHeight / 2, to.Z)),
		Vector3.new(0.4, roof.RailGuardHeight, length),
		look.Glass
	)
	guard.Transparency = 1
	guard.CanQuery = false
	guard.CastShadow = false
end
railing(railMinX, railMinZ, railMaxX, railMinZ)
railing(railMaxX, railMinZ, railMaxX, railMaxZ)
railing(railMaxX, railMaxZ, railMinX, railMaxZ)
railing(railMinX, railMaxZ, railMinX, railMinZ)

-- The elevator lobby: a dark core on the north side facing the spawn pad, two brass-framed doors under a canopy, and
-- the club's name over them
local spawnX, spawnZ = room.spawnX, room.spawnZ
local coreW, coreD, coreH = 24, 9, 14
local coreX, coreZ = spawnX - 2, deck.minZ + 2 + coreD / 2
claim("elevator core", coreX, coreZ, coreW, coreD)
box(lobbyModel, "Plinth", coreX, FLOOR, coreZ, coreW + 0.6, 1, coreD + 0.6, look.Stone, Enum.Material.SmoothPlastic)
box(lobbyModel, "Core", coreX, FLOOR + 1, coreZ, coreW, coreH - 1, coreD, look.Metal, Enum.Material.SmoothPlastic)
box(lobbyModel, "Cap", coreX, FLOOR + coreH, coreZ, coreW + 1, 0.8, coreD + 1, look.Brass, Enum.Material.SmoothPlastic)
local doorFace = coreZ + coreD / 2
for _, offset in { -5, 5 } do
	box(lobbyModel, "DoorFrame", coreX + offset, FLOOR + 1, doorFace + 0.15, 5.2, 8.6, 0.3, look.Brass, Enum.Material.SmoothPlastic)
	local door = box(lobbyModel, "Door", coreX + offset, FLOOR + 1, doorFace + 0.32, 4.4, 8, 0.1, look.DoorGlass)
	door.Reflectance = 0
	box(lobbyModel, "Seam", coreX + offset, FLOOR + 1, doorFace + 0.4, 0.08, 8, 0.05, look.Brass, Enum.Material.SmoothPlastic, false)
	local lamp = box(lobbyModel, "CallLight", coreX + offset + 3, FLOOR + 4.5, doorFace + 0.35, 0.4, 0.8, 0.1, look.Glow, Enum.Material.Neon, false)
	lamp.CastShadow = false
end
-- The canopy over the doors, with a warm downlight strip under its edge
local canopyD = 7
box(lobbyModel, "Canopy", coreX, FLOOR + 11, doorFace + canopyD / 2, coreW + 4, 0.6, canopyD, look.Metal, Enum.Material.SmoothPlastic)
local canopyGlow = box(lobbyModel, "CanopyGlow", coreX, FLOOR + 10.9, doorFace + canopyD - 0.4, coreW + 3, 0.1, 0.4, look.Glow, Enum.Material.Neon, false)
canopyGlow.CastShadow = false
glow(canopyGlow, 1.2, 14, look.Glow)
for _, side in { -1, 1 } do
	box(lobbyModel, "CanopyPost", coreX + side * (coreW / 2 + 1.6), FLOOR, doorFace + canopyD - 0.9, 0.4, 11, 0.4, look.Metal, Enum.Material.SmoothPlastic)
end
local sign = box(lobbyModel, "Sign", coreX, FLOOR + 11.6, doorFace + canopyD - 0.1, 12, 2.2, 0.2, look.Metal, Enum.Material.SmoothPlastic, false)
local gui = Instance.new("SurfaceGui")
gui.Face = Enum.NormalId.Back
gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
gui.PixelsPerStud = 40
gui.LightInfluence = 0.2
local label = Instance.new("TextLabel")
label.BackgroundTransparency = 1
label.Size = UDim2.fromScale(1, 1)
label.Text = "POOL!"
label.TextScaled = true
label.FontFace = Theme.DisplayFont
label.TextColor3 = look.Brass
label.Parent = gui
gui.Parent = sign
-- Planters flanking the canopy
planter(greenModel, coreX - coreW / 2 - 4, coreZ + 2, 4, 6, true, 1)
planter(greenModel, coreX + coreW / 2 + 4, coreZ + 2, 4, 6, true, 2)

-- The spawn pad becomes a rust rug (the install below paints it and hides its stock decal) with a tan trim band inset
-- from its edge, the same muted rug colors as the lodge's (STYLE: Setting)
local spawnPad = workspace:FindFirstChildOfClass("SpawnLocation")
local padW = if spawnPad then spawnPad.Size.X else 12
local trimIn, trimW = 0.8, 0.35
for _, strip in {
	{ spawnX, spawnZ - padW / 2 + trimIn, padW - trimIn * 2 + trimW, trimW },
	{ spawnX, spawnZ + padW / 2 - trimIn, padW - trimIn * 2 + trimW, trimW },
	{ spawnX - padW / 2 + trimIn, spawnZ, trimW, padW - trimIn * 2 - trimW },
	{ spawnX + padW / 2 - trimIn, spawnZ, trimW, padW - trimIn * 2 - trimW },
} do
	local trim = box(lobbyModel, "RugTrim", strip[1], RUG_TOP, strip[2], strip[3], RUG_TRIM, strip[4], look.RugTrim, nil, false)
	trim.CastShadow = false
end

-- West: the sunset terrace
local westX = deck.minX + 6
for k, z in { -14, 0, 14 } do
	daybed(loungeModel, westX + 4, z, Vector3.new(-1, 0, 0))
	if k < 3 then
		box(loungeModel, "SideTable", westX + 4, FLOOR, z + 7, 1.6, 1.8, 1.6, look.Brass, Enum.Material.SmoothPlastic)
		claim("side table", westX + 4, z + 7, 1.6, 1.6)
	end
end
binoculars(loungeModel, deck.minX + 2.2, -22, Vector3.new(-1, 0, 0))
binoculars(loungeModel, deck.minX + 2.2, 22, Vector3.new(-1, 0, 0))
planter(greenModel, deck.minX + 4, deck.minZ + 14, 5, 5, true, 3)
planter(greenModel, deck.minX + 4, deck.maxZ - 6, 5, 5, true, 4)

-- North lounges, east of the lobby
local northZ = (deck.minZ + room.minZ) / 2
for k, x in { -26, 6, 36 } do
	sofa(loungeModel, x, northZ - 6, 9, Vector3.new(0, 0, 1))
	fireTable(loungeModel, x, northZ, 5, 3)
	armchair(loungeModel, x - 6.5, northZ + 1, Vector3.new(1, 0, -0.4).Unit)
	armchair(loungeModel, x + 6.5, northZ + 1, Vector3.new(-1, 0, -0.4).Unit)
	if k < 3 then
		planter(greenModel, x + 15, deck.minZ + 4, 7, 3, k == 2, 5 + k)
	end
	lampPost(loungeModel, x - 9, deck.minZ + 3)
end

-- South: a long lounge under a slatted pergola, then more seats facing the city
local southZ = (deck.maxZ + room.maxZ) / 2
local pergolaX1, pergolaX2 = -44, 14
local pergolaZ1, pergolaZ2 = southZ - 7, southZ + 7
claim("pergola", (pergolaX1 + pergolaX2) / 2, southZ, pergolaX2 - pergolaX1, 14)
for _, x in { pergolaX1, (pergolaX1 + pergolaX2) / 2, pergolaX2 } do
	for _, z in { pergolaZ1, pergolaZ2 } do
		box(loungeModel, "PergolaPost", x, FLOOR, z, 0.6, 9, 0.6, look.Metal, Enum.Material.SmoothPlastic)
	end
end
for _, z in { pergolaZ1, pergolaZ2 } do
	box(loungeModel, "PergolaBeam", (pergolaX1 + pergolaX2) / 2, FLOOR + 9, z, pergolaX2 - pergolaX1 + 1, 0.6, 0.6, look.Metal, Enum.Material.SmoothPlastic)
end
for x = pergolaX1 + 1, pergolaX2 - 0.5, look.SlatSpacing do
	box(loungeModel, "Slat", x, FLOOR + 9.6, southZ, look.SlatWidth, 0.5, pergolaZ2 - pergolaZ1 + 1.5, look.DeckDark, Enum.Material.SmoothPlastic)
end
for _, x in { -36, -20, -4, 8 } do
	sofa(loungeModel, x, southZ + 3, 9, Vector3.new(0, 0, -1))
end
for _, x in { -28, -12 } do
	fireTable(loungeModel, x, southZ - 3, 5, 3)
end
for k, x in { 26, 40 } do
	daybed(loungeModel, x, deck.maxZ - 6, Vector3.new(0, 0, 1))
	planter(greenModel, x + 7, deck.maxZ - 4, 3, 5, k == 1, 9 + k)
end
planter(greenModel, -54, deck.maxZ - 4, 6, 3, true, 12)

-- East: the bar under its canopy, facing west over the tables to the sunset
local barX = deck.maxX - 14
local barZ1, barZ2 = -16, 16
claim("bar", barX + 4, 0, 16, barZ2 - barZ1 + 8)
box(barModel, "Counter", barX, FLOOR, 0, 2.4, 3.6, barZ2 - barZ1, look.Metal, Enum.Material.SmoothPlastic)
box(barModel, "CounterTop", barX, FLOOR + 3.6, 0, 3, 0.3, barZ2 - barZ1 + 0.6, look.Stone, Enum.Material.SmoothPlastic)
box(barModel, "Footrail", barX - 1.35, FLOOR + 0.5, 0, 0.25, 0.25, barZ2 - barZ1 - 1, look.Footrail, Enum.Material.SmoothPlastic, false)
for z = barZ1 + 2, barZ2 - 1, 4.5 do
	cylinder(barModel, "StoolPost", barX - 3.2, FLOOR, z, 0.3, 2.6, look.Metal, Enum.Material.SmoothPlastic)
	cylinder(barModel, "StoolSeat", barX - 3.2, FLOOR + 2.6, z, 1.4, 0.35, look.Brass, Enum.Material.SmoothPlastic)
end
-- The back bar: shelves of sodas, milkshakes and coffee, and an espresso machine
local backX = barX + 6
box(barModel, "BackBar", backX, FLOOR, 0, 1.6, 3.4, barZ2 - barZ1, look.Metal, Enum.Material.SmoothPlastic)
box(barModel, "BackTop", backX, FLOOR + 3.4, 0, 1.8, 0.2, barZ2 - barZ1 + 0.4, look.Stone, Enum.Material.SmoothPlastic)
-- The espresso machine: a dark body with a steel top, a brass group head and spout over a drip tray, and a cup under it
do
	local ex, ez, top = backX, -6, FLOOR + 3.6
	box(barModel, "EspressoBody", ex + 0.15, top, ez, 1, 1.3, 1.8, look.Metal)
	box(barModel, "EspressoTop", ex + 0.15, top + 1.3, ez, 1.1, 0.12, 1.9, look.Steel)
	box(barModel, "EspressoTray", ex - 0.5, top, ez, 0.5, 0.08, 1.4, look.Steel, nil, false)
	box(barModel, "EspressoHead", ex - 0.45, top + 0.75, ez, 0.4, 0.22, 0.5, look.Brass, nil, false)
	box(barModel, "EspressoSpout", ex - 0.45, top + 0.55, ez, 0.12, 0.2, 0.12, look.Brass, nil, false)
	cylinder(barModel, "EspressoCup", ex - 0.48, top + 0.08, ez, 0.3, 0.26, look.Drinks.Cup, nil, false)
end
-- Few, large drinks so each reads from the tables: soda cans in threes on the lower shelf, milkshakes (cream and a
-- straw) and coffee cups (with a handle) on the upper one. Nothing looks like a bottle (GAME_SPEC: no alcohol).
local drinks = look.Drinks
local shelfX = backX + 0.3
for _, shelfY in { 5.2, 6.8 } do
	box(barModel, "Shelf", shelfX, FLOOR + shelfY, 0, 1, 0.15, barZ2 - barZ1 - 2, look.DeckDark)
end
local lower, upper = FLOOR + 5.35, FLOOR + 6.95
for g, groupZ in { -10, -1, 8 } do
	for k = -1, 1 do
		local z = groupZ + k * 0.85
		cylinder(barModel, "Can", shelfX, lower, z, 0.7, 1.05, drinks.Cans[1 + (g + k + 1) % #drinks.Cans], nil, false)
		cylinder(barModel, "CanTop", shelfX, lower + 0.97, z, 0.56, 0.15, drinks.CanTop, nil, false)
	end
end
for k, z in { -12, -8.5, -5, -1.5, 2, 5.5, 9, 12.5 } do
	if k % 2 == 1 then
		-- A milkshake: the shake in its glass, a cream top and a red straw
		local shake = drinks.Shakes[1 + ((k - 1) // 2) % #drinks.Shakes]
		cylinder(barModel, "Shake", shelfX, upper, z, 0.75, 0.95, shake, nil, false)
		ball(barModel, "Cream", Vector3.new(shelfX, upper + 0.98, z), 0.72, drinks.Cream)
		block(
			barModel,
			"Straw",
			CFrame.new(shelfX - 0.1, upper + 1.35, z + 0.12) * CFrame.Angles(math.rad(14), 0, math.rad(10)),
			Vector3.new(0.09, 0.8, 0.09),
			drinks.Straw,
			nil,
			false
		)
	else
		-- A coffee cup: the cup, the coffee showing at its top, and a handle facing the room
		cylinder(barModel, "Cup", shelfX, upper, z, 0.75, 0.6, drinks.Cup, nil, false)
		cylinder(barModel, "Coffee", shelfX, upper + 0.5, z, 0.6, 0.16, drinks.Coffee, nil, false)
		box(barModel, "Handle", shelfX - 0.45, upper + 0.15, z, 0.18, 0.32, 0.14, drinks.Cup, nil, false)
	end
end
-- A small menu card standing on the back counter, facing the tables
local menuX = backX - 0.5
box(barModel, "MenuBack", menuX + 0.04, FLOOR + 3.6, 6, 0.08, 1.4, 3.6, look.MenuInk, nil, false)
local menu = box(barModel, "Menu", menuX - 0.06, FLOOR + 3.68, 6, 0.06, 1.24, 3.44, look.Menu, nil, false)
local menuGui = Instance.new("SurfaceGui")
menuGui.Face = Enum.NormalId.Left
menuGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
menuGui.PixelsPerStud = 60
menuGui.LightInfluence = 0.6
local menuText = Instance.new("TextLabel")
menuText.BackgroundTransparency = 1
menuText.AnchorPoint = Vector2.new(0.5, 0.5)
menuText.Position = UDim2.fromScale(0.5, 0.5)
menuText.Size = UDim2.fromScale(0.9, 0.7)
menuText.Text = "Sodas · Shakes · Coffee"
menuText.TextScaled = true
menuText.FontFace = Theme.DisplayFont
menuText.TextColor3 = look.MenuInk
menuText.Parent = menuGui
menuGui.Parent = menu
-- The bar's canopy, its posts at the back, never over a table
local barCanopyW = 12
box(barModel, "Canopy", barX + 3, FLOOR + 10, 0, barCanopyW, 0.6, barZ2 - barZ1 + 8, look.Metal, Enum.Material.SmoothPlastic)
for _, z in { barZ1 - 3, barZ2 + 3 } do
	box(barModel, "CanopyPost", backX + 2, FLOOR, z, 0.5, 10, 0.5, look.Metal, Enum.Material.SmoothPlastic)
end
for z = barZ1, barZ2, 8 do
	-- A cream shade with a small glowing core peeking out under it
	local shade = cylinder(barModel, "PendantShade", barX, FLOOR + 8.3, z, 0.55, 0.35, look.PendantShade, Enum.Material.SmoothPlastic, false)
	shade.CastShadow = false
	local core = ball(barModel, "PendantCore", Vector3.new(barX, FLOOR + 8.28, z), 0.3, look.Glow, Enum.Material.Neon)
	core.CastShadow = false
	box(barModel, "Cord", barX, FLOOR + 8.65, z, 0.06, 1.35, 0.06, look.Metal, Enum.Material.SmoothPlastic, false)
	glow(core, 1.1, 12, look.Glow)
end
-- High tables and planters on the east terrace's corners
for _, z in { barZ1 - 14, barZ2 + 14 } do
	cylinder(loungeModel, "HighTable", barX - 6, FLOOR, z, 2.4, 3.6, look.Stone, Enum.Material.SmoothPlastic)
	claim("high table", barX - 6, z, 2.4, 2.4)
	planter(greenModel, deck.maxX - 4, z, 4, 8, true, 14)
end
lampPost(loungeModel, barX - 12, barZ1 - 20)
lampPost(loungeModel, barX - 12, barZ2 + 20)

-- One warm light over each table's felt
local tables = workspace:FindFirstChild("Tables")
if tables then
	for _, model in tables:GetChildren() do
		local felt = model:FindFirstChild("Felt", true)
		if felt and felt:IsA("BasePart") then
			local anchor = box(
				lightsModel,
				model.Name,
				felt.Position.X,
				felt.Position.Y + felt.Size.Y / 2 + roof.TableLightHeight,
				felt.Position.Z,
				0.2,
				0.2,
				0.2,
				look.TableLight,
				Enum.Material.SmoothPlastic,
				false
			)
			anchor.Transparency = 1
			anchor.CanQuery = false
			anchor.CastShadow = false
			glow(anchor, roof.TableLightBrightness, roof.TableLightRange, look.TableLight)
		end
	end
end

-- Checks before anything in the place changes ---------------------------------------------------------------------------

local problem: string? = nil
-- Props stay out of the table area (east of the spawn area, inside the old room) and off the spawn pad
local tableArea = { minX = room.dividerX, maxX = room.maxX, minZ = room.minZ, maxZ = room.maxZ }
for _, prop in props do
	if prop.minX < tableArea.maxX and prop.maxX > tableArea.minX and prop.minZ < tableArea.maxZ and prop.maxZ > tableArea.minZ then
		problem = `{prop.name} at ({(prop.minX + prop.maxX) / 2}, {(prop.minZ + prop.maxZ) / 2}) is in the table area`
		break
	end
	local dx, dz = math.max(prop.minX - spawnX, 0, spawnX - prop.maxX), math.max(prop.minZ - spawnZ, 0, spawnZ - prop.maxZ)
	if math.sqrt(dx * dx + dz * dz) < 6 then
		problem = `{prop.name} crowds the spawn pad`
		break
	end
	if prop.minX < deck.minX or prop.maxX > deck.maxX or prop.minZ < deck.minZ or prop.maxZ > deck.maxZ then
		problem = `{prop.name} hangs off the deck`
		break
	end
end
if not spawnPad then
	problem = problem or "no SpawnLocation in Workspace"
end

-- Install --------------------------------------------------------------------------------------------------------------

local recording = ChangeHistoryService:TryBeginRecording("Build rooftop")
local moved: { { item: Instance, parent: Instance? } } = {}
local lightingBefore: { [string]: any } = {}
local spawnBefore: CFrame? = nil
local paintBefore: { color: Color3, material: string, decal: number? }? = nil
local ok, err = pcall(function()
	if problem then
		error(problem, 0)
	end
	local keep = retired()
	-- The lodge and its ground, kept in ServerStorage, never deleted
	for _, name in { "Lodge", "Baseplate" } do
		local item = workspace:FindFirstChild(name)
		if item then
			table.insert(moved, { item = item, parent = item.Parent })
			local older = keep:FindFirstChild(name)
			if older then
				error(`ServerStorage.RetiredLodge already holds a {name}; restore or remove it first`, 0)
			end
			item.Parent = keep
		end
	end
	-- The lodge's lighting, saved once, then the sunset
	local sunset = Theme.Sunset
	for _, key in LIGHTING_KEYS do
		lightingBefore[key] = (Lighting :: any)[key]
		if keep:GetAttribute("Lighting" .. key) == nil then
			keep:SetAttribute("Lighting" .. key, (Lighting :: any)[key])
		end
		if sunset[key] ~= nil then
			(Lighting :: any)[key] = sunset[key]
		end
	end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	for key, value in sunset.Atmosphere do
		(atmosphere :: any)[key] = value
	end
	atmosphere.Parent = Lighting
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Intensity, bloom.Size, bloom.Threshold = sunset.Bloom.Intensity, sunset.Bloom.Size, sunset.Bloom.Threshold
	end
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays then
		rays.Intensity, rays.Spread = sunset.SunRays.Intensity, sunset.SunRays.Spread
	end
	local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if grade then
		grade.Brightness, grade.Contrast = sunset.Grade.Brightness, sunset.Grade.Contrast
		grade.Saturation, grade.TintColor = sunset.Grade.Saturation, sunset.Grade.Tint
	end
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover, clouds.Density, clouds.Color = sunset.Clouds.Cover, sunset.Clouds.Density, sunset.Clouds.Color
	clouds.Parent = workspace.Terrain
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		if keep:GetAttribute("SkySunAngularSize") == nil then
			keep:SetAttribute("SkySunAngularSize", sky.SunAngularSize)
		end
		sky.SunAngularSize = sunset.SunAngularSize
		if keep:GetAttribute("SkyStarCount") == nil then
			keep:SetAttribute("SkyStarCount", sky.StarCount)
		end
		sky.StarCount = sunset.StarCount
		if keep:GetAttribute("SkyMoonAngularSize") == nil then
			keep:SetAttribute("SkyMoonAngularSize", sky.MoonAngularSize)
		end
		sky.MoonAngularSize = sunset.MoonAngularSize
	end
	workspace.GlobalWind = sunset.Wind
	-- The spawn pad, facing west over the sunset terrace
	local pad = spawnPad :: SpawnLocation
	spawnBefore = pad.CFrame
	if keep:GetAttribute("SpawnCFrame") == nil then
		keep:SetAttribute("SpawnCFrame", pad.CFrame)
	end
	pad.CFrame = CFrame.lookAt(Vector3.new(spawnX, RUG_TOP - pad.Size.Y / 2, spawnZ), Vector3.new(spawnX - 1, RUG_TOP - pad.Size.Y / 2, spawnZ))
	-- The pad becomes the rust rug: its paint saved once, its stock decal hidden (kept, not deleted)
	local paint = padPaint(pad)
	paintBefore = paint
	if keep:GetAttribute("SpawnColor") == nil then
		keep:SetAttribute("SpawnColor", paint.color)
		keep:SetAttribute("SpawnMaterial", paint.material)
		if paint.decal then
			keep:SetAttribute("SpawnDecalTransparency", paint.decal)
		end
	end
	setPadPaint(pad, look.Rug, "SmoothPlastic", 1)
	-- Replace an earlier rooftop: it only leaves the place, so Studio's undo can bring it back
	local old = workspace:FindFirstChild("Rooftop")
	stage.Parent = workspace
	if old then
		old.Parent = nil
	end
end)
if not ok then
	stage.Parent = nil
	for _, entry in moved do
		entry.item.Parent = entry.parent
	end
	for key, value in lightingBefore do
		(Lighting :: any)[key] = value
	end
	if spawnBefore and spawnPad then
		spawnPad.CFrame = spawnBefore
	end
	if paintBefore and spawnPad then
		setPadPaint(spawnPad, paintBefore.color, paintBefore.material, paintBefore.decal)
	end
end
if recording then
	ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error(`Rooftop build failed; the place is as it was: {err}`, 0)
end
print(
	string.format(
		"Built the rooftop: %.0f × %.0f stud deck, %d parts, the lodge kept in ServerStorage.RetiredLodge. Save the place.",
		deckW,
		deckD,
		count
	)
)
