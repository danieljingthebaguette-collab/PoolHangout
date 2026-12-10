--!strict
-- Builds the lodge's room into Workspace.Lodge, from Config.Lodge through Shared/TableLayout, all from parts: a plank
-- floor; plank walls in three tones over dark wainscoting, with timber posts, windows and a lintelled entrance; a
-- gabled roof with exposed rafters, tie beams and king posts; a lantern over every table; and the props: a counter
-- serving sodas, milkshakes and coffee, a stone fireplace with a couch and armchairs, benches, shelves, picture frames,
-- rugs and low-poly plants, none mirroring each other; outside, a railed porch, painted ground in two greens with a
-- darker band at the tree line, faceted pines and a ring of far hills, so the horizon never shows bare. Moves the
-- SpawnLocation to the spawn spot and lays it flat on its rug, moves the old Workspace.Lamps (two bare lights) to
-- ServerStorage.RetiredLamps now that every table has a lantern, and removes the old TestFloor once the new floor is
-- in. tools/BuildTable.luau places the tables; run this first, then it.
--
-- Lodge.Overhead (roof, rafters, beams, lanterns) is a Persistent model: the top-down camera sits far above it, so
-- Client/TopDownView hides it on your own screen while the view is on. Nothing outside Overhead may stand over a table.
-- Props keep out of every table's reach, the aisle and the entrances; beside the tables they stay within
-- Config.Lodge.WallPropDepth of a wall. The build checks all of that before it changes the place.
--
-- Not synced to Studio. Run it in Studio's command bar in edit mode, or have Claude run it through the MCP's
-- execute_luau. Running it again rebuilds the room the same way. Save the place afterwards.
-- Like BuildTable: everything is staged and checked before anything in the place changes, and a failure puts back
-- what it moved. From the command bar the run is one undo step; another tool's open recording is left alone.

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):Clone()) :: any
local TableLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TableLayout")) :: any

local lodge = Config.Lodge
local room = TableLayout.room()
local slots = TableLayout.slots()
local reachX, reachZ = TableLayout.reach()

-- Painted, matte colors (docs/STYLE.md): warm browns and reds, honey trim, greens from the plants, the felt the
-- strongest color in the room
local FLOOR_BASE = Color3.fromRGB(84, 54, 34) -- also the seams between planks
-- A shade darker than the first pass, so the floor between tables sits in shadow and the felt leads
local PLANK_TONES = { Color3.fromRGB(128, 86, 56), Color3.fromRGB(138, 94, 61), Color3.fromRGB(147, 102, 66) }
local WALL_SEAM = Color3.fromRGB(62, 40, 27) -- behind the wall planks, showing between them
local WALL_TONES = { Color3.fromRGB(132, 86, 55), Color3.fromRGB(144, 95, 60), Color3.fromRGB(122, 79, 50) }
local WAINSCOT = Color3.fromRGB(96, 50, 36)
local BATTEN = Color3.fromRGB(80, 41, 30)
local TRIM = Color3.fromRGB(184, 134, 88) -- rails, sills, window and door frames
local TIMBER = Color3.fromRGB(72, 45, 30) -- posts, beams, rafters
-- Dark ceiling boards (about #4A2A18), so the room's top recedes and the lanterns' pools read
local ROOF_TONES = { Color3.fromRGB(74, 42, 24), Color3.fromRGB(80, 46, 27), Color3.fromRGB(68, 39, 22) }
-- Rugs stay muted: side red (#ED105D) means side A and gold (#F8D734) the turn, so no floor piece uses either
local RUNNER_COLOR = Color3.fromRGB(106, 46, 30) -- #6A2E1E, dark rust
local RUNNER_EDGE = Color3.fromRGB(194, 146, 123) -- #C2927B, the palette's tan
local RUG_RUST, RUG_UMBER = Color3.fromRGB(124, 62, 40), Color3.fromRGB(88, 52, 36)
local STONE_TONES = { Color3.fromRGB(134, 120, 106), Color3.fromRGB(118, 105, 93), Color3.fromRGB(148, 134, 118) }
local STONE_TOP = Color3.fromRGB(170, 156, 138)
local SOOT = Color3.fromRGB(34, 24, 20)
local LOG = Color3.fromRGB(98, 60, 38)
local FLAME_TONES = { Color3.fromRGB(255, 140, 48), Color3.fromRGB(255, 196, 84) }
local LIGHT_COLOR = Color3.fromRGB(255, 212, 156)
local LANTERN_GLOW = Color3.fromRGB(255, 196, 106) -- #FFC46A, amber
local WINDOW_PANE = Color3.fromRGB(255, 226, 168)
local FIRE_LIGHT = Color3.fromRGB(255, 160, 90)
local RUG_RED, RUG_MUSTARD = Color3.fromRGB(146, 54, 40), Color3.fromRGB(206, 152, 62)
local RUG_CREAM, RUG_GREEN = Color3.fromRGB(236, 220, 188), Color3.fromRGB(64, 98, 62)
local SOFA, SOFA_DARK = Color3.fromRGB(172, 82, 52), Color3.fromRGB(140, 64, 42)
local CHAIR, CUSHION = Color3.fromRGB(198, 142, 66), Color3.fromRGB(238, 224, 196)
local LEAF_TONES = { Color3.fromRGB(70, 128, 64), Color3.fromRGB(88, 146, 70), Color3.fromRGB(58, 108, 58) }
local LEAF_TOP = Color3.fromRGB(120, 172, 86)
local SOIL = Color3.fromRGB(62, 44, 32)
-- Pots in a few glazes, each a body and a darker rim, so no two neighbours match
local POT_TONES = {
	{ Color3.fromRGB(188, 100, 64), Color3.fromRGB(160, 82, 52) }, -- terracotta
	{ Color3.fromRGB(222, 206, 176), Color3.fromRGB(186, 168, 138) }, -- cream glaze
	{ Color3.fromRGB(70, 92, 84), Color3.fromRGB(52, 70, 64) }, -- slate green
	{ Color3.fromRGB(150, 84, 58), Color3.fromRGB(116, 62, 42) }, -- dark clay
}
-- Painted ground in two greens, a darker band at the tree line, and the far hills
local GROUND_DARK, GROUND_LIGHT = Color3.fromRGB(78, 107, 52), Color3.fromRGB(92, 122, 60) -- #4E6B34, #5C7A3C
local GROUND_BAND = Color3.fromRGB(58, 82, 40)
local PATH = Color3.fromRGB(150, 118, 84)
local HILL_TONES = { Color3.fromRGB(66, 94, 62), Color3.fromRGB(80, 106, 70), Color3.fromRGB(96, 116, 84) }
local TRUNK = Color3.fromRGB(92, 62, 42)
local PINE_TONES = { Color3.fromRGB(52, 92, 56), Color3.fromRGB(64, 108, 62), Color3.fromRGB(46, 80, 52) }
local PINE_TOP = Color3.fromRGB(88, 128, 72) -- the faces that point up are a little lighter
local COUNTER_FRONT, COUNTER_TOP = Color3.fromRGB(126, 72, 44), Color3.fromRGB(190, 140, 92)
local COFFEE_MACHINE, MACHINE_DARK = Color3.fromRGB(178, 60, 46), Color3.fromRGB(46, 36, 30)
local SHAKE_MACHINE, MACHINE_LIGHT = Color3.fromRGB(232, 168, 160), Color3.fromRGB(214, 206, 192)
local CUP = Color3.fromRGB(246, 239, 224)
local CUP_TONES = {
	Color3.fromRGB(214, 70, 58),
	Color3.fromRGB(70, 120, 196),
	Color3.fromRGB(232, 184, 64),
	Color3.fromRGB(120, 176, 110),
}
local SHAKE_TONES = { Color3.fromRGB(240, 170, 186), Color3.fromRGB(150, 98, 70), Color3.fromRGB(246, 232, 200) }
local BOOK_TONES = {
	Color3.fromRGB(150, 56, 44),
	Color3.fromRGB(62, 92, 70),
	Color3.fromRGB(196, 146, 70),
	Color3.fromRGB(86, 70, 110),
	Color3.fromRGB(176, 104, 62),
	Color3.fromRGB(70, 96, 128),
}
local PAINT_SKY = { Color3.fromRGB(246, 196, 128), Color3.fromRGB(176, 206, 214), Color3.fromRGB(238, 170, 120) }
local PAINT_HILLS = { Color3.fromRGB(96, 140, 84), Color3.fromRGB(70, 112, 74), Color3.fromRGB(128, 104, 120) }
local PLANK_WIDTH, SEAM = 2, 0.08
-- The SpawnLocation, laid flat on its rug: studs across, and thin enough that no side face shows
local SPAWN_PAD, SPAWN_THICKNESS = 12, 0.1
local MATTE = Enum.Material.SmoothPlastic

-- Seeded, so a rebuild gives the same room
local seed = 20261130
local function random(): number
	seed = seed * 16807 % 2147483647
	return seed / 2147483647
end
local function pick<T>(list: { T }): T
	return list[1 + math.floor(random() * #list)]
end

type PartOptions = { class: string?, material: Enum.Material?, shape: Enum.PartType?, shadow: boolean? }

-- A part of any size at any CFrame
local function piece(name: string, size: Vector3, cframe: CFrame, color: Color3, options: PartOptions?): BasePart
	local o: PartOptions = options or {}
	local item = Instance.new(o.class or "Part") :: BasePart
	item.Name = name
	item.Anchored = true
	item.Material = o.material or MATTE
	item.Color = color
	item.TopSurface = Enum.SurfaceType.Smooth
	item.BottomSurface = Enum.SurfaceType.Smooth
	if o.shape and item:IsA("Part") then
		item.Shape = o.shape
	end
	item.Size = size
	item.CFrame = cframe
	if o.shadow == false then
		item.CastShadow = false
	end
	return item
end

-- An axis-aligned block between two corners
local function block(
	name: string,
	x0: number,
	x1: number,
	y0: number,
	y1: number,
	z0: number,
	z1: number,
	color: Color3
): BasePart
	return piece(
		name,
		Vector3.new(math.abs(x1 - x0), y1 - y0, math.abs(z1 - z0)),
		CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		color
	)
end

local recording = ChangeHistoryService:TryBeginRecording("Build lodge")
local stage = Instance.new("Folder")
stage.Name = "Lodge"
local counts: { [string]: number } = {}
local function add(item: Instance, parent: Instance?): any
	counts[item.Name] = (counts[item.Name] or 0) + 1
	item.Parent = parent or stage
	return item
end
local function folder(name: string, parent: Instance?): Folder
	local item = Instance.new("Folder")
	item.Name = name
	item.Parent = parent or stage
	return item
end
local function model(name: string, parent: Instance): Model
	local item = Instance.new("Model")
	item.Name = name
	item.Parent = parent
	return item
end

local top, t = lodge.FloorTop, lodge.WallThickness
local minX, maxX, minZ, maxZ = room.minX, room.maxX, room.minZ, room.maxZ
local wallTop = top + lodge.WallHeight
local feltTop = lodge.FeltCentreY + 0.2
local gap = lodge.EntranceWidth / 2
local dividerX = room.dividerX
local planksTop = top + 0.045

-- The roof's underside: on the walls' tops at the side walls, rising to the ridge over the aisle
local function roofUnderside(z: number): number
	return wallTop + lodge.RoofRise * (1 - math.abs(z) / maxZ)
end

-- Where a wall's inside face is, at `u` along it, on the floor, looking into the room: local +X runs along the wall,
-- +Y up, and −Z (the look direction) into the room
local function wallCF(side: string, u: number): CFrame
	if side == "N" then
		return CFrame.lookAt(Vector3.new(u, top, maxZ), Vector3.new(u, top, maxZ - 1))
	elseif side == "S" then
		return CFrame.lookAt(Vector3.new(u, top, minZ), Vector3.new(u, top, minZ + 1))
	elseif side == "E" then
		return CFrame.lookAt(Vector3.new(maxX, top, u), Vector3.new(maxX - 1, top, u))
	end
	return CFrame.lookAt(Vector3.new(minX, top, u), Vector3.new(minX + 1, top, u))
end
-- A block on a wall: centred `x` along it, from `y0` to `y1` above the floor, from `d0` to `d1` out from its face
local function onWall(
	name: string,
	cf: CFrame,
	x: number,
	width: number,
	y0: number,
	y1: number,
	d0: number,
	d1: number,
	color: Color3,
	options: PartOptions?
): BasePart
	return piece(
		name,
		Vector3.new(width, y1 - y0, d1 - d0),
		cf * CFrame.new(x, (y0 + y1) / 2, -(d0 + d1) / 2),
		color,
		options
	)
end

-- Openings in each wall, in its own run (u) and height above the floor
type Hole = { u0: number, u1: number, y0: number, y1: number }
local windowHalf = lodge.WindowWidth / 2
local sill, head = lodge.WindowSill, lodge.WindowHead
local function window(u: number): Hole
	return { u0 = u - windowHalf, u1 = u + windowHalf, y0 = sill, y1 = head }
end
-- Windows face the tables' columns on the long walls and each row on the east wall; the spawn area gets one each side
-- on the west wall
local columns: { number } = {}
for _, slot in slots do
	if slot.built and not table.find(columns, slot.x) then
		table.insert(columns, slot.x)
	end
end
table.sort(columns)
local holes: { [string]: { Hole } } = { N = {}, S = {}, E = {}, W = {} }
for _, x in columns do
	table.insert(holes.N, window(x))
	table.insert(holes.S, window(x))
end
table.insert(holes.E, window(-lodge.PitchZ / 2))
table.insert(holes.E, window(lodge.PitchZ / 2))
table.insert(holes.W, window(-14))
table.insert(holes.W, window(14))
table.insert(holes.W, { u0 = -gap, u1 = gap, y0 = 0, y1 = lodge.DoorHeight })
-- Each wall's run, from end to end of its inside face
local runs: { [string]: { number } } =
	{ N = { minX, maxX }, S = { minX, maxX }, E = { minZ, maxZ }, W = { minZ, maxZ } }
-- The long walls' local +X runs east on the north wall but west on the south one, and the east wall's runs north to
-- south; holes and props use world coordinates, so this turns a world coordinate into the wall's own run
local function along(side: string, u: number): number
	if side == "S" then
		return -u
	elseif side == "E" then
		return -u
	end
	return u
end

-- Splits the strip [a, b] × [y0, y1] around the holes, calling `emit` with each solid piece (in world run coordinates)
local function aroundHoles(
	list: { Hole },
	a: number,
	b: number,
	y0: number,
	y1: number,
	emit: (u0: number, u1: number, y0: number, y1: number) -> ()
)
	-- The holes this strip crosses, in order along it
	local cuts: { Hole } = {}
	for _, hole in list do
		if hole.y0 < y1 - 1e-6 and hole.y1 > y0 + 1e-6 and hole.u1 > a and hole.u0 < b then
			table.insert(cuts, hole)
		end
	end
	table.sort(cuts, function(p, q)
		return p.u0 < q.u0
	end)
	local u = a
	for _, hole in cuts do
		if hole.u0 > u + 1e-6 then
			emit(u, hole.u0, y0, y1)
		end
		-- Above and below the hole, where the strip reaches past it
		if hole.y0 > y0 + 1e-6 then
			emit(math.max(hole.u0, u), hole.u1, y0, math.min(hole.y0, y1))
		end
		if hole.y1 < y1 - 1e-6 then
			emit(math.max(hole.u0, u), hole.u1, math.max(hole.y1, y0), y1)
		end
		u = math.max(u, hole.u1)
	end
	if b > u + 1e-6 then
		emit(u, b, y0, y1)
	end
end

-- Keep-out areas on the floor plan, as {x0, x1, z0, z1}: every table's reach, the aisle between the rows, and the way
-- in from the entrance to the tables
local keepOut: { { number } } = {}
for _, slot in slots do
	if slot.built then
		table.insert(keepOut, { slot.x - reachX, slot.x + reachX, slot.z - reachZ, slot.z + reachZ })
	end
end
local aisleHalf = lodge.PitchZ / 2 - reachZ
table.insert(keepOut, { dividerX - 1, maxX, -aisleHalf, aisleHalf })
table.insert(keepOut, { minX - 12, dividerX + 1, -gap, gap })

local ok, problem = pcall(function()
	---------------------------------------------------------------------------------------------------------------- floor
	-- One base slab under the walls too, and planks in three close tones in staggered rows along x
	add(block("Floor", minX - t, maxX + t, top - 1, top, minZ - t, maxZ + t, FLOOR_BASE))
	local planks = folder("Planks")
	local z = minZ
	while z < maxZ - 1e-6 do
		local z1 = math.min(z + PLANK_WIDTH, maxZ)
		local x = minX - random() * 6
		while x < maxX - 1e-6 do
			local x1 = math.min(x + 4 + math.floor(random() * 11), maxX)
			local x0 = math.max(x, minX)
			if x1 - x0 > SEAM * 2 then
				add(
					block(
						"Plank",
						x0 + SEAM / 2,
						x1 - SEAM / 2,
						top - 0.005,
						planksTop,
						z + SEAM / 2,
						z1 - SEAM / 2,
						pick(PLANK_TONES)
					),
					planks
				)
			end
			x = x1
		end
		z = z1
	end
	-- Runner along the central aisle, from the divider to the far wall: muted dark rust with a thin tan stripe near
	-- each edge, flat on the planks
	local half = lodge.AisleWidth / 2
	add(block("Runner", dividerX, maxX, planksTop, top + 0.065, -half, half, RUNNER_COLOR)).CastShadow = false
	for _, s in { 1, -1 } do
		local z0, z1 = s * (half - 0.45), s * (half - 0.3)
		add(
			block(
				"RunnerEdge",
				dividerX,
				maxX,
				top + 0.065,
				top + 0.07,
				math.min(z0, z1),
				math.max(z0, z1),
				RUNNER_EDGE
			)
		).CastShadow =
			false
	end

	---------------------------------------------------------------------------------------------------------------- walls
	local walls = folder("Walls")
	-- The tie beams' spots along the room, which the posts on the long walls hold up: the middle of the spawn area,
	-- the divider's line, and between and past the tables' columns
	local beamXs: { number } = { (minX + dividerX) / 2, dividerX + 4 }
	for i = 1, #columns - 1 do
		table.insert(beamXs, (columns[i] + columns[i + 1]) / 2)
	end
	table.insert(beamXs, maxX - 4)
	local wainscot = lodge.WainscotHeight
	for _, side in { "N", "S", "E", "W" } do
		local wall = model(`Wall{side}`, walls)
		counts[wall.Name] = (counts[wall.Name] or 0) + 1
		local run, list = runs[side], holes[side]
		local cf0 = wallCF(side, 0)
		-- Pieces in world run coordinates: turned into the wall's own run for placing
		local function strip(
			name: string,
			u0: number,
			u1: number,
			y0: number,
			y1: number,
			d0: number,
			d1: number,
			color: Color3,
			options: PartOptions?
		): BasePart
			local a, b = along(side, u0), along(side, u1)
			return add(onWall(name, cf0, (a + b) / 2, math.abs(b - a), y0, y1, d0, d1, color, options), wall)
		end
		-- The wall itself, dark, out to its corners, with the openings cut out: it shows in the seams between planks
		local ext = t
		aroundHoles(list, run[1] - ext, run[2] + ext, 0, lodge.WallHeight, function(u0, u1, y0, y1)
			strip("Backing", u0, u1, y0, y1, -t, 0, WALL_SEAM)
		end)
		-- Upper wall: horizontal planks in three tones, a seam's gap apart
		local y = wainscot
		while y < lodge.WallHeight - 1e-6 do
			local y1 = math.min(y + PLANK_WIDTH, lodge.WallHeight)
			local tone = pick(WALL_TONES)
			aroundHoles(list, run[1], run[2], y + SEAM / 2, y1 - SEAM / 2, function(u0, u1, a, b)
				strip("WallPlank", u0, u1, a, b, 0, 0.12, tone, { shadow = false })
			end)
			y = y1
		end
		-- Wainscoting: a dark baseboard, a red-brown panel with battens, and a honey rail on top
		aroundHoles(list, run[1], run[2], 0, 0.7, function(u0, u1, a, b)
			strip("Baseboard", u0, u1, a, b, 0, 0.3, BATTEN, { shadow = false })
		end)
		aroundHoles(list, run[1], run[2], 0.7, wainscot - 0.3, function(u0, u1, a, b)
			strip("Wainscot", u0, u1, a, b, 0, 0.14, WAINSCOT, { shadow = false })
		end)
		aroundHoles(list, run[1], run[2], wainscot - 0.3, wainscot + 0.1, function(u0, u1, a, b)
			strip("ChairRail", u0, u1, a, b, 0, 0.34, TRIM, { shadow = false })
		end)
		local u = run[1] + 2
		while u < run[2] - 1 do
			local inHole = false
			for _, hole in list do
				if hole.y0 < wainscot and u > hole.u0 - 0.5 and u < hole.u1 + 0.5 then
					inHole = true
				end
			end
			if not inHole then
				strip("Batten", u - 0.15, u + 0.15, 0.7, wainscot - 0.3, 0.14, 0.24, BATTEN, { shadow = false })
			end
			u += 3
		end
		-- A top plate under the roof
		strip("TopPlate", run[1], run[2], lodge.WallHeight - 0.9, lodge.WallHeight, 0, 0.7, TIMBER, { shadow = false })
		-- Windows and the door: a honey frame, a deep sill and a cross of mullions in each window
		for _, hole in list do
			local w = 0.4
			if hole.y0 > 0 then
				strip("WindowSill", hole.u0 - 0.5, hole.u1 + 0.5, hole.y0 - 0.35, hole.y0, -0.3, 0.55, TRIM)
				strip("WindowFrame", hole.u0 - w, hole.u1 + w, hole.y1, hole.y1 + w, 0, 0.25, TRIM)
				strip("WindowFrame", hole.u0 - w, hole.u0, hole.y0, hole.y1, 0, 0.25, TRIM)
				strip("WindowFrame", hole.u1, hole.u1 + w, hole.y0, hole.y1, 0, 0.25, TRIM)
				local mid = (hole.u0 + hole.u1) / 2
				strip("Mullion", mid - 0.12, mid + 0.12, hole.y0, hole.y1, -0.6, -0.4, TRIM, { shadow = false })
				local cross = hole.y0 + (hole.y1 - hole.y0) * 0.6
				strip("Mullion", hole.u0, hole.u1, cross - 0.12, cross + 0.12, -0.6, -0.4, TRIM, { shadow = false })
				-- A warm pane, a little see-through: daylight glows through it, and it stops a player's camera at the
				-- wall (Roblox's camera passes anything see-through past 25% or that doesn't collide), so a camera behind
				-- a seat by a window never slips outside
				local pane =
					strip("WindowPane", hole.u0, hole.u1, hole.y0, hole.y1, -0.8, -0.7, WINDOW_PANE, { shadow = false })
				pane.Transparency = 0.2
			else
				-- The doorway: thick posts and a lintel
				strip("DoorFrame", hole.u0 - 0.8, hole.u0, 0, hole.y1 + 0.8, -t, 0.45, TIMBER)
				strip("DoorFrame", hole.u1, hole.u1 + 0.8, 0, hole.y1 + 0.8, -t, 0.45, TIMBER)
				strip("DoorFrame", hole.u0 - 0.8, hole.u1 + 0.8, hole.y1, hole.y1 + 0.8, -t, 0.45, TIMBER)
			end
		end
		-- Timber posts on the long walls, under each tie beam, and in every corner
		if side == "N" or side == "S" then
			for _, bx in beamXs do
				strip("Post", bx - 0.6, bx + 0.6, 0, lodge.WallHeight, 0, 0.8, TIMBER)
			end
		end
		strip("Post", run[1], run[1] + 1, 0, lodge.WallHeight, 0, 0.8, TIMBER)
		strip("Post", run[2] - 1, run[2], 0, lodge.WallHeight, 0, 0.8, TIMBER)
	end
	-- The low divider between the spawn area and the tables, open on the aisle, with a honey cap
	local dividerTop = top + lodge.DividerHeight
	add(block("Divider", dividerX - 0.3, dividerX + 0.3, top, dividerTop, minZ, -gap, WAINSCOT), walls)
	add(block("Divider", dividerX - 0.3, dividerX + 0.3, top, dividerTop, gap, maxZ, WAINSCOT), walls)
	add(block("DividerCap", dividerX - 0.5, dividerX + 0.5, dividerTop, dividerTop + 0.25, minZ, -gap, TRIM), walls)
	add(block("DividerCap", dividerX - 0.5, dividerX + 0.5, dividerTop, dividerTop + 0.25, gap, maxZ, TRIM), walls)
	-- The gables above the end walls, under the roof: two wedges at each end, tall at the ridge
	local span = maxZ + t
	for _, x in { minX - t / 2, maxX + t / 2 } do
		for _, s in { 1, -1 } do
			local rise = lodge.RoofRise * span / maxZ
			local centre = Vector3.new(x, wallTop + rise / 2, s * span / 2)
			-- A wedge is tall at its back (+Z) and comes down to nothing at its front (the way it looks)
			add(
				piece(
					"Gable",
					Vector3.new(t, rise, span),
					CFrame.lookAt(centre, centre + Vector3.new(0, 0, s)),
					WALL_SEAM,
					{ class = "WedgePart" }
				),
				walls
			)
		end
	end

	------------------------------------------------------------------------------------------------------------- overhead
	-- Everything above the walls' tops, and the lanterns: hidden on your own screen in the top-down view
	local overhead = Instance.new("Model")
	overhead.Name = "Overhead"
	overhead.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	overhead.Parent = stage
	local roof = folder("Roof", overhead)
	local slopeLength = math.sqrt(maxZ * maxZ + lodge.RoofRise * lodge.RoofRise)
	local slope = math.atan2(lodge.RoofRise, maxZ)
	local overhang = 1.5
	local roofMinX, roofMaxX = minX - t - overhang, maxX + t + overhang
	local roofLength = roofMaxX - roofMinX
	local roofMidX = (roofMinX + roofMaxX) / 2
	-- A frame on each slope: from the ridge (0) down to the eave, local +Y up out of the roof
	local function slopeCF(s: number, along_: number, up: number): CFrame
		local ridge = CFrame.new(roofMidX, wallTop + lodge.RoofRise, 0)
		-- Turn about x so local −Z runs down the slope towards side s
		local frame = ridge * CFrame.Angles(if s > 0 then slope else -slope, 0, 0)
		local down = if s > 0 then 1 else -1
		return frame * CFrame.new(0, up, down * along_)
	end
	for _, s in { 1, -1 } do
		local length = slopeLength + (t + overhang) / math.cos(slope)
		-- The roof's shell, dark, showing in the seams between the boards
		add(
			piece("RoofShell", Vector3.new(roofLength, 0.6, length), slopeCF(s, length / 2, 0.3 + 0.2), WALL_SEAM),
			roof
		)
		-- Boards along the room on its underside, in three tones
		local a = 0
		while a < length - 1e-6 do
			local b = math.min(a + PLANK_WIDTH, length)
			add(
				piece(
					"RoofBoard",
					Vector3.new(roofLength, 0.2, b - a - SEAM),
					slopeCF(s, (a + b) / 2, 0.1),
					pick(ROOF_TONES),
					{ shadow = false }
				),
				roof
			)
			a = b
		end
		-- Exposed rafters under the boards
		local x = minX + 1
		while x < maxX - 0.5 do
			local rafter = slopeLength - 0.6
			add(
				piece(
					"Rafter",
					Vector3.new(0.5, 0.8, rafter),
					slopeCF(s, rafter / 2 + 0.3, -0.4) + Vector3.new(x - roofMidX, 0, 0),
					TIMBER,
					{ shadow = false }
				),
				roof
			)
			x += lodge.RafterSpacing
		end
	end
	add(
		piece(
			"Ridge",
			Vector3.new(maxX - minX, 1.2, 1),
			CFrame.new((minX + maxX) / 2, wallTop + lodge.RoofRise - 0.6, 0),
			TIMBER,
			{ shadow = false }
		),
		roof
	)
	-- A cap over the ridge, where the two slopes meet, so no daylight slips through the seam
	add(
		piece(
			"RidgeCap",
			Vector3.new(roofLength, 0.8, 2.4),
			CFrame.new(roofMidX, wallTop + lodge.RoofRise + 0.7, 0),
			WALL_SEAM
		),
		roof
	)
	-- Purlins along the room over each row of tables, which the lanterns hang from
	for _, s in { 1, -1 } do
		local pz = s * lodge.PitchZ / 2
		add(
			piece(
				"Purlin",
				Vector3.new(maxX - minX, 0.7, 0.7),
				CFrame.new((minX + maxX) / 2, roofUnderside(pz) - 0.8 - 0.35, pz),
				TIMBER,
				{ shadow = false }
			),
			roof
		)
	end
	-- Trusses: a tie beam across the room on each pair of posts, a king post up to the ridge, and two struts
	local beams = folder("Beams", overhead)
	for _, bx in beamXs do
		local tieY = wallTop - 0.6
		add(
			piece("TieBeam", Vector3.new(1, 1.2, maxZ - minZ), CFrame.new(bx, tieY, 0), TIMBER, { shadow = false }),
			beams
		)
		local kingTop = wallTop + lodge.RoofRise - 1.2
		add(block("KingPost", bx - 0.4, bx + 0.4, tieY + 0.6, kingTop, -0.4, 0.4, TIMBER), beams).CastShadow = false
		for _, s in { 1, -1 } do
			local from = Vector3.new(bx, tieY + 0.8, s * 0.4)
			local to = Vector3.new(bx, roofUnderside(maxZ * 0.55) - 0.8, s * maxZ * 0.55)
			add(
				piece(
					"Strut",
					Vector3.new(0.6, 0.6, (to - from).Magnitude),
					CFrame.lookAt((from + to) / 2, to),
					TIMBER,
					{ shadow = false }
				),
				beams
			)
		end
	end
	-- A lantern bar over every table: a wooden bar on two rods from the purlin, two lanterns with warm panes under
	-- it, and one PointLight below, so the felt's middle is the brightest thing in the room
	local lanterns = folder("Lanterns", overhead)
	for _, slot in slots do
		if slot.built then
			local lantern = model(`Lantern{slot.name:match("%d+")}`, lanterns)
			counts.Lantern = (counts.Lantern or 0) + 1
			local base = feltTop + lodge.LampHeight
			local barY = base + 2.2
			add(
				piece("Bar", Vector3.new(9, 0.4, 0.6), CFrame.new(slot.x, barY, slot.z), TIMBER, { shadow = false }),
				lantern
			)
			local purlinBottom = roofUnderside(slot.z) - 0.8 - 0.7
			for _, s in { -4, 4 } do
				add(
					block(
						"Rod",
						slot.x + s - 0.08,
						slot.x + s + 0.08,
						barY + 0.2,
						purlinBottom,
						slot.z - 0.08,
						slot.z + 0.08,
						TIMBER
					),
					lantern
				).CastShadow =
					false
			end
			for _, s in { -3, 3 } do
				local cx = slot.x + s
				local function part(name: string, size: Vector3, y: number, color: Color3, material: Enum.Material?)
					add(
						piece(name, size, CFrame.new(cx, y, slot.z), color, { material = material, shadow = false }),
						lantern
					)
				end
				part("Hook", Vector3.new(0.15, 0.6, 0.15), barY - 0.5, TIMBER)
				part("Cap", Vector3.new(1.6, 0.3, 1.6), base + 1.55, TIMBER)
				part("CapTop", Vector3.new(1, 0.25, 1), base + 1.8, TIMBER)
				part("Pane", Vector3.new(1.1, 1.1, 1.1), base + 0.85, LANTERN_GLOW, Enum.Material.Neon)
				part("Base", Vector3.new(1.4, 0.25, 1.4), base + 0.15, TIMBER)
				for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
					add(
						piece(
							"Corner",
							Vector3.new(0.18, 1.2, 0.18),
							CFrame.new(cx + c[1] * 0.6, base + 0.85, slot.z + c[2] * 0.6),
							TIMBER,
							{ shadow = false }
						),
						lantern
					)
				end
			end
			-- The light, on a small invisible part under the lanterns, LanternLightHeight over the felt: low enough that it
			-- fades out past the rails
			local spot = add(
				piece(
					"LightSpot",
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(slot.x, feltTop + lodge.LanternLightHeight, slot.z),
					LIGHT_COLOR,
					{ shadow = false }
				),
				lantern
			)
			spot.Transparency = 1
			spot.CanCollide = false
			spot.CanQuery = false
			spot.CanTouch = false
			local light = Instance.new("PointLight")
			light.Range = lodge.LanternRange
			light.Brightness = lodge.LanternBrightness
			light.Color = LIGHT_COLOR
			light.Shadows = true
			light.Parent = spot
			-- Out of reach and out of the way: a player's camera passes a lantern rather than snapping in front of it
			for _, item in lantern:GetDescendants() do
				if item:IsA("BasePart") then
					item.CanCollide = false
					item.CanQuery = false
					item.CanTouch = false
				end
			end
		end
	end

	---------------------------------------------------------------------------------------------------------------- props
	local props = folder("Props")
	-- A low-poly plant in a terracotta pot: tilted blocks of leaves in close greens, lighter on top; `tall` grows a
	-- trunk with its leaves up high
	local function plant(name: string, at: Vector3, size: number, tall: boolean): Model
		local m = model(name, props)
		local function leaf(position: Vector3, s: number, color: Color3)
			add(
				piece(
					"Leaf",
					Vector3.new(s, s * 0.8, s),
					CFrame.new(position)
						* CFrame.Angles(
							math.rad(random() * 40 - 20),
							math.rad(random() * 90),
							math.rad(random() * 40 - 20)
						),
					color,
					{ shadow = false }
				),
				m
			)
		end
		-- Each pot its own glaze, proportions and turn, so neighbouring plants never match
		local glaze = pick(POT_TONES)
		local potH = (0.9 + random() * 0.4) * size
		local potW = (1.15 + random() * 0.3) * size
		local turn = CFrame.Angles(0, math.rad(if random() > 0.5 then 45 else 0), 0)
		add(
			piece(
				"Pot",
				Vector3.new(potW, potH, potW),
				CFrame.new(at + Vector3.new(0, potH / 2, 0)) * turn,
				glaze[1],
				{ shadow = false }
			),
			m
		)
		add(
			piece(
				"PotRim",
				Vector3.new(potW + 0.2 * size, 0.25 * size, potW + 0.2 * size),
				CFrame.new(at + Vector3.new(0, potH, 0)) * turn,
				glaze[2],
				{ shadow = false }
			),
			m
		)
		add(
			piece(
				"Soil",
				Vector3.new(1.2 * size, 0.1, 1.2 * size),
				CFrame.new(at + Vector3.new(0, potH + 0.1, 0)),
				SOIL,
				{ shadow = false }
			),
			m
		)
		local crown = potH + 0.5 * size
		if tall then
			add(
				piece(
					"Trunk",
					Vector3.new(0.3 * size, 2.4 * size, 0.3 * size),
					CFrame.new(at + Vector3.new(0, potH + 1.2 * size, 0)),
					TRUNK,
					{ shadow = false }
				),
				m
			)
			crown = potH + 2.6 * size
		end
		local n = if tall then 7 else 5
		for i = 1, n do
			local angle = (i / n) * math.pi * 2 + random()
			local r = (0.25 + random() * 0.25) * size
			local h = crown + (random() * 0.9 - 0.2) * size
			leaf(
				at + Vector3.new(math.cos(angle) * r, h, math.sin(angle) * r),
				(0.7 + random() * 0.35) * size,
				pick(LEAF_TONES)
			)
		end
		leaf(at + Vector3.new(0, crown + 0.8 * size, 0), 0.9 * size, LEAF_TOP)
		return m
	end
	-- A big floor plant, `height` studs tall (3 to 4), but narrow enough (about 2 studs) to stand against a wall: a
	-- squat pot and long tilted leaf blades rising from it in tiers, the top ones lighter; `spread` (0 to 1) is how far
	-- they lean out
	local function bigPlant(at: Vector3, height: number, spread: number): Model
		local m = model("BigPlant", props)
		local glaze = pick(POT_TONES)
		local potH, potW = 1.1, 1.5
		add(
			piece(
				"Pot",
				Vector3.new(potW, potH, potW),
				CFrame.new(at + Vector3.new(0, potH / 2, 0)),
				glaze[1],
				{ shadow = false }
			),
			m
		)
		add(
			piece(
				"PotRim",
				Vector3.new(potW + 0.2, 0.25, potW + 0.2),
				CFrame.new(at + Vector3.new(0, potH, 0)),
				glaze[2],
				{ shadow = false }
			),
			m
		)
		add(
			piece(
				"Soil",
				Vector3.new(potW - 0.1, 0.1, potW - 0.1),
				CFrame.new(at + Vector3.new(0, potH + 0.1, 0)),
				SOIL,
				{ shadow = false }
			),
			m
		)
		local blades = 14
		for i = 1, blades do
			local tier = (i - 1) / (blades - 1) -- 0 at the bottom, 1 at the top
			local length = 1.3 + (height - potH - 1.3) * (0.55 + 0.45 * tier)
			local lean = math.rad((28 - 22 * tier + random() * 8) * spread)
			local angle = i * 2.4 + random() * 0.4
			-- A blade standing on the soil, leaning out by `lean` toward `angle`
			local cf = CFrame.new(at + Vector3.new(0, potH + 0.1, 0))
				* CFrame.Angles(0, angle, 0)
				* CFrame.Angles(lean, 0, 0)
				* CFrame.new(0, length / 2, 0)
			add(
				piece(
					"Blade",
					Vector3.new(0.75 + random() * 0.25, length, 0.18),
					cf,
					if tier > 0.75 then LEAF_TOP else pick(LEAF_TONES),
					{ shadow = false }
				),
				m
			)
		end
		return m
	end
	-- A rug: a border, its field, and two stripes across it (none when `stripe` is nil)
	local function rug(
		name: string,
		cx: number,
		cz: number,
		sx: number,
		sz: number,
		border: Color3,
		field: Color3,
		stripe: Color3?
	): Model
		local m = model(name, props)
		local y = planksTop
		add(block("RugBorder", cx - sx / 2, cx + sx / 2, y, y + 0.03, cz - sz / 2, cz + sz / 2, border), m)
		add(
			block(
				"RugField",
				cx - sx / 2 + 0.6,
				cx + sx / 2 - 0.6,
				y + 0.03,
				y + 0.05,
				cz - sz / 2 + 0.6,
				cz + sz / 2 - 0.6,
				field
			),
			m
		)
		local stripes: { number } = if stripe then { -0.25, 0.25 } else {}
		for _, f in stripes do
			assert(stripe)
			local along_ = if sx >= sz then "x" else "z"
			if along_ == "x" then
				local x = cx + f * sx
				add(
					block(
						"RugStripe",
						x - 0.35,
						x + 0.35,
						y + 0.05,
						y + 0.06,
						cz - sz / 2 + 0.6,
						cz + sz / 2 - 0.6,
						stripe
					),
					m
				)
			else
				local zz = cz + f * sz
				add(
					block(
						"RugStripe",
						cx - sx / 2 + 0.6,
						cx + sx / 2 - 0.6,
						y + 0.05,
						y + 0.06,
						zz - 0.35,
						zz + 0.35,
						stripe
					),
					m
				)
			end
		end
		for _, item in m:GetDescendants() do
			if item:IsA("BasePart") then
				item.CastShadow = false
				item.CanCollide = false
			end
		end
		return m
	end
	-- A plank bench against a wall, `width` long, at `u` along it (plain parts: you can stand on it, not sit). Three
	-- styles, so no two neighbours match: a two-slat back, a low single-board back, or backless with a cushion
	local BENCH_STYLES = { "slats", "low", "cushion" }
	local function bench(side: string, u: number, width: number, style: string)
		local m = model("Bench", props)
		local cf = wallCF(side, 0) * CFrame.new(along(side, u), 0, 0)
		add(piece("Seat", Vector3.new(width, 0.3, 1.5), cf * CFrame.new(0, 1.65, -1.05), COUNTER_TOP), m)
		add(
			piece(
				"Apron",
				Vector3.new(width - 0.4, 0.4, 0.15),
				cf * CFrame.new(0, 1.3, -1.65),
				COUNTER_FRONT,
				{ shadow = false }
			),
			m
		)
		local legs: { number } = if width > 5 then { -1, 0, 1 } else { -1, 1 }
		for _, s in legs do
			add(
				piece(
					"Leg",
					Vector3.new(0.3, 1.5, 1.3),
					cf * CFrame.new(s * (width / 2 - 0.4), 0.75, -1.05),
					TIMBER,
					{ shadow = false }
				),
				m
			)
		end
		if style == "slats" then
			add(
				piece(
					"Back",
					Vector3.new(width, 0.5, 0.2),
					cf * CFrame.new(0, 3.1, -0.45),
					COUNTER_TOP,
					{ shadow = false }
				),
				m
			)
			add(
				piece(
					"Back",
					Vector3.new(width, 0.5, 0.2),
					cf * CFrame.new(0, 2.4, -0.45),
					COUNTER_FRONT,
					{ shadow = false }
				),
				m
			)
		elseif style == "low" then
			add(
				piece(
					"Back",
					Vector3.new(width, 0.8, 0.2),
					cf * CFrame.new(0, 2.5, -0.45),
					WAINSCOT,
					{ shadow = false }
				),
				m
			)
		else
			add(
				piece(
					"Cushion",
					Vector3.new(width - 0.5, 0.25, 1.2),
					cf * CFrame.new(0, 1.92, -1.05),
					pick({ SOFA, CHAIR, RUG_GREEN }),
					{ shadow = false }
				),
				m
			)
		end
	end
	-- A framed painting on a wall: a little landscape in flat bands with a sun, at `u` along it, centred `y` up
	local function painting(side: string, u: number, y: number, w: number, h: number)
		local m = model("Painting", props)
		local cf = wallCF(side, 0) * CFrame.new(along(side, u), y, 0)
		local function layer(name: string, size: Vector3, offset: Vector3, color: Color3)
			add(piece(name, size, cf * CFrame.new(offset), color, { shadow = false }), m)
		end
		-- Frames in three woods, so a row of them never matches
		layer("Frame", Vector3.new(w, h, 0.3), Vector3.new(0, 0, -0.27), pick({ TIMBER, TRIM, WAINSCOT }))
		local iw, ih = w - 0.6, h - 0.6
		layer("Canvas", Vector3.new(iw, ih, 0.1), Vector3.new(0, 0, -0.45), pick(PAINT_SKY))
		layer("Sun", Vector3.new(ih * 0.22, ih * 0.22, 0.1), Vector3.new(iw * 0.22, ih * 0.18, -0.52), RUG_CREAM)
		local hill = pick(PAINT_HILLS)
		layer("Hill", Vector3.new(iw * 0.7, ih * 0.5, 0.1), Vector3.new(-iw * 0.15, -ih * 0.1, -0.5), hill)
		layer("Hill", Vector3.new(iw, ih * 0.3, 0.1), Vector3.new(0, -ih * 0.35, -0.55), pick(LEAF_TONES))
	end
	-- A tall shelf against a wall with books and a plant, at `u` along it
	local function bookshelf(side: string, u: number, width: number)
		local m = model("Bookshelf", props)
		local cf = wallCF(side, 0) * CFrame.new(along(side, u), 0, 0)
		local h, d = 7, 1.4
		add(piece("Back", Vector3.new(width, h, 0.2), cf * CFrame.new(0, h / 2, -0.1), WAINSCOT), m)
		for _, s in { -1, 1 } do
			add(
				piece(
					"Side",
					Vector3.new(0.3, h, d),
					cf * CFrame.new(s * (width / 2 - 0.15), h / 2, -d / 2),
					COUNTER_FRONT
				),
				m
			)
		end
		for i = 0, 3 do
			local sy = 0.3 + i * 2.1
			add(
				piece(
					"Shelf",
					Vector3.new(width, 0.25, d),
					cf * CFrame.new(0, sy, -d / 2),
					COUNTER_TOP,
					{ shadow = false }
				),
				m
			)
			if i < 3 then
				-- Books of different heights and colors, leaving a gap now and then
				local x = -width / 2 + 0.45
				while x < width / 2 - 0.6 do
					local bw = 0.25 + random() * 0.2
					if random() > 0.12 then
						local bh = 1.1 + random() * 0.6
						add(
							piece(
								"Book",
								Vector3.new(bw, bh, d * 0.75),
								cf * CFrame.new(x + bw / 2, sy + 0.125 + bh / 2, -d * 0.45),
								pick(BOOK_TONES),
								{ shadow = false }
							),
							m
						)
					end
					x += bw + 0.03
				end
			end
		end
		add(
			piece(
				"Top",
				Vector3.new(width + 0.3, 0.3, d + 0.2),
				cf * CFrame.new(0, h + 0.15, -d / 2),
				COUNTER_TOP,
				{ shadow = false }
			),
			m
		)
	end
	-- A small cup with a lid and a straw, or a mug, standing on a surface at `at`
	local function cup(parent: Instance, at: Vector3, color: Color3, kind: string)
		if kind == "mug" then
			add(
				piece(
					"Mug",
					Vector3.new(0.4, 0.45, 0.4),
					CFrame.new(at + Vector3.new(0, 0.225, 0)),
					color,
					{ shadow = false }
				),
				parent
			)
			add(
				piece(
					"Handle",
					Vector3.new(0.12, 0.3, 0.1),
					CFrame.new(at + Vector3.new(0.25, 0.25, 0)),
					color,
					{ shadow = false }
				),
				parent
			)
		else
			add(
				piece(
					"Cup",
					Vector3.new(0.45, 0.7, 0.45),
					CFrame.new(at + Vector3.new(0, 0.35, 0)),
					CUP,
					{ shadow = false }
				),
				parent
			)
			add(
				piece(
					"Sleeve",
					Vector3.new(0.47, 0.25, 0.47),
					CFrame.new(at + Vector3.new(0, 0.35, 0)),
					color,
					{ shadow = false }
				),
				parent
			)
			add(
				piece(
					"Lid",
					Vector3.new(0.5, 0.08, 0.5),
					CFrame.new(at + Vector3.new(0, 0.74, 0)),
					color,
					{ shadow = false }
				),
				parent
			)
			add(
				piece(
					"Straw",
					Vector3.new(0.06, 0.5, 0.06),
					CFrame.new(at + Vector3.new(0.05, 0.98, 0)) * CFrame.Angles(0, 0, math.rad(-12)),
					RUG_CREAM,
					{ shadow = false }
				),
				parent
			)
		end
	end
	-- A tall shake glass with whipped cream
	local function shake(parent: Instance, at: Vector3, color: Color3)
		add(
			piece(
				"ShakeGlass",
				Vector3.new(0.45, 0.9, 0.45),
				CFrame.new(at + Vector3.new(0, 0.45, 0)),
				color,
				{ shadow = false }
			),
			parent
		)
		add(
			piece(
				"Cream",
				Vector3.new(0.4, 0.25, 0.4),
				CFrame.new(at + Vector3.new(0, 1, 0)) * CFrame.Angles(0, math.rad(45), 0),
				CUP,
				{ shadow = false }
			),
			parent
		)
		add(
			piece(
				"Cherry",
				Vector3.new(0.14, 0.14, 0.14),
				CFrame.new(at + Vector3.new(0, 1.18, 0)),
				CUP_TONES[1],
				{ shadow = false }
			),
			parent
		)
	end

	-- The counter, along the south wall of the spawn area: a front with battens and a honey top, a coffee machine, a
	-- milkshake mixer, cups with lids and straws, shakes, a cake stand, and a back shelf with mugs. Stools to sit on.
	local counterModel = model("Counter", props)
	local cx0, cx1 = minX + 3, dividerX - 5
	local cz0, cz1 = minZ + 6.3, minZ + 8.8
	local counterTop = top + 3.6
	add(block("CounterBody", cx0, cx1, top, counterTop, cz0, cz1, COUNTER_FRONT), counterModel)
	add(block("CounterKick", cx0 + 0.2, cx1 - 0.2, top, top + 0.5, cz1, cz1 + 0.05, BATTEN), counterModel).CastShadow =
		false
	add(
		block("CounterTop", cx0 - 0.3, cx1 + 0.3, counterTop, counterTop + 0.3, cz0 - 0.3, cz1 + 0.4, COUNTER_TOP),
		counterModel
	)
	local bx = cx0 + 1
	while bx < cx1 - 0.5 do
		add(block("Batten", bx - 0.15, bx + 0.15, top + 0.5, counterTop - 0.2, cz1, cz1 + 0.12, TRIM), counterModel).CastShadow =
			false
		bx += 2
	end
	local surface = counterTop + 0.3
	-- The coffee machine, with a cup under its spout
	local coffee = model("CoffeeMachine", counterModel)
	local kx, kz = cx0 + 2.5, (cz0 + cz1) / 2 - 0.2
	add(block("Body", kx - 0.9, kx + 0.9, surface, surface + 2, kz - 0.7, kz + 0.5, COFFEE_MACHINE), coffee)
	add(block("TopCap", kx - 1, kx + 1, surface + 2, surface + 2.25, kz - 0.8, kz + 0.6, MACHINE_DARK), coffee)
	add(block("Head", kx - 0.35, kx + 0.35, surface + 1.1, surface + 1.5, kz + 0.5, kz + 0.9, MACHINE_DARK), coffee).CastShadow =
		false
	add(block("Tray", kx - 0.6, kx + 0.6, surface, surface + 0.12, kz + 0.5, kz + 1.1, MACHINE_DARK), coffee).CastShadow =
		false
	add(block("Dial", kx - 0.6, kx - 0.3, surface + 1.5, surface + 1.8, kz + 0.5, kz + 0.56, CUP), coffee).CastShadow =
		false
	cup(coffee, Vector3.new(kx, surface + 0.12, kz + 0.8), CUP, "mug")
	-- The milkshake mixer: a base, a column and a head over two steel-grey cups (painted, not metal)
	local mixer = model("ShakeMixer", counterModel)
	local mx = cx0 + 6
	add(block("Base", mx - 0.8, mx + 0.8, surface, surface + 0.35, kz - 0.4, kz + 0.8, SHAKE_MACHINE), mixer)
	add(block("Column", mx - 0.3, mx + 0.3, surface + 0.35, surface + 2.4, kz - 0.4, kz + 0.1, SHAKE_MACHINE), mixer)
	add(block("Head", mx - 0.8, mx + 0.8, surface + 2.1, surface + 2.6, kz - 0.4, kz + 0.7, SHAKE_MACHINE), mixer)
	for _, s in { -0.4, 0.4 } do
		add(
			block(
				"Spindle",
				mx + s - 0.05,
				mx + s + 0.05,
				surface + 1.3,
				surface + 2.1,
				kz + 0.35,
				kz + 0.45,
				MACHINE_LIGHT
			),
			mixer
		).CastShadow =
			false
		add(
			block(
				"MixCup",
				mx + s - 0.22,
				mx + s + 0.22,
				surface + 0.35,
				surface + 1.4,
				kz + 0.18,
				kz + 0.62,
				MACHINE_LIGHT
			),
			mixer
		).CastShadow =
			false
	end
	-- Drinks along the front of the counter: shakes, sodas with straws, a stack of cups
	local drinks = model("Drinks", counterModel)
	local fz = cz1 - 0.2
	shake(drinks, Vector3.new(cx0 + 8.3, surface, fz), SHAKE_TONES[1])
	shake(drinks, Vector3.new(cx0 + 9, surface, fz - 0.4), SHAKE_TONES[2])
	cup(drinks, Vector3.new(cx0 + 10.3, surface, fz), CUP_TONES[1], "soda")
	cup(drinks, Vector3.new(cx0 + 10.9, surface, fz - 0.5), CUP_TONES[2], "soda")
	cup(drinks, Vector3.new(cx0 + 11.5, surface, fz), CUP_TONES[3], "soda")
	for i = 0, 4 do
		add(
			piece(
				"CupStack",
				Vector3.new(0.5, 0.2, 0.5),
				CFrame.new(cx0 + 4.2, surface + 0.1 + i * 0.2, kz - 0.3),
				CUP,
				{ shadow = false }
			),
			drinks
		)
	end
	shake(drinks, Vector3.new(cx1 - 1.4, surface, fz), SHAKE_TONES[3])
	-- A cake stand with a cake
	local cake = model("CakeStand", counterModel)
	local ckx = cx1 - 3
	add(
		piece(
			"Stem",
			Vector3.new(0.2, 0.5, 0.2),
			CFrame.new(ckx, surface + 0.25, kz),
			MACHINE_LIGHT,
			{ shadow = false }
		),
		cake
	)
	add(
		piece(
			"Plate",
			Vector3.new(1.4, 0.08, 1.4),
			CFrame.new(ckx, surface + 0.54, kz) * CFrame.Angles(0, math.rad(45), 0),
			CUP,
			{ shadow = false }
		),
		cake
	)
	add(
		piece(
			"Cake",
			Vector3.new(0.9, 0.55, 0.9),
			CFrame.new(ckx, surface + 0.85, kz) * CFrame.Angles(0, math.rad(20), 0),
			SHAKE_TONES[1],
			{ shadow = false }
		),
		cake
	)
	add(
		piece(
			"Icing",
			Vector3.new(0.95, 0.12, 0.95),
			CFrame.new(ckx, surface + 1.17, kz) * CFrame.Angles(0, math.rad(20), 0),
			CUP,
			{ shadow = false }
		),
		cake
	)
	-- The back shelf on the south wall: a low cabinet with two shelves of mugs and plates above it
	local back = model("BackShelf", counterModel)
	local sz0 = minZ
	add(block("Cabinet", cx0, cx1, top, top + 3.3, sz0, sz0 + 1.4, COUNTER_FRONT), back)
	add(block("CabinetTop", cx0 - 0.2, cx1 + 0.2, top + 3.3, top + 3.55, sz0, sz0 + 1.6, COUNTER_TOP), back)
	for i = 0, 2 do
		local doorX = cx0 + 1 + i * ((cx1 - cx0 - 2) / 3)
		add(
			block(
				"CabinetDoor",
				doorX + 0.2,
				doorX + (cx1 - cx0 - 2) / 3 - 0.2,
				top + 0.5,
				top + 3,
				sz0 + 1.4,
				sz0 + 1.5,
				WAINSCOT
			),
			back
		).CastShadow =
			false
	end
	for _, sy in { top + 6, top + 8.4 } do
		add(block("Shelf", cx0 + 1, cx1 - 1, sy - 0.25, sy, sz0, sz0 + 1.1, COUNTER_TOP), back).CastShadow = false
		local x = cx0 + 1.6
		while x < cx1 - 1.4 do
			if random() > 0.25 then
				cup(back, Vector3.new(x, sy, sz0 + 0.6), pick(CUP_TONES), "mug")
			else
				for k = 0, 3 do
					add(
						piece(
							"Plate",
							Vector3.new(0.9, 0.06, 0.9),
							CFrame.new(x, sy + 0.05 + k * 0.08, sz0 + 0.55),
							CUP,
							{ shadow = false }
						),
						back
					)
				end
			end
			x += 0.8 + random() * 0.4
		end
	end
	cup(back, Vector3.new(cx0 + 2, top + 3.55, sz0 + 0.8), CUP_TONES[4], "mug")
	plant("CounterPlant", Vector3.new(cx1 - 1.5, top + 3.55, sz0 + 0.8), 0.6, false).Parent = counterModel
	-- Stools along the counter's front: real seats
	for i = 0, 3 do
		local sx = cx0 + 2 + i * ((cx1 - cx0 - 4) / 3)
		local stool = model("Stool", counterModel)
		add(
			piece("Post", Vector3.new(0.3, 2.2, 0.3), CFrame.new(sx, top + 1.1, cz1 + 1.6), TIMBER, { shadow = false }),
			stool
		)
		add(
			piece("Foot", Vector3.new(1.1, 0.2, 1.1), CFrame.new(sx, top + 0.1, cz1 + 1.6), TIMBER, { shadow = false }),
			stool
		)
		add(
			piece(
				"Ring",
				Vector3.new(0.9, 0.12, 0.9),
				CFrame.new(sx, top + 0.9, cz1 + 1.6) * CFrame.Angles(0, math.rad(45), 0),
				TRIM,
				{ shadow = false }
			),
			stool
		)
		add(
			piece(
				"StoolSeat",
				Vector3.new(1.3, 0.35, 1.3),
				CFrame.new(sx, top + 2.35, cz1 + 1.6),
				SOFA,
				{ class = "Seat", shadow = false }
			),
			stool
		)
	end
	-- Two pendant lights over the counter
	for _, px in { cx0 + 4, cx1 - 4 } do
		local pendant = model("Pendant", counterModel)
		local pz = (cz0 + cz1) / 2
		local py = top + 8
		add(block("Cord", px - 0.06, px + 0.06, py + 0.6, roofUnderside(pz), pz - 0.06, pz + 0.06, TIMBER), pendant).CastShadow =
			false
		add(
			piece("Shade", Vector3.new(1.4, 0.6, 1.4), CFrame.new(px, py + 0.3, pz), WAINSCOT, { shadow = false }),
			pendant
		)
		add(
			piece(
				"Bulb",
				Vector3.new(0.5, 0.3, 0.5),
				CFrame.new(px, py - 0.1, pz),
				LANTERN_GLOW,
				{ material = Enum.Material.Neon, shadow = false }
			),
			pendant
		)
		local light = Instance.new("PointLight")
		light.Color = LIGHT_COLOR
		light.Brightness = lodge.PendantBrightness
		light.Range = lodge.PendantRange
		light.Shadows = false
		light.Parent = pendant:FindFirstChild("Bulb")
	end

	-- The fireplace, on the north wall of the spawn area: faceted stone, a soot-dark firebox with logs and a small
	-- flame, a wooden mantel with a few things on it, and the chimney breast up to the roof
	local fire = model("Fireplace", props)
	local fx = (minX + dividerX) / 2
	local fcf = wallCF("N", 0) * CFrame.new(fx, 0, 0)
	local function stone(
		name: string,
		x: number,
		y0: number,
		y1: number,
		d0: number,
		d1: number,
		w: number,
		color: Color3?
	)
		local p = add(onWall(name, fcf, x, w, y0, y1, d0, d1, color or pick(STONE_TONES)), fire)
		-- A small random turn, so the stones read as hand-laid
		p.CFrame = p.CFrame
			* CFrame.Angles(math.rad(random() * 4 - 2), math.rad(random() * 6 - 3), math.rad(random() * 4 - 2))
		return p
	end
	add(onWall("Hearth", fcf, 0, 10, 0, 0.5, 0, 3.6, STONE_TOP), fire)
	-- The surround: stacked stones either side of the firebox, a lintel stone over it, then the breast
	for row = 0, 3 do
		local y0 = 0.5 + row * 1.1
		stone("Stone", -3.1 + (row % 2) * 0.2, y0, y0 + 1.1, 0, 2.3, 2)
		stone("Stone", 3.1 - (row % 2) * 0.2, y0, y0 + 1.1, 0, 2.3, 2)
	end
	add(onWall("Firebox", fcf, 0, 4.2, 0.5, 4.9, 0, 0.6, SOOT), fire)
	add(onWall("FireboxFloor", fcf, 0, 4.2, 0.5, 0.6, 0, 2, SOOT), fire).CastShadow = false
	for _, s in { -1, 1 } do
		add(onWall("FireboxSide", fcf, s * 2.0, 0.2, 0.5, 4.9, 0, 2.1, SOOT), fire).CastShadow = false
	end
	stone("Lintel", 0, 4.9, 5.9, 0, 2.4, 8.4, STONE_TOP)
	for row = 0, 1 do
		local y0 = 5.9 + row * 1
		for k = -1, 1 do
			stone("Stone", k * 2.4 + (row % 2) * 0.5, y0, y0 + 1, 0, 1.9, 2.5)
		end
	end
	add(onWall("Mantel", fcf, 0, 9.4, 7.9, 8.3, 0, 2.6, COUNTER_TOP), fire)
	add(onWall("Breast", fcf, 0, 6, 8.3, lodge.WallHeight, 0, 1.6, STONE_TONES[2]), fire)
	for row = 0, 3 do
		local y0 = 8.3 + row * 1.9
		stone("Stone", -1.5 + (row % 2) * 0.6, y0 + 0.2, y0 + 1.6, 1.5, 1.7, 2.2)
		stone("Stone", 1.6 - (row % 2) * 0.5, y0 + 0.9, y0 + 1.8, 1.5, 1.7, 1.8)
	end
	-- The chimney: the breast runs on up past the tie beam and through the roof, as a narrower stack with a cap
	add(onWall("Chimney", fcf, 0.3, 4.2, lodge.WallHeight - 0.2, lodge.WallHeight + 5, 0.1, 1.5, STONE_TONES[1]), fire)
	add(onWall("ChimneyCap", fcf, 0.3, 5, lodge.WallHeight + 5, lodge.WallHeight + 5.5, 0, 1.6, STONE_TOP), fire)
	add(onWall("ChimneyFlue", fcf, 0.3, 3, lodge.WallHeight + 5.5, lodge.WallHeight + 5.6, 0.3, 1.3, SOOT), fire).CastShadow =
		false
	-- Logs and the fire: the room's only bright orange, small Neon accents, about the firebox's width
	for _, s in { -1, 1 } do
		local log = add(onWall("Log", fcf, s * 0.5, 3.4, 0.6, 1.2, 0.7, 1.4, LOG, { shadow = false }), fire)
		log.CFrame = log.CFrame * CFrame.Angles(0, math.rad(s * 16), 0)
	end
	add(onWall("Log", fcf, 0, 3, 1.2, 1.7, 0.9, 1.4, LOG, { shadow = false }), fire).CFrame *= CFrame.Angles(
		0,
		math.rad(-6),
		0
	)
	for i, s in { -1.1, -0.45, 0.1, 0.6, 1.15 } do
		local tall = 1.6 + (i % 2) * 0.8 + (if i == 3 then 0.5 else 0)
		local flame = add(
			onWall("Flame", fcf, s, 0.9, 1.2, 1.2 + tall, 0.8, 1.45, FLAME_TONES[1 + i % 2], {
				class = "WedgePart",
				material = Enum.Material.Neon,
				shadow = false,
			}),
			fire
		)
		flame.CFrame = flame.CFrame * CFrame.Angles(0, math.rad(90 * i + 20), 0)
	end
	local fireLight = Instance.new("PointLight")
	fireLight.Color = FIRE_LIGHT
	fireLight.Brightness = lodge.FireBrightness
	fireLight.Range = lodge.FireRange
	fireLight.Shadows = false
	fireLight.Parent = fire:FindFirstChild("Log")
	-- On the mantel: a little clock, two candles in holders (unlit) and a small plant
	add(onWall("Clock", fcf, -2.8, 0.9, 8.3, 9.4, 0.8, 1.4, TIMBER, { shadow = false }), fire)
	add(onWall("ClockFace", fcf, -2.8, 0.6, 8.55, 9.15, 1.4, 1.45, CUP, { shadow = false }), fire)
	for _, s in { 1.4, 2.2 } do
		add(onWall("Candle", fcf, s, 0.25, 8.3, 9.1 - s * 0.1, 1.1, 1.35, CUP, { shadow = false }), fire)
	end
	plant("MantelPlant", (fcf * CFrame.new(3.6, 8.3, -1.3)).Position, 0.45, false).Parent = fire
	painting("N", fx - 8.5, 8.4, 3.2, 2.4)
	painting("N", fx + 8.5, 8.2, 2.4, 3)

	-- The lounge in front of the fire: a rug, a couch facing it, two armchairs turned in, and a low table
	rug("RugLounge", fx, maxZ - 9.5, 13, 8, RUG_RED, RUG_MUSTARD, RUG_CREAM)
	local lounge = model("Lounge", props)
	local couchZ = maxZ - 13.2
	local function sofa(name: string, cf: CFrame, width: number, color: Color3)
		local m = model(name, lounge)
		-- Built facing −Z (its look): the seat at the front, the back behind
		add(piece("SofaBase", Vector3.new(width, 1.2, 2.6), cf * CFrame.new(0, 0.6, 0), SOFA_DARK), m)
		add(piece("SofaBack", Vector3.new(width, 2.2, 0.7), cf * CFrame.new(0, 2.1, 1.0), color), m)
		for _, s in { -1, 1 } do
			add(
				piece("SofaArm", Vector3.new(0.7, 1.1, 2.6), cf * CFrame.new(s * (width / 2 - 0.35), 1.75, 0), color),
				m
			)
		end
		local seats = math.max(1, math.floor((width - 1.4) / 2.2))
		local seatW = (width - 1.4) / seats
		for k = 1, seats do
			local sx = -width / 2 + 0.7 + (k - 0.5) * seatW
			add(
				piece(
					"Cushion",
					Vector3.new(seatW - 0.1, 0.5, 1.9),
					cf * CFrame.new(sx, 1.45, -0.3),
					CUSHION,
					{ class = "Seat" }
				),
				m
			)
		end
	end
	-- The couch faces the fire (north): its look is +z
	sofa("Couch", CFrame.lookAt(Vector3.new(fx, top, couchZ), Vector3.new(fx, top, couchZ + 1)), 7, SOFA)
	for _, s in { -1, 1 } do
		local at = Vector3.new(fx + s * 6, top, maxZ - 8.5)
		sofa("Armchair", CFrame.lookAt(at, Vector3.new(fx, top, maxZ - 9.5)), 3, CHAIR)
	end
	local tableZ = maxZ - 9.4
	add(block("LowTable", fx - 1.8, fx + 1.8, top + 1.1, top + 1.4, tableZ - 1, tableZ + 1, COUNTER_TOP), lounge)
	for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		add(
			block(
				"TableLeg",
				fx + c[1] * 1.5 - 0.15,
				fx + c[1] * 1.5 + 0.15,
				top,
				top + 1.1,
				tableZ + c[2] * 0.7 - 0.15,
				tableZ + c[2] * 0.7 + 0.15,
				TIMBER
			),
			lounge
		).CastShadow =
			false
	end
	cup(lounge, Vector3.new(fx + 0.8, top + 1.4, tableZ - 0.2), CUP_TONES[1], "mug")
	add(
		piece(
			"Book",
			Vector3.new(1, 0.2, 0.7),
			CFrame.new(fx - 0.6, top + 1.5, tableZ + 0.1) * CFrame.Angles(0, math.rad(15), 0),
			BOOK_TONES[2],
			{ shadow = false }
		),
		lounge
	)

	-- The spawn: rugs leading in from the door, plants and a bookshelf by the lounge, paintings on the west wall
	-- The spawn rug is muted (side red and gold mean sides and turns): a dark rust border, an umber field, a thin tan
	-- line round the spawn pad, which the install paints rust and lays flat on the field
	local spawnRug = rug("RugSpawn", room.spawnX, 0, 16, 15, RUNNER_COLOR, RUG_UMBER, nil)
	local padHalf = SPAWN_PAD / 2
	for _, s in { 1, -1 } do
		local x0, x1 = room.spawnX + s * (padHalf + 0.3), room.spawnX + s * (padHalf + 0.45)
		local edge = padHalf + 0.45
		local strips = {
			block(
				"RugLine",
				math.min(x0, x1),
				math.max(x0, x1),
				planksTop + 0.05,
				planksTop + 0.055,
				-edge,
				edge,
				RUNNER_EDGE
			),
			block(
				"RugLine",
				room.spawnX - edge,
				room.spawnX + edge,
				planksTop + 0.05,
				planksTop + 0.055,
				s * (padHalf + 0.3),
				s * (padHalf + 0.45),
				RUNNER_EDGE
			),
		}
		for _, strip in strips do
			strip.CastShadow = false
			strip.CanCollide = false
			add(strip, spawnRug)
		end
	end
	rug("Doormat", minX + 1.6, 0, 2.6, 6, RUG_UMBER, RUG_RUST, nil)
	-- Plants round the spawn, none matching its neighbour or the one across the door
	plant("Plant", Vector3.new(minX + 1.3, planksTop, maxZ - 1.3), 0.9, true)
	plant("Plant", Vector3.new(minX + 1.2, planksTop, gap + 1.9), 0.75, true)
	plant("Plant", Vector3.new(minX + 1.4, planksTop, -gap - 1.5), 1.0, false)
	plant("Plant", Vector3.new(dividerX - 1.4, planksTop, maxZ - 1.4), 1.0, false)
	plant("Plant", Vector3.new(dividerX - 1.5, planksTop, minZ + 1.5), 1.2, true)
	-- A big floor plant at the aisle's west end, beside the opening into the tables
	bigPlant(Vector3.new(dividerX - 2.1, planksTop, gap + 2.2), 3.6, 0.8)
	bookshelf("W", 22, 4.2)
	painting("W", -8.6, 8.7, 2.4, 2)
	painting("W", 7.9, 7.9, 2, 3)
	-- Planters along the top of the divider, spaced differently on each side
	for s, spots in { [1] = { 2.5, 9, 17.5 }, [-1] = { 4, 12.5, 19 } } do
		for _, dz in spots do
			plant(
				"DividerPlant",
				Vector3.new(dividerX, top + lodge.DividerHeight + 0.25, s * (gap + dz)),
				0.4 + random() * 0.25,
				false
			)
		end
	end

	-- Beside the tables: benches under the walls between the windows and posts, paintings over them, plants in the
	-- corners and by the posts, bookshelves on the east wall either side of a big painting at the end of the aisle
	local spaces: { { number } } = {}
	local hallMarks: { number } = { dividerX + 1 }
	for _, bxs in beamXs do
		if bxs > dividerX then
			table.insert(hallMarks, bxs)
		end
	end
	for _, x in columns do
		table.insert(hallMarks, x)
	end
	table.insert(hallMarks, maxX - 1)
	table.sort(hallMarks)
	for i = 1, #hallMarks - 1 do
		table.insert(spaces, { hallMarks[i], hallMarks[i + 1] })
	end
	-- Each wall picks its own mix, so the long walls never mirror each other: a bench of its own length and style,
	-- set off-centre in its space, with a painting of its own size and height; or a plant, or a plant beside a short
	-- bench; never the same thing twice running on one wall
	for _, side in { "N", "S" } do
		local last = ""
		local zSign = if side == "N" then 1 else -1
		for _, space in spaces do
			local a, b = space[1], space[2]
			-- Each space runs between a post (or wall end) and a window's middle: keep clear of the window's frame
			local isWindowA, isWindowB = table.find(columns, a) ~= nil, table.find(columns, b) ~= nil
			local a1 = if isWindowA then a + windowHalf + 1 else a + 1.2
			local b1 = if isWindowB then b - windowHalf - 1 else b - 1.2
			local width = b1 - a1
			local mid = (a1 + b1) / 2
			local roll = random()
			local choice = if width < 5
				then "plant"
				elseif roll < 0.45 then "bench"
				elseif roll < 0.75 then "pair"
				else "plant"
			if choice == last and width >= 5 then
				choice = if choice == "bench" then "pair" else "bench"
			end
			last = choice
			if choice == "bench" then
				local length = math.min(width, 3.5 + random() * 3.5)
				local u = a1 + length / 2 + random() * (width - length)
				bench(side, u, length, pick(BENCH_STYLES))
				local pw = math.min(2 + random() * 2.2, width)
				local pu = math.clamp(u + (random() - 0.5) * 1.5, a1 + pw / 2 - 0.4, b1 - pw / 2 + 0.4)
				painting(side, pu, 7.8 + random() * 1.4, pw, 1.8 + random() * 1.6)
			elseif choice == "pair" then
				local length = math.min(width - 2.2, 3 + random() * 1.5)
				local benchFirst = random() > 0.5
				local u = if benchFirst then a1 + length / 2 else b1 - length / 2
				local plantU = if benchFirst then b1 - 1 else a1 + 1
				bench(side, u, length, pick(BENCH_STYLES))
				plant(
					"Plant",
					Vector3.new(plantU, planksTop, zSign * (maxZ - 1.05)),
					0.65 + random() * 0.3,
					random() > 0.4
				)
				local pw = 1.8 + random() * 1.4
				painting(
					side,
					math.clamp(u, a1 + pw / 2 - 0.4, b1 - pw / 2 + 0.4),
					8 + random() * 1.2,
					pw,
					2 + random() * 1.4
				)
			elseif width >= 1.5 then
				plant(
					"Plant",
					Vector3.new(mid + (random() - 0.5) * math.max(0, width - 2), planksTop, zSign * (maxZ - 1.05)),
					0.7 + random() * 0.3,
					random() > 0.5
				)
			end
		end
	end
	plant("Plant", Vector3.new(maxX - 1.1, planksTop, maxZ - 1.1), 0.95, true)
	-- The aisle's east end: a big plant on one side of the painting, a bookshelf on the other, and a big plant in the
	-- far corner
	bigPlant(Vector3.new(maxX - 1.05, planksTop, 5.9), 3.8, 0.45)
	bookshelf("E", -6.6, 3.8)
	bigPlant(Vector3.new(maxX - 1.05, planksTop, minZ + 1.05), 3.3, 0.45)
	painting("E", 0.4, 8.5, 6.4, 4.2)

	--------------------------------------------------------------------------------------------------------- outside
	local outside = folder("Outside")
	-- Painted ground over the grey baseplate, just under the lodge's floor: the darker green everywhere, a darker band
	-- out at the tree line, and the lighter green in a clearing round the lodge. Each is a few slabs at small turns, so
	-- the edges between them are ragged, never a straight ruled line
	local centreX = (minX + maxX) / 2
	add(block("Grass", -1024, 1024, -0.3, 0.07, -1024, 1024, GROUND_DARK), outside).CastShadow = false
	local function patch(name: string, halfX: number, halfZ: number, y: number, color: Color3, turns: { number })
		for _, turn in turns do
			local slab = piece(
				name,
				Vector3.new(halfX * 2, 0.2, halfZ * 2),
				CFrame.new(centreX, y - 0.1, 0) * CFrame.Angles(0, math.rad(turn), 0),
				color,
				{ shadow = false }
			)
			slab.CanCollide = false
			add(slab, outside)
		end
	end
	patch("GroundBand", (maxX - minX) / 2 + 52, maxZ + 46, 0.074, GROUND_BAND, { 0, 7, -5 })
	patch("GroundClear", (maxX - minX) / 2 + 26, maxZ + 20, 0.078, GROUND_LIGHT, { 0, -8, 5 })
	-- A worn path from the porch's steps out west, in three short legs
	local porchX0 = minX - t - 7
	local pathAt = Vector3.new(porchX0, 0, 0)
	for _, leg in { { 9, 4 }, { 10, -9 }, { 9, 6 } } do
		local heading = math.rad(leg[2])
		local stepTo = pathAt + Vector3.new(-math.cos(heading) * leg[1], 0, math.sin(heading) * leg[1])
		local mid = (pathAt + stepTo) / 2
		local slab = piece(
			"Path",
			Vector3.new(3.4, 0.2, leg[1] + 1),
			CFrame.lookAt(Vector3.new(mid.X, 0.082 - 0.1, mid.Z), Vector3.new(stepTo.X, 0.082 - 0.1, stepTo.Z)),
			PATH,
			{ shadow = false }
		)
		slab.CanCollide = false
		add(slab, outside)
		pathAt = stepTo
	end

	-- The porch: a deck out of the door with plank strips, two posts and a small roof, both doors swung open, and a
	-- railing round its three open sides with a gap onto the path
	add(block("Deck", porchX0, minX - t, 0, top, -gap - 3, gap + 3, FLOOR_BASE), outside)
	local dz = -gap - 3
	while dz < gap + 3 - 1e-6 do
		add(
			block(
				"DeckPlank",
				porchX0 + 0.05,
				minX - t,
				top,
				planksTop,
				dz + SEAM / 2,
				dz + PLANK_WIDTH - SEAM / 2,
				pick(PLANK_TONES)
			),
			outside
		).CastShadow =
			false
		dz += PLANK_WIDTH
	end
	for _, s in { -1, 1 } do
		add(
			block(
				"PorchPost",
				porchX0 + 0.3,
				porchX0 + 1.1,
				top,
				lodge.DoorHeight + 2.2,
				s * (gap + 2.2) - 0.4,
				s * (gap + 2.2) + 0.4,
				TIMBER
			),
			outside
		)
		-- A door leaf swung out flat against the outside wall
		local leaf =
			block("Door", minX - t - 0.4, minX - t - 0.1, top, top + lodge.DoorHeight - 0.2, 0, 0, COUNTER_FRONT)
		leaf.Size = Vector3.new(0.3, lodge.DoorHeight - 0.2, gap - 0.2)
		leaf.Position =
			Vector3.new(minX - t - 0.25, top + (lodge.DoorHeight - 0.2) / 2, s * (gap + 0.9 + (gap - 0.2) / 2))
		add(leaf, outside)
		add(
			block(
				"DoorRail",
				minX - t - 0.5,
				minX - t - 0.4,
				top + 4,
				top + 4.4,
				s * (gap + 1),
				s * (gap * 2 + 0.6),
				TRIM
			),
			outside
		).CastShadow =
			false
	end
	add(
		block(
			"PorchRoof",
			porchX0 - 0.6,
			minX - t,
			lodge.DoorHeight + 2.2,
			lodge.DoorHeight + 2.7,
			-gap - 4,
			gap + 4,
			TIMBER
		),
		outside
	)
	local railing = model("PorchRailing", outside)
	local railTop = top + lodge.PorchRailHeight
	-- One run of railing from `a` to `b` on the deck's top: a post at each end, a top and bottom rail, balusters between
	local function railRun(a: Vector3, b: Vector3)
		local run = (b - a).Magnitude
		local frame = CFrame.lookAt(a, b)
		for _, p in { a, b } do
			add(block("RailPost", p.X - 0.22, p.X + 0.22, top, railTop + 0.25, p.Z - 0.22, p.Z + 0.22, TIMBER), railing)
		end
		add(
			piece("RailTop", Vector3.new(0.4, 0.22, run), frame * CFrame.new(0, railTop - a.Y, -run / 2), TRIM),
			railing
		)
		add(
			piece(
				"RailBottom",
				Vector3.new(0.25, 0.2, run),
				frame * CFrame.new(0, top + 0.5 - a.Y, -run / 2),
				TIMBER,
				{ shadow = false }
			),
			railing
		)
		local n = math.max(1, math.floor(run / 0.75))
		for k = 1, n - 1 do
			add(
				piece(
					"Baluster",
					Vector3.new(0.16, railTop - top - 0.6, 0.16),
					frame * CFrame.new(0, (top + 0.6 + railTop) / 2 - a.Y, -run * k / n),
					COUNTER_FRONT,
					{ shadow = false }
				),
				railing
			)
		end
	end
	local deckEdgeZ = gap + 3 - 0.25
	local railX0 = porchX0 + 0.25
	for _, s in { -1, 1 } do
		-- Along each side of the deck, from the wall out to its corner, then along its front to the gap onto the path
		railRun(Vector3.new(minX - t - 0.3, 0, s * deckEdgeZ), Vector3.new(railX0, 0, s * deckEdgeZ))
		railRun(Vector3.new(railX0, 0, s * deckEdgeZ), Vector3.new(railX0, 0, s * 2.2))
	end

	-- A faceted low-poly peak: four wedges round a centre, each tall at the middle and sloping down to its edge, so
	-- seen from any side it's a sharp triangle with a crease down every face. `base` is its bottom centre
	local function star(
		parent: Instance,
		name: string,
		base: Vector3,
		width: number,
		height: number,
		yaw: number,
		color: Color3
	)
		for k = 0, 3 do
			add(
				piece(
					name,
					Vector3.new(width, height, width / 2),
					CFrame.new(base + Vector3.new(0, height / 2, 0))
						* CFrame.Angles(0, yaw + k * math.pi / 2, 0)
						* CFrame.new(0, 0, -width / 4),
					color,
					{ class = "WedgePart", shadow = false }
				),
				parent
			)
		end
	end
	-- A low-poly pine: a trunk and `tiers` faceted tiers, each turned 45° from the one under it, the top lighter
	local function pine(at: Vector3, size: number, tiers: number)
		local m = model("Pine", outside)
		add(
			piece(
				"Trunk",
				Vector3.new(0.8 * size, 3 * size, 0.8 * size),
				CFrame.new(at + Vector3.new(0, 1.5 * size, 0)),
				TRUNK
			),
			m
		)
		local y = 2.2 * size
		local turn = random() * math.pi
		for tier = 0, tiers - 1 do
			local f = tier / math.max(1, tiers - 1)
			local w = (6 - 3.2 * f) * size
			local h = (3.6 - 0.9 * f) * size
			star(
				m,
				"Needles",
				at + Vector3.new(0, y, 0),
				w,
				h,
				turn + tier * math.pi / 4,
				if tier == tiers - 1 then PINE_TOP else PINE_TONES[1 + tier % #PINE_TONES]
			)
			y += h * 0.6
		end
	end
	-- Past the door, the first thing a new player sees: pines of clearly different heights, 15 to 40 studs out from the
	-- porch, either side of the path
	local near, far = lodge.PineNear, lodge.PineFar
	for _, p in { { 0, 9, 1.2 }, { 0.25, -12, 0.95 }, { 0.5, 17, 1.55 }, { 0.78, -6, 1.85 }, { 1, 7, 1.4 } } do
		pine(Vector3.new(porchX0 - (near + p[1] * (far - near)), 0, p[2] + random() * 2), p[3], 4)
	end
	-- Pines out past the windows, of different sizes, never in a line
	for _, side in { -1, 1 } do
		local x = minX + 6
		while x < maxX - 2 do
			local d = 9 + random() * 14
			pine(Vector3.new(x + random() * 6, 0, side * (maxZ + t + d)), 0.9 + random() * 0.8, 3)
			x += 9 + random() * 8
		end
	end
	for k = -2, 2 do
		pine(Vector3.new(maxX + t + 10 + random() * 12, 0, k * 11 + random() * 4), 0.9 + random() * 0.7, 3)
	end
	-- A loose ring of big pines farther out, then faceted hills all round, so the horizon never shows bare ground
	for k = 0, 27 do
		local angle = k / 28 * math.pi * 2 + random() * 0.15
		local r = 95 + random() * 45
		pine(Vector3.new(centreX + math.cos(angle) * r * 1.3, 0, math.sin(angle) * r), 2.2 + random() * 1.4, 2)
	end
	local hills = model("Hills", outside)
	for k = 0, 17 do
		local angle = k / 18 * math.pi * 2 + random() * 0.2
		local r = 250 + random() * 60
		local width = 90 + random() * 50
		star(
			hills,
			"Hill",
			Vector3.new(centreX + math.cos(angle) * r * 1.2, 0, math.sin(angle) * r),
			width,
			26 + random() * 22,
			random() * math.pi,
			pick(HILL_TONES)
		)
	end

	---------------------------------------------------------------------------------------------------------- checks
	local expected: { [string]: number } = {
		Floor = 1,
		Runner = 1,
		WallN = 1,
		WallS = 1,
		WallE = 1,
		WallW = 1,
		Divider = 2,
		Gable = 4,
		RoofShell = 2,
		Ridge = 1,
		Grass = 1,
	}
	for name, n in expected do
		assert((counts[name] or 0) == n, `incomplete lodge stage: {counts[name] or 0} {name}, expected {n}`)
	end
	for _, name in { "Fireplace", "Counter", "Lounge" } do
		assert(props:FindFirstChild(name), `incomplete lodge stage: no {name}`)
	end
	assert((counts.Plank or 0) > 100, "incomplete lodge stage: too few planks")
	local built = 0
	for _, slot in slots do
		if slot.built then
			built += 1
		end
	end
	assert(counts.Lantern == built, `incomplete lodge stage: {counts.Lantern or 0} lanterns for {built} tables`)
	-- Props stay out of the tables' reach, the aisle and the way in; beside the tables they hug a wall
	for _, item in props:GetChildren() do
		if item:IsA("Model") and not item.Name:match("^Rug") and item.Name ~= "Doormat" then
			-- Its footprint on world axes (a model's own bounding box follows its pivot's turn)
			local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
			for _, p in item:GetDescendants() do
				if p:IsA("BasePart") then
					local c, s = p.CFrame, p.Size
					local ex = (
						math.abs(c.RightVector.X * s.X)
						+ math.abs(c.UpVector.X * s.Y)
						+ math.abs(c.LookVector.X * s.Z)
					) / 2
					local ez = (
						math.abs(c.RightVector.Z * s.X)
						+ math.abs(c.UpVector.Z * s.Y)
						+ math.abs(c.LookVector.Z * s.Z)
					) / 2
					x0, x1 = math.min(x0, c.Position.X - ex), math.max(x1, c.Position.X + ex)
					z0, z1 = math.min(z0, c.Position.Z - ez), math.max(z1, c.Position.Z + ez)
				end
			end
			local cf = CFrame.new((x0 + x1) / 2, 0, (z0 + z1) / 2)
			for _, r in keepOut do
				local overlaps = x0 < r[2] - 1e-3 and x1 > r[1] + 1e-3 and z0 < r[4] - 1e-3 and z1 > r[3] + 1e-3
				-- Planters on the divider stand on it, and paintings hang on a wall above heads: neither is in the way
				if overlaps and item.Name ~= "DividerPlant" and item.Name ~= "Painting" then
					error(`{item.Name} at ({cf.Position.X}, {cf.Position.Z}) is in a keep-out area`)
				end
			end
			if x0 > dividerX + 0.5 then
				local depth = lodge.WallPropDepth
				local hugs = z1 > maxZ - depth - 1e-3 and z0 > maxZ - depth - 1e-3
					or z0 < minZ + depth + 1e-3 and z1 < minZ + depth + 1e-3
					or x0 > maxX - depth - 1e-3
				assert(hugs, `{item.Name} at ({cf.Position.X}, {cf.Position.Z}) reaches too far into the walkway`)
			end
		end
	end
	-- Nothing but Overhead stands over a table: the top-down view sees straight down onto the felt
	for _, item in stage:GetDescendants() do
		if item:IsA("BasePart") and not item:IsDescendantOf(overhead) then
			local cf, size = item.CFrame, item.Size
			local ex = math.abs(cf.RightVector.X * size.X)
				+ math.abs(cf.UpVector.X * size.Y)
				+ math.abs(cf.LookVector.X * size.Z)
			local ez = math.abs(cf.RightVector.Z * size.X)
				+ math.abs(cf.UpVector.Z * size.Y)
				+ math.abs(cf.LookVector.Z * size.Z)
			local ey = math.abs(cf.RightVector.Y * size.X)
				+ math.abs(cf.UpVector.Y * size.Y)
				+ math.abs(cf.LookVector.Y * size.Z)
			for _, slot in slots do
				if slot.built then
					local overX = math.abs(cf.Position.X - slot.x) < ex / 2 + Config.Table.Length / 2 + 2
					local overZ = math.abs(cf.Position.Z - slot.z) < ez / 2 + Config.Table.Width / 2 + 2
					if overX and overZ and cf.Position.Y + ey / 2 > feltTop + 0.3 and item.Name ~= "Grass" then
						error(`{item:GetFullName()} stands over {slot.name}`)
					end
				end
			end
		end
	end
end)
if not ok then
	stage:Destroy()
end

-- Install: put in the new room, move the spawn and paint it as a rug, move the old lamps to ServerStorage, then
-- retire the old room and the TestFloor. Undone if anything fails. The old room and the TestFloor stay in place until
-- the end, then only leave the place (never Destroy), so Studio's undo can bring them back.
local old = workspace:FindFirstChild("Lodge")
local spawn = workspace:FindFirstChild("SpawnLocation") :: BasePart?
local testFloor = workspace:FindFirstChild("TestFloor")
local lamps = workspace:FindFirstChild("Lamps")
local spawnBefore = spawn
	and { cframe = spawn.CFrame, color = spawn.Color, material = spawn.Material, size = spawn.Size }
local decal = spawn and spawn:FindFirstChildOfClass("Decal")
local decalBefore = decal and decal.Transparency
local lampsParentBefore = lamps and lamps.Parent
if ok then
	ok, problem = pcall(function()
		stage.Parent = workspace
		if spawn then
			-- Laid flat on the spawn rug's field, thin enough that no side face shows, in the rug's muted rust
			spawn.Size = Vector3.new(SPAWN_PAD, SPAWN_THICKNESS, SPAWN_PAD)
			spawn.CFrame = CFrame.new(room.spawnX, planksTop + 0.05 + SPAWN_THICKNESS / 2, room.spawnZ)
			spawn.Color = RUG_RUST
			spawn.Material = MATTE
			if decal then
				decal.Transparency = 1
			end
		end
		-- Every table has its own lantern now: the two old lamps go to ServerStorage, out of the world but kept
		if lamps then
			lamps.Name = "RetiredLamps"
			lamps.Parent = ServerStorage
		end
	end)
	if not ok then
		stage:Destroy()
		if spawn and spawnBefore then
			spawn.Size = spawnBefore.size
			spawn.CFrame = spawnBefore.cframe
			spawn.Color = spawnBefore.color
			spawn.Material = spawnBefore.material
		end
		if decal and decalBefore then
			decal.Transparency = decalBefore
		end
		if lamps and lampsParentBefore then
			lamps.Name = "Lamps"
			lamps.Parent = lampsParentBefore
		end
	else
		-- They only leave the place, so Studio's undo can put them back (Destroy locks a part's parent, which undo
		-- can't restore)
		if old then
			old.Parent = nil
		end
		if testFloor then
			testFloor.Parent = nil
		end
	end
end

if recording then
	ChangeHistoryService:FinishRecording(
		recording,
		if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel
	)
end
if not ok then
	error(`Lodge build failed; the place is as it was: {problem}`, 0)
end
local parts, lights = 0, 0
for _, item in stage:GetDescendants() do
	if item:IsA("BasePart") then
		parts += 1
	elseif item:IsA("Light") then
		lights += 1
	end
end
print(
	string.format(
		"Built the lodge: %.0f × %.0f studs inside, %d parts, %d lights, spawn at (%.1f, %.1f). Now run tools/BuildTable.luau, then save the place.",
		room.maxX - room.minX,
		room.maxZ - room.minZ,
		parts,
		lights,
		room.spawnX,
		room.spawnZ
	)
)
