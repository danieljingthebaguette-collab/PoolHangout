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
end
