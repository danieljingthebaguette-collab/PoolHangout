--!strict
-- Ability mastery (Shared/Progress/Mastery) and the record's mastery field.
local Config = require("../src/Shared/Config")
local Mastery = require("../src/Shared/Progress/Mastery")
local SaveData = require("../src/Shared/SaveData")

return function(test, check)
	local tiers = Config.Progress.Mastery.Tiers

	test("tiers: 0 uses is tier 0, each threshold reaches the next, the top tier stops", function()
		local tier, into, need = Mastery.tier(0)
		check.equal(tier, 0)
		check.equal(into, 0)
		check.equal(need, tiers[1])
		tier, into = Mastery.tier(tiers[1])
		check.equal(tier, 1)
		check.equal(into, 0)
		local top, _, left = Mastery.tier(1e9)
		check.equal(top, #tiers)
		check.equal(left, 0)
	end)

	test("only real games count, unknown abilities are ignored, and one game counts at most the cap", function()
		local mastery = {}
		Mastery.countGame(mastery, { "bot" }, { powerShot = 3 })
		check.equal(mastery.powerShot, nil, "a game with Coach")
		Mastery.countGame(mastery, { "complete" }, { powerShot = 99, notAnAbility = 4 })
		check.equal(mastery.powerShot, Config.Progress.Mastery.PerGameCap)
		check.equal(mastery.notAnAbility, nil)
	end)

	test("reaching a threshold reports the new tier once", function()
		local mastery = { freeze = tiers[1] - 1 }
		local raised = Mastery.countGame(mastery, { "complete" }, { freeze = 1 })
		check.equal(#raised, 1)
		check.equal(raised[1].id, "freeze")
		check.equal(raised[1].tier, 1)
		check.equal(#Mastery.countGame(mastery, { "complete" }, { freeze = 1 }), 0)
	end)

	test("the record: new players have none; damaged entries are cleaned", function()
		check.equal(next(SaveData.new().mastery), nil)
		local cleaned =
			SaveData.migrate({ version = 4, mastery = { freeze = 7.9, powerShot = -2, [5] = 3, oilSlick = "x" } })
		check.equal(cleaned.mastery.freeze, 7)
		check.equal(cleaned.mastery.powerShot, 0)
		check.equal(cleaned.mastery.oilSlick, 0)
		check.equal(cleaned.mastery[5 :: any], nil)
	end)
end
