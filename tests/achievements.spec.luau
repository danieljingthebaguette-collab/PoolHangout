--!strict
-- Achievements (Shared/Progress/Achievements) and the save record's version 4 fields.
local Achievements = require("../src/Shared/Progress/Achievements")
local Config = require("../src/Shared/Config")
local SaveData = require("../src/Shared/SaveData")

return function(test, check)
	local function byId(list: { Achievements.Achievement }): { [string]: boolean }
		local out = {}
		for _, a in list do
			out[a.id] = true
		end
		return out
	end

	test("every achievement has a unique id, a known counter, a goal and Coins", function()
		local seen = {}
		for _, a in Achievements.LIST do
			check.equal(seen[a.id], nil, "duplicate " .. a.id)
			seen[a.id] = true
			check.truthy(table.find({ "realGames", "realWins", "pots", "level" }, a.stat) ~= nil, a.id)
			check.truthy(a.goal >= 1 and a.coins >= 0, a.id)
		end
	end)

	test("only real games count: Coach, short, left and idle games add nothing", function()
		local record = SaveData.new()
		for _, reason in { "bot", "short", "left", "idle" } do
			Achievements.countGame(record, { reason }, 7, true)
		end
		check.equal(record.stats.realGames, 0)
		check.equal(record.stats.realWins, 0)
		check.equal(record.stats.pots, 0)
		Achievements.countGame(record, { "complete", "win" }, 3, true)
		Achievements.countGame(record, { "complete" }, 99, false)
		check.equal(record.stats.realGames, 2)
		check.equal(record.stats.realWins, 1)
		check.equal(record.stats.pots, 3 + 15, "one game counts at most 15 pots")
	end)

	test("a win the other side barely played (no win bonus) is a real game but not a real win", function()
		-- P15: an idle second account let a quick win count toward First Win and Ten Wins though the end screen
		-- said the win paid no bonus
		local record = SaveData.new()
		Achievements.countGame(record, { "complete", "noWinBonus" }, 7, true)
		check.equal(record.stats.realGames, 1)
		check.equal(record.stats.realWins, 0)
		check.equal(record.stats.pots, 7)
		check.equal(byId(Achievements.award(record, 9, 1, 0)).firstWin, nil)
	end)

	test("a reached achievement pays once, and never again", function()
		local record = SaveData.new()
		Achievements.countGame(record, { "complete", "win" }, 2, true)
		local first = Achievements.award(record, 42, 1, 1000)
		check.truthy(byId(first).firstWin, "the first real win")
		local firstWin = Achievements.get("firstWin") :: Achievements.Achievement
		check.equal(record.coins, firstWin.coins)
		check.equal(#Achievements.award(record, 42, 1, 2000), 0, "nothing new")
		check.equal(record.coins, firstWin.coins, "not paid twice")
		check.truthy(table.find(record.achievements, "firstWin") ~= nil)
	end)

	test("level goals use the XP level, and a record that already has the id isn't paid", function()
		local record = SaveData.new()
		record.achievements = { "level5" }
		local got = byId(Achievements.award(record, 7, 10, 0))
		check.equal(got.level5, nil)
		check.truthy(got.level10)
		check.equal(record.coins, (Achievements.get("level10") :: Achievements.Achievement).coins)
	end)

	test("with the flag off nothing is earned", function()
		local flags = Config.Progress.Achievements :: any
		flags.Enabled = false
		local record = SaveData.new()
		Achievements.countGame(record, { "complete", "win" }, 2, true)
		local got = #Achievements.award(record, 1, 99, 0)
		flags.Enabled = true
		check.equal(got, 0)
		check.equal(record.coins, 0)
	end)

	test("version 4: a version 3 record gains the counters and an empty list; damaged values are cleaned", function()
		local old = SaveData.migrate({ version = 3, xp = 300, stats = { games = 5 } })
		check.equal(old.version, SaveData.VERSION)
		check.equal(old.stats.games, 5)
		check.equal(old.stats.realGames, 0)
		check.equal(#old.achievements, 0)
		check.equal(old.xp, 300)
		local damaged =
			SaveData.migrate({ version = 4, achievements = { "firstWin", 5, "firstWin" }, stats = { pots = -3 } })
		check.equal(#damaged.achievements, 1)
		check.equal(damaged.stats.pots, 0)
	end)

	test("progress lists every achievement with its value capped at the goal", function()
		local list = Achievements.progress({ realGames = 12, realWins = 0, pots = 0, level = 1 }, { "regular" })
		check.equal(#list, #Achievements.LIST)
		for _, row in list do
			if row.id == "regular" then
				check.equal(row.value, 10)
				check.truthy(row.done)
			end
		end
	end)
end
