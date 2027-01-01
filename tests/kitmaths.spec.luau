--!strict
-- The kit's tooltip placement (Client/KitMaths): over its target, inside the screen, its pointer at the target.
local KitMaths = require("../src/Client/KitMaths")

return function(test, check)
	test("tooltip: centred over its target, pointing at its middle", function()
		local x, y, pointer, under =
			KitMaths.tip({ x = 400, y = 300, width = 80, height = 40 }, 200, 28, 9, 8, 12, 1000)
		check.equal(x, 340)
		check.equal(y, 300 - 9 - 28)
		check.equal(pointer, 100)
		check.equal(under, false)
	end)

	test("a pinned panel's top edge stays put whatever its height", function()
		local look = { TopShare = 0.1, BottomShare = 0.04 }
		for _, height in { 120, 300, 480 } do
			local centre, tallest = KitMaths.pinned(623, height, look)
			check.near(centre - height / 2, 62.3, 1e-9)
			check.near(tallest, 623 * 0.86, 1e-9)
		end
	end)

	test("panel header by touch: a thumb-sized close button inside it at every scale", function()
		-- Theme.Menu's Close and Header
		for scale = 0.3, 1.5, 0.1 do
			local close, header = KitMaths.touchHeader(36, 60, 44, scale)
			check.truthy(close * scale >= 44 - 1e-9, `close {close * scale} px at {scale}`)
			check.truthy(header >= close and header >= 60, `header {header} at {scale}`)
		end
		local close, header = KitMaths.touchHeader(36, 60, 44, 1.5)
		check.equal(close, 36)
		check.equal(header, 60)
	end)

	test("tooltip: goes under a target at the top of the screen", function()
		local _, y, _, under = KitMaths.tip({ x = 400, y = 20, width = 80, height = 40 }, 200, 28, 9, 8, 12, 1000)
		check.equal(under, true)
		check.equal(y, 20 + 40 + 9)
	end)

	test("tooltip: stays on screen at either side, still pointing at its target", function()
		for _, targetX in { 0, 30, 500, 900, 960 } do
			local target = { x = targetX, y = 300, width = 40, height = 40 }
			local x, _, pointer = KitMaths.tip(target, 260, 28, 9, 8, 12, 1000)
			check.truthy(x >= 8 and x + 260 <= 992, `on screen at {targetX}`)
			check.truthy(pointer >= 12 and pointer <= 248, `pointer on the card at {targetX}`)
			if targetX > 0 and targetX < 960 then
				check.near(x + pointer, targetX + 20, 1e-9)
			end
		end
	end)
end
