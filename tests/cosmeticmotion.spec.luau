--!strict
-- The animated cosmetics' maths (Shared/CosmeticMotion) and the limits Theme.CosmeticMotion keeps: nothing strobes,
-- trails' sparks die fast, every value stays in range
local fs = require("@lune/fs")
local CosmeticMotion = require("../src/Shared/CosmeticMotion")

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

return function(test, check)
	test("cyclic blends neighbours and wraps either way", function()
		local i, j, mix = CosmeticMotion.cyclic(4, 0)
		check.equal(i, 1)
		check.equal(j, 2)
		check.near(mix, 0, 1e-9)
		i, j, mix = CosmeticMotion.cyclic(4, 0.875)
		check.equal(i, 4)
		check.equal(j, 1, "the last blends back into the first")
		check.near(mix, 0.5, 1e-9)
		i, j = CosmeticMotion.cyclic(4, -0.125)
		check.equal(i, 4, "negative wraps")
		check.equal(j, 1)
		check.equal((CosmeticMotion.cyclic(1, 0.7)), 1, "one color is that color")
	end)

	test("flow is continuous along the shaft and in time, and loops each period", function()
		local function value(t: number, u: number): number
			local i, j, mix = CosmeticMotion.flow(3, 1.5, 4, t, u)
			-- A stand-in for the color: its place round the loop
			local a, b = (i - 1) / 3, (j - 1) / 3
			if b < a then
				b += 1
			end
			return (a + (b - a) * mix) % 1
		end
		for step = 0, 200 do
			local u = step / 200
			local now, next = value(1.3, u), value(1.3, u + 0.001)
			local d = math.abs(now - next)
			check.truthy(math.min(d, 1 - d) < 0.01, `a jump at {u}`)
		end
		check.truthy(near(value(0.5, 0.3), value(4.5, 0.3)), "the same a period later")
		check.truthy(not near(value(0.5, 0.3), value(1.5, 0.3)), "and moving between")
	end)

	test("pulse swells smoothly between low and high, starting low", function()
		check.near(CosmeticMotion.pulse(0, 2, 0.5, 1.3), 0.5, 1e-9)
		check.near(CosmeticMotion.pulse(1, 2, 0.5, 1.3), 1.3, 1e-9)
		check.near(CosmeticMotion.pulse(2, 2, 0.5, 1.3), 0.5, 1e-9)
		for t = 0, 40 do
			local v = CosmeticMotion.pulse(t / 10, 2, 0.5, 1.3, 0.37)
			check.truthy(v >= 0.5 - 1e-9 and v <= 1.3 + 1e-9)
		end
		check.equal(CosmeticMotion.pulse(3, 0, 0.2, 1), 0.2, "no period, no pulse")
	end)

	test("bump is 1 at its centre and 0 past its width", function()
		check.near(CosmeticMotion.bump(0.5, 0.5, 0.1), 1, 1e-9)
		check.equal(CosmeticMotion.bump(0.61, 0.5, 0.1), 0)
		check.near(CosmeticMotion.bump(0.55, 0.5, 0.1), 0.5, 1e-9)
		check.equal(CosmeticMotion.bump(0.5, 0.5, 0), 0)
	end)

	test("a glint sweeps end to end in its share of the period, then rests out of sight", function()
		check.near(CosmeticMotion.glintAt(0, 3, 0.4, 0.1) :: number, -0.1, 1e-9)
		check.near(CosmeticMotion.glintAt(0.6, 3, 0.4, 0.1) :: number, 0.5, 1e-9)
		check.equal(CosmeticMotion.glintAt(1.3, 3, 0.4, 0.1), nil)
		check.near(CosmeticMotion.glintAt(3, 3, 0.4, 0.1) :: number, -0.1, 1e-9, "again next period")
		local heat = { style = "glint", period = 3, width = 0.1, sweep = 0.4 }
		check.equal(CosmeticMotion.heat(heat, 2, 0.5), 0, "nothing while it rests")
		check.near(CosmeticMotion.heat(heat, 0.6, 0.5), 1, 1e-9)
	end)

	test("coals and shimmer stay between their rest and full heat, and coals don't all pulse together", function()
		local coals = { style = "coals", period = 2.6, width = 0.1, spots = 6, low = 0.05 }
		local shimmer = { style = "shimmer", period = 3.5, width = 0.22, low = 0.1 }
		for t = 0, 30 do
			for u = 0, 20 do
				for _, look in { coals, shimmer } do
					local h = CosmeticMotion.heat(look :: any, t / 10, u / 20)
					check.truthy(h >= look.low - 1e-9 and h <= 1 + 1e-9, `{look.style} at {t}, {u}`)
				end
			end
		end
		-- Two coals' centres at the same moment
		local first = CosmeticMotion.heat(coals :: any, 0.7, 1 / 12)
		local second = CosmeticMotion.heat(coals :: any, 0.7, 3 / 12)
		check.truthy(math.abs(first - second) > 0.05)
		check.equal(CosmeticMotion.heat({ style = "none", period = 1, width = 1 }, 0, 0), 0)
	end)

	test("samples run evenly from 0 to 1, at least two", function()
		local list = CosmeticMotion.samples(5)
		check.equal(#list, 5)
		check.equal(list[1], 0)
		check.equal(list[5], 1)
		check.near(list[3], 0.5, 1e-9)
		check.equal(#CosmeticMotion.samples(0), 2)
	end)

	test("photosensitive: a pulse or glint is never faster than the flash limit", function()
		for _, rate in { 3, 2, 1 } do
			for _, period in { 0.05, 0.2, 1, 5 } do
				local safe = CosmeticMotion.safePeriod(period, rate)
				check.truthy(1 / safe <= rate + 1e-9)
				check.truthy(safe >= period)
			end
		end
		check.equal(CosmeticMotion.safePeriod(1, 0), math.huge, "no flashing at all")
	end)

	test("jitter stays in [-1, 1], holds between its steps and differs by seed", function()
		for k = 0, 100 do
			local v = CosmeticMotion.jitter(k / 37, 14, 1)
			check.truthy(v >= -1 and v <= 1)
		end
		check.equal(CosmeticMotion.jitter(0.001, 14, 1), CosmeticMotion.jitter(0.07, 14, 1), "one step")
		check.truthy(CosmeticMotion.jitter(0.5, 14, 1) ~= CosmeticMotion.jitter(0.5, 14, 2))
	end)

	test("a burst's share follows the effects level, and never vanishes entirely", function()
		check.equal(CosmeticMotion.share(100, 40, 40), 100)
		check.equal(CosmeticMotion.share(100, 20, 40), 50)
		check.equal(CosmeticMotion.share(100, 8, 40), 20)
		check.equal(CosmeticMotion.share(3, 1, 40), 1)
		check.equal(CosmeticMotion.share(0, 40, 40), 0)
		check.equal(CosmeticMotion.share(50, 80, 40), 50, "never more than asked")
	end)

	-- Theme.CosmeticMotion's numbers, read from the source (Lune can't load Theme's colours)
	local source = string.gsub(fs.readFile("src/Shared/Theme.luau"), "\r\n", "\n")
	local from = string.find(source, "\n\tCosmeticMotion = {\n", 1, true)
	assert(from, "Theme.CosmeticMotion not found")
	local section = string.sub(source, from, (string.find(source, "\n\t},\n", from, true)))

	test("Theme.CosmeticMotion: every animation period is at least a second, so nothing strobes", function()
		local count = 0
		for value in string.gmatch(section, "Period = ([%d%.]+)") do
			count += 1
			check.truthy(tonumber(value) :: number >= 1, `Period = {value}`)
		end
		check.truthy(count >= 8, "found the periods")
	end)

	test("Theme.CosmeticMotion: trail sparks live under half a second and stay small", function()
		for value in string.gmatch(section, "Lifetime = ([%d%.]+)") do
			check.truthy(tonumber(value) :: number <= 0.5, `Lifetime = {value}`)
		end
		for value in string.gmatch(section, "\t\t\t\t\tSize = ([%d%.]+)") do
			check.truthy(tonumber(value) :: number <= 1, `spark Size = {value} ball radii`)
		end
	end)

	test("Theme.CosmeticMotion: the cue ribbon is never wider than the shaft", function()
		local width = tonumber(string.match(section, "CueRibbonWidth = ([%d%.]+)")) :: number
		check.truthy(width > 0 and width <= 1)
	end)
end
