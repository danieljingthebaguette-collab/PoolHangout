--!strict
-- The opening's flight (Shared/IntroPath): it keeps clear of every building and the tower, runs to its last key,
-- starts low in a street and ends above the deck with the whole court in view.
local Config = require("../src/Shared/Config")
local CityLayout = require("../src/Shared/CityLayout")
local IntroPath = require("../src/Shared/IntroPath")

return function(test, check)
	local intro = Config.Intro

	test("the flight never comes closer than the clearance to a building or the tower", function()
		local least, when = IntroPath.clearance(intro.Samples)
		check.truthy(least >= intro.Clearance, string.format("%.1f studs at %.2f s", least, when))
	end)

	test("the keys run forward in time and the last one ends the flight", function()
		local keys = intro.Keys
		for n = 2, #keys do
			check.truthy(keys[n].t > keys[n - 1].t, "key " .. n .. " after key " .. (n - 1))
		end
		check.near(IntroPath.duration(), keys[#keys].t, 1e-9)
	end)

	test("the flight starts on its first key and settles on its last", function()
		local first, last = intro.Keys[1], intro.Keys[#intro.Keys]
		local at = IntroPath.at(0)
		check.near(at.x, first.at[1], 1e-6)
		check.near(at.z, first.at[3], 1e-6)
		local final, look = IntroPath.at(IntroPath.duration() + 5)
		check.near(final.x, last.at[1], 1e-6)
		check.near(final.y, Config.Lodge.FloorTop + last.at[2], 1e-6)
		check.near(look.x, last.look[1], 1e-6)
	end)

	test("it ends above the deck, looking down across it with the court in view", function()
		local at, look = IntroPath.at(IntroPath.duration())
		check.truthy(at.y > Config.Lodge.FloorTop + 40, "well above the deck")
		local dx, dy, dz = look.x - at.x, look.y - at.y, look.z - at.z
		local length = math.sqrt(dx * dx + dy * dy + dz * dz)
		local down = -dy / length
		check.truthy(down > 0.1 and down < 0.6, "looking down at an angle, not straight down or level")
		-- The deck's centre is near the middle of the view
		local cx, cz = CityLayout.centre()
		local tx, ty, tz = cx - at.x, Config.Lodge.FloorTop - at.y, cz - at.z
		local toCentre = math.sqrt(tx * tx + ty * ty + tz * tz)
		local cosine = (dx * tx + dy * ty + dz * tz) / (length * toCentre)
		check.truthy(cosine > math.cos(math.rad(25)), "the deck's centre within 25 degrees of the view's middle")
	end)

	test("it starts low in a street", function()
		local at = IntroPath.at(0)
		check.truthy(at.y < CityLayout.streetY() + 60, "street level")
	end)
end
