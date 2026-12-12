--!strict
-- The Christmas trees in the city: on sidewalks and roofs, never in a building, a street or the tower.
local Config = require("../src/Shared/Config")
local CityLayout = require("../src/Shared/CityLayout")
local ChristmasLayout = require("../src/Shared/ChristmasLayout")

return function(test, check)
	local buildings = CityLayout.buildings()
	local street = ChristmasLayout.streetTrees()
	local plaza = ChristmasLayout.plazaTrees()
	local roofs = ChristmasLayout.rooftopTrees(buildings)
	local deck = CityLayout.deck()

	local function insideBuilding(x: number, z: number, margin: number): boolean
		for _, b in buildings do
			if math.abs(x - b.x) < b.width / 2 + margin and math.abs(z - b.z) < b.depth / 2 + margin then
				return true
			end
		end
		return false
	end

	test("there are street trees, and none stands in a building", function()
		check.truthy(#street > 60, "a city's worth of street trees")
		for _, t in street do
			check.truthy(not insideBuilding(t.x, t.z, 2), "a street tree clear of every building")
		end
	end)

	test("no street tree stands on a street", function()
		local half = Config.City.StreetWidth / 2
		for _, t in street do
			for _, s in CityLayout.roads().segments do
				local alongX = s.z1 == s.z2
				local minA, maxA = math.min(s.x1, s.x2), math.max(s.x1, s.x2)
				local minB, maxB = math.min(s.z1, s.z2), math.max(s.z1, s.z2)
				local onStreet = if alongX
					then t.x > minA and t.x < maxA and math.abs(t.z - s.z1) < half + 1
					else t.z > minB and t.z < maxB and math.abs(t.x - s.x1) < half + 1
				check.truthy(not onStreet, "on the sidewalk, not the road")
			end
		end
	end)

	test("the same trees every run", function()
		local again = ChristmasLayout.streetTrees()
		check.equal(#again, #street)
		for n = 1, #street, 11 do
			check.equal(again[n].x, street[n].x)
			check.equal(again[n].height, street[n].height)
		end
	end)

	test("the plaza's trees stand on the plaza, clear of the tower and the buildings", function()
		local area = CityLayout.plaza()
		check.truthy(plaza[1].decorated, "the big tree is a Christmas tree")
		for _, t in plaza do
			check.truthy(t.x > area.minX and t.x < area.maxX and t.z > area.minZ and t.z < area.maxZ, "on the plaza")
			local inTower = t.x > deck.minX - 8 and t.x < deck.maxX + 8 and t.z > deck.minZ - 8 and t.z < deck.maxZ + 8
			check.truthy(not inTower, "clear of the tower's podium")
			check.truthy(not insideBuilding(t.x, t.z, 2), "clear of every building")
		end
	end)

	test("rooftop trees stand on their own roofs, below the deck", function()
		check.truthy(#roofs > 0 and #roofs <= Config.Season.RooftopTrees, "a few rooftop trees")
		for _, t in roofs do
			local on = false
			for _, b in buildings do
				local w, d = ChristmasLayout.top(b)
				if math.abs(t.x - b.x) < w / 2 - 4 and math.abs(t.z - b.z) < d / 2 - 4 then
					on = true
					check.near(t.bottom, CityLayout.streetY() + b.height + 1.2, 1e-9)
				end
			end
			check.truthy(on, "inside its roof, with room for the branches")
			check.truthy(t.bottom + t.height < Config.Lodge.FloorTop, "under the deck")
		end
	end)
end
