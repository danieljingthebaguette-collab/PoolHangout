--!strict
-- GAME_SPEC's "Leaving": who plays for a seat once its player has gone, and when that decides the game.
local Leaving = require("../src/Shared/Rules/Leaving")

local ALL_HUMAN = { true, true, true, true }

return function(test, check)
	test("a seat still in shoots for itself", function()
		check.equal(Leaving.shooterSeat(1, { "in", "in" }, 2), 1)
		check.equal(Leaving.shooterSeat(4, { "in", "in", "in", "in" }, 4), 4)
	end)

	test("on an open seat's turn the game waits, in 1v1 and in 2v2", function()
		check.equal(Leaving.shooterSeat(2, { "in", "open" }, 2), nil)
		check.equal(Leaving.shooterSeat(3, { "in", "in", "open", "in" }, 4), nil, "even with a teammate in")
	end)

	test("2v2: the teammate plays for a seat that left with Leave, or is gone after the wait", function()
		check.equal(Leaving.shooterSeat(3, { "in", "in", "left", "in" }, 4), 1)
		check.equal(Leaving.shooterSeat(1, { "gone", "in", "in", "in" }, 4), 3)
		check.equal(Leaving.shooterSeat(2, { "in", "left", "in", "in" }, 4), 4)
	end)

	test("2v2: with the teammate's seat open too, the game waits", function()
		check.equal(Leaving.shooterSeat(1, { "left", "in", "open", "in" }, 4), nil)
	end)

	test("1v1: a seat that's gone, with nobody to play for it, decides the game for the other side", function()
		check.equal(Leaving.verdict({ "in", "gone" }, 2, ALL_HUMAN), "A")
		check.equal(Leaving.verdict({ "left", "in" }, 2, ALL_HUMAN), "B", "Leave in 1v1 loses at once")
	end)

	test("1v1: while the leaver's seat is open the game goes on", function()
		check.equal(Leaving.verdict({ "in", "open" }, 2, ALL_HUMAN), nil)
	end)

	test("2v2: one player gone leaves the teammate playing; the whole side out loses", function()
		check.equal(Leaving.verdict({ "gone", "in", "in", "in" }, 4, ALL_HUMAN), nil)
		check.equal(Leaving.verdict({ "gone", "in", "left", "in" }, 4, ALL_HUMAN), "B")
		check.equal(Leaving.verdict({ "in", "left", "in", "gone" }, 4, ALL_HUMAN), "A")
	end)

	test("2v2: a side whose seats are all empty but one is still open waits for a taker", function()
		check.equal(Leaving.verdict({ "left", "in", "open", "in" }, 4, ALL_HUMAN), nil)
		check.equal(Leaving.sideStatus({ "left", "in", "open", "in" }, 4, "A"), "waiting")
	end)

	test("everyone gone resets the table, and Coach alone doesn't keep it going", function()
		check.equal(Leaving.verdict({ "open", "open" }, 2, ALL_HUMAN), "reset")
		check.equal(Leaving.verdict({ "left", "open" }, 2, ALL_HUMAN), "reset")
		-- A tester and Coach: the tester leaves the server
		check.equal(Leaving.verdict({ "open", "in" }, 2, { false, false } :: any), "reset")
		check.equal(Leaving.verdict({ "in", "in" }, 2, { true, false } :: any), nil)
	end)

	test("Take seat: the seat the game waits on first, then the first open seat, then a gone one", function()
		check.equal(Leaving.seatToTake({ "in", "in", "gone", "open" }, 4, 3), 3)
		check.equal(Leaving.seatToTake({ "in", "gone", "in", "open" }, 4, nil), 4)
		check.equal(Leaving.seatToTake({ "in", "gone", "in", "in" }, 4, nil), 2)
		check.equal(Leaving.seatToTake({ "in", "left", "in", "in" }, 4, nil), nil, "Leave's seat can't be taken")
		check.equal(Leaving.seatToTake({ "in", "in" }, 2, nil), nil)
	end)

	test("timeouts in a row: the configured count removes the player", function()
		local inRow, removed = Leaving.afterTimeout(nil, 2)
		check.equal(inRow, 1)
		check.truthy(not removed, "the first timeout only fouls")
		inRow, removed = Leaving.afterTimeout(inRow, 2)
		check.equal(inRow, 2)
		check.truthy(removed, "the second in a row removes")
		local _, removedAtThree = Leaving.afterTimeout(1, 3)
		check.truthy(not removedAtThree, "with 3 configured, two don't")
	end)

	test("a rematch needs every seat still held by its player", function()
		check.truthy(Leaving.allIn({ "in", "in" }, 2))
		check.truthy(not Leaving.allIn({ "in", "left" }, 2))
		check.truthy(not Leaving.allIn({ "in", "in", "gone", "in" }, 4))
	end)
end
