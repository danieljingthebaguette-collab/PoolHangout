--!strict
-- The shared UI motion's curves (Client/MotionMaths): exact ends, the spring's overshoot, count-ups and staggering.
local MotionMaths = require("../src/Client/MotionMaths")

return function(test, check)
	test("curves start at 0 and end at exactly 1, clamped outside", function()
		check.equal(MotionMaths.out(0), 0)
		check.equal(MotionMaths.out(1), 1)
		check.equal(MotionMaths.out(-1), 0)
		check.equal(MotionMaths.out(2), 1)
		for _, overshoot in { 0, 1.7, 2.5 } do
			check.near(MotionMaths.back(0, overshoot), 0, 1e-12, `back({overshoot}) at 0`)
			check.near(MotionMaths.back(1, overshoot), 1, 1e-12, `back({overshoot}) at 1`)
		end
	end)

	test("ease out rises the whole way without passing 1", function()
		local last = 0
		for i = 1, 100 do
			local value = MotionMaths.out(i / 100)
			check.truthy(value >= last and value <= 1, `out at {i / 100}`)
			last = value
		end
	end)

	test("the spring overshoots by about its strength and settles; 0 never overshoots", function()
		local peak = 0
		for i = 0, 1000 do
			peak = math.max(peak, MotionMaths.back(i / 1000, 1.70158))
		end
		check.near(peak, 1.1, 0.005, "the classic back curve peaks about 10% past")
		for i = 0, 100 do
			check.truthy(MotionMaths.back(i / 100, 0) <= 1 + 1e-12, `no overshoot at {i / 100}`)
		end
	end)

	test("a count-up rises in whole numbers and lands exactly on the total", function()
		local last = 0
		for i = 0, 60 do
			local shown = MotionMaths.count(0, 49, i / 60)
			check.equal(shown, math.floor(shown), "whole numbers")
			check.truthy(shown >= last and shown <= 49, `count at {i}`)
			last = shown
		end
		check.equal(MotionMaths.count(0, 49, 1), 49)
		check.equal(MotionMaths.count(10, 3, 1), 3)
		check.equal(MotionMaths.count(5, 5, 0.3), 5)
	end)

	test("a box's shake starts and ends still and grows", function()
		check.near(MotionMaths.shake(0, 5, 1, 7), 0, 1e-9)
		check.near(MotionMaths.shake(1, 5, 1, 7), 0, 1e-9)
		-- Each back-and-forth's peak is bigger than the one before
		local last = 0
		for cycle = 0, 4 do
			local peak = math.abs(MotionMaths.shake((cycle + 0.25) / 5, 5, 1, 7))
			check.truthy(peak > last, `peak {cycle}`)
			last = peak
		end
		check.truthy(last <= 7, "never past its largest")
	end)

	test("a pulse goes up once and back to 0", function()
		check.equal(MotionMaths.pulse(0), 0)
		check.near(MotionMaths.pulse(0.5), 1, 1e-12)
		check.near(MotionMaths.pulse(1), 0, 1e-9)
	end)

	test("effect counts are cut down to the budget, never over it", function()
		local kept = MotionMaths.budget({ 10, 20, 30 }, 60)
		check.equal(kept[1] + kept[2] + kept[3], 60)
		local cut = MotionMaths.budget({ 40, 40, 40 }, 60)
		check.truthy(cut[1] + cut[2] + cut[3] <= 60, "within the cap")
		check.equal(cut[1], 20)
		local none = MotionMaths.budget({ 0, -3 }, 10)
		check.equal(none[1], 0)
		check.equal(none[2], 0)
	end)

	test("a stagger is evenly spaced and squeezed so the last starts by the longest wait", function()
		check.equal(MotionMaths.stagger(1, 1, 0.06, 0.5), 0)
		check.near(MotionMaths.stagger(3, 4, 0.06, 0.5), 0.12, 1e-12)
		-- 21 rows at 0.06 would take 1.2 s: squeezed to 0.5
		check.near(MotionMaths.stagger(21, 21, 0.06, 0.5), 0.5, 1e-12)
		check.near(MotionMaths.stagger(11, 21, 0.06, 0.5), 0.25, 1e-12)
	end)
end
