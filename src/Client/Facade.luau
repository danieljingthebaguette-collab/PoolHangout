--!strict
-- The hero buildings' architecture (Shared/CityDetail picks them): the city's most visible towers, in the opening's
-- flight and from the deck, built as real facades instead of banded boxes. Client/City calls it with its own part
-- maker, so the parts are counted, merged and snowed like the rest of the city.
--
-- Every facade is a dark core set back behind a frame of piers (vertical) and spandrels (horizontal), so the windows
-- sit in real recesses with depth, for a few parts a storey rather than a few per window. The styles:
--   curtain: a glass tower, slim metal mullions and thin floor lines in front of tinted glass
--   grid:    an office tower, deep concrete piers and spandrels round dark windows
--   brick:   an apartment block, brick piers and spandrels, stone sills, some balconies
--   stone:   an older low building, limestone with a rusticated base and a heavy cornice
-- Some curtain and brick towers get rounded corners. Every one stands on a storefront storey (warm lit glass,
-- stone piers, a sign band and canvas awnings) and carries a roof: a parapet, plant rooms with louvres, cooling
-- towers or a water tank, and masts on the tallest. Thin parts are never thinner than the feature size from the deck
-- (City.feature), so nothing blinks from up there; their spacing widens with them.
--
-- Names: "Ledge" marks facade detail and "Core" the hidden bodies, which take no snow (Client/ChristmasCity).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)

local Facade = {}

export type Kit = {
	box: (
		parent: Instance,
		x: number,
		bottom: number,
		z: number,
		width: number,
		height: number,
		depth: number,
		color: Color3,
		material: Enum.Material?,
		shadow: boolean?
	) -> Part,
	part: (
		parent: Instance,
		cframe: CFrame,
		size: Vector3,
		color: Color3,
		material: Enum.Material?,
		shadow: boolean?
	) -> Part,
	feature: (x: number, z: number, low: number, high: number, halfW: number?, halfD: number?) -> number,
	spaced: (base: number, thickness: number) -> number,
	palette: { [string]: any },
	litChance: number,
}

type Style = {
	recess: number, -- studs from the frame's face back to the glass
	bay: number, -- studs between piers
	pier: number, -- a pier's least width
	spandrel: number, -- a spandrel's least height, as a share of a storey
	frameMaterial: Enum.Material,
	glassMaterial: Enum.Material,
}

local STYLES: { [string]: Style } = {
	curtain = {
		recess = 0.6,
		bay = 6,
		pier = 0.6,
		spandrel = 0.05,
		frameMaterial = Enum.Material.Metal,
		glassMaterial = Enum.Material.Glass,
	},
	grid = {
		recess = 1.4,
		bay = 9,
		pier = 1.8,
		spandrel = 0.36,
		frameMaterial = Enum.Material.Concrete,
		glassMaterial = Enum.Material.Glass,
	},
	brick = {
		recess = 1.1,
		bay = 8,
		pier = 1.6,
		spandrel = 0.4,
		frameMaterial = Enum.Material.Brick,
		glassMaterial = Enum.Material.Glass,
	},
	stone = {
		recess = 1.3,
		bay = 9,
		pier = 2.2,
		spandrel = 0.42,
		frameMaterial = Enum.Material.Limestone,
		glassMaterial = Enum.Material.Glass,
	},
}

local function roll(b: CityLayout.Building, salt: number): number
	return CityLayout.roll(b.seed, 500 + salt)
end

local function pick<T>(list: { T }, b: CityLayout.Building, salt: number): T
	return list[1 + math.floor(roll(b, salt) * #list) % #list]
end

-- Which facade a hero building wears, and whether its corners are rounded
function Facade.styleOf(b: CityLayout.Building): (string, boolean)
	local look = Theme.Facade
	local kind = "grid"
	if b.style == "glass" then
		kind = "curtain"
	elseif b.style == "residential" then
		kind = "brick"
	end
	if (b.style == "office" or b.style == "residential") and b.height <= look.StoneMaxHeight then
		if roll(b, 1) < look.StoneShare then
			kind = "stone"
		end
	end
	local rounded = (kind == "curtain" or kind == "brick") and roll(b, 2) < look.RoundShare
	return kind, rounded
end

-- One section of a facade, from `bottom` to `top`, on a w × d footprint at (x, z)
local function section(
	parent: Instance,
	kit: Kit,
	b: CityLayout.Building,
	kind: string,
	rounded: boolean,
	x: number,
	z: number,
	w: number,
	d: number,
	bottom: number,
	top: number,
	storefront: boolean,
	full: boolean,
	fine: Instance?
)
	local look = Theme.Facade
	local style = STYLES[kind]
	local floor = Config.Rooftop.FloorHeight
	local least = kit.feature(x, z, bottom, top, w / 2, d / 2)
	local frameColor = pick(look.Frame[kind], b, 3)
	local glassColor = pick(look.Glass[kind], b, 4)
	local r = style.recess
	local base = bottom
	if storefront then
		base = bottom + look.StoreHeight
	end
	local height = top - base
	if height <= 0 then
		return
	end

	-- Rounded corners: a glass column at each corner, and everything else stops where it meets them, so a wrap is two
	-- crossed boxes instead of one (their overlap merges away in the union)
	local corner = if rounded then math.min(w, d) * look.RoundCorner else 0
	local function wrap(
		into: Instance,
		bottomAt: number,
		h: number,
		ww: number,
		dd: number,
		color: Color3,
		material: Enum.Material
	): Part
		if corner > 0 then
			kit.box(into, x, bottomAt, z, ww - 2 * corner, h, dd, color, material).Name = "Ledge"
			-- the second box is a hair shorter, so the two never share a top or bottom face (shared planes inside a union
			-- come out as dark slivers)
			return kit.box(into, x, bottomAt + 0.04, z, ww, h - 0.08, dd - 2 * corner, color, material)
		end
		return kit.box(into, x, bottomAt, z, ww, h, dd, color, material)
	end

	-- The core: the glass the windows show, set back behind the frame. A glass tower's is a few stacked tints, lighter
	-- toward the top, where a curtain wall catches more of the sky
	local tints = if kind == "curtain" then look.CurtainTints else 1
	for k = 0, tints - 1 do
		local tint = if tints > 1 then glassColor:Lerp(look.CurtainTop, look.CurtainLift * k / (tints - 1)) else glassColor
		local h = height / tints
		local core = wrap(parent, base + k * h, h, w - 2 * r, d - 2 * r, tint, style.glassMaterial)
		core.CastShadow = true
		core.Name = "Core"
	end

	-- Spandrels: one wrap round the building per storey, or every few where the feature size from the deck needs it
	local spandrel = math.max(floor * style.spandrel, least)
	local every = kit.spaced(floor, spandrel * 0.6)
	local spandrelColor = if kind == "curtain" then look.CurtainSpandrel else frameColor
	for y = base + floor - spandrel, top - floor * 0.5, every do
		wrap(parent, y, spandrel, w, d, spandrelColor, style.frameMaterial).Name = "Ledge"
	end

	-- Piers on each face, full height, from the core to the frame's face, never past the corners. A glass tower has
	-- none: its slim mullions are fine detail, shown close up only
	local pier = math.max(style.pier, least)
	local spacing = kit.spaced(style.bay, pier)
	local function piers(into: Instance, thickness: number, gap: number, depth: number, length: number, along: Vector3, out: Vector3, color: Color3, material: Enum.Material)
		local span = length - 2 * corner - thickness
		local count = math.max(1, math.floor(span / gap))
		local step = span / count
		for k = 0, count do
			local offset = -span / 2 + k * step
			local at = Vector3.new(x, base + height / 2, z) + along * offset + out
			local size = if along.X ~= 0
				then Vector3.new(thickness, height, depth)
				else Vector3.new(depth, height, thickness)
			kit.part(into, CFrame.new(at), size, color, material).Name = "Ledge"
		end
	end
	local function allFaces(into: Instance, thickness: number, gap: number, depth: number, outer: number, color: Color3, material: Enum.Material)
		-- outer: how far the parts' outer faces stand from the frame's face (negative: behind it)
		local mid = outer - depth / 2
		piers(into, thickness, gap, depth, w, Vector3.xAxis, Vector3.new(0, 0, d / 2 + mid), color, material)
		piers(into, thickness, gap, depth, w, Vector3.xAxis, Vector3.new(0, 0, -(d / 2 + mid)), color, material)
		piers(into, thickness, gap, depth, d, Vector3.zAxis, Vector3.new(w / 2 + mid, 0, 0), color, material)
		piers(into, thickness, gap, depth, d, Vector3.zAxis, Vector3.new(-(w / 2 + mid), 0, 0), color, material)
	end
	if kind ~= "curtain" then
		-- Piers stand PierProud past the spandrels, so their faces never share a plane
		allFaces(parent, pier, spacing, r + look.PierProud, look.PierProud, frameColor, style.frameMaterial)
	end
	-- Rounded corners: a glass column at each corner
	if rounded then
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local cx, cz = x + sx * (w / 2 - corner), z + sz * (d / 2 - corner)
				local column = kit.part(
					parent,
					CFrame.new(cx, base + height / 2, cz) * CFrame.Angles(0, 0, math.rad(90)),
					Vector3.new(height, corner * 2, corner * 2),
					glassColor,
					style.glassMaterial,
					true
				)
				column.Shape = Enum.PartType.Cylinder
				column.Name = "Core"
			end
		end
	end

	-- Fine detail, shown only while the camera is close (Client/CityLOD): a glass tower's band at every storey and
	-- slim mullions; brick and stone sills under every window. All of it a little behind the coarse frame's faces or
	-- in front of them by a clear step, never on the same plane
	if fine then
		if kind == "curtain" then
			for y = base + floor - look.FineSpandrel, top - floor * 0.5, floor do
				wrap(fine, y, look.FineSpandrel, w - 0.1, d - 0.1, look.CurtainSpandrel, Enum.Material.Metal).Name = "Ledge"
			end
			allFaces(fine, look.FineMullion, look.MullionSpacing, r - 0.1, -0.1, frameColor, Enum.Material.Metal)
		elseif kind == "brick" or kind == "stone" then
			local sill = look.FineSill
			for y = base + floor - spandrel - sill, top - floor * 0.5, floor do
				wrap(fine, y, sill, w + 0.5, d + 0.5, look.Sill, Enum.Material.Limestone).Name = "Ledge"
			end
		end
	end

	-- Balconies on some brick fronts: a slab and a dark rail panel every other storey on the long faces
	if full and kind == "brick" and roll(b, 5) < look.BalconyShare then
		local slab = math.max(0.6, least)
		local long = w >= d
		for y = base + floor * 2, top - floor, kit.spaced(floor * 2, slab) do
			for _, side in { -1, 1 } do
				local face = if long then d / 2 else w / 2
				local span = (if long then w else d) * 0.6
				local at = if long
					then Vector3.new(x, y, z + side * (face + 1.2))
					else Vector3.new(x + side * (face + 1.2), y, z)
				local size = if long then Vector3.new(span, slab, 2.4) else Vector3.new(2.4, slab, span)
				local s = kit.part(parent, CFrame.new(at + Vector3.new(0, slab / 2, 0)), size, look.Sill, Enum.Material.Concrete)
				s.Name = "Ledge"
				local railAt = if long
					then Vector3.new(x, y + slab + 1.6, z + side * (face + 2.3))
					else Vector3.new(x + side * (face + 2.3), y + slab + 1.6, z)
				local railSize = if long then Vector3.new(span, 3.2, 0.3) else Vector3.new(0.3, 3.2, span)
				local rail = kit.part(parent, CFrame.new(railAt), railSize, look.Rail, Enum.Material.Metal)
				rail.Name = "Ledge"
			end
		end
	end

	-- Lights on along runs of windows on the faces turned from the sun (east, north and south): one warm panel spanning
	-- a few bays, just in front of the glass, that the piers in front split into separate windows. LitShare of the
	-- windows, in runs of 2 to 5 bays, so a few dozen parts light a tower
	local window = floor * (1 - style.spandrel)
	local floors = math.max(1, math.floor(height / floor))
	local bays = math.max(1, (w + d) / 2 / spacing)
	local count = math.min(math.floor(floors * 3 * bays * look.LitShare / look.LitRunAverage), look.LitMax)
	for n = 1, count do
		local face = 1 + math.floor(roll(b, 40 + n) * 3)
		local storey = math.floor(roll(b, 60 + n) * floors)
		local level = base + storey * floor + window / 2
		local run = 2 + math.floor(roll(b, 70 + n) * 4)
		local length = if face == 1 then d else w
		local width = math.min(run * spacing - pier - 0.4, length - 2 * r - 2 * corner - 1)
		if width <= 0 then
			continue
		end
		local room = length - 2 * r - 2 * corner - width
		local along = (roll(b, 80 + n) - 0.5) * room
		local size = Vector3.new(width, window * look.LitHeight, 0.12)
		local cf
		if face == 1 then
			cf = CFrame.new(x + w / 2 - r + 0.08, level, z + along) * CFrame.Angles(0, math.rad(90), 0)
		elseif face == 2 then
			cf = CFrame.new(x + along, level, z - d / 2 + r - 0.08)
		else
			cf = CFrame.new(x + along, level, z + d / 2 - r + 0.08)
		end
		local lit = kit.part(parent, cf, size, pick(look.Lit, b, 90 + n), Enum.Material.Neon)
		lit.Name = "Ledge"
	end

	-- The storefront storey: dark shop glass set deep behind stone piers, each bay with a door and, in most, a warm
	-- lit interior; a sign band and canvas awnings over it
	if storefront then
		local store = look.StoreHeight
		local inset = r + look.StoreInset
		local glass = kit.box(
			parent,
			x,
			bottom,
			z,
			w - 2 * inset,
			store - 2,
			d - 2 * inset,
			look.StoreGlass,
			Enum.Material.SmoothPlastic
		)
		glass.Name = "Core"
		local band = kit.box(
			parent,
			x,
			bottom + store - 2.4,
			z,
			w + 2 * look.PierProud,
			2.4,
			d + 2 * look.PierProud,
			look.SignBand,
			Enum.Material.Slate
		)
		band.Name = "Ledge"
		local storePier = math.max(2, least)
		local storeSpacing = kit.spaced(look.StoreBay, storePier)
		local awnings = look.Awnings
		local awningColor = pick(awnings, b, 6)
		type Face = { along: Vector3, out: Vector3, length: number, across: number }
		local faces: { Face } = {
			{ along = Vector3.xAxis, out = Vector3.zAxis, length = w, across = d },
			{ along = Vector3.zAxis, out = Vector3.xAxis, length = d, across = w },
		}
		for _, face in faces do
			local along, out, length, across = face.along, face.out, face.length, face.across
			local count2 = math.max(1, math.floor(length / storeSpacing))
			local step = (length - storePier) / count2
			for _, side in { -1, 1 } do
				for k = 0, count2 do
					local offset = -(length - storePier) / 2 + k * step
					local at = Vector3.new(x, bottom + (store - 2.4) / 2, z)
						+ along * offset
						+ out * side * (across / 2 - inset / 2)
					local size = if along.X ~= 0
						then Vector3.new(storePier, store - 2.4, inset)
						else Vector3.new(inset, store - 2.4, storePier)
					local p = kit.part(parent, CFrame.new(at), size, look.StorePier, Enum.Material.Limestone)
					p.Name = "Ledge"
					-- The bay to this pier's right: a door at its left end, and a lit interior across the rest in
					-- most of them, just proud of the dark glass
					if k < count2 then
						local open = step - storePier
						local front = out * side * (across / 2 - inset)
						local doorWidth = math.min(look.DoorWidth, open * 0.35)
						local doorAt = Vector3.new(x, bottom + look.DoorHeight / 2, z)
							+ along * (offset + storePier / 2 + 0.3 + doorWidth / 2)
							+ front
							+ out * side * look.DoorProud / 2
						local doorSize = if along.X ~= 0
							then Vector3.new(doorWidth, look.DoorHeight, look.DoorProud)
							else Vector3.new(look.DoorProud, look.DoorHeight, doorWidth)
						local door = kit.part(parent, CFrame.new(doorAt), doorSize, look.Door, Enum.Material.SmoothPlastic)
						door.Name = "Ledge"
						if roll(b, 300 + k * 4 + (side + 1) + (if along.X ~= 0 then 0 else 2)) < look.StoreLitShare then
							local litWidth = open - doorWidth - 1.2
							local litHeight = (store - 2.4) * look.StoreLitHeight
							local litAt = Vector3.new(x, bottom + 1 + litHeight / 2, z)
								+ along * (offset + storePier / 2 + 0.6 + doorWidth + litWidth / 2)
								+ front
								+ out * side * look.DoorProud / 4
							local litSize = if along.X ~= 0
								then Vector3.new(litWidth, litHeight, look.DoorProud / 2)
								else Vector3.new(look.DoorProud / 2, litHeight, litWidth)
							local lit = kit.part(parent, CFrame.new(litAt), litSize, look.StoreGlow, Enum.Material.Neon)
							lit.Name = "Ledge"
							-- A dark counter across its foot and a mullion up its middle, so it reads as a lit room
							-- behind glass, not a glowing board
							local inFront = out * side * look.DoorProud / 2
							local counter = kit.part(
								parent,
								CFrame.new(litAt - Vector3.new(0, litHeight / 2 - look.CounterHeight / 2, 0) + inFront),
								if along.X ~= 0
									then Vector3.new(litWidth, look.CounterHeight, look.DoorProud / 2)
									else Vector3.new(look.DoorProud / 2, look.CounterHeight, litWidth),
								look.StoreDark
							)
							counter.Name = "Ledge"
							local mullion = kit.part(
								parent,
								CFrame.new(litAt + inFront),
								if along.X ~= 0
									then Vector3.new(look.StoreMullion, litHeight, look.DoorProud / 2)
									else Vector3.new(look.DoorProud / 2, litHeight, look.StoreMullion),
								look.StoreDark
							)
							mullion.Name = "Ledge"
						end
					end
					-- An awning over most bays, tilted down and out
					if full and k < count2 and roll(b, 200 + k * 4 + (side + 1)) < look.AwningShare then
						local mid = offset + step / 2
						local width = step - storePier - 0.6
						local tilt = math.rad(look.AwningTilt)
						local hang = Vector3.new(x, bottom + store - 3.4, z)
							+ along * mid
							+ out * side * (across / 2 + look.AwningDepth / 2 * math.cos(tilt))
						local yaw = if along.X ~= 0 then 0 else math.rad(90)
						local facing = side
						local cf = CFrame.new(hang)
							* CFrame.Angles(0, yaw, 0)
							* CFrame.Angles(facing * tilt, 0, 0)
						local a = kit.part(
							parent,
							cf,
							Vector3.new(width, 0.35, look.AwningDepth),
							awningColor,
							Enum.Material.Fabric
						)
						a.Name = "Ledge"
					end
				end
			end
		end
	end
end

-- The roof of a section: a slab (it takes the snow), a parapet, and plant
local function roof(
	parent: Instance,
	kit: Kit,
	b: CityLayout.Building,
	kind: string,
	x: number,
	z: number,
	w: number,
	d: number,
	top: number,
	main: boolean
)
	local look = Theme.Facade
	local palette = kit.palette
	local least = kit.feature(x, z, top, top + 10, w / 2, d / 2)
	kit.box(parent, x, top, z, w - 1, 1, d - 1, palette.Roof, Enum.Material.Concrete)
	local wall = math.max(1, least)
	local frameColor = pick(look.Frame[kind], b, 3)
	local parapetMaterial = if kind == "curtain" then Enum.Material.Glass else STYLES[kind].frameMaterial
	local parapetColor = if kind == "curtain" then pick(look.Glass.curtain, b, 4) else frameColor
	local parapetHeight = if kind == "curtain" then look.ScreenWall else look.Parapet
	for _, side in { -1, 1 } do
		local a = kit.box(parent, x, top, z + side * (d / 2 - wall / 2), w, parapetHeight, wall, parapetColor, parapetMaterial)
		a.Name = "Ledge"
		local c = kit.box(
			parent,
			x + side * (w / 2 - wall / 2),
			top,
			z,
			wall,
			parapetHeight,
			d - 2 * wall,
			parapetColor,
			parapetMaterial
		)
		c.Name = "Ledge"
	end
	if not main then
		return
	end
	-- A plant room with louvre bands
	local pw, pd = w * (0.3 + 0.2 * roll(b, 10)), d * (0.3 + 0.2 * roll(b, 11))
	local ph = 7 + 7 * roll(b, 12)
	local px = x + (roll(b, 13) - 0.5) * (w - pw) * 0.5
	local pz = z + (roll(b, 14) - 0.5) * (d - pd) * 0.5
	kit.box(parent, px, top + 1, pz, pw, ph, pd, look.Plant, Enum.Material.Concrete)
	local louvre = math.max(0.8, least)
	for y = top + 2.5, top + ph - 1.5, kit.spaced(2.2, louvre) do
		local l = kit.box(parent, px, y, pz, pw + 0.4, louvre, pd + 0.4, look.Louvre, Enum.Material.Metal)
		l.Name = "Ledge"
	end
	-- Cooling towers, or a timber water tank on older buildings
	if kind == "stone" or kind == "brick" then
		local tx, tz = x - (px - x) * 0.6, z - (pz - z) * 0.6
		local leg = math.max(0.6, least)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local l = kit.box(parent, tx + sx * 2.6, top + 1, tz + sz * 2.6, leg, 6, leg, look.Louvre, Enum.Material.Metal)
				l.Name = "Ledge"
			end
		end
		local tank = kit.part(
			parent,
			CFrame.new(tx, top + 7 + 4.5, tz) * CFrame.Angles(0, 0, math.rad(90)),
			Vector3.new(9, 8, 8),
			look.Tank,
			Enum.Material.WoodPlanks
		)
		tank.Shape = Enum.PartType.Cylinder
		local cap = kit.part(
			parent,
			CFrame.new(tx, top + 16.5, tz) * CFrame.Angles(0, 0, math.rad(90)),
			Vector3.new(1, 8.6, 8.6),
			look.Louvre,
			Enum.Material.Metal
		)
		cap.Shape = Enum.PartType.Cylinder
	else
		for n = 1, 1 + math.floor(roll(b, 15) * 2) do
			local tx = x - (px - x) * 0.5 + (n - 1.5) * 7
			local tz = z - (pz - z) * 0.5
			local t = kit.part(
				parent,
				CFrame.new(tx, top + 1 + 3, tz) * CFrame.Angles(0, 0, math.rad(90)),
				Vector3.new(6, 6, 6),
				look.Louvre,
				Enum.Material.Metal
			)
			t.Shape = Enum.PartType.Cylinder
		end
	end
	-- Masts on the tall ones, a red light on the tallest
	if top - CityLayout.streetY() > look.MastHeight then
		for n = 1, 1 + math.floor(roll(b, 16) * 2) do
			local mast = 12 + 22 * roll(b, 17 + n)
			local width = math.max(0.7, kit.feature(x, z, top, top + mast))
			local mx = px + (roll(b, 20 + n) - 0.5) * pw * 0.6
			local mz = pz + (roll(b, 24 + n) - 0.5) * pd * 0.6
			local m = kit.box(parent, mx, top + 1 + ph, mz, width, mast, width, palette.Fin, Enum.Material.Metal)
			m.Name = "Ledge"
			if n == 1 and top - CityLayout.streetY() > 330 then
				local beacon =
					kit.box(parent, mx, top + 1 + ph + mast, mz, 1.6, 1.6, 1.6, palette.Beacon, Enum.Material.Neon)
				beacon.Name = "Beacon"
			end
		end
	end
end

-- Builds a hero building (glass, office or residential; deco and round towers keep Client/City's own build). With
-- `full` it gets everything: storefront awnings, balconies, roof plant and the fine detail in a "Fine" folder that
-- Client/CityLOD shows only within its Reach (Config.City.FinePixels: the fine parts never draw thinner than that).
-- Without, it's the second tier, for buildings seen mostly from the deck: the frame, lit windows and a parapet
function Facade.hero(parent: Instance, kit: Kit, b: CityLayout.Building, full: boolean)
	local look = Theme.Facade
	local street = CityLayout.streetY()
	local kind, rounded = Facade.styleOf(b)
	local top = street + b.height
	local fine: Folder? = nil
	if full then
		local folder = Instance.new("Folder")
		folder.Name = "Fine"
		folder:SetAttribute("Center", Vector3.new(b.x, street + b.height / 2, b.z))
		folder:SetAttribute("Half", Vector3.new(b.width / 2, b.height / 2, b.depth / 2))
		local studsPerPixel = 2
			* math.tan(math.rad(Config.City.FeatureFieldOfView / 2))
			/ Config.City.FeatureScreenHeight
		local thinnest = math.min(look.FineMullion, look.FineSill, look.FineSpandrel)
		folder:SetAttribute("Reach", thinnest / (Config.City.FinePixels * studsPerPixel))
		folder.Parent = parent
		fine = folder
	end
	local setback = b.setback
	if setback then
		local lower = street + setback.height
		section(parent, kit, b, kind, rounded, b.x, b.z, b.width, b.depth, street, lower, true, full, fine)
		roof(parent, kit, b, kind, b.x, b.z, b.width, b.depth, lower, false)
		local w, d = b.width - setback.inset * 2, b.depth - setback.inset * 2
		section(parent, kit, b, kind, rounded, b.x, b.z, w, d, lower + 1, top, false, full, fine)
		roof(parent, kit, b, kind, b.x, b.z, w, d, top, full)
	else
		section(parent, kit, b, kind, rounded, b.x, b.z, b.width, b.depth, street, top, true, full, fine)
		roof(parent, kit, b, kind, b.x, b.z, b.width, b.depth, top, full)
	end
end

return Facade
