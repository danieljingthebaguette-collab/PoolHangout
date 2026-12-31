--!strict
-- The storyboard's other placements in the physics (development, docs/ABILITIES.md): Barriers (walls on the felt that
-- break after two distinct hits), Vortices (a pull that bends or slows, never speeds up) and Freeze Spaces (no
-- friction inside, with the creep safeguard), and Spring Pad hits counted once per collision. Their numbers are
-- provisional (Config.Abilities), so these tests read them rather than repeat them.
local Config = require("../src/Shared/Config")
local Items = require("../src/Shared/Items")
local Geometry = require("../src/Shared/Physics/Geometry")
local Placement = require("../src/Shared/Placement")
local Preview = require("../src/Shared/Physics/Preview")
local Simulate = require("../src/Shared/Physics/Simulate")

local T, P = Config.Table, Config.Physics
local A = Config.Abilities
local RADIUS = T.BallRadius
local HALF = A.Barrier.Thickness * RADIUS / 2
local LAST_STEP = P.TimeCap / P.TimeStep

local function roll(): number
	return 0
end

-- A barrier across the table at x, from y0 to y1
local function wallAt(x: number, y0: number, y1: number, hits: number?): Simulate.Barrier
	return { ax = x, ay = y0, bx = x, by = y1, hits = hits or 0 }
end

local function shoot(
	balls: { Simulate.Ball },
	dx: number,
	dy: number,
	speed: number,
	effects: Simulate.Effects?,
	top: number?,
	side: number?
)
	local len = math.sqrt(dx * dx + dy * dy)
	return Simulate.start(
		balls,
		{ dirX = dx / len, dirY = dy / len, power = 1, speed = speed, spinTop = top, spinSide = side },
		nil,
		effects
	)
end

local function speedOf(ball: Simulate.Ball): number
	return math.sqrt(ball.vx * ball.vx + ball.vy * ball.vy)
end

local function wallEvents(sim: Simulate.Sim): { Simulate.Event }
	local list = {}
	for _, event in sim.events do
		if event.wall then
			table.insert(list, event)
		end
	end
	return list
end

return function(test, check)
	test("a barrier bounces a ball like a rail: same angle, RailBounce of the speed into it, one hit", function()
		local sim = shoot({ { id = 0, x = 3, y = 0.2, vx = 0, vy = 0 } }, -1, 0, 6, { barriers = { wallAt(0, -1, 1) } })
		local before = 6
		for _ = 1, 2000 do
			Simulate.step(sim, 1)
			if #wallEvents(sim) > 0 then
				break
			end
			before = speedOf(sim.balls[1])
		end
		local ball = sim.balls[1]
		check.equal(#wallEvents(sim), 1)
		check.truthy(ball.vx > 0, "it comes back")
		check.near(speedOf(ball), before * P.RailBounce, 0.05, "RailBounce of the speed it arrived with")
		check.truthy(ball.x >= HALF + RADIUS - 1e-6, "never inside it")
		check.equal(sim.wallHits[1], 1)
	end)

	test("two distinct hits break a barrier (the breaking hit still bounces), and nothing hits it after", function()
		-- Bounces between the barrier and the +x cushion until the barrier breaks
		local sim = shoot(
			{ { id = 0, x = 6, y = 0, vx = 0, vy = 0 } },
			1,
			0,
			P.FullPowerSpeed,
			{ barriers = { wallAt(4, -1, 1) } }
		)
		while not sim.done do
			Simulate.step(sim, 1)
		end
		local events = wallEvents(sim)
		check.equal(#events, 2, "exactly two hits counted")
		check.equal(events[1].broke, nil)
		check.equal(events[2].broke, true)
		check.equal(sim.wallHits[1], 2)
	end)

	test(
		"the aim line stops at a standing barrier, where the shot first touches it, and ignores a broken one",
		function()
			local layout = Geometry.build(T)
			local balls = { { id = 0, x = -4, y = 0 }, { id = 1, x = 4, y = 0 } }
			local wall = wallAt(0, -1, 1)
			local contact = Preview.firstContact(balls, 1, 0, T, layout, P, { barriers = { wall } })
			check.equal(contact.kind, "rail")
			check.near(contact.x, -HALF - RADIUS, 1e-9)
			-- The shot's own first rail event is at that point too
			local sim = shoot({ { id = 0, x = -4, y = 0, vx = 0, vy = 0 } }, 1, 0, 6, { barriers = { wall } })
			Simulate.step(sim, LAST_STEP)
			check.truthy(sim.wallHits[1] == 1, "the shot hit it")
			local broken =
				Preview.firstContact(balls, 1, 0, T, layout, P, { barriers = { wallAt(0, -1, 1, A.Barrier.Hits) } })
			check.equal(broken.kind, "ball")
			-- Ball in hand can't sit inside it
			check.equal(Placement.clearOfBarriers(T, 0, 0, { wall }), false)
			check.equal(Placement.clearOfBarriers(T, -HALF - RADIUS - 0.01, 0, { wall }), true)
		end
	)

	test("a barrier with its hits used up isn't in the shot at all", function()
		local open = shoot({ { id = 0, x = 3, y = 0, vx = 0, vy = 0 } }, -1, 0, 6)
		local broken = shoot({ { id = 0, x = 3, y = 0, vx = 0, vy = 0 } }, -1, 0, 6, {
			barriers = { wallAt(0, -1, 1, A.Barrier.Hits) },
		})
		Simulate.step(open, math.huge)
		Simulate.step(broken, math.huge)
		check.equal(broken.balls[1].x, open.balls[1].x)
		check.equal(broken.balls[1].y, open.balls[1].y)
	end)

	test("one collision is one hit, even at a corner that touches two sides", function()
		-- Aimed diagonally into the barrier's top end, over a sweep of offsets, so some touch an end and a side together
		for k = 0, 20 do
			local y = 1 - 0.05 + k * 0.01
			local sim = shoot(
				{ { id = 0, x = 2, y = y + 2, vx = 0, vy = 0 } },
				-1,
				-1,
				8,
				{ barriers = { wallAt(0, -1, 1) } }
			)
			local firstTime: number? = nil
			while not sim.done do
				Simulate.step(sim, 1)
				for _, event in sim.events do
					if event.kind == "rail" and math.abs(sim.balls[1].x) < 1 and not firstTime then
						firstTime = event.time
					end
				end
			end
			local counted = 0
			for _, event in wallEvents(sim) do
				if firstTime and event.time - firstTime <= A.HitGap then
					counted += 1
				end
			end
			check.truthy(counted <= 1, `offset {k}: {counted} hits from one collision`)
		end
	end)

	test("no tunnelling: at the fastest speed the physics allows, a ball never crosses a barrier", function()
		local fastest = P.FullPowerSpeed * P.BreakPower
		for k = 0, 10 do
			local y = -0.9 + k * 0.18
			local sim = shoot(
				{ { id = 0, x = 6, y = y, vx = 0, vy = 0 } },
				-1,
				0,
				fastest,
				{ barriers = { wallAt(0, -1, 1) } }
			)
			local crossed = false
			while not sim.done and #wallEvents(sim) == 0 do
				Simulate.step(sim, 1)
				if sim.balls[1].x < 0 then
					crossed = true
				end
			end
			check.truthy(not crossed, `lane {k}`)
			check.equal(#wallEvents(sim), 1, `lane {k} hits it`)
		end
	end)

	test("two balls from opposite sides each count, and break it together", function()
		local sim = Simulate.start(
			{ { id = 0, x = 3, y = 0, vx = 0, vy = 0 }, { id = 5, x = -3, y = 0.3, vx = 6, vy = 0 } },
			{ dirX = -1, dirY = 0, power = 1, speed = 6 },
			nil,
			{ barriers = { wallAt(0, -1, 1) } }
		)
		local ids = {}
		while not sim.done and #wallEvents(sim) < 2 do
			Simulate.step(sim, 1)
		end
		for _, event in wallEvents(sim) do
			ids[event.id] = true
		end
		check.truthy(ids[0] and ids[5], "both balls hit it")
		check.equal(sim.wallHits[1], 2)
	end)

	test("barriers never add energy: a ball's speed never rises through any number of bounces", function()
		local sim = shoot({ { id = 0, x = 3, y = 0.1, vx = 0, vy = 0 } }, -1, 0.3, 25, {
			barriers = { wallAt(0, -1, 1), { ax = -4, ay = -2, bx = -4, by = 2, hits = 0 } },
		})
		local last = 25
		while not sim.done do
			Simulate.step(sim, 1)
			local now = speedOf(sim.balls[1])
			check.truthy(now <= last + 1e-9, "speed went up")
			last = now
		end
	end)

	test("Spring Pads: two balls hitting the same pad in the same moment are two hits", function()
		local hw = T.Width / 2
		local sim = Simulate.start(
			{ { id = 0, x = -4, y = -hw + 1, vx = 0, vy = 0 }, { id = 3, x = -3.5, y = -hw + 1, vx = 0, vy = -5 } },
			{ dirX = 0, dirY = -1, power = 1, speed = 5 },
			nil,
			{ pads = { { rail = 1, from = 0.1, to = 0.6, hits = 0 } } }
		)
		while not sim.done do
			Simulate.step(sim, 1)
		end
		local pads = 0
		for _, event in sim.events do
			if event.pad then
				pads += 1
			end
		end
		check.equal(pads, 2, "one per ball")
		check.equal(sim.padHits[1], 2)
	end)

	test("a vortex bends a passing ball toward its centre", function()
		local function finalY(effects: Simulate.Effects?): number
			local sim = shoot({ { id = 0, x = -6, y = 0.6, vx = 0, vy = 0 } }, 1, 0, 5, effects)
			local lowest = math.huge
			while not sim.done do
				Simulate.step(sim, 1)
				lowest = math.min(lowest, math.abs(sim.balls[1].y))
			end
			return lowest
		end
		local plain = finalY(nil)
		local pulled = finalY({ vortices = { { x = -3, y = 0 } } })
		check.near(plain, 0.6, 1e-9, "straight on its own")
		check.truthy(pulled < plain - 0.02, `bent in: {pulled}`)
	end)

	test("a vortex never speeds a ball up, and leaves a resting ball where it is", function()
		local sim = Simulate.start(
			{ { id = 0, x = -6, y = 0.3, vx = 0, vy = 0 }, { id = 9, x = 3.2, y = 0.1, vx = 0, vy = 0 } },
			{ dirX = 1, dirY = 0, power = 1, speed = 8 },
			nil,
			{ vortices = { { x = -3, y = 0 }, { x = 3, y = 0 } } }
		)
		local last = 8
		local cueBall = sim.balls[1]
		while not sim.done and not cueBall.pocket do
			Simulate.step(sim, 1)
			local now = speedOf(cueBall)
			if cueBall.x < 1 then
				check.truthy(now <= last + 1e-9, "faster in the vortex")
			end
			last = now
			if cueBall.x > 1 then
				break
			end
		end
		check.equal(sim.balls[2].x, 3.2, "the resting ball in the other vortex hasn't moved")
	end)

	test("Freeze Space: a ball keeps its speed across it, then slows normally", function()
		local radius = A.FreezeSpace.Radius * RADIUS
		local sim = shoot({ { id = 0, x = -6, y = 0, vx = 0, vy = 0 } }, 1, 0, 6, { spaces = { { x = -2, y = 0 } } })
		local entry, exit = nil, nil
		while not sim.done do
			Simulate.step(sim, 1)
			local ball = sim.balls[1]
			if not entry and ball.x > -2 - radius + 0.05 then
				entry = speedOf(ball)
			elseif entry and not exit and ball.x > -2 + radius - 0.05 then
				exit = speedOf(ball)
			end
		end
		check.truthy(entry and exit, "it crossed")
		check.near(exit :: number, entry :: number, 0.02, "no slowing inside")
	end)

	test("Freeze Space: a ball slower than CreepSpeed still stops inside it", function()
		local sim = shoot({ { id = 0, x = -2.2, y = 0, vx = 0, vy = 0 } }, 1, 0, A.FreezeSpace.CreepSpeed * 0.9, {
			spaces = { { x = -2, y = 0 } },
		})
		Simulate.step(sim, LAST_STEP)
		check.truthy(sim.done)
		check.truthy(sim.steps < LAST_STEP, "ended by slowing, not by the time cap")
		check.truthy(math.abs(sim.balls[1].x + 2) < A.FreezeSpace.Radius * RADIUS, "stopped inside")
	end)

	test("Freeze Space holds backspin until the ball leaves it", function()
		local sim = shoot(
			{ { id = 0, x = -2, y = 0, vx = 0, vy = 0 } },
			1,
			0,
			4,
			{ spaces = { { x = -2, y = 0 } } },
			-0.5,
			0
		)
		Simulate.step(sim, 1)
		local sx, sy = sim.balls[1].sx, sim.balls[1].sy
		check.truthy(sx ~= nil, "it has spin")
		Simulate.step(sim, 3)
		check.equal(sim.balls[1].sx, sx, "unchanged inside")
		check.equal(sim.balls[1].sy, sy)
	end)

	test("every placement together, from both sides, still ends every shot well before the time cap", function()
		local effects: Simulate.Effects = {
			barriers = { wallAt(1, -1.5, 1.5), { ax = -5, ay = 2.5, bx = -3, by = 2.5, hits = 1 } },
			vortices = { { x = -3, y = 0 }, { x = 4, y = -2 } },
			spaces = { { x = -3, y = 0.5 }, { x = 5, y = 2 }, { x = 0, y = -2.5 } },
			pads = { { rail = 1, from = 0.3, to = 0.6, hits = 0 }, { rail = 6, from = 0.2, to = 0.5, hits = 1 } },
		}
		for k = 0, 23 do
			local angle = k / 24 * 2 * math.pi
			local sim = shoot(
				{
					{ id = 0, x = -6, y = 0.2, vx = 0, vy = 0 },
					{ id = 1, x = 2, y = 0.1, vx = 0, vy = 0 },
					{ id = 2, x = -1, y = -1, vx = 0, vy = 0 },
				},
				math.cos(angle),
				math.sin(angle),
				P.FullPowerSpeed,
				effects,
				if k % 3 == 0 then 0.4 else nil,
				if k % 2 == 0 then -0.3 else nil
			)
			Simulate.step(sim, LAST_STEP)
			check.truthy(sim.done and sim.steps < LAST_STEP * 0.8, `angle {k}: {sim.steps} steps`)
		end
	end)

	test(
		"Barrier as an ability: placed on the felt, refused on a ball or a pocket, one per side, gone when broken",
		function()
			local state = Items.new(2)
			Items.give(state, 1, "barriers")
			local item, waits = Items.activate(state, 1, 1, roll)
			check.equal(item, "barriers")
			check.truthy(waits, "it waits for a place")
			local balls = { { id = 3, x = 2, y = 0, vx = 0, vy = 0 } }
			local _, _, onBall = Items.place(state, 1, { x = 2, y = 0, turn = 2 }, balls, T)
			check.equal(onBall, "It can't go on a ball")
			local _, _, nearPocket = Items.place(state, 1, { x = 0, y = T.Width / 2 - 0.4, turn = 0 }, balls, T)
			check.equal(nearPocket, "Too close to a pocket")
			local _, _, junk = Items.place(state, 1, { x = 0 / 0, y = 1 }, balls, T)
			check.equal(junk, "Pick a place on the table")
			local placed, spot = Items.place(state, 1, { x = -2, y = 0, turn = 2 }, balls, T)
			check.equal(placed, "barriers")
			check.near((spot :: any).ax, -2, 1e-9, "turn 2 of 4 stands it across the table")
			check.equal(#Items.effects(state).barriers :: any, 1)
			-- A cue ball can't be put inside it
			check.equal(Placement.clearOfBarriers(T, -2, 0, state.barriers :: any), false)
			check.truthy(Placement.clearOfBarriers(T, -2 + 2 * RADIUS, 0, state.barriers :: any))
			-- One per side
			Items.newShot(state, 1, false)
			Items.give(state, 1, "barriers")
			Items.activate(state, 1, 1, roll)
			local _, _, second = Items.place(state, 1, { x = 4, y = 0 }, balls, T)
			check.equal(second, "You have a barrier on the table already")
			Items.cancel(state, 1)
			-- Broken after the shot that gave it its second hit
			Items.afterShot(state, {}, { A.Barrier.Hits })
			check.equal(#state.barriers, 0)
		end
	)

	test(
		"Vortex and Freeze Space as abilities: placed anywhere on the felt, and gone after the other side's next turn",
		function()
			local state = Items.new(2)
			Items.give(state, 1, "vortex")
			Items.give(state, 1, "freezeSpace")
			Items.activate(state, 1, 1, roll)
			local _, _, off = Items.place(state, 1, { x = T.Length, y = 0 }, {}, T)
			check.equal(off, "Keep it on the table")
			check.equal(Items.place(state, 1, { x = -3, y = 1 }, {}, T), "vortex")
			Items.newShot(state, 1, false)
			Items.activate(state, 1, 1, roll)
			check.equal(Items.place(state, 1, { x = 3, y = -1 }, {}, T), "freezeSpace")
			local effects = Items.effects(state)
			check.equal((effects.vortices :: any)[1].x, -3)
			check.equal((effects.spaces :: any)[1].y, -1)
			-- Side A's turn ends; side B's turn starts and ends: both go
			Items.turnEnded(state, 1)
			Items.newShot(state, 2, true)
			check.equal(#state.vortices, 1, "still there during their turn")
			Items.turnEnded(state, 2)
			check.equal(#state.vortices, 0)
			check.equal(#state.spaces, 0)
		end
	)

	test("placement shots are deterministic: the same shot twice gives the same result", function()
		local effects: Simulate.Effects = {
			barriers = { wallAt(1, -1.5, 1.5) },
			vortices = { { x = -3, y = 0 } },
			spaces = { { x = 3, y = 1 } },
		}
		local function run()
			local sim = shoot(
				{ { id = 0, x = -6, y = 0.2, vx = 0, vy = 0 }, { id = 1, x = 2, y = 0.1, vx = 0, vy = 0 } },
				1,
				0.13,
				20,
				effects,
				0.3,
				-0.2
			)
			Simulate.step(sim, math.huge)
			return sim
		end
		local a, b = run(), run()
		for i, ball in a.balls do
			check.equal(ball.x, b.balls[i].x)
			check.equal(ball.y, b.balls[i].y)
		end
		check.equal(a.steps, b.steps)
		check.equal(#a.events, #b.events)
	end)
	test("Vortex's turn model: the same bend at every speed, never faster, every shot ends", function()
		local V = Config.Abilities.Vortex
		local saved = { V.Model, V.TurnRate }
		V.Model, V.TurnRate = "turn", 1
		local function pass(speed: number): (number, boolean)
			local sim = shoot({ { id = 0, x = -10 * RADIUS, y = 2 * RADIUS, vx = 0, vy = 0 } }, 1, 0, speed, {
				vortices = { { x = 0, y = 0 } },
			})
			local ball = sim.balls[1]
			local faster = false
			local last = speed
			while not sim.done and ball.x < 8 * RADIUS do
				Simulate.step(sim, 1)
				local now = speedOf(ball)
				faster = faster or now > last + 1e-9
				last = now
			end
			return (2 * RADIUS - ball.y) / (2 * RADIUS), faster
		end
		local slow, fasterSlow = pass(4)
		local medium, fasterMedium = pass(10)
		local fast, fasterFast = pass(20)
		check.truthy(medium > 1, `a medium shot bends: {medium} ball widths`)
		check.near(fast, medium, 0.1, "the same bend fast as medium")
		check.truthy(slow > 1, `and slow: {slow}`)
		check.equal(fasterSlow or fasterMedium or fasterFast, false, "never faster")
		-- A ball rolled straight at the centre still stops: the cloth slows it as usual
		local sim = shoot({ { id = 0, x = -10 * RADIUS, y = 0.01, vx = 0, vy = 0 } }, 1, 0, 3, {
			vortices = { { x = 0, y = 0 } },
		})
		local steps = 0
		while not sim.done do
			Simulate.step(sim, 1)
			steps += 1
		end
		check.truthy(steps < LAST_STEP, "the shot ended on its own")
		V.Model, V.TurnRate = saved[1], saved[2]
	end)

	test("Vortex stress: by pockets, cushions, the rack and two at once: no trap, orbit or speed-up", function()
		local EightBall = require("../src/Shared/Rules/EightBall")
		local V = Config.Abilities.Vortex
		local saved = { V.Model, V.TurnRate }
		local layout = Geometry.build(T)
		local corner = layout.pockets[1]
		local spots = {
			{ { x = 0, y = 0 } },
			{ { x = corner.x * 0.85, y = corner.y * 0.7 } },
			{ { x = 1.5, y = T.Width / 2 - 1.2 * RADIUS } },
			{ { x = layout.rack[1].x + 2 * RADIUS, y = 0 } },
			{ { x = -1, y = 0.5 }, { x = -1 + 3 * RADIUS, y = 0.5 } },
		}
		local seed = 9
		local function rand(): number
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end
		for _, rate in { 1, 3 } do
			V.Model, V.TurnRate = "turn", rate
			for _, spot in spots do
				for n = 1, 12 do
					local balls = EightBall.rack(layout, function(k: number): number
						return 1 + math.floor(rand() * k)
					end)
					local isBreak = n % 6 == 0
					local dy = if isBreak then 0 else (rand() - 0.5) * 1.2
					local l = math.sqrt(1 + dy * dy)
					local sim = Simulate.start(balls, {
						dirX = 1 / l,
						dirY = dy / l,
						power = if isBreak then 1 else 0.2 + rand() * 0.8,
						isBreak = isBreak,
					}, nil, { vortices = spot })
					local last: { [number]: number } = {}
					local seen = 0
					while not sim.done do
						Simulate.step(sim, 1)
						local hit = false
						for i = seen + 1, #sim.events do
							hit = hit or sim.events[i].kind == "ball"
						end
						seen = #sim.events
						for _, b in sim.balls do
							-- The messages are only built on a failure: this runs for every ball on every step
							local v = speedOf(b)
							local before = last[b.id]
							if not hit and before and not (v <= before + 1e-9) then
								check.truthy(false, `rate {rate}: ball {b.id} sped up with no hit`)
							end
							last[b.id] = v
							if
								not b.pocket and not (math.abs(b.x) <= T.Length / 2 and math.abs(b.y) <= T.Width / 2)
							then
								check.truthy(false, "on the felt")
							end
						end
					end
					check.truthy(sim.steps < LAST_STEP, `rate {rate}: the shot ended on its own`)
				end
			end
		end
		V.Model, V.TurnRate = saved[1], saved[2]
	end)
end
