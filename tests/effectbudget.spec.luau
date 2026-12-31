--!strict
-- How much of the effects each screen gets (Shared/EffectBudget), and the photosensitive rule
local Config = require("../src/Shared/Config")
local EffectBudget = require("../src/Shared/EffectBudget")

local function caps(quality: number, phone: boolean?, motion: boolean?, flashes: boolean?): EffectBudget.Caps
	return EffectBudget.caps({
		quality = quality,
		phone = phone == true,
		reducedMotion = motion == true,
		reducedFlashes = flashes,
	})
end

return function(test, check)
	test("the graphics level picks the level: low minimal, middle reduced, high and automatic full", function()
		local want = { [0] = "full", "minimal", "minimal", "minimal", "reduced", "reduced", "reduced" }
		for quality = 0, 10 do
			check.equal(caps(quality).level, want[quality] or "full", `level {quality}`)
		end
	end)

	test("a phone gets one level less, never below minimal", function()
		check.equal(caps(0, true).level, "reduced")
		check.equal(caps(10, true).level, "reduced")
		check.equal(caps(5, true).level, "minimal")
		check.equal(caps(1, true).level, "minimal")
	end)

	test("nonsense graphics levels read as automatic or clamp", function()
		check.equal(EffectBudget.level({ quality = 0 / 0, phone = false, reducedMotion = false }), "full")
		check.equal(EffectBudget.level({ quality = 99, phone = false, reducedMotion = false }), "full")
		check.equal(EffectBudget.level({ quality = -4, phone = false, reducedMotion = false }), "full")
		check.equal(EffectBudget.level({ quality = "x" :: any, phone = false, reducedMotion = false }), "full")
	end)

	test("each level is Config's, and lower levels never get more", function()
		local full, reduced, minimal = caps(10), caps(5), caps(2)
		for _, pair in { { full, "full" }, { reduced, "reduced" }, { minimal, "minimal" } } do
			local set = Config.Effects.Levels[pair[2]]
			check.equal(pair[1].particles, set.Particles)
			check.equal(pair[1].effects, set.Effects)
			check.equal(pair[1].trailSegments, set.TrailSegments)
			check.equal(pair[1].lights, set.Lights)
		end
		for _, field in { "particles", "effects", "trailSegments", "flashRate" } do
			check.truthy((full :: any)[field] >= (reduced :: any)[field], field)
			check.truthy((reduced :: any)[field] >= (minimal :: any)[field], field)
		end
		check.equal(minimal.lights, false)
		check.equal(minimal.screenFlashes, false)
		check.equal(minimal.camera, false)
	end)

	test("photosensitive: nothing ever flashes more than 3 times a second, at any level or setting", function()
		check.truthy(Config.Effects.MaxFlashRate <= 3)
		for quality = 0, 10 do
			for _, phone in { false, true } do
				for _, motion in { false, true } do
					for _, flashes in { false, true } do
						local each = caps(quality, phone, motion, flashes)
						check.truthy(each.flashRate <= 3, `level {quality}: {each.flashRate}`)
						check.truthy(each.flashRate >= 0)
					end
				end
			end
		end
	end)

	test("photosensitive: reduced flashing or Reduced motion means no full-screen flashes and slow flashing", function()
		for quality = 0, 10 do
			for _, phone in { false, true } do
				for _, settings in { { false, true }, { true, false }, { true, true } } do
					local each = caps(quality, phone, settings[1], settings[2])
					check.equal(each.screenFlashes, false, `level {quality}`)
					check.truthy(each.flashRate <= Config.Effects.ReducedFlashRate)
				end
			end
		end
		check.equal(caps(10).screenFlashes, true, "allowed otherwise at full")
	end)

	test("Reduced motion turns camera emphasis off; reduced flashing alone leaves it", function()
		check.equal(caps(10).camera, true)
		check.equal(caps(10, false, true).camera, false)
		check.equal(caps(10, false, false, true).camera, true)
	end)

	test("a pool reuses what's released, caps what's out, and destroys past what it keeps", function()
		local made, destroyed, limit = 0, 0, 3
		local pool = EffectBudget.pool(
			function()
				made += 1
				return { id = made }
			end,
			function(item)
				item.reset = true
			end,
			function()
				destroyed += 1
			end,
			2,
			function()
				return limit
			end
		)
		local a, b, c = pool.acquire(), pool.acquire(), pool.acquire()
		check.truthy(a and b and c)
		check.equal(pool.acquire(), nil, "past the effects cap")
		pool.release(a :: any)
		pool.release(a :: any) -- twice does nothing more
		check.equal(pool.out(), 2)
		local again = pool.acquire()
		check.equal(again, a, "reused")
		check.equal((again :: any).reset, true)
		check.equal(made, 3)
		pool.release(a :: any)
		pool.release(b :: any)
		pool.release(c :: any)
		check.equal(pool.waiting(), 2)
		check.equal(destroyed, 1, "the third past keep")
		pool.release({} :: any) -- not the pool's
		check.equal(destroyed, 1)
		pool.clear()
		check.equal(destroyed, 3)
		check.equal(pool.waiting(), 0)
		limit = 0
		check.equal(pool.acquire(), nil, "the cap is read fresh")
	end)

	test("caps are frozen and shared: read every frame without a copy, changed by nobody", function()
		local a = caps(10)
		check.truthy(table.isfrozen(a))
		check.errors(function()
			(a :: any).particles = 999
		end, "a caller can't raise everyone's cap")
		check.equal(a.particles, Config.Effects.Levels.full.Particles)
	end)

	test("one count of effects at once for the whole screen, its cap read at each take", function()
		local slots = EffectBudget.slots()
		check.truthy(slots.take(2))
		check.truthy(slots.take(2))
		check.equal(slots.take(2), false, "past the cap")
		check.truthy(slots.take(3), "a higher cap read fresh")
		check.equal(slots.live(), 3)
		slots.give()
		slots.give()
		slots.give()
		slots.give() -- one too many never goes below 0
		check.equal(slots.live(), 0)
		check.equal(slots.take(0), false, "minimal with no room")
	end)

	test("the flash count covers every module's flashes in the last second, never above 3", function()
		local flashes = EffectBudget.flashes()
		check.truthy(flashes.allow(0, 3))
		check.truthy(flashes.allow(0.1, 3))
		check.truthy(flashes.allow(0.2, 3))
		check.equal(flashes.allow(0.3, 3), false, "a 4th inside the second")
		check.equal(flashes.allow(0.4, 10), false, "a rate over the rule still stops at 3")
		check.truthy(flashes.allow(1.05, 3), "the first has left the second")
		local calm = EffectBudget.flashes()
		check.truthy(calm.allow(0, 1))
		check.equal(calm.allow(0.9, 1), false, "reduced flashing: 1 a second")
		check.truthy(calm.allow(1, 1))
		-- A long run never keeps more than a second of history
		local long = EffectBudget.flashes()
		local allowed = 0
		for step = 0, 600 do
			if long.allow(step / 60, 3) then
				allowed += 1
			end
		end
		check.truthy(allowed <= 3 * 11, "at most 3 a second over 10 s")
	end)
end
