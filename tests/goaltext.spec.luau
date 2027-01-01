--!strict
-- The "Next up" goals' words (Client/GoalText), on Goals' own output.
local GoalText = require("../src/Client/GoalText")
local Goals = require("../src/Shared/Progress/Goals")

return function(test, check)
	test("a collection counts things, never wins", function()
		check.equal(
			GoalText.line({ kind = "collection", current = 1, target = 7, label = "Victory", id = "victory" }),
			"Victory poses · 1/7"
		)
		local Cosmetics = require("../src/Shared/Progress/Cosmetics")
		for kind in Cosmetics.KIND_NAMES do
			check.truthy(GoalText.COLLECTIONS[kind], `no collection words for {kind}`)
		end
	end)

	test("each kind reads plainly", function()
		check.equal(
			GoalText.line({ kind = "level", current = 40, target = 175, label = "Level 8" }),
			"135 XP to Level 8"
		)
		check.equal(
			GoalText.line({ kind = "box", current = 2, target = 5, label = "Cue Box" }),
			"3 games to your next free box"
		)
		check.equal(
			GoalText.line({ kind = "box", current = 4, target = 5, label = "Cue Box" }),
			"1 game to your next free box"
		)
		check.equal(GoalText.line({ kind = "collection", current = 4, target = 9, label = "Cues" }), "Cues · 4/9")
		check.equal(
			GoalText.line({ kind = "achievement", current = 0, target = 1, label = "First Win" }),
			"First Win · 0/1"
		)
		check.equal(
			GoalText.line({ kind = "achievement", current = 1, target = 5, label = "Level 5", text = "Reach level 5" }),
			"Reach level 5 · 1/5"
		)
		check.equal(
			GoalText.line({ kind = "afford", current = 120, target = 1500, label = "Walnut Cue" }),
			"1,380 Coins to Walnut Cue"
		)
		check.equal(
			GoalText.line({ kind = "afford", current = 2000, target = 1500, label = "Walnut Cue", affordable = true }),
			"You can get Walnut Cue"
		)
	end)

	test("no line mentions time, streaks or coming back", function()
		for _, kind in Goals.KINDS do
			local text = string.lower(GoalText.line({ kind = kind, current = 1, target = 3, label = "X" }))
			for _, word in { "day", "hour", "minute", "streak", "back", "left!", "hurry", "only" } do
				check.truthy(not string.find(text, word, 1, true), `{kind}: "{text}" has "{word}"`)
			end
		end
	end)

	test("bars are 0 to 1", function()
		check.equal(GoalText.share({ kind = "level", current = 50, target = 100, label = "" }), 0.5)
		check.equal(GoalText.share({ kind = "afford", current = 300, target = 100, label = "" }), 1)
		check.equal(GoalText.share({ kind = "box", current = 0, target = 0, label = "" }), 0)
		check.equal(GoalText.share({ kind = "box", current = 0 / 0, target = 3, label = "" }), 0)
	end)

	test("the top goals, plus an affordable buy", function()
		local all = {
			{ kind = "level", current = 90, target = 100, label = "Level 2" },
			{ kind = "box", current = 1, target = 5, label = "Cue Box" },
			{ kind = "collection", current = 4, target = 9, label = "Cues" },
			{ kind = "afford", current = 500, target = 300, label = "Walnut Cue", affordable = true },
		}
		local top = { all[1], all[3] }
		local shown = GoalText.pick(top, all, 2)
		check.equal(#shown, 3)
		check.equal(shown[3].kind, "afford")
		check.truthy(GoalText.ready(shown[3]))
		-- Already among the top: not twice
		local again = GoalText.pick({ all[4], all[1] }, all, 2)
		check.equal(#again, 2)
		-- Not affordable: left out
		all[4].affordable = false
		check.equal(#GoalText.pick(top, all, 2), 2)
		check.equal(#GoalText.pick({}, {}, 2), 0)
	end)
end
