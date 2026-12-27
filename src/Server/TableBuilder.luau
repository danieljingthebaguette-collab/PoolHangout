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
local Theme = require(ReplicatedStorage.Shared.Theme)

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

local FELT_COLOR = Theme.Table.Felt
local CUSHION_COLOR = Theme.Table.Cushion
local WOOD_COLOR = Theme.Table.Wood
local BODY_COLOR = Theme.Table.Body
local DIAMOND_COLOR = Theme.Table.Diamond
local BLACK = Theme.Table.Black
local MATTE = Enum.Material.SmoothPlastic
-- Flat pieces stand this far proud of what they lie on (markings, pocket discs and diamonds), and the floor shadow's
-- layers this far above the floor, clear of the rooftop court's tiles (0.02 tall), so no two surfaces share a plane and
-- nothing flickers as the camera moves
local MARK_RAISE = 0.03
local SHADOW_INNER, SHADOW_OUTER = 0.09, 0.06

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

-- Cut once, copied to every table (BUILD_PLAN 2b): each CSG result, kept by what went into it, measured from the
-- felt's centre-top, so the next table with the same pieces gets a moved copy instead of its own cut. The key is the
-- operands' class, shape, size and placement, so a slider's new pocket size cuts afresh. Cleared past CACHE_LIMIT
-- entries, so the physics test mode's slider rebuilds can't grow it without end.
local CACHE_LIMIT = 64
local cutCache: { [string]: { part: BasePart, at: CFrame } } = {}
local cutCount = 0

local function signature(parts: { BasePart }, origin: CFrame, subtract: boolean): string
	local bits = { if subtract then "-" else "+" }
	for _, item in parts do
		local shape = if item:IsA("Part") then item.Shape.Name else ""
		local size = item.Size
		table.insert(
			bits,
			`{item.ClassName}{shape}{math.round(size.X * 1e4)},{math.round(size.Y * 1e4)},{math.round(size.Z * 1e4)}`
		)
		for _, value in { origin:ToObjectSpace(item.CFrame):GetComponents() } do
			table.insert(bits, string.format("%d", math.round(value * 1e4)))
		end
	end
	return table.concat(bits, "|")
end

-- Rebuilds the table around its Felt, where the Felt sits now. Returns how many parts it built. `look` "prototype"
-- builds step 2b's look (Theme.Table.Prototype): plank rails with seams, wooden corner blocks, a head line and foot
-- spot, a deeper apron with a trim band, tapered legs and a shadow on the floor. Every part the physics or the HUD
-- lines up with (felt, cushions, rails' outline, pockets, plates' outline) is the same in both looks.
function TableBuilder.build(tableModel: Model, tableParams: Geometry.TableParams, look: string?): number
	local proto = if look == "prototype" then Theme.Table.Prototype else nil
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
	local BODY_BOTTOM = FELT_TOP - (if proto then proto.ApronDepth else 0.9)
	-- The floor under the table (the lodge's planks), where the prototype's feet and shadow stand; 0 if nothing's there
	local FLOOR = 0
	if proto then
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { tableModel, staging }
		params.FilterType = Enum.RaycastFilterType.Exclude
		local hit =
			workspace:Raycast(Vector3.new(CENTER_X, FELT_TOP, CENTER_Z), Vector3.new(0, -FELT_TOP - 10, 0), params)
		FLOOR = if hit then hit.Position.Y else 0
	end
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
	local origin = CFrame.new(CENTER_X, FELT_TOP, CENTER_Z)
	local function csg(first: BasePart, others: { BasePart }, subtract: boolean): BasePart
		local key = signature({ first, table.unpack(others) }, origin, subtract)
		local cached = cutCache[key]
		if cached then
			destroy(first)
			for _, other in others do
				destroy(other)
			end
			local copy = cached.part:Clone()
			copy.CFrame = origin * cached.at
			return copy
		end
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
		if cutCount >= CACHE_LIMIT then
			for _, entry in cutCache do
				entry.part:Destroy()
			end
			table.clear(cutCache)
			cutCount = 0
		end
		cutCache[key] = { part = (result :: BasePart):Clone(), at = origin:ToObjectSpace((result :: BasePart).CFrame) }
		cutCount += 1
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
	-- The prototype paints planks over the rails, so the rail itself is the darker wood showing between and round them
	local RAIL_COLOR = if proto then proto.Corner else WOOD_COLOR
	for _, side in { -1, 1 } do
		local rail = block(
			"Rail",
			-railEndX,
			railEndX,
			RAIL_BOTTOM,
			WOOD_TOP,
			side * (W / 2 + CUSHION_WIDTH),
			side * OUT_Z,
			RAIL_COLOR,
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
				RAIL_COLOR,
				MATTE
			)
		)
	end

	-- The prototype's planks: three along each rail, in turn through the tones, with a thin seam between them. On the
	-- long rails they stop short of the side pocket, so the dark rail wood rings the hole
	if proto then
		local count = #proto.Planks
		local plankWidth = WOOD_WIDTH / count
		local half = proto.PlankSeam / 2
		local top = WOOD_TOP + proto.PlankRaise
		local bottom = WOOD_TOP - 0.05
		local collar = SIDE_HOLE_RADIUS + proto.SideCollar
		for _, side in { -1, 1 } do
			for i = 1, count do
				local tone = proto.Planks[i]
				-- Long rails: across from the cushion outward, each in two runs either side of the side pocket
				local z0 = side * (W / 2 + CUSHION_WIDTH + (i - 1) * plankWidth + half)
				local z1 = side * (W / 2 + CUSHION_WIDTH + i * plankWidth - half)
				for _, run in { { -railEndX, -collar }, { collar, railEndX } } do
					add(block("Plank", run[1], run[2], bottom, top, z0, z1, tone, MATTE))
				end
				-- End rails
				local x0 = side * (L / 2 + CUSHION_WIDTH + (i - 1) * plankWidth + half)
				local x1 = side * (L / 2 + CUSHION_WIDTH + i * plankWidth - half)
				add(block("Plank", x0, x1, bottom, top, -railEndZ, railEndZ, proto.Planks[count + 1 - i], MATTE))
			end
		end
		-- The head line across the felt, where the break's cue ball sits, and the foot spot, where the rack's apex sits
		local lineHalf = proto.HeadLineWidth / 2
		add(
			block(
				"Marking",
				-L / 4 - lineHalf,
				-L / 4 + lineHalf,
				FELT_TOP,
				FELT_TOP + MARK_RAISE,
				-W / 2,
				W / 2,
				proto.Marking
			)
		)
		add(disc("Marking", proto.FootSpotRadius, FELT_TOP, FELT_TOP + MARK_RAISE, L / 4, 0, proto.Marking))
	end

	-- Diamonds, sunk a hair into the rail: every eighth of the length on the long rails, every quarter of the width on
	-- the ends
	local function diamond(x: number, z: number)
		local raise = if proto then proto.PlankRaise else 0
		local cframe = CFrame.new(world(x, WOOD_TOP + raise + MARK_RAISE / 2, z)) * CFrame.Angles(0, math.rad(45), 0)
		add(part("Diamond", Vector3.new(0.14, MARK_RAISE, 0.14), cframe, DIAMOND_COLOR))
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
					if proto then proto.Corner else BLACK,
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
			add(disc("Pocket", CORNER_MOUTH / 2, FELT_TOP, FELT_TOP + MARK_RAISE, sx * L / 2, sz * W / 2, BLACK))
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
				if proto then proto.PocketCup else BLACK
			)
		)
		add(disc("Pocket", SIDE_MOUTH / 2, FELT_TOP, FELT_TOP + MARK_RAISE, 0, side * W / 2, BLACK))
	end

	-- Body under the rails, set in from the edge, and legs
	add(
		block("Body", -OUT_X + 0.2, OUT_X - 0.2, BODY_BOTTOM, RAIL_BOTTOM, -OUT_Z + 0.2, OUT_Z - 0.2, BODY_COLOR, MATTE)
	)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			if proto then
				-- A plain square column on a wider foot block, just inside the apron's face at each corner, so it shows
				-- from beside the table
				local inset = 0.3 + proto.FootWidth / 2
				local cx, cz = sx * (OUT_X - inset), sz * (OUT_Z - inset)
				local h = proto.LegWidth / 2
				local top = FLOOR + proto.FootHeight
				add(block("Leg", cx - h, cx + h, top, BODY_BOTTOM, cz - h, cz + h, proto.Leg, MATTE))
				local foot = proto.FootWidth / 2
				add(block("LegFoot", cx - foot, cx + foot, FLOOR, top, cz - foot, cz + foot, proto.Leg, MATTE))
			else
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
	end
	if proto then
		-- A lighter trim band round the foot of the apron, standing a little proud of it
		local x, z = OUT_X - 0.2 + proto.TrimOut, OUT_Z - 0.2 + proto.TrimOut
		local y0, y1 = BODY_BOTTOM, BODY_BOTTOM + proto.TrimHeight
		local inX, inZ = OUT_X - 0.2, OUT_Z - 0.2
		for _, side in { -1, 1 } do
			add(block("ApronTrim", -x, x, y0, y1, side * inZ, side * z, proto.Trim, MATTE))
			add(block("ApronTrim", side * inX, side * x, y0, y1, -inZ, inZ, proto.Trim, MATTE))
		end
		-- A soft shadow on the floor under the table: two see-through layers, so its edge fades instead of reading as a rug
		for _, layer in
			{
				{ grow = -proto.ShadowInset, transparency = proto.ShadowInnerTransparency, y = SHADOW_INNER },
				{ grow = proto.ShadowOuterGrow, transparency = proto.ShadowOuterTransparency, y = SHADOW_OUTER },
			}
		do
			local sx, sz = OUT_X + layer.grow, OUT_Z + layer.grow
			local shadow = block("FloorShadow", -sx, sx, FLOOR, FLOOR + layer.y, -sz, sz, proto.ShadowColor)
			shadow.Transparency = layer.transparency
			add(shadow)
		end
	end

	for _, item in built do
		if
			item.Name == "Pocket"
			or item.Name == "Diamond"
			or item.Name == "SidePocket"
			or item.Name == "Marking"
			or item.Name == "FloorShadow"
		then
			item.CanCollide = false
			item.CastShadow = false
		end
		-- The prototype's flat pieces on the felt and floor: clicks and the aim's raycasts go through them
		if item.Name == "Marking" or item.Name == "FloorShadow" then
			item.CanQuery = false
			item.CanTouch = false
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
	if proto then
		-- Each rail's planks (two runs on the long rails), head line and foot spot, feet, trim and two shadow layers
		local planks = #proto.Planks
		expectedCounts.Plank = 6 * planks
		expectedCounts.Marking = 2
		expectedCounts.LegFoot = 4
		expectedCounts.ApronTrim = 4
		expectedCounts.FloorShadow = 2
	end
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
