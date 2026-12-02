--!strict
-- Builds a greybox table from table params: felt, cushions with angled jaws, slim wooden rails with diamonds, black
-- corner plates, side pocket holes, body and legs, and the Seats folder of invisible markers where each seat's
-- player is moved when a game starts. Keeps Felt (resized to the params) and the runtime Balls folder; replaces every
-- other part, and removes the Platforms folder the seats replaced. Built to docs/MODELS.md until Phase 4's final
-- looks. The look follows docs/STYLE.md: matte, painted-looking flat colors (SmoothPlastic everywhere, no textured
-- materials).
-- tools/BuildTable.luau runs it in edit mode from Config, and the physics test mode runs it live from the pocket
-- sliders. Yields.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Geometry = require(ReplicatedStorage.Shared.Physics.Geometry)

local CUSHION_WIDTH, WOOD_WIDTH = 0.35, 0.75
-- Heights relative to the felt's top. Rails stay under Config.Aim.CueHeight ball radii, where the cue is drawn.
local FELT_THICKNESS = 0.4
local PLATE_RADIUS = 0.5 -- the corner plates' outer rounding
local CORNER_JAW_SLOPE, SIDE_JAW_SLOPE = 1, math.tan(math.rad(20)) -- how far each cushion's back runs past its nose
-- The seat markers, exactly where the platforms they replaced were: the middle of each long side, this far from the
-- table's centre, sitting on the floor this far below the felt's top. On a 2v2 table the two seats of each side sit
-- this far either side of the middle.
local SEAT_OUT, SEAT_DROP = 7.1, 2.4
local SEAT_SIZE = Vector3.new(4, 0.2, 3)
local SEAT_SPREAD = 3

local FELT_COLOR = Color3.fromRGB(50, 122, 76)
local CUSHION_COLOR = Color3.fromRGB(34, 88, 52)
local WOOD_COLOR = Color3.fromRGB(122, 70, 40) -- painted reddish-brown, darker than the honey floor planks
local BODY_COLOR = Color3.fromRGB(86, 50, 30)
local DIAMOND_COLOR = Color3.fromRGB(246, 239, 224) -- the HUD's cream
local BLACK = Color3.fromRGB(20, 16, 14)
local MATTE = Enum.Material.SmoothPlastic

local TableBuilder = {}

local function part(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local item = Instance.new("Part")
	item.Name = name
	item.Anchored = true
	item.Size = size
	item.CFrame = cframe
	item.Color = color
	item.Material = material or Enum.Material.SmoothPlastic
	item.Shape = shape or Enum.PartType.Block
	item.TopSurface = Enum.SurfaceType.Smooth
	item.BottomSurface = Enum.SurfaceType.Smooth
	return item
end

local function destroy(instance: Instance?)
	if instance then
		pcall(function()
			instance:Destroy()
		end)
	end
end

-- Rebuilds the table around its Felt, where the Felt sits now. Returns how many parts it built.
function TableBuilder.build(tableModel: Model, tableParams: Geometry.TableParams): number
	local felt = tableModel:FindFirstChild("Felt") :: BasePart
	assert(felt and felt:IsA("BasePart"), "table is missing its Felt part")
	local staging = Instance.new("Model")
	staging.Name = "TableBuildStage"

	-- Where the playing surface sits: its center on the floor plan, and its top's height. Kept from the current Felt.
	local CENTER_X, CENTER_Z = felt.Position.X, felt.Position.Z
	local FELT_TOP = felt.Position.Y + felt.Size.Y / 2

	local L, W = tableParams.Length, tableParams.Width
	local CORNER_MOUTH, SIDE_MOUTH = tableParams.CornerPocketMouth, tableParams.SidePocketMouth
	local OUT_X, OUT_Z = L / 2 + CUSHION_WIDTH + WOOD_WIDTH, W / 2 + CUSHION_WIDTH + WOOD_WIDTH
	local CUSHION_BOTTOM, CUSHION_TOP = FELT_TOP - FELT_THICKNESS, FELT_TOP + 0.3
	local RAIL_BOTTOM, WOOD_TOP, PLATE_TOP = FELT_TOP - 0.6, FELT_TOP + 0.35, FELT_TOP + 0.37
	local BODY_BOTTOM = FELT_TOP - 0.9
	-- How far corner plates reach onto the felt, so the plate's inner corner sits on the pocket's edge
	local INSET = CORNER_MOUTH / (2 * math.sqrt(2))
	-- Side pocket holes: centered this far past the felt's edge, and just wide enough to pass through the physics'
	-- jaw pins (SIDE_MOUTH / 2 along the edge), so each cushion's nose ends exactly at its pin at every mouth size
	local SIDE_HOLE_OUT = 0.1
	local SIDE_HOLE_RADIUS = math.sqrt((SIDE_MOUTH / 2) ^ 2 + SIDE_HOLE_OUT ^ 2)

	local function world(x: number, y: number, z: number): Vector3
		return Vector3.new(CENTER_X + x, y, CENTER_Z + z)
	end

	local function block(
		name: string,
		x0: number,
		x1: number,
		y0: number,
		y1: number,
		z0: number,
		z1: number,
		color: Color3,
		material: Enum.Material?
	): Part
		local cframe = CFrame.new(world((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
		return part(name, Vector3.new(math.abs(x1 - x0), y1 - y0, math.abs(z1 - z0)), cframe, color, material)
	end

	-- An upright cylinder. Roblox cylinders run along their X axis.
	local function disc(name: string, radius: number, y0: number, y1: number, x: number, z: number, color: Color3): Part
		local cframe = CFrame.new(world(x, (y0 + y1) / 2, z)) * CFrame.Angles(0, 0, math.rad(90))
		return part(name, Vector3.new(y1 - y0, 2 * radius, 2 * radius), cframe, color, MATTE, Enum.PartType.Cylinder)
	end

	local function sideHoleCutters(): { BasePart }
		local cutters: { BasePart } = {}
		for _, side in { -1, 1 } do
			table.insert(
				cutters,
				disc("Cut", SIDE_HOLE_RADIUS, 0, FELT_TOP + 2, 0, side * (W / 2 + SIDE_HOLE_OUT), BLACK)
			)
		end
		return cutters
	end

	local built: { BasePart } = {}
	local function add(item: BasePart): BasePart
		table.insert(built, item)
		item.Parent = staging
		return item
	end
	-- Legacy BasePart CSG requires Workspace-parented inputs. Keep each operation protected and clean every
	-- operand regardless of outcome; the replacement parts remain staged and the existing table is untouched.
	local function csg(first: BasePart, others: { BasePart }, subtract: boolean): BasePart
		local result: any = nil
		local ok, problem = pcall(function()
			first.Parent = workspace
			for _, other in others do
				other.Parent = workspace
			end
			result = if subtract then first:SubtractAsync(others) else first:UnionAsync(others)
			local output = result
			output.Name = first.Name
			output.Anchored = true
			output.UsePartColor = true
			output.Color = first.Color
			output.Material = first.Material
		end)
		destroy(first)
		for _, other in others do
			destroy(other)
		end
		if not ok then
			destroy(result)
			destroy(staging)
			error(problem, 0)
		end
		return result :: BasePart
	end

	-- A cushion with its nose from A to B on the felt's edge, `out` pointing away from the felt. Each end's back runs
	-- `slope` × its width past its nose, so the end is cut at an angle into the pocket.
	local function cushion(
		ax: number,
		az: number,
		bx: number,
		bz: number,
		outX: number,
		outZ: number,
		slopeA: number,
		slopeB: number,
		nearSide: boolean
	)
		local a, b, out = Vector3.new(ax, 0, az), Vector3.new(bx, 0, bz), Vector3.new(outX, 0, outZ)
		local along = (b - a).Unit
		local length = (b - a).Magnitude + CUSHION_WIDTH * (slopeA + slopeB)
		local middle = (a + b) / 2 + along * (CUSHION_WIDTH * (slopeB - slopeA) / 2) + out * CUSHION_WIDTH / 2
		local y = (CUSHION_BOTTOM + CUSHION_TOP) / 2
		local base = part(
			"Cushion",
			Vector3.new(length, CUSHION_TOP - CUSHION_BOTTOM, CUSHION_WIDTH),
			CFrame.fromMatrix(world(middle.X, y, middle.Z), along, Vector3.yAxis),
			CUSHION_COLOR,
			MATTE
		)
		local cuts: { BasePart } = {}
		for _, finish in
			{ { nose = b, direction = along, slope = slopeB }, { nose = a, direction = -along, slope = slopeA } }
		do
			local nose, direction, slope = finish.nose, finish.direction, finish.slope
			local back = nose + out * CUSHION_WIDTH + direction * CUSHION_WIDTH * slope
			local face = (back - nose).Unit
			local normal = Vector3.new(face.Z, 0, -face.X)
			if normal:Dot(direction) < 0 then
				normal = -normal
			end
			local center = (nose + back) / 2 + normal * 2
			table.insert(
				cuts,
				part(
					"Cut",
					Vector3.new(4, 4, 4),
					CFrame.fromMatrix(world(center.X, y, center.Z), normal, Vector3.yAxis),
					BLACK
				)
			)
		end
		if nearSide then
			for _, cutter in sideHoleCutters() do
				table.insert(cuts, cutter)
			end
		end
		add(csg(base, cuts, true))
	end

	local cornerGap, sideGap = CORNER_MOUTH / math.sqrt(2), SIDE_MOUTH / 2
	for _, side in { -1, 1 } do
		cushion(
			-L / 2 + cornerGap,
			side * W / 2,
			-sideGap,
			side * W / 2,
			0,
			side,
			CORNER_JAW_SLOPE,
			SIDE_JAW_SLOPE,
			true
		)
		cushion(sideGap, side * W / 2, L / 2 - cornerGap, side * W / 2, 0, side, SIDE_JAW_SLOPE, CORNER_JAW_SLOPE, true)
	end
	for _, side in { -1, 1 } do
		cushion(
			side * L / 2,
			-W / 2 + cornerGap,
			side * L / 2,
			W / 2 - cornerGap,
			side,
			0,
			CORNER_JAW_SLOPE,
			CORNER_JAW_SLOPE,
			false
		)
	end

	-- Wooden rails, ending where the corner plates begin so no two parts share a face (shared faces flicker)
	local railEndX, railEndZ = L / 2 - INSET, W / 2 - INSET
	for _, side in { -1, 1 } do
		local rail = block(
			"Rail",
			-railEndX,
			railEndX,
			RAIL_BOTTOM,
			WOOD_TOP,
			side * (W / 2 + CUSHION_WIDTH),
			side * OUT_Z,
			WOOD_COLOR,
			MATTE
		)
		add(csg(rail, sideHoleCutters(), true))
		add(
			block(
				"Rail",
				side * (L / 2 + CUSHION_WIDTH),
				side * OUT_X,
				RAIL_BOTTOM,
				WOOD_TOP,
				-railEndZ,
				railEndZ,
				WOOD_COLOR,
				MATTE
			)
		)
	end

	-- Diamonds, sunk a hair into the rail: every eighth of the length on the long rails, every quarter of the width on
	-- the ends
	local function diamond(x: number, z: number)
		local cframe = CFrame.new(world(x, WOOD_TOP + 0.005, z)) * CFrame.Angles(0, math.rad(45), 0)
		add(part("Diamond", Vector3.new(0.14, 0.02, 0.14), cframe, DIAMOND_COLOR))
	end
	for _, side in { -1, 1 } do
		for _, step in { -3, -2, -1, 1, 2, 3 } do
			diamond(step * L / 8, side * (W / 2 + CUSHION_WIDTH + WOOD_WIDTH / 2))
		end
		for _, step in { -1, 0, 1 } do
			diamond(side * (L / 2 + CUSHION_WIDTH + WOOD_WIDTH / 2), step * W / 4)
		end
	end

	-- Corner plates: one merged matte black part each, rounded on the outside, from where the rails end to the edge.
	-- Each has a round notch the pocket's size cut down to the felt, over the black pocket disc: no ball that's still
	-- in play reaches into the plate farther than that from the corner, so balls never show sunk into a plate.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local roundX, roundZ = sx * (OUT_X - PLATE_RADIUS), sz * (OUT_Z - PLATE_RADIUS)
			local plate = csg(
				block(
					"CornerPlate",
					sx * railEndX,
					roundX,
					RAIL_BOTTOM,
					PLATE_TOP,
					sz * railEndZ,
					sz * OUT_Z,
					BLACK,
					MATTE
				),
				{
					block("P", roundX, sx * OUT_X, RAIL_BOTTOM, PLATE_TOP, sz * railEndZ, roundZ, BLACK),
					disc("P", PLATE_RADIUS, RAIL_BOTTOM, PLATE_TOP, roundX, roundZ, BLACK),
				},
				false
			)
			plate = csg(
				plate,
				{ disc("P", CORNER_MOUTH / 2, FELT_TOP, PLATE_TOP + 0.1, sx * L / 2, sz * W / 2, BLACK) },
				true
			)
			plate.CastShadow = false
			add(plate)
			add(disc("Pocket", CORNER_MOUTH / 2, FELT_TOP, FELT_TOP + 0.02, sx * L / 2, sz * W / 2, BLACK))
		end
	end

	-- Side pockets: the hole's black bottom, a touch wider than the hole so its walls stay hidden, and the opening on
	-- the felt
	for _, side in { -1, 1 } do
		add(
			disc(
				"SidePocket",
				SIDE_HOLE_RADIUS + 0.01,
				RAIL_BOTTOM + 0.1,
				FELT_TOP - 0.01,
				0,
				side * (W / 2 + SIDE_HOLE_OUT),
				BLACK
			)
		)
		add(disc("Pocket", SIDE_MOUTH / 2, FELT_TOP, FELT_TOP + 0.02, 0, side * W / 2, BLACK))
	end

	-- Body under the rails, set in from the edge, and legs
	add(
		block("Body", -OUT_X + 0.2, OUT_X - 0.2, BODY_BOTTOM, RAIL_BOTTOM, -OUT_Z + 0.2, OUT_Z - 0.2, BODY_COLOR, MATTE)
	)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			add(
				block(
					"Leg",
					sx * (L / 2 - 1.5),
					sx * (L / 2 - 0.5),
					0,
					BODY_BOTTOM,
					sz * (W / 2 - 1.5),
					sz * (W / 2 - 0.5),
					BODY_COLOR,
					MATTE
				)
			)
		end
	end

	for _, item in built do
		if item.Name == "Pocket" or item.Name == "Diamond" or item.Name == "SidePocket" then
			item.CanCollide = false
			item.CastShadow = false
		end
	end

	-- A on the felt's −Z side, B on the other. A 2v2 table (its Mode attribute) has A1 and A2 side by side, and B1 and
	-- B2 across from them.
	local seats = Instance.new("Folder")
	seats.Name = "Seats"
	local spots: { [string]: Vector2 } = if tableModel:GetAttribute("Mode") == "2v2"
		then {
			A1 = Vector2.new(-SEAT_SPREAD, -1),
			A2 = Vector2.new(SEAT_SPREAD, -1),
			B1 = Vector2.new(-SEAT_SPREAD, 1),
			B2 = Vector2.new(SEAT_SPREAD, 1),
		}
		else { A1 = Vector2.new(0, -1), B1 = Vector2.new(0, 1) }
	for name, spot in spots do
		local marker = part(name, SEAT_SIZE, CFrame.new(world(spot.X, FELT_TOP - SEAT_DROP, spot.Y * SEAT_OUT)), BLACK)
		marker.Transparency = 1
		marker.CanCollide = false
		marker.CanTouch = false
		marker.CanQuery = false
		marker.CastShadow = false
		marker.Parent = seats
	end
	seats.Parent = staging

	local expectedCounts: { [string]: number } = {
		Cushion = 6,
		Rail = 4,
		CornerPlate = 4,
		Pocket = 6,
		SidePocket = 2,
		Diamond = 18,
		Body = 1,
		Leg = 4,
	}
	local counts: { [string]: number } = {}
	for _, item in built do
		counts[item.Name] = (counts[item.Name] or 0) + 1
	end
	for name, expected in expectedCounts do
		if counts[name] ~= expected then
			destroy(staging)
			error(`incomplete table stage: expected {expected} {name} parts, got {counts[name] or 0}`, 0)
		end
	end
	local requiredSeats: { string } = if tableModel:GetAttribute("Mode") == "2v2"
		then { "A1", "B1", "A2", "B2" }
		else { "A1", "B1" }
	for _, name in requiredSeats do
		local marker = seats:FindFirstChild(name)
		if not (marker and marker:IsA("BasePart")) then
			destroy(staging)
			error(`incomplete table stage: missing seat {name}`, 0)
		end
	end

	local keep = { Felt = true, Balls = true }
	local oldChildren: { Instance } = {}
	for _, child in tableModel:GetChildren() do
		if (not keep[child.Name] and child:IsA("BasePart")) or child.Name == "Seats" or child.Name == "Platforms" then
			table.insert(oldChildren, child)
		end
	end
	local previousFelt = { size = felt.Size, position = felt.Position, color = felt.Color, material = felt.Material }
	local installed: { Instance } = {}
	-- The old parts stay where they are until the new ones are in (nothing yields in between, so nobody sees both),
	-- and are retired below
	local ok, problem = pcall(function()
		for _, item in staging:GetChildren() do
			item.Parent = tableModel
			table.insert(installed, item)
		end
		felt.Size = Vector3.new(L, FELT_THICKNESS, W)
		felt.Position = world(0, FELT_TOP - FELT_THICKNESS / 2, 0)
		felt.Color = FELT_COLOR
		felt.Material = MATTE
	end)
	if not ok then
		for _, item in installed do
			destroy(item)
		end
		pcall(function()
			felt.Size = previousFelt.size
			felt.Position = previousFelt.position
			felt.Color = previousFelt.color
			felt.Material = previousFelt.material
		end)
		destroy(staging)
		error(problem, 0)
	end
	-- In edit mode the old parts only leave the place, so Studio's undo can put them back: Destroy locks a part's
	-- parent, which undo can't restore. In a running game (the test mode's live rebuilds) they're destroyed.
	local editing = not RunService:IsRunning()
	for _, child in oldChildren do
		if editing then
			child.Parent = nil
		else
			destroy(child)
		end
	end
	destroy(staging)
	return #built
end

return TableBuilder
