--!strict
-- Ratio's split (development, docs/ABILITIES.md "Ratio"), fixed ("split", 70/30) and chosen ("variable", 20-80%),
-- against every placement and enhancer: Spring Pad, Barriers, Vortex, Freeze Space, Bomb Ball, Infinite Spin and the
-- 200% Shot. Over the same seeded shots aimed at the marked ball: the shot ends on its own, no ball passes the break's
-- speed, every ball stays on the felt or in a pocket, the temporary half is gone at the end and never counts as dropped
-- or as the first ball hit, and the same shot plays the same twice.
local Config = require("../src/Shared/Config")
local Geometry = require("../src/Shared/Physics/Geometry")
local Simulate = require("../src/Shared/Physics/Simulate")

local T, P = Config.Table, Config.Physics
local LAST_STEP = P.TimeCap / P.TimeStep
local CAP = P.FullPowerSpeed * P.BreakPower
local layout = Geometry.build(T)
local SHOTS = 12

local seed = 1
local function rnd(): number
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end
local function scattered(): { Simulate.Ball }
	local balls = {}
	for id = 0, 15 do
		table.insert(balls, {
			id = id,
			x = (rnd() - 0.5) * (T.Length - 2),
			y = (rnd() - 0.5) * (T.Width - 2),
			vx = 0,
			vy = 0,
		})
	end
	return balls
end

type Partner = {
	name: string,
	make: (balls: { Simulate.Ball }, k: number) -> (Simulate.Effects, number?, number?, number?),
}

-- A point a little past the marked ball, along the shot: where the two halves go
local function beyond(balls: { Simulate.Ball }, k: number): (number, number)
	local cue, target = balls[1], balls[2 + k % 15]
	local dx, dy = target.x - cue.x, target.y - cue.y
	local len = math.sqrt(dx * dx + dy * dy)
	return math.clamp(target.x + dx / len * 0.8, -7, 7), math.clamp(target.y + dy / len * 0.8, -3.5, 3.5)
end

local PARTNERS: { Partner } = {
	{
		name = "Spring Pad",
		make = function(_, k)
			return { pads = { { rail = 1 + k % #layout.rails, from = 0.2, to = 0.8, hits = 0 } } }
		end,
	},
	{
		name = "Barriers",
		make = function(balls, k)
			local x, y = beyond(balls, k)
			-- Clear of every ball, as Placement requires
			for _, ball in balls do
				if (ball.x - x) ^ 2 + (ball.y - y) ^ 2 < 0.5 then
					return {}
				end
			end
			return { barriers = { { ax = x - 0.4, ay = y, bx = x + 0.4, by = y, hits = 0 } } }
		end,
	},
	{
		name = "Vortex",
		make = function(balls, k)
			local x, y = beyond(balls, k)
			return { vortices = { { x = x, y = y } } }
		end,
	},
	{
		name = "Freeze Space",
		make = function(balls, k)
			local x, y = beyond(balls, k)
			return { spaces = { { x = x, y = y } } }
		end,
	},
	{
		name = "Bomb Ball",
		make = function()
			return { bomb = true }
		end,
	},
	{
		name = "Infinite Spin",
		make = function()
			local m = Config.Spin.MaxOffset
			return { holdSpin = true }, nil, m * (rnd() * 2 - 1), m * (rnd() * 2 - 1)
		end,
	},
	{
		name = "200% Shot",
		make = function()
			return {}, Config.Abilities.DoubleShot.Max
		end,
	},
}

local MODES = {
	{ mode = "split", share = nil },
	{ mode = "variable", share = 0.2 },
	{ mode = "variable", share = 0.5 },
	{ mode = "variable", share = 0.8 },
}

local function fingerprint(sim: Simulate.Sim): string
	local parts = {}
	for _, ball in sim.balls do
		table.insert(parts, string.format("%d:%.17g,%.17g,%s", ball.id, ball.x, ball.y, tostring(ball.pocket)))
	end
	return table.concat(parts, ";")
end

local function shotFor(balls: { Simulate.Ball }, k: number, power: number?, top: number?, side: number?): Simulate.Shot
	local cue, target = balls[1], balls[2 + k % 15]
	local dx, dy = target.x - cue.x, target.y - cue.y
	local len = math.sqrt(dx * dx + dy * dy)
	return {
		dirX = dx / len,
		dirY = dy / len,
		power = power or (0.4 + (k % 6) / 10),
		spinTop = top,
		spinSide = side,
	}
end

local function play(balls: { Simulate.Ball }, shot: Simulate.Shot, effects: Simulate.Effects)
	local sim = Simulate.start(balls, shot, nil, effects)
	local fastestSq, split = 0, false
	while not sim.done and sim.steps < LAST_STEP do
		Simulate.step(sim, 1)
		for _, ball in sim.balls do
			fastestSq = math.max(fastestSq, ball.vx * ball.vx + ball.vy * ball.vy)
			split = split or ball.temp == true
		end
	end
	return sim, math.sqrt(fastestSq), split
end

return function(test, check)
	local ratio = Config.Abilities.Ratio
	for _, partner in PARTNERS do
		test("Ratio split, fixed and chosen, with " .. partner.name, function()
			local savedMode = ratio.Mode
			local splits = 0
			for _, m in MODES do
				ratio.Mode = m.mode
				seed = 11
				for k = 0, SHOTS - 1 do
					local balls = scattered()
					local effects, power, top, side = partner.make(balls, k)
					effects.ratio = { id = balls[2 + k % 15].id, boost = ratio.Boost, share = m.share }
					local copy = table.clone(balls)
					for i, ball in copy do
						copy[i] = table.clone(ball)
					end
					local sim, fastest, split = play(balls, shotFor(balls, k, power, top, side), effects)
					local label = `{m.mode} {m.share or ""} with {partner.name}, shot {k}`
					splits += if split then 1 else 0
					check.truthy(sim.done and sim.steps < LAST_STEP, `{label}: ends on its own`)
					check.truthy(fastest <= CAP + 1e-9, `{label}: never past the break's speed`)
					for _, ball in sim.balls do
						check.truthy(not ball.temp and ball.id < Simulate.SPLIT_BASE, `{label}: the half is gone`)
						if not ball.pocket then
							local onFelt = math.abs(ball.x) <= T.Length / 2 and math.abs(ball.y) <= T.Width / 2
							check.truthy(onFelt, `{label}: ball {ball.id} on the felt`)
						end
					end
					for _, drop in Simulate.dropped(sim) do
						check.truthy(drop.id < Simulate.SPLIT_BASE, `{label}: the half never scores`)
					end
					local real = sim.firstHit == nil or sim.firstHit < Simulate.SPLIT_BASE
					check.truthy(real, `{label}: first hit is real`)
					if top == nil then
						-- In one go this time: how it's stepped mustn't matter either
						local again = Simulate.run(copy, shotFor(copy, k, power, top, side), nil, effects)
						check.equal(fingerprint(again), fingerprint(sim), `{label}: plays the same twice`)
					end
				end
			end
			ratio.Mode = savedMode
			-- Most shots really split: the matrix tests the split, not shots that missed the marked ball
			check.truthy(splits >= #MODES * SHOTS / 3, `{partner.name}: {splits} of {#MODES * SHOTS} shots split`)
		end)
	end

	test("the half's cushion counts for the rail rule only while HalfCountsForRail is on", function()
		local saved = ratio.HalfCountsForRail
		local half = Simulate.SPLIT_BASE + 3
		-- The cue ball hits the 3, it splits, and only the half reaches a cushion afterwards
		local sim = {
			events = {
				{ time = 0.1, kind = "ball", id = 0, speed = 5 },
				{ time = 0.4, kind = "rail", id = half, speed = 1 },
			},
		} :: any
		ratio.HalfCountsForRail = true
		check.equal(Simulate.railAfterFirstHit(sim), true, "counts")
		ratio.HalfCountsForRail = false
		check.equal(Simulate.railAfterFirstHit(sim), false, "doesn't count")
		table.insert(sim.events, { time = 0.6, kind = "rail", id = 3, speed = 1 })
		check.equal(Simulate.railAfterFirstHit(sim), true, "a real ball's cushion always counts")
		ratio.HalfCountsForRail = saved
	end)
end
