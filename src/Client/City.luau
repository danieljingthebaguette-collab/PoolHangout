--!strict
-- Draws the tower under the rooftop and the city round it on this screen only, from Shared/CityLayout, so it never
-- streams out, costs the server nothing and loads a few hundred parts a frame. The deck itself, which players walk
-- on, is in the place (tools/BuildRooftop.luau). Every part here is anchored, never collides, never takes a ray and
-- never touches, so the pool, the characters and the cameras ignore it.
--
-- Detail falls off with distance (Config.City): near buildings get floor bands, fins, a crown and a few lit windows;
-- mid ones a setback and a few bands; far ones a box or two; the horizon ring big, sparse boxes that the
-- atmosphere's haze softens into a skyline.

local GeometryService = game:GetService("GeometryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityDetail = require(ReplicatedStorage.Shared.CityDetail)
local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local PremiumLook = require(script.Parent.PremiumLook)
local CityLOD = require(script.Parent.CityLOD)
local Facade = require(script.Parent.Facade)
local Street = require(script.Parent.Street)

local City = {}

local PAINT_HEIGHT = Config.City.PaintHeight

-- The city's colors and lit windows for the season in use (City.start's options): Theme.City, with any of its colors
-- replaced
local palette: typeof(Theme.City) = Theme.City
local litWindowChance = Config.City.LitWindowChance

-- The thinnest detail that stays readable at a spot, in studs: FeaturePixels pixels at its distance from the deck
-- (Config.City.FeaturePixels). x, z and the height range give a box; its nearest point to the deck counts
local studsPerPixel = 2
	* math.tan(math.rad(Config.City.FeatureFieldOfView / 2))
	/ Config.City.FeatureScreenHeight
local function feature(x: number, z: number, low: number, high: number, halfW: number?, halfD: number?): number
	local cx, cz = CityLayout.centre()
	local eyeY = Config.Lodge.FloorTop + 5
	local dx = math.max(0, math.abs(x - cx) - (halfW or 0))
	local dz = math.max(0, math.abs(z - cz) - (halfD or 0))
	local dy = if eyeY > high then eyeY - high elseif eyeY < low then low - eyeY else 0
	return Config.City.FeaturePixels * studsPerPixel * math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- A detail's thickness at a spot: its own, or the feature size there if that's bigger
local function thick(base: number, x: number, z: number, low: number, high: number, halfW: number?, halfD: number?): number
	return math.max(base, feature(x, z, low, high, halfW, halfD))
end

-- A repeated detail's spacing for a thickness: its own, or a whole multiple of it wide enough to keep the gaps open
local function spaced(base: number, thickness: number): number
	return base * math.max(1, math.ceil(thickness * Config.City.FeatureGapShare / base))
end

local built = 0
local function part(
	parent: Instance,
	cframe: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	shadow: boolean?
): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = shadow == true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = material or Enum.Material.SmoothPlastic
	p.Color = color
	p.Size = size
	p.CFrame = cframe
	p.Parent = parent
	built += 1
	return p
end

-- A box from its footprint's centre, its bottom and its size
local function box(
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
): Part
	return part(
		parent,
		CFrame.new(x, bottom + height / 2, z),
		Vector3.new(width, height, depth),
		color,
		material,
		shadow
	)
end

-- A vertical cylinder from its centre, bottom, diameter and height
local function drum(
	parent: Instance,
	x: number,
	bottom: number,
	z: number,
	diameter: number,
	height: number,
	color: Color3,
	material: Enum.Material?,
	shadow: boolean?
): Part
	local p = part(
		parent,
		CFrame.new(x, bottom + height / 2, z) * CFrame.Angles(0, 0, math.rad(90)),
		Vector3.new(height, diameter, diameter),
		color,
		material,
		shadow
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function styleColors(style: string): { Color3 }
	local city = palette
	if style == "glass" then
		return city.Glass
	elseif style == "office" then
		return city.Office
	elseif style == "residential" then
		return city.Residential
	elseif style == "deco" then
		return city.Deco
	end
	return city.Round
end

-- A few lit windows on the faces turned from the sun (east, north and south), never on the sunlit west face
local function litWindows(
	parent: Instance,
	b: CityLayout.Building,
	bottom: number,
	height: number,
	w: number,
	d: number
)
	-- The premium look sets smaller windows, more of them (Theme.Premium.City); the season's palette has none of these
	local premium = palette :: any
	local count = math.floor(
		height / Config.Rooftop.FloorHeight * (w + d) / 10 * litWindowChance * (premium.LitWindowMore or 1)
	)
	count = math.min(count, premium.LitWindowCap or 14)
	local floor = Config.Rooftop.FloorHeight
	for n = 1, count do
		local face = 1 + math.floor(CityLayout.roll(b.seed, 40 + n) * 3) -- 1 east, 2 north, 3 south
		local along = (CityLayout.roll(b.seed, 60 + n) - 0.5) * 0.8
		local level = bottom
			+ floor * (1 + math.floor(CityLayout.roll(b.seed, 80 + n) * (height / floor - 2)))
			+ floor / 2
		local size = Vector3.new(0.3, floor * (premium.LitWindowTall or 0.45), premium.LitWindowWidth or 4)
		local cf
		if face == 1 then
			cf = CFrame.new(b.x + w / 2 + 0.2, level, b.z + along * d)
		elseif face == 2 then
			cf = CFrame.new(b.x + along * w, level, b.z - d / 2 - 0.2) * CFrame.Angles(0, math.rad(90), 0)
		else
			cf = CFrame.new(b.x + along * w, level, b.z + d / 2 + 0.2) * CFrame.Angles(0, math.rad(90), 0)
		end
		part(parent, cf, size, palette.LitWindow, Enum.Material.Neon)
	end
end

-- The roof: a cap, a plant room or two, and a red beacon on the tallest
local function crown(parent: Instance, b: CityLayout.Building, top: number, w: number, d: number, detailed: boolean)
	local city = palette
	box(parent, b.x, top, b.z, w + 0.8, 1.2, d + 0.8, city.Roof, Enum.Material.Concrete, detailed)
	if not detailed then
		return
	end
	local units = 1 + math.floor(CityLayout.roll(b.seed, 5) * 3)
	for n = 1, units do
		local uw = w * (0.18 + 0.2 * CityLayout.roll(b.seed, 10 + n))
		local ud = d * (0.18 + 0.2 * CityLayout.roll(b.seed, 20 + n))
		local ux = b.x + (CityLayout.roll(b.seed, 30 + n) - 0.5) * (w - uw) * 0.8
		local uz = b.z + (CityLayout.roll(b.seed, 35 + n) - 0.5) * (d - ud) * 0.8
		box(
			parent,
			ux,
			top + 1.2,
			uz,
			uw,
			4 + 6 * CityLayout.roll(b.seed, 50 + n),
			ud,
			city.Machine,
			Enum.Material.Metal,
			true
		)
	end
	if top - CityLayout.streetY() > 330 then
		local mast = 18 + 30 * CityLayout.roll(b.seed, 7)
		local mastWidth = thick(0.8, b.x, b.z, top, top + mast)
		box(parent, b.x, top + 1.2, b.z, mastWidth, mast, mastWidth, city.Fin, Enum.Material.Metal)
		local beacon = box(parent, b.x, top + 1.2 + mast, b.z, 1.6, 1.6, 1.6, city.Beacon, Enum.Material.Neon)
		beacon.Name = "Beacon"
	end
end

-- One section of a near building: the body and its facade detail, by style
local function section(
	parent: Instance,
	b: CityLayout.Building,
	bottom: number,
	height: number,
	w: number,
	d: number,
	color: Color3
)
	local city = palette
	local floor = Config.Rooftop.FloorHeight
	-- The detail's smallest readable size on this section, from the deck (Config.City.FeaturePixels)
	local least = feature(b.x, b.z, bottom, bottom + height, w / 2, d / 2)
	if b.style == "glass" then
		local body = box(parent, b.x, bottom, b.z, w, height, d, color, Enum.Material.Glass, true)
		body.Reflectance = 0.08
		local band = math.max(0.9, least)
		for y = bottom + floor * 2, bottom + height - floor, spaced(floor * 2, band) do
			box(parent, b.x, y, b.z, w + 0.6, band, d + 0.6, city.Band, Enum.Material.Concrete)
		end
		local fin = math.max(0.6, least)
		local spacing = spaced(Config.Rooftop.FinSpacing * 2, fin)
		for _, side in { -1, 1 } do
			for x = -w / 2 + spacing / 2, w / 2 - spacing / 4, spacing do
				box(
					parent,
					b.x + x,
					bottom,
					b.z + side * (d / 2 + 0.25),
					fin,
					height,
					0.5,
					city.Fin,
					Enum.Material.Metal
				)
			end
			for z = -d / 2 + spacing / 2, d / 2 - spacing / 4, spacing do
				box(
					parent,
					b.x + side * (w / 2 + 0.25),
					bottom,
					b.z + z,
					0.5,
					height,
					fin,
					city.Fin,
					Enum.Material.Metal
				)
			end
		end
	elseif b.style == "office" or b.style == "residential" then
		local material = if b.style == "office" then Enum.Material.Concrete else Enum.Material.Brick
		box(parent, b.x, bottom, b.z, w, height, d, color, material, true)
		-- Window ribbons: one dark glass band per storey, just proud of the wall
		-- (the ribbons are a storey's share tall, so they only grow, and spread out, on a far section)
		local ribbon = if b.style == "office" then floor * 0.5 else floor * 0.38
		local ribbonEvery = floor
		if least > ribbon then
			ribbon = least
			ribbonEvery = spaced(floor, least * 0.5)
		end
		for y = bottom + floor * 0.35, bottom + height - floor * 0.6, ribbonEvery do
			local band = box(parent, b.x, y, b.z, w + 0.3, ribbon, d + 0.3, city.DarkBand, Enum.Material.Glass)
			band.Reflectance = 0.06
		end
		if b.style == "residential" then
			-- Balcony slabs every other storey on the long faces
			local slab = math.max(0.5, least)
			for y = bottom + floor * 2, bottom + height - floor, spaced(floor * 2, slab) do
				box(parent, b.x, y, b.z, w + 2.4, slab, d * 0.7, city.Band, Enum.Material.Concrete)
			end
		end
	end
end

local function nearBuilding(parent: Instance, b: CityLayout.Building)
	local street = CityLayout.streetY()
	local colors = styleColors(b.style)
	local color = colors[b.tone]
	local city = palette
	if b.style == "deco" then
		-- Three steps and a spire, with dark vertical piers up each face
		local steps = { { share = 0.55, scale = 1 }, { share = 0.25, scale = 0.74 }, { share = 0.12, scale = 0.5 } }
		local at = street
		for _, s in steps do
			local h = b.height * s.share
			local w = b.width * s.scale
			box(parent, b.x, at, b.z, w, h, w, color, Enum.Material.Limestone, true)
			local pier = thick(1.2, b.x, b.z, at, at + h, w / 2, w / 2)
			for k = -2, 2 do
				local offset = k * w / 6
				box(parent, b.x + offset, at, b.z - w / 2 - 0.2, pier, h, 0.4, city.DarkBand, Enum.Material.Glass)
				box(parent, b.x + offset, at, b.z + w / 2 + 0.2, pier, h, 0.4, city.DarkBand, Enum.Material.Glass)
				box(parent, b.x - w / 2 - 0.2, at, b.z + offset, 0.4, h, pier, city.DarkBand, Enum.Material.Glass)
				box(parent, b.x + w / 2 + 0.2, at, b.z + offset, 0.4, h, pier, city.DarkBand, Enum.Material.Glass)
			end
			box(parent, b.x, at + h - 1.5, b.z, w + 1.4, 1.5, w + 1.4, Theme.Rooftop.Brass, Enum.Material.Metal)
			at += h
		end
		local spire = b.height * 0.08
		-- The spire: two brass stages narrowing to a mast
		box(
			parent,
			b.x,
			at,
			b.z,
			b.width * 0.26,
			spire * 0.6,
			b.width * 0.26,
			Theme.Rooftop.Brass,
			Enum.Material.Metal,
			true
		)
		box(
			parent,
			b.x,
			at + spire * 0.6,
			b.z,
			b.width * 0.13,
			spire * 0.4,
			b.width * 0.13,
			Theme.Rooftop.Brass,
			Enum.Material.Metal,
			true
		)
		local tipWidth = thick(0.8, b.x, b.z, at + spire, at + spire + 26)
		local tip = box(parent, b.x, at + spire, b.z, tipWidth, 26, tipWidth, city.Fin, Enum.Material.Metal)
		tip.Name = "Spire"
		local beacon = box(parent, b.x, at + spire + 26, b.z, 1.6, 1.6, 1.6, city.Beacon, Enum.Material.Neon)
		beacon.Name = "Beacon"
		litWindows(parent, b, street, b.height * 0.55, b.width, b.width)
		return
	end
	if b.style == "round" then
		local body = drum(parent, b.x, street, b.z, b.width, b.height, color, Enum.Material.Glass, true)
		body.Reflectance = 0.1
		local band = thick(0.9, b.x, b.z, street, street + b.height, b.width / 2, b.width / 2)
		for y = street + 24, street + b.height - 12, spaced(24, band) do
			drum(parent, b.x, y, b.z, b.width + 0.8, band, city.Band, Enum.Material.Concrete)
		end
		-- Vertical fins all the way round, so the drum reads as a glazed facade, not a plain cylinder
		local fin = thick(0.9, b.x, b.z, street, street + b.height, b.width / 2, b.width / 2)
		local count = math.floor(math.pi * b.width / spaced(Config.Rooftop.FinSpacing, fin))
		for k = 1, count do
			local angle = 2 * math.pi * k / count
			local p = part(
				parent,
				CFrame.new(b.x, street + b.height / 2, b.z)
					* CFrame.Angles(0, angle, 0)
					* CFrame.new(0, 0, b.width / 2 + 0.2),
				Vector3.new(fin, b.height, 0.6),
				city.Fin,
				Enum.Material.Metal
			)
			p.Name = "Ledge"
		end
		drum(parent, b.x, street + b.height, b.z, b.width * 0.7, 6, city.Roof, Enum.Material.Concrete, true)
		local mast = thick(0.8, b.x, b.z, street + b.height, street + b.height + 36)
		box(parent, b.x, street + b.height + 6, b.z, mast, 30, mast, city.Fin, Enum.Material.Metal)
		local beacon = box(parent, b.x, street + b.height + 36, b.z, 1.6, 1.6, 1.6, city.Beacon, Enum.Material.Neon)
		beacon.Name = "Beacon"
		return
	end
	local setback = b.setback
	if setback then
		section(parent, b, street, setback.height, b.width, b.depth, color)
		box(
			parent,
			b.x,
			street + setback.height,
			b.z,
			b.width + 0.6,
			1,
			b.depth + 0.6,
			city.Roof,
			Enum.Material.Concrete
		)
		local w, d = b.width - setback.inset * 2, b.depth - setback.inset * 2
		section(parent, b, street + setback.height + 1, b.height - setback.height - 1, w, d, color)
		crown(parent, b, street + b.height, w, d, true)
		litWindows(parent, b, street, setback.height, b.width, b.depth)
	else
		section(parent, b, street, b.height, b.width, b.depth, color)
		crown(parent, b, street + b.height, b.width, b.depth, true)
		litWindows(parent, b, street, b.height, b.width, b.depth)
	end
end

local function midBuilding(parent: Instance, b: CityLayout.Building)
	local street = CityLayout.streetY()
	local color = styleColors(b.style)[b.tone]
	local material = if b.style == "glass" or b.style == "round" then Enum.Material.Glass else Enum.Material.Concrete
	local top = b.height
	local w, d = b.width, b.depth
	if b.setback then
		box(parent, b.x, street, b.z, w, b.setback.height, d, color, material, true)
		w, d = w - b.setback.inset * 2, d - b.setback.inset * 2
		box(parent, b.x, street + b.setback.height, b.z, w, top - b.setback.height, d, color, material, true)
	else
		box(parent, b.x, street, b.z, w, top, d, color, material, true)
	end
	-- A few bands, so a tower reads as storeys from across the city
	local bandColor = if material == Enum.Material.Glass then palette.Band else palette.DarkBand
	local band = thick(1.2, b.x, b.z, street, street + top, b.width / 2, b.depth / 2)
	for y = street + 48, street + top - 24, spaced(48, band) do
		local inBase = b.setback and y < street + b.setback.height
		local bw, bd = if inBase then b.width else w, if inBase then b.depth else d
		box(parent, b.x, y, b.z, bw + 0.6, band, bd + 0.6, bandColor, Enum.Material.Concrete)
	end
	crown(parent, b, street + top, w, d, false)
end

local function farBuilding(parent: Instance, b: CityLayout.Building)
	local street = CityLayout.streetY()
	local tones = palette.Far
	local color = if b.tier == "horizon" then palette.Horizon else tones[1 + (b.tone % #tones)]
	-- Some of the far city keeps its own colors, mixed toward the haze, so it doesn't read as one grey
	if b.tier == "far" and b.tone <= 2 then
		color = styleColors(b.style)[b.tone]:Lerp(color, 0.55)
	end
	if b.setback then
		box(parent, b.x, street, b.z, b.width, b.setback.height, b.depth, color)
		local w, d = b.width - b.setback.inset * 2, b.depth - b.setback.inset * 2
		box(parent, b.x, street + b.setback.height, b.z, w, b.height - b.setback.height, d, color)
	else
		box(parent, b.x, street, b.z, b.width, b.height, b.depth, color)
	end
end

-- Our own tower, under the deck: glass with a stone slab at every storey, dark fins, stone corner piers and a stone
-- podium at the street with a canopy over the entrance
local function tower(parent: Instance)
	local deck = CityLayout.deck()
	local street = CityLayout.streetY()
	local roof = Config.Rooftop
	local city = palette
	local cx, cz = CityLayout.centre()
	local w, d = deck.maxX - deck.minX, deck.maxZ - deck.minZ
	-- The deck's slab and fascia are in the place; the tower stops just under them
	local top = Config.Lodge.FloorTop - 3
	local podium = roof.FloorHeight * 3
	box(parent, cx, street, cz, w + 10, podium, d + 10, Theme.Rooftop.Stone, Enum.Material.Limestone, true)
	box(parent, cx + w / 2 + 9, street + podium * 0.55, cz, 8, 1.5, 40, Theme.Rooftop.Metal, Enum.Material.Metal, true)
	local body =
		box(parent, cx, street + podium, cz, w, top - street - podium, d, city.Tower, Enum.Material.Glass, true)
	body.Reflectance = 0.12
	for y = street + podium + roof.FloorHeight, top - 1, roof.FloorHeight do
		box(parent, cx, y, cz, w + 0.8, 1.1, d + 0.8, city.TowerBand, Enum.Material.Concrete)
	end
	local height = top - street - podium
	for _, side in { -1, 1 } do
		for x = -w / 2 + roof.FinSpacing, w / 2 - roof.FinSpacing / 2, roof.FinSpacing do
			box(
				parent,
				cx + x,
				street + podium,
				cz + side * (d / 2 + 0.35),
				0.7,
				height,
				0.7,
				city.Fin,
				Enum.Material.Metal
			)
		end
		for z = -d / 2 + roof.FinSpacing, d / 2 - roof.FinSpacing / 2, roof.FinSpacing do
			box(
				parent,
				cx + side * (w / 2 + 0.35),
				street + podium,
				cz + z,
				0.7,
				height,
				0.7,
				city.Fin,
				Enum.Material.Metal
			)
		end
		for _, other in { -1, 1 } do
			box(
				parent,
				cx + side * w / 2,
				street + podium,
				cz + other * d / 2,
				3,
				height,
				3,
				Theme.Rooftop.Stone,
				Enum.Material.Limestone,
				true
			)
		end
	end
	-- Offices still lit on the shaded faces
	local fake: CityLayout.Building = {
		x = cx,
		z = cz,
		width = w,
		depth = d,
		height = top - street,
		tier = "near",
		style = "glass",
		tone = 1,
		setback = nil,
		seed = Config.City.Seed,
	}
	litWindows(parent, fake, street + podium, height, w, d)
end

-- The streets: one asphalt plane, sidewalks on every block out to the mid ring, the plaza, and on the near streets a
-- double yellow centre line, crossings and street lights
local function ground(parent: Instance, jobs: { () -> () })
	local city = palette
	local street = CityLayout.streetY()
	local cx, cz = CityLayout.centre()
	-- The ground, in pieces that meet edge to edge and never overlap, so no two surfaces share a plane. Inside the
	-- merged square one slab per cell: asphalt inside the street grid's ring, where the raised sidewalks leave only
	-- the streets showing, and a light, warm urban grey beyond it. Outside the square, big tiles of that grey out past
	-- the horizon ring, their edges on the square's
	local cell, reach = Config.City.MergeCell, Config.City.MergeReach
	for x = -reach, reach - cell, cell do
		table.insert(jobs, function()
			for z = -reach, reach - cell, cell do
				local mx, mz = x + cell / 2, z + cell / 2
				local inGrid = math.sqrt(mx * mx + mz * mz) < Config.City.MidRadius
				box(parent, cx + mx, street - 2, cz + mz, cell, 2, cell, if inGrid then city.Street else city.Ground)
			end
		end)
	end
	local tile = reach
	local outer = math.ceil((Config.City.HorizonRadius + tile) / tile) * tile
	for x = -outer, outer - tile, tile do
		table.insert(jobs, function()
			for z = -outer, outer - tile, tile do
				if x >= -reach and x + tile <= reach and z >= -reach and z + tile <= reach then
					continue
				end
				box(parent, cx + x + tile / 2, street - 2, cz + z + tile / 2, tile, 2, tile, city.Ground)
			end
		end)
	end
	local plaza = CityLayout.plaza()
	table.insert(jobs, function()
		box(
			parent,
			(plaza.minX + plaza.maxX) / 2,
			street,
			(plaza.minZ + plaza.maxZ) / 2,
			plaza.maxX - plaza.minX,
			0.6,
			plaza.maxZ - plaza.minZ,
			city.Plaza,
			Enum.Material.Slate
		)
	end)
	for _, block in CityLayout.blocks() do
		table.insert(jobs, function()
			box(parent, block.x, street, block.z, block.size, 0.6, block.size, city.Sidewalk, Enum.Material.Concrete)
		end)
	end
	local nearRadius = Config.City.NearRadius
	for _, s in CityLayout.roads().segments do
		local mx, mz = (s.x1 + s.x2) / 2, (s.z1 + s.z2) / 2
		if math.sqrt((mx - cx) ^ 2 + (mz - cz) ^ 2) > nearRadius then
			continue
		end
		table.insert(jobs, function()
			local alongX = s.z1 == s.z2
			local length = math.abs(s.x2 - s.x1) + math.abs(s.z2 - s.z1) - Config.City.StreetWidth
			-- The double centre line: each line at least a readable width from the deck, with a gap as wide between
			local line = thick(0.4, mx, mz, street, street)
			for _, offset in { -line, line } do
				local size = if alongX
					then Vector3.new(length, PAINT_HEIGHT, line)
					else Vector3.new(line, PAINT_HEIGHT, length)
				local at = if alongX
					then Vector3.new(mx, street + PAINT_HEIGHT / 2, mz + offset)
					else Vector3.new(mx + offset, street + PAINT_HEIGHT / 2, mz)
				part(parent, CFrame.new(at), size, city.CentreLine)
			end
			-- Crossings at both ends: five stripes across the street
			for _, sign in { -1, 1 } do
				for k = -2, 2 do
					local spread = k * 4
					local endDistance = length / 2 - 3
					local at = if alongX
						then Vector3.new(mx + sign * endDistance, street + PAINT_HEIGHT / 2, mz + spread)
						else Vector3.new(mx + spread, street + PAINT_HEIGHT / 2, mz + sign * endDistance)
					local size = if alongX then Vector3.new(5, PAINT_HEIGHT, 2) else Vector3.new(2, PAINT_HEIGHT, 5)
					part(parent, CFrame.new(at), size, city.Lane)
				end
			end
			-- Street lights along both kerbs
			for _, sign in { -1, 1 } do
				for _, along in { -0.25, 0.25 } do
					local kerb = Config.City.StreetWidth / 2 + 1
					local at = if alongX
						then Vector3.new(mx + along * length, street, mz + sign * kerb)
						else Vector3.new(mx + sign * kerb, street, mz + along * length)
					local pole = thick(0.5, at.X, at.Z, at.Y, at.Y + 14)
					box(parent, at.X, at.Y, at.Z, pole, 14, pole, palette.Fin, Enum.Material.Metal)
					box(parent, at.X, at.Y + 14, at.Z, 1.4, 0.6, 1.4, city.StreetLight, Enum.Material.Neon)
				end
			end
		end)
	end
end

-- A part's axis-aligned bounds, turned or not
local function bounds(p: BasePart): (Vector3, Vector3)
	local cf, half = p.CFrame, p.Size / 2
	local r, u, l = cf.RightVector * half.X, cf.UpVector * half.Y, cf.LookVector * half.Z
	local extent = Vector3.new(
		math.abs(r.X) + math.abs(u.X) + math.abs(l.X),
		math.abs(r.Y) + math.abs(u.Y) + math.abs(l.Y),
		math.abs(r.Z) + math.abs(u.Z) + math.abs(l.Z)
	)
	return cf.Position - extent, cf.Position + extent
end

-- Merges parts into one union that also holds a small block hidden inside the tower's top, so its bounds reach the
-- deck and Roblox draws it at every graphics level (Config.City.MergeReach). Every part in one merge shares a material
-- (Concrete, Brick, Glass, Neon for the lit windows and lamps...), which the union keeps, with its reflectance from
-- Theme.City.Reflectance. If the merge fails the parts stay as they are, so the city is never missing.
--
-- Without reachDeck the union keeps its own tight bounds: a hero building's facade detail (Client/Facade), merged one
-- building at a time. Its thin, close-set parts need the precision: stretched to reach the deck, CSG rounds them into
-- slivers bridging the windows (seen 2026-12-13). Such a union is drawn like any part, by its distance from the camera,
-- over its hero's glass core, which does reach the deck, so the building itself never disappears
local merged = 0
local function merge(parts: { BasePart }, material: Enum.Material, shadow: boolean, parent: Instance, reachDeck: boolean)
	if #parts == 0 then
		return
	end
	local anchor: BasePart
	local rest = parts
	if reachDeck then
		local cx, cz = CityLayout.centre()
		local block = Instance.new("Part")
		block.Size = Vector3.one
		block.CFrame = CFrame.new(cx, Config.Lodge.FloorTop - 10, cz)
		block.Color = palette.Tower
		anchor = block
	elseif #parts == 1 then
		parts[1].Parent = parent
		return
	else
		anchor = parts[1]
		rest = table.move(parts, 2, #parts, 1, {})
	end
	local ok, result = pcall(function()
		return GeometryService:UnionAsync(anchor, rest, {
			SplitApart = false,
			RenderFidelity = Enum.RenderFidelity.Precise,
			CollisionFidelity = Enum.CollisionFidelity.Box,
		})
	end)
	if reachDeck then
		anchor:Destroy()
	end
	local union = if ok and type(result) == "table" then result[1] else nil
	if union and union:IsA("BasePart") then
		union.Anchored = true
		union.CanCollide = false
		union.CanQuery = false
		union.CanTouch = false
		union.CastShadow = shadow
		union.Material = material
		union.Reflectance = palette.Reflectance[material.Name] or 0
		if union:IsA("PartOperation") then
			union.UsePartColor = false
		end
		union.Parent = parent
		for _, p in parts do
			p:Destroy()
		end
		merged += 1
	else
		warn("City: a merge failed, so its " .. #parts .. " parts stay as they are: " .. tostring(result))
		for _, p in parts do
			p.Parent = parent
		end
	end
end

-- A season's extra layer of the city (Client/ChristmasCity): its parts are made after the city's own, reading them
-- (snow goes on their tops), and merged with them cell by cell into its own unions, in its own group in
-- Workspace.City. `build` returns jobs, each making a few dozen parts, so the build stays a few hundred parts a frame
export type Layer = {
	name: string,
	build: (city: { [string]: Folder }, into: Folder) -> { () -> () },
}

export type Options = {
	palette: { [string]: any }?, -- Theme.City colors to replace (Theme.Winter.City)
	litWindowChance: number?, -- Config.City.LitWindowChance otherwise
	layers: { Layer }?,
	christmas: boolean?, -- the street kit's Christmas dressing (Client/Street)
}

local started = false
-- Each build's number: stopping or rebuilding bumps it, and a build still running sees that and gives up
local generation = 0

-- Builds the city off screen a few hundred parts a frame, then any season's layers, merges it into unions one cell at
-- a time (nearest first, so the city round the tower shows first), and shows what's left beyond the merged square as
-- plain parts. Sets "Progress" (0 to 1) on Workspace.City as it goes and "Ready" when done. Safe to call more than
-- once; City.stop() takes it away so a new season can build its own.
function City.start(options: Options?)
	if started then
		return
	end
	started = true
	-- Only with the rooftop in the place: a test place or the retired lodge keeps its own world
	if not workspace:FindFirstChild("Rooftop") then
		return
	end
	generation += 1
	local mine = generation
	local chosen: Options = options or {}
	local colors = table.clone(Theme.City) :: any
	local overrides: { [string]: any } = chosen.palette or {}
	for key, value in overrides do
		colors[key] = value
	end
	-- The premium look's glass and windows (Theme.Premium.City) over the season's
	if PremiumLook.isOn() then
		for key, value in Theme.Premium.City do
			colors[key] = value
		end
	end
	palette = colors
	litWindowChance = chosen.litWindowChance or Config.City.LitWindowChance
	local layers: { Layer } = chosen.layers or {}
	local old = workspace:FindFirstChild("City")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "City"
	local names = { "Tower", "Ground", "Near", "Mid", "Far", "Horizon" }
	for _, layer in layers do
		table.insert(names, layer.name)
	end
	local holders: { [string]: Folder } = {}
	local groups: { [string]: Folder } = {}
	for _, name in names do
		holders[name] = Instance.new("Folder")
		local group = Instance.new("Folder")
		group.Name = name
		group.Parent = folder
		groups[name] = group
	end
	folder:SetAttribute("Progress", 0)
	folder.Parent = workspace

	local jobs: { () -> () } = {}
	table.insert(jobs, function()
		tower(holders.Tower)
	end)
	ground(holders.Ground, jobs)
	Street.build(holders.Ground, { part = part }, chosen.christmas == true, jobs)
	-- The most visible buildings get the full facade (Shared/CityDetail, Client/Facade); deco and round towers keep
	-- their own build, at near detail wherever they are
	local heroes = CityDetail.heroes()
	local facades = CityDetail.facades()
	local kit: Facade.Kit = {
		box = box,
		part = part,
		feature = feature,
		spaced = spaced,
		palette = palette,
		litChance = litWindowChance,
	}
	for i, b in CityLayout.buildings() do
		table.insert(jobs, function()
			local holder = if b.tier == "near" then holders.Near else holders.Mid
			local detailed = heroes[i] or facades[i]
			if detailed and (b.style == "deco" or b.style == "round") then
				nearBuilding(holder, b)
			elseif detailed then
				local heroFolder = Instance.new("Folder")
				heroFolder.Name = "Hero"
				heroFolder.Parent = holder
				Facade.hero(heroFolder, kit, b, heroes[i] == true)
			elseif b.tier == "near" then
				nearBuilding(holders.Near, b)
			elseif b.tier == "mid" then
				midBuilding(holders.Mid, b)
			elseif b.tier == "far" then
				farBuilding(holders.Far, b)
			else
				farBuilding(holders.Horizon, b)
			end
		end)
	end
	task.spawn(function()
		local buildStart = os.clock()
		local budget = Config.City.BuildPerFrame
		local function current(): boolean
			return mine == generation and folder.Parent ~= nil
		end
		local function run(list: { () -> () }, from: number, to: number, count: () -> number): boolean
			local mark = count()
			for n, job in list do
				job()
				if count() - mark >= budget then
					mark = count()
					folder:SetAttribute("Progress", from + (to - from) * n / #list)
					task.wait()
					if not current() then
						return false
					end
				end
			end
			return true
		end
		local function cityCount(): number
			return built
		end
		if not run(jobs, 0, 0.35, cityCount) then
			return
		end
		-- The season's layers, reading the city just made
		for _, layer in layers do
			local layerJobs = layer.build(holders, holders[layer.name])
			-- A layer's job makes a few dozen parts: wait every few jobs
			local done = 0
			local function jobCount(): number
				done += 1
				return done * Config.Season.LayerPartsPerJob
			end
			if not run(layerJobs, 0.35, 0.55, jobCount) then
				return
			end
		end

		-- Sort every part into its merge: the tower whole, everything else by the cell its centre is in, while the
		-- whole part stays within MergeLimit of the tower; beacons blink (CityLife) and "Loose" parts carry effects,
		-- so they stay parts
		local cx, cz = CityLayout.centre()
		local cell, limit = Config.City.MergeCell, Config.City.MergeLimit
		type Bucket = {
			parts: { BasePart },
			material: Enum.Material,
			shadow: boolean,
			parent: Folder,
			distance: number,
			reachDeck: boolean,
		}
		local buckets: { [string]: Bucket } = {}
		local loose: { { part: BasePart, parent: Folder } } = {}
		-- Each hero building's detail merges on its own (see merge), all but its glass core
		local heroCount = 0
		local function heroBucket(item: BasePart, hero: number, name: string)
			local i = math.floor((item.Position.X - cx) / cell)
			local j = math.floor((item.Position.Z - cz) / cell)
			local key = "hero" .. hero .. item.Material.Name
			local bucket = buckets[key]
			if not bucket then
				bucket = {
					parts = {},
					material = item.Material,
					shadow = Config.City.HeroShadows,
					parent = groups[name],
					distance = math.sqrt(((i + 0.5) * cell) ^ 2 + ((j + 0.5) * cell) ^ 2),
					reachDeck = false,
				}
				buckets[key] = bucket
			end
			table.insert(bucket.parts, item)
		end
		for _, name in names do
			local items: { Instance } = holders[name]:GetChildren()
			for _, group in holders[name]:GetChildren() do
				if group:IsA("Folder") and group.Name == "Fine" then
					-- The street kit's close-up detail (Client/Street): shown and hidden by Client/CityLOD
					group.Parent = groups[name]
				elseif group:IsA("Folder") and group.Name == "Hero" then
					heroCount += 1
					for _, item in group:GetChildren() do
						if item:IsA("Folder") and item.Name == "Fine" then
							-- Close-up detail: shown and hidden by Client/CityLOD, never merged
							item.Parent = groups[name]
						elseif item:IsA("BasePart") then
							if item.Name == "Core" then
								table.insert(items, item)
							elseif item.Name == "Beacon" or not Config.City.HeroMerge then
								table.insert(loose, { part = item, parent = groups[name] })
							else
								heroBucket(item, heroCount, name)
							end
						end
					end
				end
			end
			for _, item in items do
				if not item:IsA("BasePart") then
					continue
				end
				local low, high = bounds(item)
				local reach =
					math.max(math.abs(low.X - cx), math.abs(high.X - cx), math.abs(low.Z - cz), math.abs(high.Z - cz))
				if item.Name == "Beacon" or item.Name == "Loose" or reach > limit then
					table.insert(loose, { part = item, parent = groups[name] })
					continue
				end
				local material = item.Material
				local key, distance, shadow
				if name == "Tower" then
					key, distance, shadow = "tower", 0, true
				else
					local i = math.floor((item.Position.X - cx) / cell)
					local j = math.floor((item.Position.Z - cz) / cell)
					key = i .. "," .. j
					local mx, mz = (i + 0.5) * cell, (j + 0.5) * cell
					distance = math.sqrt(mx * mx + mz * mz)
					-- No shadows from the merged city (2026-12-13): each union's bounds reach the deck, so every
					-- shadow cascade drew all of them, even in the table's view: 1.2 million shadow triangles and
					-- about 780 draw calls a frame at the top graphics level, for shading too faint to see from the
					-- deck (a 0.6 mean pixel change)
					shadow = false
				end
				key ..= material.Name .. name
				local bucket = buckets[key]
				if not bucket then
					bucket = {
						parts = {},
						material = material,
						shadow = shadow,
						parent = groups[name],
						distance = distance,
						reachDeck = true,
					}
					buckets[key] = bucket
				end
				table.insert(bucket.parts, item)
			end
		end
		local order: { Bucket } = {}
		for _, bucket in buckets do
			table.insert(order, bucket)
		end
		table.sort(order, function(a, b)
			return a.distance < b.distance
		end)
		-- Seconds spent making the parts (city and season layers), for measuring the load
		folder:SetAttribute("PartsSeconds", os.clock() - buildStart)
		-- A few merges at once (Config.City.MergeWorkers): each waits on the engine, so they overlap, nearest first
		local taken, finished, workers = 0, 0, Config.City.MergeWorkers
		local mergeStart = os.clock()
		for _ = 1, workers do
			task.spawn(function()
				while current() and taken < #order do
					taken += 1
					local bucket = order[taken]
					merge(bucket.parts, bucket.material, bucket.shadow, bucket.parent, bucket.reachDeck)
					if current() then
						folder:SetAttribute("Progress", 0.55 + 0.43 * merged / #order)
					end
				end
				finished += 1
			end)
		end
		while finished < workers do
			task.wait()
		end
		if not current() then
			return
		end
		folder:SetAttribute("MergeSeconds", os.clock() - mergeStart)
		-- What's left beyond the merged square shows as plain parts, a few hundred a frame
		for n, item in loose do
			item.part.Parent = item.parent
			if n % budget == 0 then
				task.wait()
				if not current() then
					return
				end
			end
		end
		for _, holder in holders do
			holder:Destroy()
		end
		local shown = 0
		for _, item in folder:GetDescendants() do
			if item:IsA("BasePart") then
				shown += 1
			end
		end
		folder:SetAttribute("Parts", shown)
		folder:SetAttribute("Merged", merged)
		folder:SetAttribute("Progress", 1)
		folder:SetAttribute("Ready", true)
		CityLOD.watch(folder)
	end)
end

-- Takes the city away, stopping a build still running, so City.start can build it again (a season change)
function City.stop()
	generation += 1
	CityLOD.stop()
	started = false
	merged = 0
	local folder = workspace:FindFirstChild("City")
	if folder then
		folder:Destroy()
	end
end

-- The city's part maker and box helper, for a season's layers to build with the same counting
City.part = part
City.box = box
-- The smallest readable detail at a spot, from the deck (Config.City.FeaturePixels)
City.feature = feature

return City
