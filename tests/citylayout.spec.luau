--!strict
-- The rooftop's deck and the city round it: the same every run, clear of the tables, the tower and the streets, with
-- a varied skyline and the sunset left open.
local Config = require("../src/Shared/Config")
local TableLayout = require("../src/Shared/TableLayout")
local CityLayout = require("../src/Shared/CityLayout")

return function(test, check)
	local deck = CityLayout.deck()
	local buildings = CityLayout.buildings()
	local cx, cz = CityLayout.centre()

	test("the deck holds the old room, with room to spare on every side", function()
		local room = TableLayout.room()
		check.truthy(deck.minX < room.minX and deck.maxX > room.maxX, "deck wider than the room")
		check.truthy(deck.minZ < room.minZ and deck.maxZ > room.maxZ, "deck deeper than the room")
		check.truthy(deck.maxX - deck.minX >= 160, "a spacious deck, not a platform")
	end)

	test("the street is the tower's height below the deck, above where Roblox destroys falling parts", function()
		check.near(CityLayout.streetY(), Config.Lodge.FloorTop - Config.Rooftop.TowerHeight, 1e-9)
		check.truthy(CityLayout.streetY() > -500, "above FallenPartsDestroyHeight")
	end)

	test("the same city every run", function()
		local again = CityLayout.buildings()
		check.equal(#again, #buildings)
		for n = 1, #buildings, 37 do
			check.equal(again[n].x, buildings[n].x)
			check.equal(again[n].height, buildings[n].height)
			check.equal(again[n].style, buildings[n].style)
		end
	end)

	test("no two buildings overlap, so no two share faces that flicker", function()
		local overlaps = 0
		for i = 1, #buildings do
			local p = buildings[i]
			for j = i + 1, #buildings do
				local q = buildings[j]
				if math.abs(p.x - q.x) < (p.width + q.width) / 2 and math.abs(p.z - q.z) < (p.depth + q.depth) / 2 then
					overlaps += 1
				end
			end
		end
		check.equal(overlaps, 0)
	end)

	test("no building stands in the plaza round the tower's foot", function()
		local plaza = CityLayout.plaza()
		for _, b in buildings do
			local clear = b.x + b.width / 2 <= plaza.minX
				or b.x - b.width / 2 >= plaza.maxX
				or b.z + b.depth / 2 <= plaza.minZ
				or b.z - b.depth / 2 >= plaza.maxZ
			check.truthy(clear, `building at {b.x}, {b.z} is in the plaza`)
		end
	end)

	test("every tier is there, with a varied skyline: some taller than the tower, most lower", function()
		local tiers: { [string]: number } = {}
		local taller, lower = 0, 0
		local heights: { [number]: boolean } = {}
		for _, b in buildings do
			tiers[b.tier] = (tiers[b.tier] or 0) + 1
			heights[b.height] = true
			if b.tier == "near" or b.tier == "mid" then
				if b.height > Config.Rooftop.TowerHeight then
					taller += 1
				else
					lower += 1
				end
			end
		end
		for _, tier in { "near", "mid", "far", "horizon" } do
			check.truthy((tiers[tier] or 0) > 10, `{tier} has buildings ({tiers[tier] or 0})`)
		end
		check.truthy(taller >= 3, `at least 3 nearby buildings taller than the tower ({taller})`)
		check.truthy(lower > taller * 5, "most are lower")
		local distinct = 0
		for _ in heights do
			distinct += 1
		end
		check.truthy(distinct >= 25, `many different heights ({distinct})`)
	end)

	test("the sunset stays open: in its corridor every top stays under the sun, seen from the deck", function()
		local sun = CityLayout.sunBearing()
		local limit = math.tan(math.rad(Config.City.SunElevationDegrees - Config.City.SunClearanceDegrees))
		local checked = 0
		for _, b in buildings do
			local dx, dz = b.x - cx, b.z - cz
			local distance = math.sqrt(dx * dx + dz * dz)
			local d = (math.deg(math.atan2(dz, dx)) - sun) % 360
			d = if d > 180 then 360 - d else d
			if d < Config.City.SunCorridorDegrees - 1 and b.tier ~= "near" then
				checked += 1
				local rise = (b.height - Config.Rooftop.TowerHeight) / distance
				check.truthy(rise <= limit + 1e-6, `building at bearing {d}, {distance} away, is {b.height} tall`)
			end
		end
		check.truthy(checked > 20, "the corridor has buildings in it")
	end)

	test("a modest part budget: about 3,000 buildings in all, under 200 detailed ones", function()
		local near = 0
		for _, b in buildings do
			if b.tier == "near" then
				near += 1
			end
		end
		check.truthy(#buildings < 3500, `{#buildings} buildings`)
		check.truthy(near < 200, `{near} near buildings`)
	end)

	test("roads: a connected grid round the plaza, never through it", function()
		local roads = CityLayout.roads()
		check.truthy(#roads.nodes > 50, `{#roads.nodes} intersections`)
		local plaza = CityLayout.plaza()
		for _, node in roads.nodes do
			local inside = node.x > plaza.minX and node.x < plaza.maxX and node.z > plaza.minZ and node.z < plaza.maxZ
			check.truthy(not inside, "no intersection in the plaza")
		end
		-- Every intersection has a way on, so a car never gets stuck
		for n, list in roads.links do
			check.truthy(#list >= 1, `intersection {n} leads somewhere`)
		end
		-- And one car can reach every intersection from the first
		local seen, queue, count = { [1] = true }, { 1 }, 1
		while #queue > 0 do
			local at = table.remove(queue) :: number
			for _, next in roads.links[at] do
				if not seen[next] then
					seen[next] = true
					count += 1
					table.insert(queue, next)
				end
			end
		end
		check.equal(count, #roads.nodes, "one connected network")
	end)
end
