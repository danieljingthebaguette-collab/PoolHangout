--!strict
-- The normal pool tutorial's step machine (Shared/Rules/Tutorial): order, early actions, the 8's retry, skip and the
-- one-off reward.
local Tutorial = require("../src/Shared/Rules/Tutorial")

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

local function run(events: { string }): (Tutorial.State, { string })
	local state = Tutorial.new()
	local all: { string } = {}
	for _, event in events do
		local _, result = Tutorial.advance(state, event)
		for _, action in result.actions do
			table.insert(all, action)
		end
	end
	return state, all
end

return function(test, check)
	test("the steps go in the storyboard's order, and the 8 finishes it", function()
		local state = Tutorial.new()
		local order = {}
		for _, step in Tutorial.STEPS do
			table.insert(order, step.id)
		end
		check.equal(table.concat(order, ","), "join,breakShot,spin,groups,keepShooting,ballInHand,view,eight")
		for _, step in Tutorial.STEPS do
			check.equal((Tutorial.current(state) :: Tutorial.Step).id, step.id)
			Tutorial.advance(state, step.waitsFor)
		end
		check.truthy(state.finished)
		check.equal(Tutorial.current(state), nil)
	end)

	test("an event for a later step waits, then that step is skipped", function()
		local state = run({ "joined", "viewToggled" })
		check.equal((Tutorial.current(state) :: Tutorial.Step).id, "breakShot", "F early doesn't jump ahead")
		for _, event in { "shotTaken", "spinSet", "groupSet", "keptTurn", "placedCue" } do
			Tutorial.advance(state, event)
		end
		check.equal((Tutorial.current(state) :: Tutorial.Step).id, "eight", "the F step was already done")
	end)

	test("reaching the 8 asks for one snapshot; a lost 8 restores it and stays", function()
		local state, actions =
			run({ "joined", "shotTaken", "spinSet", "groupSet", "keptTurn", "placedCue", "viewToggled" })
		check.equal(#actions, 1)
		check.equal(actions[1], "snapshot")
		local _, result = Tutorial.advance(state, "eightIllegal")
		check.truthy(has(result.actions, "restore"))
		check.equal(result.message, Tutorial.EIGHT_RETRY)
		check.equal((Tutorial.current(state) :: Tutorial.Step).id, "eight")
		check.equal(state.eightTries, 1)
		local _, won = Tutorial.advance(state, "eightLegal")
		check.truthy(has(won.actions, "finish"))
		check.truthy(state.finished and not state.skipped)
	end)

	test("an 8 before its step neither restores nor counts later", function()
		local state, actions = run({ "joined", "eightLegal", "eightIllegal" })
		check.equal(#actions, 0)
		check.equal((Tutorial.current(state) :: Tutorial.Step).id, "breakShot")
		for _, event in { "shotTaken", "spinSet", "groupSet", "keptTurn", "placedCue", "viewToggled" } do
			Tutorial.advance(state, event)
		end
		check.equal((Tutorial.current(state) :: Tutorial.Step).id, "eight", "the early 8 didn't finish it")
	end)

	test("skip ends it from any step; nothing after the end changes it", function()
		local state, actions = run({ "joined", "skip", "shotTaken", "eightLegal" })
		check.truthy(state.skipped and not state.finished)
		check.equal(table.concat(actions, ","), "finish")
		local done = run({
			"joined",
			"shotTaken",
			"spinSet",
			"groupSet",
			"keptTurn",
			"placedCue",
			"viewToggled",
			"eightLegal",
			"skip",
		})
		check.truthy(done.finished and not done.skipped, "skip after finishing does nothing")
	end)

	test("unknown events are ignored", function()
		local state, actions = run({ "hack", "eight", "finish" })
		check.equal(state.index, 1)
		check.equal(#actions, 0)
	end)

	test("the reward pays once, only for finishing", function()
		local pay, saved = Tutorial.reward({ done = false, paid = false }, true, 50)
		check.equal(pay, 50)
		check.truthy(saved.done and saved.paid)
		pay, saved = Tutorial.reward(saved, true, 50)
		check.equal(pay, 0, "finishing again pays nothing")
		pay, saved = Tutorial.reward({ done = false, paid = false }, false, 50)
		check.equal(pay, 0, "skipping pays nothing")
		check.truthy(saved.done and not saved.paid)
		pay = Tutorial.reward(saved, true, 50)
		check.equal(pay, 50, "finishing after an earlier skip still pays once")
	end)

	-- The 8's set-up table, on today's table and a full rack
	local Config = require("../src/Shared/Config")
	local Geometry = require("../src/Shared/Physics/Geometry")
	local Simulate = require("../src/Shared/Physics/Simulate")
	local layout = Geometry.build(Config.Table)
	local R = Config.Table.BallRadius
	local function rack(): { any }
		local balls = { { id = 0, x = layout.headLineX, y = 0, vx = 0, vy = 0 } }
		for id, spot in layout.rack do
			table.insert(balls, { id = id, x = spot.x, y = spot.y, vx = 0, vy = 0 })
		end
		return balls
	end
	local function setUp(group: string): ({ any }, number, { any })
		local before = rack()
		local balls, pocket = Tutorial.eightTable(
			before,
			group,
			layout.pockets,
			Config.Table.Length,
			Config.Table.Width,
			R,
			Config.Tutorial.EightFromPocket,
			Config.Tutorial.CueBehindEight
		)
		return balls, pocket, before
	end

	test("the 8's table: the group down, the 8 and cue ball up, nothing overlapping, the rack untouched", function()
		for _, group in { "solids", "stripes" } do
			local balls, _, before = setUp(group)
			check.equal(#balls, 16)
			for _, ball in balls do
				local mine = if group == "solids" then ball.id >= 1 and ball.id <= 7 else ball.id >= 9 and ball.id <= 15
				check.equal(ball.pocket ~= nil, mine, `ball {ball.id} down only if it's the group's`)
			end
			for i, a in balls do
				for j, b in balls do
					if i < j and not a.pocket and not b.pocket then
						local apart = math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
						check.truthy(apart >= 2 * R, `balls {a.id} and {b.id} overlap`)
					end
				end
				check.truthy(
					math.abs(a.x) <= Config.Table.Length / 2 - R and math.abs(a.y) <= Config.Table.Width / 2 - R,
					`ball {a.id} on the felt`
				)
			end
			for _, ball in before do
				check.equal(ball.pocket, nil, "the rack passed in is unchanged")
			end
		end
	end)

	test("the 8's table: a straight soft shot from the cue ball through the 8 sinks it in the set-up pocket", function()
		local balls, pocket = setUp("solids")
		local cue, eight
		for _, ball in balls do
			if ball.id == 0 then
				cue = ball
			elseif ball.id == 8 then
				eight = ball
			end
		end
		local dx, dy = eight.x - cue.x, eight.y - cue.y
		local d = math.sqrt(dx * dx + dy * dy)
		local sim = Simulate.start(balls, { dirX = dx / d, dirY = dy / d, power = 0.4 })
		while not Simulate.step(sim, 120) do
		end
		local sunk = nil
		for _, drop in Simulate.dropped(sim) do
			if drop.id == 8 then
				sunk = drop.pocket
			end
		end
		check.equal(sunk, pocket)
	end)

	test("the economy pointer shows once, after the first paid game, and only when switched on", function()
		check.equal(Tutorial.economyTip({ economy = false }, 0, true), false, "no paid game yet")
		check.equal(Tutorial.economyTip({ economy = false }, 1, true), true)
		check.equal(Tutorial.economyTip({ economy = true }, 5, true), false, "already seen")
		check.equal(Tutorial.economyTip({ economy = false }, 3, false), false, "switched off")
		local SaveData = require("../src/Shared/SaveData")
		check.equal(SaveData.new().tutorial.economy, false)
		local kept = SaveData.migrate({ version = 4, tutorial = { done = true, paid = true, economy = true } })
		check.equal(kept.tutorial.economy, true)
		check.equal(SaveData.migrate({ version = 4, tutorial = { done = true } }).tutorial.economy, false)
	end)
end
