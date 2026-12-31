--!nocheck
-- What the server keeps for players who have left (cleanup audit, 2026-12-30). Skipped in Studio, where there's no
-- harness (tests/serverharness).
local Config = require("../src/Shared/Config")

local loaded, Harness = pcall(function()
	return require("./serverharness")
end)

return function(test, check)
	if not loaded then
		return
	end
	local c = Config.Progress.Coins
	local DAY = 86400

	local function game(a, b, seconds)
		return {
			id = "g" .. math.random(1, 1e9),
			seconds = seconds,
			winner = "A",
			bot = false,
			seats = {
				{ player = a, side = "A", shots = 9, sunk = 3, present = true, used = {} },
				{ player = b, side = "B", shots = 9, sunk = 3, present = true, used = {} },
			},
		}
	end

	test("a player who left is forgotten once their repeat window and day are over, and not before", function()
		-- Noon UTC, so the window ends the same day
		local h = Harness.new({ now = 20000 * DAY + DAY / 2 })
		local a, b, last = h.join(1), h.join(2), h.join(3)
		h.advance(1)
		h.finished(game(a, b, 300))
		check.equal((h.Progression.remembered()), 2)
		h.leave(a)
		h.leave(b)
		h.advance(1)
		check.equal((h.Progression.remembered()), 2, "still needed: they may come back")
		h.advance(DAY)
		h.leave(last)
		h.advance(1)
		check.equal(h.Progression.remembered(), 0)
		check.equal(#h.errors, 0, table.concat(h.errors, "; "))
	end)

	test("leaving and coming back inside the window doesn't reset the repeat rule", function()
		local h = Harness.new({ now = 20000 * DAY + DAY / 2 })
		local a, b = h.join(1), h.join(2)
		h.advance(1)
		-- Too short to be a real game, so repeats pay the repeat share
		local short = c.QualitySeconds - 10
		for _ = 1, c.RepeatFree or 3 do
			h.finished(game(a, b, short))
		end
		h.leave(a)
		h.advance(30)
		a = h.join(1)
		h.advance(30)
		local before = h.PlayerData.get(a).coins
		h.finished(game(a, b, short))
		h.advance(1)
		local _, last = h.got("CoinsEarned")
		check.truthy(table.find(last[2], "repeat"), "still counted as a repeat")
		check.truthy(h.PlayerData.get(a).coins > before)
	end)

	test("a player who left while Roblox was asked about them is sent nothing and kept nowhere", function()
		local h = Harness.new({ policyLatency = 5, policy = { ArePaidRandomItemsRestricted = true } })
		local a = h.join(1)
		h.advance(1)
		h.leave(a)
		h.advance(1)
		h.advance(10)
		local _, answers = h.Progression.remembered()
		check.equal(answers, 0)
	end)
end
