--!strict
-- The ability tutorial's step machine (Shared/Rules/AbilityTutorial): order, only the current step's event counts,
-- the charges it lends, checkpoints after a lost turn, Coach's Parry, and its table set-ups in the real physics.
local AbilityTutorial = require("../src/Shared/Rules/AbilityTutorial")
local Config = require("../src/Shared/Config")
local Geometry = require("../src/Shared/Physics/Geometry")
local Simulate = require("../src/Shared/Physics/Simulate")
local Placement = require("../src/Shared/Placement")

local function kinds(result: AbilityTutorial.Result): string
	local out = {}
	for _, action in result.actions do
		local text = action.kind
		if action.kind == "lend" then
			text ..= ":" .. table.concat((action :: any).items, "+")
		elseif action.kind == "setup" then
			text ..= ":" .. (action :: any).setup
		end
		table.insert(out, text)
	end
	return table.concat(out, ",")
end

local function stepId(state: AbilityTutorial.State): string
	local step = AbilityTutorial.current(state)
	return if step then step.id else "done"
end

local function rack(): { any }
	local layout = Geometry.build(Config.Table)
	local balls = { { id = 0, x = layout.headLineX, y = 0, vx = 0, vy = 0 } }
	for id, spot in layout.rack do
		table.insert(balls, { id = id, x = spot.x, y = spot.y, vx = 0, vy = 0 })
	end
	return balls
end

return function(test, check)
	test("the basic course: a lent 200% Shot, selecting it, then one enhanced shot finishes", function()
		local state = AbilityTutorial.new("basic")
		check.equal(kinds(AbilityTutorial.start(state)), "lend:shot200")
		AbilityTutorial.advance(state, "ack")
		check.equal(stepId(state), "select")
		-- Activating before selecting doesn't skip the lesson
		AbilityTutorial.advance(state, "enhancedShot")
		check.equal(stepId(state), "select")
		AbilityTutorial.advance(state, "abilitySelected")
		check.equal(stepId(state), "enhancer")
		-- Picked before its lesson: the lesson passes as it starts
		local early = AbilityTutorial.new("basic")
		AbilityTutorial.advance(early, "abilitySelected")
		AbilityTutorial.advance(early, "ack")
		check.equal(stepId(early), "enhancer")
		local back = AbilityTutorial.new("basic")
		AbilityTutorial.advance(back, "abilitySelected")
		AbilityTutorial.advance(back, "abilityDeselected")
		AbilityTutorial.advance(back, "ack")
		check.equal(stepId(back), "select")
		-- Used during the reading: select passes, and the armed shot finishes the course
		local used = AbilityTutorial.new("basic")
		AbilityTutorial.advance(used, "abilityActivated")
		AbilityTutorial.advance(used, "ack")
		check.equal(stepId(used), "enhancer")
		AbilityTutorial.advance(used, "enhancedShot")
		check.truthy(used.finished)
		-- A lost turn stays on the lesson and lends the charge again
		local r = AbilityTutorial.turnLost(state)
		check.equal(stepId(state), "enhancer")
		check.equal(kinds(r), "lend:shot200")
		local _, last = AbilityTutorial.advance(state, "enhancedShot")
		check.truthy(state.finished)
		check.equal(kinds(last), "finish")
		-- The full course is still all 15, and no tip runs long
		check.equal(#AbilityTutorial.new("full").steps, 15)
		for _, list in { AbilityTutorial.STEPS, AbilityTutorial.BASIC_STEPS } do
			for _, step in list do
				local words = select(2, step.tip:gsub("%S+", ""))
				check.truthy(words <= 20, `{step.id}: {words} words`)
				for _, item in step.lend or {} do
					check.truthy(table.find(Config.Abilities.Dev, item) ~= nil, `{item} is a storyboard ability`)
				end
			end
		end
	end)
	test("the lessons go in order, each passed only by its own event, and the last one finishes", function()
		local state = AbilityTutorial.new()
		check.equal(kinds(AbilityTutorial.start(state)), "")
		local events = {
			"ack",
			"ack",
			"abilitySelected",
			"abilityDeselected",
			"abilityActivated",
			"abilityCancelled",
			"abilityPlaced",
			"padHit",
			"enhancedShot",
			"parryUp",
			"parried",
			"shotTaken",
			"abilityPlaced",
			"keptTurn",
		}
		for _, event in events do
			-- An event that isn't the step's does nothing
			local before = state.index
			AbilityTutorial.advance(state, "comboShot")
			check.equal(state.index, before, `comboShot early at {stepId(state)}`)
			AbilityTutorial.advance(state, event)
			check.equal(state.index, before + 1, event)
		end
		check.equal(stepId(state), "comboShot")
		local _, last = AbilityTutorial.advance(state, "comboShot")
		check.truthy(state.finished)
		check.equal(kinds(last), "finish")
		-- Nothing after the end
		local _, after = AbilityTutorial.advance(state, "ack")
		check.equal(kinds(after), "")
	end)

	test("the course lends its charges as their lessons start, and only tutorial-safe ones", function()
		local state = AbilityTutorial.new()
		local _, r = AbilityTutorial.advance(state, "ack")
		check.equal(kinds(r), "lend:springPad")
		state.index = 7 -- place
		_, r = AbilityTutorial.advance(state, "abilityPlaced")
		check.equal(kinds(r), "setup:padShot")
		_, r = AbilityTutorial.advance(state, "padHit")
		check.equal(kinds(r), "lend:shot200")
		for _, step in AbilityTutorial.STEPS do
			for _, item in step.lend or {} do
				check.truthy(table.find(Config.Abilities.Dev, item) ~= nil, `{item} is a storyboard ability`)
			end
		end
	end)

	test("a client can only send the reading and its own screen's states, and unknown events do nothing", function()
		for event in AbilityTutorial.CLIENT_EVENTS do
			check.truthy(AbilityTutorial.EVENTS[event], event)
		end
		check.equal(AbilityTutorial.CLIENT_EVENTS.padHit, nil)
		check.equal(AbilityTutorial.CLIENT_EVENTS.comboShot, nil)
		local state = AbilityTutorial.new()
		AbilityTutorial.advance(state, "give me everything")
		check.equal(state.index, 1)
	end)

	test("a lost turn goes back to the checkpoint, clears the pad, and lends again what it needs", function()
		local state = AbilityTutorial.new()
		state.index = 8 -- padHit
		local r = AbilityTutorial.turnLost(state)
		check.equal(stepId(state), "place")
		check.equal(kinds(r), "clearPads,lend:springPad")
		check.equal(state.misses, 1)
		-- The combo's pot or shot goes back to placing its pad, with both charges
		state.index = 15 -- comboShot
		r = AbilityTutorial.turnLost(state)
		check.equal(stepId(state), "comboPad")
		check.equal(kinds(r), "clearPads,lend:springPad+shot200")
		-- The counter step starts over with Coach raising its Parry again
		state.index = 11
		r = AbilityTutorial.turnLost(state)
		check.equal(stepId(state), "counterWait")
		check.truthy(AbilityTutorial.coachParries(state))
		-- A reading step loses nothing
		state.index = 3 -- select
		r = AbilityTutorial.turnLost(state)
		check.equal(stepId(state), "select")
		check.equal(kinds(r), "lend:springPad")
		-- Misses keep counting until a step is passed
		check.equal(state.misses, 4)
		AbilityTutorial.advance(state, "abilitySelected")
		check.equal(state.misses, 0)
	end)

	test("skip finishes from any lesson", function()
		local state = AbilityTutorial.new()
		state.index = 9
		local _, r = AbilityTutorial.advance(state, "skip")
		check.truthy(state.skipped)
		check.equal(kinds(r), "finish")
	end)

	test("the course's table has no rack: the cue ball, two of each group and the 8, the rest down", function()
		local layout = Geometry.build(Config.Table)
		local R = Config.Table.BallRadius
		local balls = AbilityTutorial.layout(rack(), Config.Table.Length, Config.Table.Width, R, layout.headLineX)
		local up = {}
		for _, ball in balls do
			if not ball.pocket then
				table.insert(up, ball.id)
			end
		end
		table.sort(up)
		check.equal(table.concat(up, ","), "0,1,2,8,9,10")
		for i, a in balls do
			for j, b in balls do
				if i < j and not a.pocket and not b.pocket then
					check.truthy(math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) > 4 * R, `{a.id} and {b.id} apart`)
				end
			end
		end
	end)

	test("the pad shot lines the cue ball up so a straight shot hits the pad, in the real physics", function()
		local layout = Geometry.build(Config.Table)
		local R = Config.Table.BallRadius
		local balls = AbilityTutorial.layout(rack(), Config.Table.Length, Config.Table.Width, R, layout.headLineX)
		for rail = 1, 6 do
			local pad = { rail = rail, from = 0.4, to = 0.6, hits = 0 }
			local frame = Placement.frame(Config.Table, pad) :: any
			local set = AbilityTutorial.padShot(balls, frame, 3, R, Config.Table.Length, Config.Table.Width)
			local copy = {}
			for i, ball in set do
				copy[i] = table.clone(ball)
			end
			local sim = Simulate.start(
				copy :: any,
				{ dirX = -frame.nx, dirY = -frame.ny, power = 0.4 },
				nil,
				{ pads = { pad } } :: any
			)
			while not Simulate.step(sim, 120) do
			end
			check.truthy((sim.padHits[1] or 0) >= 1, `rail {rail}: the pad was hit`)
		end
	end)
end
