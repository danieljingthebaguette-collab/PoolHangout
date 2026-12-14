--!strict
-- The hero buildings (Shared/CityDetail): the most visible ones in the opening's flight and from the deck get the full
-- facade, a bounded number of them, never the horizon ring and never past the merged square.
local CityDetail = require("../src/Shared/CityDetail")
local CityLayout = require("../src/Shared/CityLayout")
local Config = require("../src/Shared/Config")
local IntroPath = require("../src/Shared/IntroPath")

return function(test, check)
	local hero = Config.City.Hero
	local heroes = CityDetail.heroes()
	local buildings = CityLayout.buildings()

	test("a bounded number of buildings are heroes", function()
		local count = 0
		for _ in heroes do
			count += 1
		end
		check.truthy(count >= 40 and count <= 200, count .. " heroes")
	end)

	test("every hero is inside the merged square and not in the horizon ring", function()
		local cx, cz = CityLayout.centre()
		for i in heroes do
			local b = buildings[i]
			check.truthy(b.tier ~= "horizon", "building " .. i .. " is in the horizon ring")
			local outer = math.max(math.abs(b.x - cx) + b.width / 2, math.abs(b.z - cz) + b.depth / 2)
			check.truthy(outer <= Config.City.MergeReach, "building " .. i .. " reaches " .. outer)
		end
	end)

	test("every building that fills the screen in the flight or from the deck is a hero", function()
		local flight = IntroPath.coverage(hero.Samples, hero.FieldOfView, hero.Aspect)
		local cx, cz = CityLayout.centre()
		for i, b in buildings do
			local outer = math.max(math.abs(b.x - cx) + b.width / 2, math.abs(b.z - cz) + b.depth / 2)
			if b.tier == "horizon" or outer > Config.City.MergeReach then
				continue
			end
			if (flight[i] or 0) >= hero.FlightShare or CityDetail.deckShare(b) >= hero.DeckShare then
				check.truthy(heroes[i] == true, "building " .. i .. " should be a hero")
			end
		end
	end)

	test("the buildings lining the opening's street are heroes", function()
		-- The flight starts low in the street at its first key, looking west down it; the buildings either side of the
		-- street just ahead fill the screen
		local first = Config.Intro.Keys[1]
		local x, z = first.at[1], first.at[3]
		local near = 0
		for i, b in buildings do
			if b.x < x and x - b.x < 200 and math.abs(b.z - z) < 120 then
				near += 1
				check.truthy(heroes[i] == true, "building " .. i .. " by the street isn't a hero")
			end
		end
		check.truthy(near >= 2, near .. " buildings by the street")
	end)

	test("the choice is the same every time", function()
		local again = CityDetail.heroes()
		for i in heroes do
			check.truthy(again[i] == true, "building " .. i)
		end
	end)
end
