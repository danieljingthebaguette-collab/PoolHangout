--!strict
-- The Spring Pad (development, docs/ABILITIES.md): where it may be placed (Placement), how it launches balls in the
-- physics (Simulate's pads), and its life as an ability (Items: activate, place, cancel, hits, lifetime). Its numbers
-- are provisional (Config.Abilities.SpringPad), so these tests read them rather than repeat them.
local Config = require("../src/Shared/Config")
local Geometry = require("../src/Shared/Physics/Geometry")
local Items = require("../src/Shared/Items")
local Placement = require("../src/Shared/Placement")
local Simulate = require("../src/Shared/Physics/Simulate")

local T, P = Config.Table, Config.Physics
local PAD = Config.Abilities.SpringPad
local RADIUS = T.BallRadius
local CAP = P.FullPowerSpeed * P.BreakPower * PAD.MaxSpeedShare

local function roll(): number
	return 0
end

-- A pad (Simulate.Pad) aimed at (x, y), with `hits` taken already
local function padAt(x: number, y: number, hits: number?): Simulate.Pad
	local spot = assert(Placement.cushion(T, x, y), "a spot")
	return { rail = spot.rail, from = spot.from, to = spot.to, hits = hits or 0 }
end

-- A lone cue ball at (x, y) sent along (dx, dy) at `speed`; steps until its first rail event and returns that event,
-- its speed and velocity just after, and the sim
local function firstBounce(
	x: number,
	y: number,
	dx: number,
	dy: number,
	speed: number,
	effects: Simulate.Effects?,
	spinTop: number?,
	spinSide: number?
)
	local len = math.sqrt(dx * dx + dy * dy)
	local sim = Simulate.start(
		{ { id = 0, x = x, y = y, vx = 0, vy = 0 } },
		{ dirX = dx / len, dirY = dy / len, power = 1, speed = speed, spinTop = spinTop, spinSide = spinSide },
		nil,
		effects
	)
	for _ = 1, 20000 do
		Simulate.step(sim, 1)
		for _, event in sim.events do
			if event.kind == "rail" then
				local ball = sim.balls[1]
				return event, math.sqrt(ball.vx * ball.vx + ball.vy * ball.vy), ball.vx, ball.vy, sim
			end
		end
		if sim.done then
			break
		end
	end
	error("no rail hit")
end

return function(test, check)
	test("placement snaps to the cushion nearest the mouse, centred on its nearest point", function()
		local hw = T.Width / 2
		local spot = assert(Placement.cushion(T, -4, -hw + 1.2))
		check.equal(spot.rail, 1, "the head-side long cushion on the −y side")
		check.near(spot.x, -4, 1e-9)
		check.near(spot.y, -hw, 1e-9, "on the cushion's face")
		check.equal(spot.ny, 1, "its normal points into the table")
		check.truthy(spot.valid)
		-- From the middle of the table the nearest cushion still wins: the storyboard's "closest point on the wall"
		local far = assert(Placement.cushion(T, -7.5, 0.3))
		check.equal(far.rail, 5, "the head cushion")
		check.equal(far.nx, 1)
		check.equal(Placement.cushion(T, 0 / 0, 1), nil, "a NaN point is no spot at all")
	end)

	test("a pad can't cover a pocket's mouth or overlap another pad", function()
		local layout = Geometry.build(T)
		local rail = layout.rails[1]
		-- Right against the side pocket's jaw: the pad would hang over the mouth
		local nearPocket = assert(Placement.cushion(T, rail.bx - 0.05, rail.ay))
		check.equal(nearPocket.valid, false)
		check.equal(nearPocket.why, "Too close to a pocket")
		local first = assert(Placement.cushion(T, -4, rail.ay))
		local overlap = assert(Placement.cushion(T, -4 + RADIUS, rail.ay, { first }))
		check.equal(overlap.valid, false, "overlapping a pad")
		local clear = assert(Placement.cushion(T, -4 + PAD.Length * RADIUS + 0.01, rail.ay, { first }))
		check.truthy(clear.valid, "just clear of it")
	end)

	test("a ball off a pad leaves at Boost times the cushion's rebound, along the same line", function()
		local hw = T.Width / 2
		for _, angle in { 0, 30, 60 } do
			local dx = math.tan(math.rad(angle))
			local plain, plainSpeed, pvx, pvy = firstBounce(-4 - dx * 2, -hw + 2.2, dx, -1, 5)
			local padded, padSpeed, vx, vy = firstBounce(-4 - dx * 2, -hw + 2.2, dx, -1, 5, { pads = { padAt(-4, -hw) } })
			check.equal(plain.pad, nil)
			check.equal(padded.pad, 1, `the pad took the hit at {angle}°`)
			check.near(padSpeed / plainSpeed, PAD.Boost, 0.02, `twice as fast at {angle}°`)
			-- Same direction as the plain bounce: the pad only changes how fast
			check.near(vx * pvy - vy * pvx, 0, 1e-6, `same line at {angle}°`)
		end
	end)

	test("a launch never leaves faster than the cap, and the ball never passes through anything", function()
		local hw = T.Width / 2
		local _, speed, _, _, sim = firstBounce(-4, 0, 0, -1, CAP, { pads = { padAt(-4, -hw) } })
		check.truthy(speed <= CAP + 1e-9, `capped at {CAP}, got {speed}`)
		Simulate.step(sim, math.huge)
		local ball = sim.balls[1]
		check.truthy(sim.done, "the shot ends")
		check.truthy(ball.pocket ~= nil or (math.abs(ball.x) <= T.Length / 2 and math.abs(ball.y) <= hw), "on the table")
	end)

	test("hits count across shots: the second hit launches and breaks it, a third is a plain cushion", function()
		local hw = T.Width / 2
		local first = firstBounce(-4, 0, 0, -1, 5, { pads = { padAt(-4, -hw, 0) } })
		check.equal(first.pad, 1)
		check.equal(first.broke, nil, "one hit cracks it")
		local second, secondSpeed = firstBounce(-4, 0, 0, -1, 5, { pads = { padAt(-4, -hw, 1) } })
		check.equal(second.pad, 1)
		check.equal(second.broke, true, "the second breaks it")
		local third, thirdSpeed = firstBounce(-4, 0, 0, -1, 5, { pads = { padAt(-4, -hw, PAD.Hits) } })
		check.equal(third.pad, nil, "a broken pad is just cushion")
		check.near(secondSpeed / thirdSpeed, PAD.Boost, 0.02)
	end)

	test("a ball bouncing between a pad and the far cushion uses only the pad's hits, and the shot ends", function()
		local hw = T.Width / 2
		local sim = Simulate.run(
			{ { id = 0, x = -4, y = 0, vx = 0, vy = 0 } },
			{ dirX = 0, dirY = -1, power = 1, speed = P.FullPowerSpeed },
			nil,
			{ pads = { padAt(-4, -hw) } }
		)
		check.truthy(sim.done, "the shot ends")
		check.equal(sim.padHits[1], PAD.Hits, "never more than its hits")
		local launches = 0
		for _, event in sim.events do
			if event.pad then
				launches += 1
			end
		end
		check.equal(launches, PAD.Hits)
	end)

	test("no pads, or an empty list, runs exactly today's shot", function()
		local balls = {}
		local layout = Geometry.build(T)
		table.insert(balls, { id = 0, x = layout.headLineX, y = 0.1, vx = 0, vy = 0 })
		for id, spot in layout.rack do
			table.insert(balls, { id = id, x = spot.x, y = spot.y, vx = 0, vy = 0 })
		end
		local shot = { dirX = 1, dirY = 0, power = 1, isBreak = true }
		local plain = Simulate.run(balls, shot)
		local empty = Simulate.run(balls, shot, nil, { pads = {} })
		check.equal(plain.steps, empty.steps)
		for i, ball in plain.balls do
			check.equal(ball.x, empty.balls[i].x, `ball {ball.id} x`)
			check.equal(ball.y, empty.balls[i].y, `ball {ball.id} y`)
		end
	end)

	test("spin through a pad stays deterministic and finite, and a pad hit counts as a rail for the rules", function()
		local hw = T.Width / 2
		for _, spin in { { 0.5, 0 }, { -0.5, 0 }, { 0, 0.5 }, { 0.35, -0.35 } } do
			local effects = { pads = { padAt(-4, -hw) } }
			local shot = { dirX = 0.2, dirY = -1, power = 0.8, spinTop = spin[1], spinSide = spin[2] }
			local a = Simulate.run({ { id = 0, x = -4.4, y = 1, vx = 0, vy = 0 } }, shot, nil, effects)
			local b = Simulate.run({ { id = 0, x = -4.4, y = 1, vx = 0, vy = 0 } }, shot, nil, effects)
			check.equal(a.balls[1].x, b.balls[1].x, "the same result twice")
			check.equal(a.steps, b.steps)
			check.truthy(a.done and a.balls[1].x == a.balls[1].x, "finite")
		end
		-- Cue ball hits a ball, which then hits the pad: a legal "rail after the first hit"
		local balls = { { id = 0, x = -4, y = 2, vx = 0, vy = 0 }, { id = 3, x = -4, y = 0, vx = 0, vy = 0 } }
		local sim = Simulate.run(balls, { dirX = 0, dirY = -1, power = 0.3 }, nil, { pads = { padAt(-4, -hw) } })
		check.equal(sim.firstHit, 3)
		check.truthy(Simulate.railAfterFirstHit(sim))
	end)

	test("activating compacts the slots and waits for a place; placing checks it like the server must", function()
		local state = Items.new(2)
		Items.give(state, 1, "springPad")
		Items.give(state, 1, "freeze")
		check.equal(Items.use(state, 1, 1, nil, {}, T, roll), nil, "the legacy flow won't use a storyboard ability")
		local item, waits = Items.activate(state, 1, 1, roll)
		check.equal(item, "springPad")
		check.truthy(waits)
		check.equal(state.bars[1].slots[1], "freeze", "the second ability moved up")
		check.equal(state.bars[1].slots[2], false)
		local again, _, why = Items.activate(state, 1, 1, roll)
		check.equal(again, nil, "nothing else while one waits")
		check.equal(why, "Place your last ability first")
		local layout = Geometry.build(T)
		local rail = layout.rails[1]
		local _, _, bad = Items.place(state, 1, { x = rail.bx - 0.01, y = rail.ay }, {}, T)
		check.equal(bad, "Too close to a pocket", "a bad place is refused and it still waits")
		check.truthy(state.pending)
		check.equal(Items.place(state, 2, { x = -4, y = rail.ay }, {}, T), nil, "another seat can't place it")
		local _, _, junk = Items.place(state, 1, { x = "no" }, {}, T)
		check.equal(junk, "Pick a place on a cushion")
		local placed, spot = Items.place(state, 1, { x = -4, y = rail.ay - 3 }, {}, T)
		check.equal(placed, "springPad")
		check.equal(spot.rail, 1, "snapped by the server from the mouse point")
		check.equal(#state.pads, 1)
		check.equal(state.pending, nil)
		check.equal(#((Items.effects(state).pads) :: { Simulate.Pad }), 1)
	end)

	test("cancelling a placement refunds or spends it, and a shot ending while it waits spends it", function()
		local state = Items.new(2)
		Items.give(state, 1, "springPad")
		Items.give(state, 1, "freeze")
		Items.activate(state, 1, 1, roll)
		local item, back = Items.cancel(state, 1)
		check.equal(item, "springPad")
		check.equal(back, PAD and Config.Abilities.PlacementCancel == "refund")
		if back then
			check.equal(state.bars[1].slots[1], "springPad", "back in the first slot")
			check.equal(state.bars[1].slots[2], "freeze")
			check.equal(state.used, false, "the shot may use an ability again")
		end
		Items.activate(state, 1, 1, roll)
		Items.newShot(state, 2, true)
		check.equal(state.pending, nil, "the clock ran out: spent")
	end)

	test("one pad per side, broken pads leave, and a pad lasts until the end of the other side's next turn", function()
		local state = Items.new(2)
		local hw = T.Width / 2
		Items.give(state, 1, "springPad")
		Items.give(state, 1, "springPad")
		Items.activate(state, 1, 1, roll)
		Items.place(state, 1, { x = -4, y = -hw }, {}, T)
		Items.newShot(state, 1, false)
		Items.activate(state, 1, 1, roll)
		local _, _, why = Items.place(state, 1, { x = 4, y = hw }, {}, T)
		check.equal(why, "You have a pad on the table already")
		Items.cancel(state, 1)
		Items.afterShot(state, { 1 })
		check.equal(state.pads[1].hits, 1)
		if PAD.Lifetime == "turn" then
			Items.turnEnded(state, 1)
			Items.newShot(state, 2, true)
			check.equal(#state.pads, 1, "still there through the other side's turn")
			Items.turnEnded(state, 2)
			check.equal(#state.pads, 0, "gone at its end")
		end
		local fresh = Items.new(2)
		Items.give(fresh, 1, "springPad")
		Items.activate(fresh, 1, 1, roll)
		Items.place(fresh, 1, { x = -4, y = -hw }, {}, T)
		Items.afterShot(fresh, { PAD.Hits })
		check.equal(#fresh.pads, 0, "broken after its last hit")
	end)
end
