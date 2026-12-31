--!strict
-- The game-feel effects' numbers (Client/FeelMaths): intensity from speed, piece budgets, effect slots, the flash
-- limit and the rail loop.
local FeelMaths = require("../src/Client/FeelMaths")

return function(test, check)
	test("intensity: nothing under the threshold, full at full power, held above it", function()
		check.equal(FeelMaths.intensity(0.3, 0.5), 0)
		check.equal(FeelMaths.intensity(0.5, 0.5), 0)
		check.near(FeelMaths.intensity(0.75, 0.5), 0.5, 1e-12)
		check.equal(FeelMaths.intensity(1, 0.5), 1)
		check.equal(FeelMaths.intensity(2.5, 0.5), 1)
		check.equal(FeelMaths.intensity(0 / 0, 0.5), 0)
	end)

	test("only the break and Power Shots past 100% count as big", function()
		check.equal(FeelMaths.big(1, 0.05), false)
		check.equal(FeelMaths.big(1.04, 0.05), false)
		check.equal(FeelMaths.big(1.5, 0.05), true)
	end)

	test("pieces scale with intensity and never pass the screen's cap", function()
		check.equal(FeelMaths.pieces(3, 5, 0, 40), 3)
		check.equal(FeelMaths.pieces(3, 5, 1, 40), 5)
		check.equal(FeelMaths.pieces(6, 30, 1, 8), 8)
		check.equal(FeelMaths.pieces(6, 30, 1, 0), 0)
		check.equal(FeelMaths.pieces(3, 5, 7, 40), 5)
	end)

	test("a strike reads as the break, a power strike, a puff or nothing", function()
		check.equal(FeelMaths.strike(2.5, true, 0.15, 0.05), "break")
		check.equal(FeelMaths.strike(0.3, true, 0.15, 0.05), "break")
		check.equal(FeelMaths.strike(1.4, false, 0.15, 0.05), "power")
		check.equal(FeelMaths.strike(1, false, 0.15, 0.05), "puff")
		check.equal(FeelMaths.strike(0.1, false, 0.15, 0.05), "none")
	end)

	test("effects at once stay under the cap, and a slot comes back", function()
		local slots = FeelMaths.slots()
		for _ = 1, 4 do
			check.truthy(FeelMaths.take(slots, 4), "under the cap")
		end
		check.equal(FeelMaths.take(slots, 4), false)
		FeelMaths.give(slots)
		check.truthy(FeelMaths.take(slots, 4), "a freed slot")
		-- A smaller cap read later (a phone turned round) refuses at once
		check.equal(FeelMaths.take(slots, 2), false)
		for _ = 1, 10 do
			FeelMaths.give(slots)
		end
		check.equal(slots.live, 0)
	end)

	test("never more than the flash rate in any second", function()
		local history = {}
		check.truthy(FeelMaths.flash(history, 0, 3))
		check.truthy(FeelMaths.flash(history, 0.1, 3))
		check.truthy(FeelMaths.flash(history, 0.2, 3))
		check.equal(FeelMaths.flash(history, 0.5, 3), false)
		-- A second after the first, one more is allowed
		check.truthy(FeelMaths.flash(history, 1.0, 3))
		check.equal(FeelMaths.flash(history, 1.05, 3), false)
		local calm = {}
		check.truthy(FeelMaths.flash(calm, 0, 1))
		check.equal(FeelMaths.flash(calm, 0.9, 1), false)
		check.truthy(FeelMaths.flash(calm, 1.0, 1))
	end)

	test("a ring's pieces spread evenly", function()
		check.near(FeelMaths.around(1, 4, 0), 0, 1e-12)
		check.near(FeelMaths.around(3, 4, 0), math.pi, 1e-12)
	end)

	test("the rail loop goes round the table and comes back to its start", function()
		local x, y = FeelMaths.railPoint(0, 16, 8)
		check.near(x, 0, 1e-9)
		check.near(y, -4, 1e-9)
		x, y = FeelMaths.railPoint(1, 16, 8)
		check.near(x, 0, 1e-9)
		check.near(y, -4, 1e-9)
		-- A quarter of the way (12 of 48): the top right corner is 8 along, then 4 down the end
		x, y = FeelMaths.railPoint(0.25, 16, 8)
		check.near(x, 8, 1e-9)
		check.near(y, 0, 1e-9)
		for i = 0, 99 do
			local px, py = FeelMaths.railPoint(i / 100, 16, 8)
			check.truthy(math.abs(px) <= 8 + 1e-9 and math.abs(py) <= 4 + 1e-9, "on the loop")
			check.truthy(math.abs(math.abs(px) - 8) < 1e-9 or math.abs(math.abs(py) - 4) < 1e-9, "on an edge")
		end
	end)
end
