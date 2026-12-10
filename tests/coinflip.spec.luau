--!strict
-- The coin flip that picks who breaks (GAME_SPEC: Starting a game): Red is side A, Blue side B, the winning side's
-- first seat breaks, and turns go round the seats from there as usual.
local TableFlow = require("../src/Shared/Rules/TableFlow")

return function(test, check)
	test("each face of the coin names one side: 1 is Red (A), 2 is Blue (B)", function()
		check.equal(TableFlow.coinSide(1), "A")
		check.equal(TableFlow.coinSide(2), "B")
	end)

	test("the winning side's first seat breaks, in 1v1 and 2v2", function()
		check.equal(TableFlow.coinBreaker("A"), 1, "Red: A1")
		check.equal(TableFlow.coinBreaker("B"), 2, "Blue: B1")
		for _, side in { "A", "B" } :: { any } do
			check.equal(TableFlow.sideOf(TableFlow.coinBreaker(side)), side, "the breaker plays for the winning side")
		end
	end)

	test("after the break, turns go round the seats from the breaker", function()
		-- 2v2, Blue won: B1 → A2 → B2 → A1 → B1
		local seat = TableFlow.coinBreaker("B")
		local order = { seat }
		for _ = 1, 4 do
			seat = TableFlow.nextTurn(seat, 4, false, false)
			table.insert(order, seat)
		end
		check.equal(table.concat(order, ","), "2,3,4,1,2")
		-- 2v2, Red won: A1 → B1 → A2 → B2
		seat = TableFlow.coinBreaker("A")
		order = { seat }
		for _ = 1, 3 do
			seat = TableFlow.nextTurn(seat, 4, false, false)
			table.insert(order, seat)
		end
		check.equal(table.concat(order, ","), "1,2,3,4")
		-- 1v1 alternates either way
		check.equal(TableFlow.nextTurn(TableFlow.coinBreaker("B"), 2, false, false), 1)
		check.equal(TableFlow.nextTurn(TableFlow.coinBreaker("A"), 2, false, false), 2)
	end)
end
