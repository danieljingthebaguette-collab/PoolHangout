--!strict
-- XP and levels (Shared/Progress/Levels) and the save record's XP (SaveData version 3).
local Config = require("../src/Shared/Config")
local Levels = require("../src/Shared/Progress/Levels")
local SaveData = require("../src/Shared/SaveData")

return function(test, check)
	local x = Config.Progress.Xp

	test("a real game gives XP; a game with Coach, a short, left or idle one gives none", function()
		check.equal(Levels.forGame({ "complete" }, 3, false), x.Complete + 3 * x.PerPot)
		check.equal(Levels.forGame({ "complete", "win" }, 0, true), x.Complete + x.Win)
		for _, reason in { "bot", "short", "left", "idle" } do
			check.equal(Levels.forGame({ reason }, 7, true), 0, reason)
		end
	end)

	test("pots count up to the cap, and the same opponents again cut XP like Coins", function()
		check.equal(Levels.forGame({ "complete" }, 99, false), x.Complete + x.PotCap * x.PerPot)
		check.equal(Levels.forGame({ "complete" }, -5, false), x.Complete, "never negative")
		local full = Levels.forGame({ "complete", "win" }, 2, true)
		check.equal(
			Levels.forGame({ "complete", "win", "repeat" }, 2, true),
			math.floor(full * Config.Progress.Coins.RepeatShare)
		)
		check.equal(Levels.forGame({ "complete", "cap" }, 0, false), x.Complete, "the daily Coin cap doesn't stop XP")
	end)

	test("levels: 0 XP is level 1, each level needs a little more, and the top level stops", function()
		local level, into, need = Levels.of(0)
		check.equal(level, 1)
		check.equal(into, 0)
		check.equal(need, x.LevelBase)
		level, into = Levels.of(x.LevelBase)
		check.equal(level, 2)
		check.equal(into, 0)
		check.equal(Levels.toNext(2), x.LevelBase + x.LevelStep)
		level, into = Levels.of(x.LevelBase + x.LevelBase + x.LevelStep - 1)
		check.equal(level, 2)
		check.equal(into, x.LevelBase + x.LevelStep - 1)
		local top, _, left = Levels.of(1e12)
		check.equal(top, x.MaxLevel)
		check.equal(left, 0)
	end)

	test("the save record: new players start at 0 XP, a version 2 record gains it, damaged XP is cleaned", function()
		check.equal(SaveData.new().xp, 0)
		local old = SaveData.migrate({ version = 2, coins = 30 })
		check.equal(old.xp, 0)
		check.equal(old.coins, 30)
		check.equal(old.version, SaveData.VERSION)
		check.equal(SaveData.migrate({ version = 3, xp = 512.7 }).xp, 512)
		check.equal(SaveData.migrate({ version = 3, xp = -4 }).xp, 0)
		check.equal(SaveData.migrate({ version = 3, xp = "lots" }).xp, 0)
	end)
end
