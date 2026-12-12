--!strict
-- The rooftop and the city round it, worked out from Config.Rooftop, Config.City and Config.Lodge. Pure and seeded,
-- so Lune can test it and every screen draws the same city: tools/BuildRooftop.luau builds the deck from deck(),
-- Client/City draws the tower and the buildings from buildings(), and Client/CityLife drives its cars along roads().
-- Coordinates are world studs: x east, z south, y up, with the deck's top at Config.Lodge.FloorTop.

local Config = require("./Config")
local TableLayout = require("./TableLayout")

local CityLayout = {}

export type Rect = { minX: number, maxX: number, minZ: number, maxZ: number }

-- One building: its footprint's centre and size, its height from the street, how much detail it gets, its look, and
-- an optional upper section stepping in from the base
export type Building = {
	x: number,
	z: number,
	width: number, -- along x
	depth: number, -- along z
	height: number,
	tier: string, -- "near", "mid", "far" or "horizon"
	style: string, -- "glass", "office", "residential", "deco" or "round"
	tone: number, -- 1 to 4: which of its style's colors (Theme.City)
	setback: { height: number, inset: number }?, -- the base's height and how far the top steps in on every side
	seed: number, -- for the screen's own small choices (lit windows, roof kit), so they stay the same too
}

-- The street grid as a graph for traffic: intersections and the street lengths between them
export type Roads = {
	nodes: { { x: number, z: number } },
	-- For each node, its neighbours' indices
	links: { { number } },
	-- Every street's centre line in the drawn area, to paint: from (x1, z1) to (x2, z2)
	segments: { { x1: number, z1: number, x2: number, z2: number } },
}

-- A small, fast, well-mixed integer hash, so each block's choices don't depend on the order blocks are visited
local function hash(a: number, b: number, c: number): number
	-- Every product stays under 2^52, so it's exact on every machine
	local h = (Config.City.Seed % 2147483647 + (a % 65536) * 92821 + (b % 65536) * 68917 + (c % 65536) * 40387)
		% 2147483647
	for _ = 1, 3 do
		h = (h * 48271) % 2147483647
		h = (h + math.floor(h / 8192) * 1597) % 2147483647
	end
	return h
end

-- A number in [0, 1) from a block's cell and a salt
local function roll(i: number, j: number, salt: number): number
	return (hash(i, j, salt) % 1000003) / 1000003
end

-- The deck: the old room's floor plan plus the margins
function CityLayout.deck(): Rect
	local room = TableLayout.room()
	local roof = Config.Rooftop
	return {
		minX = room.minX - roof.MarginWest,
		maxX = room.maxX + roof.MarginEast,
		minZ = room.minZ - roof.MarginNorth,
		maxZ = room.maxZ + roof.MarginSouth,
	}
end

-- The deck's centre, where the city is measured from
function CityLayout.centre(): (number, number)
	local deck = CityLayout.deck()
	return (deck.minX + deck.maxX) / 2, (deck.minZ + deck.maxZ) / 2
end

-- The street's top, far below the deck
function CityLayout.streetY(): number
	return Config.Lodge.FloorTop - Config.Rooftop.TowerHeight
end

-- The open plaza round the tower's foot, where no building or road goes
function CityLayout.plaza(): Rect
	local deck = CityLayout.deck()
	local margin = Config.City.PlazaMargin
	return { minX = deck.minX - margin, maxX = deck.maxX + margin, minZ = deck.minZ - margin, maxZ = deck.maxZ + margin }
end

local function overlaps(a: Rect, b: Rect): boolean
	return a.minX < b.maxX and a.maxX > b.minX and a.minZ < b.maxZ and a.maxZ > b.minZ
end

-- The bearing, in degrees from +x towards +z, from the centre to a point; and the angle between two bearings
local function bearing(dx: number, dz: number): number
	return math.deg(math.atan2(dz, dx))
end
local function angleBetween(a: number, b: number): number
	local d = (a - b) % 360
	return if d > 180 then 360 - d else d
end

local function pitch(): number
	return Config.City.BlockSize + Config.City.StreetWidth
end

-- The tier for a distance from the centre
local function tierAt(distance: number): string?
	local city = Config.City
	if distance < city.NearRadius then
		return "near"
	elseif distance < city.MidRadius then
		return "mid"
	elseif distance < city.FarRadius then
		return "far"
	elseif distance < city.HorizonRadius then
		return "horizon"
	end
	return nil
end

-- The sunset's bearing: where Config.Rooftop's sun sets, measured like bearing()
function CityLayout.sunBearing(): number
	return Config.City.SunBearingDegrees
end

local STYLES = { "glass", "office", "residential", "glass", "office" }

-- How tall a building at (x, z) is: taller near downtown, a spread of heights everywhere, and low in the sunset's
-- corridor near the tower
local function heightAt(dx: number, dz: number, distance: number, r: number, tier: string): number
	local city = Config.City
	local downX = math.cos(math.rad(city.DowntownBearingDegrees)) * city.DowntownDistance
	local downZ = math.sin(math.rad(city.DowntownBearingDegrees)) * city.DowntownDistance
	local fromDown = math.sqrt((dx - downX) ^ 2 + (dz - downZ) ^ 2)
	local downtown = math.exp(-(fromDown / city.DowntownRadius) ^ 2)
	-- Most buildings middling, a few very tall: a power of r leans low
	local spread = r ^ 1.6
	local height = city.MinHeight + (city.MaxHeight - city.MinHeight) * spread * (0.5 + 0.5 * downtown)
	if tier == "far" or tier == "horizon" then
		-- Distant ones keep a varied, tall skyline, so the horizon reads as more city
		height = city.MinHeight + (city.MaxHeight - city.MinHeight) * (0.25 + 0.75 * r ^ 1.3) * (0.55 + 0.45 * downtown)
	end
	-- Toward the sunset, every top stays under the sun as seen from the deck, with room to spare, so the deck sees it go
	-- down and stays in its light; farther buildings may be taller, framing it
	local tower = Config.Rooftop.TowerHeight
	if angleBetween(bearing(dx, dz), CityLayout.sunBearing()) < city.SunCorridorDegrees then
		local clearance = math.rad(city.SunElevationDegrees - city.SunClearanceDegrees)
		-- Each top gets its own share of that limit, so the skyline under the sun is ragged, not one flat line
		height = math.min(height, (tower + distance * math.tan(clearance)) * (city.SunCapMinShare + (1 - city.SunCapMinShare) * r))
	end
	return math.floor(height / Config.Rooftop.FloorHeight + 0.5) * Config.Rooftop.FloorHeight
end

-- Every building in the city, nearest tiers first
function CityLayout.buildings(): { Building }
	local city = Config.City
	local cx, cz = CityLayout.centre()
	local plaza = CityLayout.plaza()
	local found: { Building } = {}
	local step = pitch()

	-- One block's lots: lotsAcross × lotsAcross buildings, each inset from its lot's edges
	local function addBlock(bx: number, bz: number, size: number, lotsAcross: number, i: number, j: number)
		local lot = size / lotsAcross
		for a = 0, lotsAcross - 1 do
			for b = 0, lotsAcross - 1 do
				local salt = a * 7 + b * 13
				local lx = bx - size / 2 + (a + 0.5) * lot
				local lz = bz - size / 2 + (b + 0.5) * lot
				local dx, dz = lx - cx, lz - cz
				local distance = math.sqrt(dx * dx + dz * dz)
				local tier = tierAt(distance)
				if not tier then
					continue
				end
				if roll(i, j, salt + 1) < city.EmptyLotChance then
					continue
				end
				-- Footprints vary: never the full lot, never square every time
				local inset = city.SidewalkWidth + 2
				local width = (lot - inset * 2) * (0.6 + 0.4 * roll(i, j, salt + 2))
				local depth = (lot - inset * 2) * (0.6 + 0.4 * roll(i, j, salt + 3))
				-- Away from the tower, buildings sit off their lot's centre, so the far city never lines up as a grid
				if tier ~= "near" then
					lx += (roll(i, j, salt + 11) - 0.5) * (lot - inset * 2 - width) * city.LotJitter * 2
					lz += (roll(i, j, salt + 12) - 0.5) * (lot - inset * 2 - depth) * city.LotJitter * 2
					dx, dz = lx - cx, lz - cz
				end
				local footprint = { minX = lx - width / 2, maxX = lx + width / 2, minZ = lz - depth / 2, maxZ = lz + depth / 2 }
				if overlaps(footprint, plaza) then
					continue
				end
				local r = roll(i, j, salt + 4)
				local height = heightAt(dx, dz, distance, r, tier)
				local styleRoll = roll(i, j, salt + 5)
				local style = STYLES[1 + math.floor(styleRoll * #STYLES)]
				local setback = nil
				if height > 140 and roll(i, j, salt + 6) < 0.55 then
					setback = {
						height = math.floor(height * (0.45 + 0.3 * roll(i, j, salt + 7)) / Config.Rooftop.FloorHeight)
							* Config.Rooftop.FloorHeight,
						inset = math.min(width, depth) * (0.1 + 0.08 * roll(i, j, salt + 8)),
					}
				end
				table.insert(found, {
					x = lx,
					z = lz,
					width = width,
					depth = depth,
					height = height,
					tier = tier,
					style = style,
					tone = 1 + math.floor(roll(i, j, salt + 9) * 4),
					setback = setback,
					seed = hash(i, j, salt + 10),
				})
			end
		end
	end

	-- The block grid, centred on the tower, out to the far ring
	local reach = math.ceil(city.FarRadius / step) + 1
	for i = -reach, reach do
		for j = -reach, reach do
			local bx, bz = cx + i * step, cz + j * step
			local distance = math.sqrt((bx - cx) ^ 2 + (bz - cz) ^ 2)
			local tier = tierAt(distance)
			-- Every few blocks out from the tower an avenue runs through with no buildings, so the far city has breaks
			local avenue = tier ~= "near" and ((i + city.AvenueOffset) % city.AvenueEvery == 0 or (j + city.AvenueOffset) % city.AvenueEvery == 0)
			if not avenue and (tier == "near" or tier == "mid" or tier == "far") then
				local lots = if tier == "near" then city.NearLots elseif tier == "mid" then city.MidLots else city.FarLots
				addBlock(bx, bz, city.BlockSize, lots, i, j)
			end
		end
	end
	-- The horizon ring on a coarser grid, so the skyline runs on to the haze with few parts
	local coarse = step * city.HorizonPitchScale
	local far = math.ceil(city.HorizonRadius / coarse) + 1
	for i = -far, far do
		for j = -far, far do
			local bx, bz = cx + i * coarse, cz + j * coarse
			local distance = math.sqrt((bx - cx) ^ 2 + (bz - cz) ^ 2)
			if distance >= city.FarRadius and distance < city.HorizonRadius and (i + city.AvenueOffset) % city.AvenueEvery ~= 0 and (j + city.AvenueOffset) % city.AvenueEvery ~= 0 then
				addBlock(bx, bz, coarse - city.StreetWidth, 1, i + 1000, j + 1000)
			end
		end
	end

	-- A few landmarks near the tower, placed by hand so the skyline has a shape: a spire taller than the tower to the
	-- east-north-east (lit by the sunset), a round tower to the south-east and an art-deco stepped tower to the north
	local landmarks = {
		{ bearing = -20, distance = 340, height = 700, style = "deco", size = 70 },
		{ bearing = 40, distance = 420, height = 560, style = "round", size = 64 },
		{ bearing = -95, distance = 380, height = 520, style = "deco", size = 60 },
		{ bearing = 110, distance = 300, height = 380, style = "round", size = 54 },
	}
	for k, mark in landmarks do
		local lx = cx + math.cos(math.rad(mark.bearing)) * mark.distance
		local lz = cz + math.sin(math.rad(mark.bearing)) * mark.distance
		-- Snap into the middle of its block, then clear whatever stood on that block
		local i, j = math.floor((lx - cx) / step + 0.5), math.floor((lz - cz) / step + 0.5)
		local bx, bz = cx + i * step, cz + j * step
		local half = city.BlockSize / 2
		for n = #found, 1, -1 do
			local b = found[n]
			if math.abs(b.x - bx) < half and math.abs(b.z - bz) < half then
				table.remove(found, n)
			end
		end
		table.insert(found, {
			x = bx,
			z = bz,
			width = mark.size,
			depth = mark.size,
			height = mark.height,
			tier = "near",
			style = mark.style,
			tone = 1 + (k % 4),
			setback = nil,
			seed = hash(i, j, 999),
		})
	end
	-- The horizon's coarser grid starts inside the far ring, so a few of its lots land on far buildings: drop those,
	-- since two buildings in one spot show their shared faces flickering
	local kept: { Building } = {}
	for _, b in found do
		local clash = false
		if b.tier == "horizon" then
			for _, other in found do
				if
					other.tier ~= "horizon"
					and math.abs(b.x - other.x) < (b.width + other.width) / 2
					and math.abs(b.z - other.z) < (b.depth + other.depth) / 2
				then
					clash = true
					break
				end
			end
		end
		if not clash then
			table.insert(kept, b)
		end
	end
	return kept
end

-- The streets where cars drive: every grid line between blocks within TrafficRadius, cut where they'd cross the
-- plaza, as a graph of intersections
function CityLayout.roads(): Roads
	local city = Config.City
	local cx, cz = CityLayout.centre()
	local plaza = CityLayout.plaza()
	local step = pitch()
	local reach = math.ceil(city.TrafficRadius / step)
	local nodes: { { x: number, z: number } } = {}
	local index: { [string]: number } = {}
	-- Intersections sit between blocks, at half steps
	for i = -reach, reach - 1 do
		for j = -reach, reach - 1 do
			local x, z = cx + (i + 0.5) * step, cz + (j + 0.5) * step
			local inPlaza = x > plaza.minX and x < plaza.maxX and z > plaza.minZ and z < plaza.maxZ
			if not inPlaza and math.sqrt((x - cx) ^ 2 + (z - cz) ^ 2) <= city.TrafficRadius then
				table.insert(nodes, { x = x, z = z })
				index[`{i},{j}`] = #nodes
			end
		end
	end
	local links: { { number } } = {}
	local segments = {}
	for n = 1, #nodes do
		links[n] = {}
	end
	for key, n in index do
		local i, j = string.match(key, "^(-?%d+),(-?%d+)$")
		local ii, jj = tonumber(i) :: number, tonumber(j) :: number
		for _, offset in { { 1, 0 }, { 0, 1 } } do
			local other = index[`{ii + offset[1]},{jj + offset[2]}`]
			if other then
				local a, b = nodes[n], nodes[other]
				-- A street along the plaza's edge would run through it: skip any that crosses it
				local segment = {
					minX = math.min(a.x, b.x) - 1,
					maxX = math.max(a.x, b.x) + 1,
					minZ = math.min(a.z, b.z) - 1,
					maxZ = math.max(a.z, b.z) + 1,
				}
				if not overlaps(segment, plaza) then
					table.insert(links[n], other)
					table.insert(links[other], n)
					table.insert(segments, { x1 = a.x, z1 = a.z, x2 = b.x, z2 = b.z })
				end
			end
		end
	end
	-- Sorted links, so every run walks them in the same order
	for _, list in links do
		table.sort(list)
	end
	table.sort(segments, function(a, b)
		if a.x1 ~= b.x1 then
			return a.x1 < b.x1
		elseif a.z1 ~= b.z1 then
			return a.z1 < b.z1
		elseif a.x2 ~= b.x2 then
			return a.x2 < b.x2
		end
		return a.z2 < b.z2
	end)
	return { nodes = nodes, links = links, segments = segments }
end

-- Every block's centre and size out to the mid ring, for the sidewalks and kerbs
function CityLayout.blocks(): { { x: number, z: number, size: number } }
	local city = Config.City
	local cx, cz = CityLayout.centre()
	local step = pitch()
	local plaza = CityLayout.plaza()
	local found = {}
	local reach = math.ceil(city.MidRadius / step)
	for i = -reach, reach do
		for j = -reach, reach do
			local bx, bz = cx + i * step, cz + j * step
			local half = city.BlockSize / 2
			local rect = { minX = bx - half, maxX = bx + half, minZ = bz - half, maxZ = bz + half }
			if math.sqrt((bx - cx) ^ 2 + (bz - cz) ^ 2) < city.MidRadius and not overlaps(rect, plaza) then
				table.insert(found, { x = bx, z = bz, size = city.BlockSize })
			end
		end
	end
	return found
end

-- A seeded number in [0, 1) for the screen's own small choices
function CityLayout.roll(seed: number, salt: number): number
	return roll(seed % 100003, math.floor(seed / 100003) % 100003, salt)
end

return CityLayout
