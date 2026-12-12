--!strict
-- Where the Christmas season's trees stand in the city (Config.Season), from the city's own layout, so every screen
-- puts them in the same places. Pure, tested in Lune: street trees on the near sidewalks, clear of the buildings, the
-- streets, the crossings and the street lights; a big decorated tree and a ring of spruces on the plaza at the
-- tower's foot; and Christmas trees on a few neighbours' roofs that the deck looks down on.

local CityLayout = require("./CityLayout")
local Config = require("./Config")

local ChristmasLayout = {}

export type Tree = {
	x: number,
	z: number,
	bottom: number, -- where its trunk stands
	height: number,
	seed: number, -- for the screen's own small choices: tiers, turn, lights
	lit: boolean, -- warm lights in its branches
	decorated: boolean, -- a Christmas tree: ornaments, lights and a star
}

-- Street trees along the near streets, both sides, in from the kerb by TreeInset, about TreeSpacing apart with
-- some spots left empty and each nudged along a little, so no street lines up with the next
function ChristmasLayout.streetTrees(): { Tree }
	local season = Config.Season
	local city = Config.City
	local cx, cz = CityLayout.centre()
	local street = CityLayout.streetY()
	local trees: { Tree } = {}
	for n, s in CityLayout.roads().segments do
		local mx, mz = (s.x1 + s.x2) / 2, (s.z1 + s.z2) / 2
		if math.sqrt((mx - cx) ^ 2 + (mz - cz) ^ 2) > season.TreeRadius then
			continue
		end
		local alongX = s.z1 == s.z2
		local length = math.abs(s.x2 - s.x1) + math.abs(s.z2 - s.z1) - city.StreetWidth
		local offset = city.StreetWidth / 2 + season.TreeInset
		-- The crossings and the corner keep clear: trees only along the middle of the block's edge
		local room = length / 2 - 16
		for side = -1, 1, 2 do
			local k = 0
			local along = -room
			while along <= room do
				k += 1
				local salt = n * 131 + k * 7 + (side + 1) * 3
				local jitter = (CityLayout.roll(salt, 1) - 0.5) * season.TreeSpacing * 0.5
				local at = math.clamp(along + jitter, -room, room)
				-- The street lights stand at a quarter of the way along each kerb: keep a few studs off them
				local nearLight = math.abs(math.abs(at) - length * 0.25) < 5
				if CityLayout.roll(salt, 2) >= season.TreeSkipChance and not nearLight then
					local x = if alongX then mx + at else mx + side * offset
					local z = if alongX then mz + side * offset else mz + at
					table.insert(trees, {
						x = x,
						z = z,
						bottom = street + 0.6, -- on the sidewalk
						height = 13 + 9 * CityLayout.roll(salt, 3),
						seed = salt,
						lit = CityLayout.roll(salt, 4) < season.LitTreeChance,
						decorated = false,
					})
				end
				along += season.TreeSpacing
			end
		end
	end
	return trees
end

-- The plaza at the tower's foot: one big decorated tree in the open strip west of the tower, under the deck's west
-- railing, and spruces round it and along the plaza's other sides
function ChristmasLayout.plazaTrees(): { Tree }
	local season = Config.Season
	local plaza = CityLayout.plaza()
	local deck = CityLayout.deck()
	local street = CityLayout.streetY()
	local towerWest = deck.minX - 5 -- the tower's podium reaches 5 studs past the deck on every side
	local stripX = (plaza.minX + towerWest) / 2
	local trees: { Tree } = {
		{
			x = stripX,
			z = 0,
			bottom = street + 0.6,
			height = season.PlazaTreeHeight,
			seed = 1,
			lit = true,
			decorated = true,
		},
	}
	-- Spruces in loose pairs up and down the west strip, clear of the big tree
	for k, z in { -78, -58, -36, 36, 58, 78 } do
		local nudge = (CityLayout.roll(k, 21) - 0.5) * 8
		table.insert(trees, {
			x = stripX + nudge,
			z = z + (CityLayout.roll(k, 22) - 0.5) * 6,
			bottom = street + 0.6,
			height = 16 + 10 * CityLayout.roll(k, 23),
			seed = 100 + k,
			lit = k % 2 == 0,
			decorated = false,
		})
	end
	-- A row along the north and south edges of the plaza, in front of the tower's long faces
	for k = 0, 7 do
		local x = deck.minX + 10 + k * (deck.maxX - deck.minX - 20) / 7
		for _, side in { -1, 1 } do
			local z = if side < 0 then (plaza.minZ + deck.minZ - 5) / 2 else (plaza.maxZ + deck.maxZ + 5) / 2
			table.insert(trees, {
				x = x + (CityLayout.roll(k, 31 + side) - 0.5) * 6,
				z = z + (CityLayout.roll(k, 33 + side) - 0.5) * 6,
				bottom = street + 0.6,
				height = 14 + 8 * CityLayout.roll(k, 35 + side),
				seed = 200 + k * 2 + (side + 1) / 2,
				lit = true,
				decorated = false,
			})
		end
	end
	return trees
end

-- The top of a building as built: its upper section's footprint when it has a setback
function ChristmasLayout.top(b: CityLayout.Building): (number, number)
	if b.setback then
		return b.width - b.setback.inset * 2, b.depth - b.setback.inset * 2
	end
	return b.width, b.depth
end

-- Christmas trees on the roofs of the near buildings the deck looks down on: the closest low, square-roofed ones,
-- each in a corner of its roof (the middle holds the plant rooms)
function ChristmasLayout.rooftopTrees(buildings: { CityLayout.Building }): { Tree }
	local season = Config.Season
	local cx, cz = CityLayout.centre()
	local street = CityLayout.streetY()
	local tower = Config.Rooftop.TowerHeight
	local options: { { b: CityLayout.Building, distance: number } } = {}
	for _, b in buildings do
		local w, d = ChristmasLayout.top(b)
		if b.tier == "near" and (b.style == "office" or b.style == "residential" or b.style == "glass") then
			if b.height < tower - 40 and b.height > 90 and w >= 24 and d >= 24 then
				table.insert(options, { b = b, distance = math.sqrt((b.x - cx) ^ 2 + (b.z - cz) ^ 2) })
			end
		end
	end
	table.sort(options, function(a, b)
		return a.distance < b.distance
	end)
	local trees: { Tree } = {}
	for n = 1, math.min(season.RooftopTrees, #options) do
		local b = options[n].b
		local w, d = ChristmasLayout.top(b)
		local corner = 1 + math.floor(CityLayout.roll(b.seed, 301) * 4)
		local sx = if corner == 1 or corner == 2 then -1 else 1
		local sz = if corner == 1 or corner == 3 then -1 else 1
		table.insert(trees, {
			x = b.x + sx * (w / 2 - 7),
			z = b.z + sz * (d / 2 - 7),
			bottom = street + b.height + 1.2, -- on the roof's cap
			height = 18 + 8 * CityLayout.roll(b.seed, 302),
			seed = b.seed,
			lit = true,
			decorated = true,
		})
	end
	return trees
end

return ChristmasLayout
