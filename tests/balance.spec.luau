--!strict
-- The P15 balance proposals (docs/PROGRESSION.md "Balance proposals, P15"): each off by default, so today's rewards are
-- unchanged, and each doing what it says when turned on.
local Boxes = require("../src/Shared/Progress/Boxes")
local Config = require("../src/Shared/Config")
local Rewards = require("../src/Shared/Progress/Rewards")

return function(test, check)
	local c = Config.Progress.Coins
	local function seat(id: number, side: Rewards.Side, shots: number, sunk: number, present: boolean?): Rewards.Seat
		return { id = id, side = side, shots = shots, sunk = sunk, present = present ~= false }
	end
	-- Runs `body` with `group[key] = value`, then puts the old value back even if a check fails
	local function with(group: { [string]: any }, key: string, value: any, body: () -> ())
		local old = group[key]
		group[key] = value
		local ok, err = pcall(body)
		group[key] = old
		if not ok then
			error(err, 0)
		end
	end

	test("every proposal is off by default", function()
		check.equal(c.FewShotsPay, false)
		check.equal(c.TeamPots, false)
		check.equal(c.LossBonus, 0)
		check.equal(c.NewPlayerGames, 0)
		check.equal(Config.Progress.Boxes.FirstBoxAt, 0)
	end)

	-- The other side ran the table: a real-length game, nobody left, the loser took 2 shots
	local runOut: Rewards.Game = {
		seconds = 200,
		winner = "A",
		bot = false,
		allPresent = true,
		seats = { seat(1, "A", 9, 7), seat(2, "B", 2, 1) },
	}

	test("FewShotsPay: off, a run-out loser is idle and the winner gets no bonus; on, both are paid", function()
		local today = Rewards.forGame(runOut, {})
		check.equal(today[2].coins, 0)
		check.truthy(table.find(today[2].why, "idle") ~= nil)
		check.truthy(table.find(today[1].why, "noWinBonus") ~= nil)
		with(c, "FewShotsPay", true, function()
			local paid = Rewards.forGame(runOut, {})
			check.equal(paid[2].coins, c.Complete + 1 * c.PerPot)
			check.equal(paid[1].coins, c.Complete + 7 * c.PerPot + c.Win)
			-- Not for a short game, a game someone left, or a player who never shot
			local short = table.clone(runOut)
			short.seconds = c.QualitySeconds - 1
			check.equal(Rewards.forGame(short, {})[2].coins, 0)
			local none: Rewards.Game = table.clone(runOut)
			none.seats = { seat(1, "A", 9, 7), seat(2, "B", 0, 0) }
			check.equal(Rewards.forGame(none, {})[2].coins, 0)
			check.truthy(table.find(Rewards.forGame(none, {})[1].why, "noWinBonus") ~= nil)
		end)
	end)

	-- 2v2: side A sank 7 between them (4 + 3), side B 3 (2 + 1)
	local team: Rewards.Game = {
		seconds = 330,
		winner = "A",
		bot = false,
		allPresent = true,
		seats = { seat(1, "A", 7, 4), seat(2, "B", 7, 2), seat(3, "A", 7, 3), seat(4, "B", 7, 1) },
	}

	test("TeamPots: off, each counts their own pots; on, their side's, capped; 1v1 unchanged", function()
		local today = Rewards.forGame(team, {})
		check.equal(today[1].pots, 4)
		check.equal(today[3].coins, c.Complete + 3 * c.PerPot + c.Win)
		with(c, "TeamPots", true, function()
			local paid = Rewards.forGame(team, {})
			check.equal(paid[1].pots, 7)
			check.equal(paid[3].coins, c.Complete + 7 * c.PerPot + c.Win)
			check.equal(paid[4].coins, c.Complete + 3 * c.PerPot)
			local oneVsOne = Rewards.forGame({
				seconds = 300,
				winner = "A",
				bot = false,
				allPresent = true,
				seats = { seat(1, "A", 12, 5), seat(2, "B", 12, 3) },
			}, {})
			check.equal(oneVsOne[1].pots, 5)
			check.equal(oneVsOne[2].pots, 3)
		end)
	end)

	test("LossBonus pays the losing side who finished, never the winner, a leaver or an idler", function()
		with(c, "LossBonus", 5, function()
			local paid = Rewards.forGame(team, {})
			check.equal(paid[2].coins, c.Complete + 2 * c.PerPot + 5)
			check.equal(paid[1].coins, c.Complete + 4 * c.PerPot + c.Win)
			check.equal(Rewards.forGame(runOut, {})[2].coins, 0, "idle still pays nothing")
		end)
	end)

	test(
		"NewPlayerBonus: a player's first NewPlayerGames paid games pay more, then never again, inside the cap",
		function()
			with(c, "NewPlayerGames", 10, function()
				with(c, "NewPlayerBonus", 10, function()
					local base = c.Complete + 4 * c.PerPot + c.Win
					check.equal(
						Rewards.forGame(team, { [1] = { earnedToday = 0, repeats = 0, paidGames = 0 } })[1].coins,
						base + 10
					)
					check.equal(
						Rewards.forGame(team, { [1] = { earnedToday = 0, repeats = 0, paidGames = 9 } })[1].coins,
						base + 10
					)
					check.equal(
						Rewards.forGame(team, { [1] = { earnedToday = 0, repeats = 0, paidGames = 10 } })[1].coins,
						base
					)
					check.equal(
						Rewards.forGame(team, { [1] = { earnedToday = c.DailyCap - 3, repeats = 0, paidGames = 0 } })[1].coins,
						3,
						"the daily cap still holds"
					)
					-- P17: the "welcome" tag says why, only while the bonus applies
					local welcomed = Rewards.forGame(team, { [1] = { earnedToday = 0, repeats = 0, paidGames = 3 } })[1]
					check.truthy(table.find(welcomed.why, "welcome") ~= nil)
					local later = Rewards.forGame(team, { [1] = { earnedToday = 0, repeats = 0, paidGames = 10 } })[1]
					check.equal(table.find(later.why, "welcome"), nil)
				end)
			end)
		end
	)

	test("FirstBoxAt: one early box, then the usual schedule from the next box", function()
		local every = Config.Progress.Boxes.GamesPerBox
		check.equal(Boxes.earned(2), nil, "off")
		with(Config.Progress.Boxes, "FirstBoxAt", 2, function()
			check.equal(Boxes.earned(1), nil)
			check.equal(Boxes.earned(2), Boxes.ORDER[1])
			check.equal(Boxes.earned(3), nil)
			check.equal(Boxes.earned(every), Boxes.ORDER[2])
			check.equal(Boxes.earned(every * 2), Boxes.ORDER[3])
		end)
		with(Config.Progress.Boxes, "FirstBoxAt", every, function()
			check.equal(Boxes.earned(every), Boxes.ORDER[1], "at or past GamesPerBox it does nothing")
		end)
	end)
end
