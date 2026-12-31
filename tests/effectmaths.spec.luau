--!strict
-- The table's effects' maths (Client/EffectMaths): screen shake sizes and decay, and the round lid over a blocked pocket.
local fs = require("@lune/fs")
local Config = require("../src/Shared/Config")
local Geometry = require("../src/Shared/Physics/Geometry")
local EffectMaths = require("../src/Client/EffectMaths")

-- Theme needs Roblox's Color3, so its numbers are read from the source
local source = string.gsub(fs.readFile("src/Shared/Theme.luau"), "\r\n", "\n")
local function number(section: string, key: string): number
	local from = string.find(source, `\n\t{section} = \{\n`, 1, true)
	local value = from and string.match(source, `\n\t\t{key} = ([%d%.]+),`, from)
	return assert(tonumber(value), `Theme.{section}.{key} not found`)
end

local look: any = {}
for _, key in { "FromShare", "Least", "Hard", "Most", "MostShare", "Seconds", "Turns" } do
	look[key] = number("Shake", key)
end

return function(test, check)
	test("shake: nothing for normal hits, 2-4 px for hard ones, up to 10 px for the break (STYLE.md)", function()
		check.equal(EffectMaths.shakeFor(0.3, look), 0)
		check.equal(EffectMaths.shakeFor(0.59, look), 0)
		check.near(EffectMaths.shakeFor(0.6, look), 2, 1e-6)
		check.near(EffectMaths.shakeFor(1, look), 4, 1e-6)
		check.near(EffectMaths.shakeFor(Config.Physics.BreakPower, look), 10, 1e-6)
		check.near(EffectMaths.shakeFor(9, look), 10, 1e-6)
		local before = 0
		for share = 0, 3, 0.05 do
			local now = EffectMaths.shakeFor(share, look)
			check.truthy(now >= before, `harder never shakes less, at {share}`)
			before = now
		end
	end)

	test("shake: never past its size, dying away, and exactly nothing once it's over", function()
		for at = 0, look.Seconds, 0.004 do
			local x, y = EffectMaths.shakeAt(at, 10, look)
			local left = 1 - at / look.Seconds
			check.truthy(math.sqrt(x * x + y * y) <= 10 * left * left + 1e-6, `at {at}`)
		end
		for _, at in { -0.1, look.Seconds, 5 } do
			local x, y = EffectMaths.shakeAt(at, 10, look)
			check.truthy(x == 0 and y == 0, `still at {at}`)
		end
	end)

	test("lid: covers every pocket's hole and never reaches over the felt", function()
		local tableParams = Config.Table
		local r = tableParams.BallRadius
		for index, pocket in Geometry.build(tableParams).pockets do
			local line = Geometry.lid(tableParams, index)
			local midX, midY = (line.ax + line.bx) / 2, (line.ay + line.by) / 2
			local out = math.sqrt((pocket.x - midX) ^ 2 + (pocket.y - midY) ^ 2)
			local radius = pocket.radius + number("ItemEffects", "LidOver") * r
			local middle = EffectMaths.lidOut(out, radius)
			check.truthy(middle - radius >= -1e-9, `pocket {index}: over the felt`)
			-- Past the line, the hole's far edge is under the lid (the slab fills the mouth's corners at the line)
			check.truthy(middle + radius >= out + pocket.radius - 1e-9, `pocket {index}: the hole's far edge`)
		end
	end)
end
