--!strict
-- Spin and energy (docs/PHYSICS_SPIN.md). Per unit mass, a ball's energy is ½v² plus ½·(2/5)·(Rω)², with Rω = v − slip
-- for the rolling-axis spin and sz for side spin. The cloth must only ever take energy away; the strike's topspin
-- speeding the ball up afterwards is spin turning into speed, not energy appearing. Config.Physics.SpinHits decides
-- what a hit does to the spin: "slip" (today) lets a drawn ball leave a cushion faster than it came off it;
-- "rails" and "capped" never let a cushion add energy.
local Config = require("../src/Shared/Config")
local Simulate = require("../src/Shared/Physics/Simulate")

local R = Config.Table.BallRadius

local function ball(id: number, x: number, y: number): Simulate.Ball
	return { id = id, x = x, y = y, vx = 0, vy = 0 }
end

local function energy(b: Simulate.Ball): number
	local sx, sy, sz = b.sx or 0, b.sy or 0, b.sz or 0
	local wx, wy = b.vx - sx, b.vy - sy
	return 0.5 * (b.vx * b.vx + b.vy * b.vy) + 0.2 * (wx * wx + wy * wy + sz * sz)
end

local function paramsWith(spinHits: string, tableOverride: any?): Simulate.Params
	local physics = table.clone(Config.Physics) :: any
	physics.SpinHits = spinHits
	return { Table = tableOverride or Config.Table, Physics = physics }
end

-- Steps a shot and returns the largest rise in the balls' total energy over one sub-step, by what happened in it
-- ("none", "rail" or "ball"), ignoring sub-steps where a ball dropped, and the finished shot
local function rises(
	balls: { Simulate.Ball },
	s: Simulate.Shot,
	params: Simulate.Params
): ({ [string]: number }, Simulate.Sim)
	local sim = Simulate.start(balls, s, params)
	local worst: { [string]: number } = { none = 0, rail = 0, ball = 0 }
	local function total(): (number, number)
		local e, dropped = 0, 0
		for _, b in sim.balls do
			if b.pocket then
				dropped += 1
			elseif b.vx ~= 0 or b.vy ~= 0 or b.sx or b.sy or b.sz then -- a resting ball has none
				e += energy(b)
			end
		end
		return e, dropped
	end
	local prev, prevDropped = total()
	local seen = 0
	while not Simulate.step(sim, 1) do
		local kind = "none"
		for i = seen + 1, #sim.events do
			local k = (sim.events[i] :: any).kind
			if k == "ball" or (k == "rail" and kind ~= "ball") then
				kind = k
			end
		end
		seen = #sim.events
		local now, dropped = total()
		if dropped == prevDropped then
			worst[kind] = math.max(worst[kind], now - prev)
		end
		prev, prevDropped = now, dropped
	end
	return worst, sim
end

-- Every event's time and speed and where every ball ended, exactly
local function path(sim: Simulate.Sim): string
	local parts = {}
	for _, event in sim.events do
		table.insert(parts, string.format("%s %d %.17g %.17g", event.kind, event.id, event.time, event.speed or 0))
	end
	for _, b in sim.balls do
		table.insert(parts, string.format("%d %.17g %.17g %s", b.id, b.x, b.y, tostring(b.pocket)))
	end
	return table.concat(parts, ";")
end

-- The fastest the cue ball goes after its first cushion, over its speed just after it, for a straight shot into the
-- end cushion from 2 studs away
local function rebound(spinHits: string, power: number, top: number): number
	local sim = Simulate.start(
		{ ball(0, 6, 0) },
		{ dirX = 1, dirY = 0, power = power, spinTop = top },
		paramsWith(spinHits)
	)
	local cue = sim.balls[1]
	local out, peak, seen, phase = 0, 0, 0, 0
	while not Simulate.step(sim, 1) do
		local speed = math.sqrt(cue.vx * cue.vx + cue.vy * cue.vy)
		local event = nil
		for i = seen + 1, #sim.events do
			event = (sim.events[i] :: any).kind
		end
		seen = #sim.events
		if phase == 0 and event == "rail" then
			out, peak, phase = speed, speed, 1
		elseif phase == 1 then
			if event then
				break
			end
			peak = math.max(peak, speed)
		end
	end
	return peak / out
end

local function seeded(seed: number): () -> number
	return function(): number
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
end

-- 150 seeded shots with 5 object balls placed apart, random power and spin in the circle
local function shots(spun: boolean): { { balls: { Simulate.Ball }, shot: Simulate.Shot } }
	local rand = seeded(23)
	local list = {}
	for _ = 1, 150 do
		local balls = { ball(0, -4 + rand(), (rand() - 0.5) * 4) }
		while #balls < 6 do
			local x, y = 1 + rand() * 5, (rand() - 0.5) * 6
			local clear = true
			for _, b in balls do
				if (b.x - x) ^ 2 + (b.y - y) ^ 2 < (2.2 * R) ^ 2 then
					clear = false
				end
			end
			if clear then
				table.insert(balls, ball(#balls, x, y))
			end
		end
		local dx, dy = rand() * 2 - 1, rand() * 2 - 1
		local l = math.sqrt(dx * dx + dy * dy)
		local top, side = (rand() * 2 - 1) * 0.35, (rand() * 2 - 1) * 0.35
		table.insert(list, {
			balls = balls,
			shot = {
				dirX = dx / l,
				dirY = dy / l,
				power = 0.2 + rand() * 0.8,
				spinTop = if spun then top else nil,
				spinSide = if spun then side else nil,
			},
		})
	end
	return list
end

return function(test, check)
	test("a free-rolling cue ball only ever loses energy, at every power and spin", function()
		local big = table.clone(Config.Table) :: any
		big.Length, big.Width = 2000, 1000
		for _, power in { 0.3, 0.6, 1 } do
			for _, top in { -0.5, -0.25, 0, 0.25, 0.5 } do
				for _, side in { -0.3, 0, 0.3 } do
					local s = { dirX = 1, dirY = 0, power = power, spinTop = top, spinSide = side }
					local worst = rises({ ball(0, -900, 0) }, s, paramsWith("slip", big))
					check.truthy(
						worst.none <= 1e-9,
						`power {power}, top {top}, side {side}: the cloth added {worst.none}`
					)
				end
			end
		end
	end)

	test("topspin's speed-up is spin turning into speed: the rolling speed is exactly what the slip allows", function()
		local big = table.clone(Config.Table) :: any
		big.Length, big.Width = 2000, 1000
		local params = paramsWith("slip", big)
		local top = Config.Spin.MaxOffset
		local sim = Simulate.start({ ball(0, -900, 0) }, { dirX = 1, dirY = 0, power = 0.6, spinTop = top }, params)
		local cue = sim.balls[1]
		local v0, slip0 = cue.vx, -(cue.sx or 0)
		check.near(slip0, 2.5 * Config.Physics.StrikeSpin * top * v0, 1e-9, "the strike's slip")
		local steps = 0
		while cue.sx do
			Simulate.step(sim, 1)
			steps += 1
		end
		-- Sliding adds 2/7 of the slip; rolling friction takes RollingSlowdown for as long as it slid
		local t = steps * Config.Physics.TimeStep
		local expected = v0 + 2 / 7 * slip0 - Config.Physics.RollingSlowdown * t
		check.near(cue.vx, expected, 0.02 * v0, "the rolling speed")
	end)

	test("no shot without spin ever gains energy, in any hit mode", function()
		local worst = { none = 0, rail = 0, ball = 0 }
		for i, case in shots(false) do
			local rose, sim = rises(case.balls, case.shot, paramsWith("slip"))
			for kind, rise in rose do
				worst[kind] = math.max(worst[kind], rise)
			end
			-- The other modes only act on spin, so they play the very same shot, with the same energy all the way
			local slip = path(sim)
			for _, mode in { "rails", "capped" } do
				local other = path(Simulate.run(case.balls, case.shot, paramsWith(mode)))
				check.truthy(other == slip, `{mode}: shot {i} differs from slip's with no spin on it`)
			end
		end
		for kind, rise in worst do
			check.truthy(rise <= 1e-6, `a {kind} sub-step added {rise}`)
		end
	end)

	test("with SpinHits rails or capped, no cushion or cloth adds energy to a spinning ball", function()
		local cases = shots(true)
		for _, mode in { "rails", "capped" } do
			local worst = { none = 0, rail = 0 }
			for _, case in cases do
				local r = rises(case.balls, case.shot, paramsWith(mode))
				worst.none = math.max(worst.none, r.none)
				worst.rail = math.max(worst.rail, r.rail)
			end
			check.truthy(worst.none <= 1e-6, `{mode}: the cloth added {worst.none}`)
			check.truthy(worst.rail <= 1e-6, `{mode}: a cushion added {worst.rail}`)
		end
	end)

	test("a full-draw rebound: today's slip rule speeds it up, rails holds it near what a real ball does", function()
		local draw = -Config.Spin.MaxOffset
		-- The measured defect the candidate fixes (docs/PHYSICS_SPIN.md): 1.49× at power 0.6 today
		check.truthy(rebound("slip", 0.6, draw) > 1.4, "today's rule speeds a drawn rebound up")
		for _, power in { 0.3, 0.6, 1 } do
			check.truthy(rebound("rails", power, draw) < 1.05, `rails at power {power}`)
			check.truthy(rebound("capped", power, draw) < 1.05, `capped at power {power}`)
			-- Neutral and topspin rebounds are the same in every mode
			for _, top in { 0, Config.Spin.MaxOffset } do
				check.near(rebound("rails", power, top), rebound("slip", power, top), 1e-9, `top {top} at {power}`)
			end
		end
	end)

	test("rails leaves draw off an object ball exactly as today", function()
		for _, power in { 0.3, 0.6, 1 } do
			local balls = { ball(0, -3, 0), ball(1, 0, 0) }
			local s = { dirX = 1, dirY = 0, power = power, spinTop = -Config.Spin.MaxOffset }
			local today = Simulate.run(balls, s, paramsWith("slip"))
			local rails = Simulate.run(balls, s, paramsWith("rails"))
			-- Same until the first cushion: the cue ball's first event after the hit is where they could part
			check.truthy(today.events[1].kind == "ball" and rails.events[1].kind == "ball", "a hit first")
			check.near(rails.events[1].time, today.events[1].time, 1e-12, "the same hit")
			if today.events[2] and today.events[2].kind == "rail" then
				check.near(rails.events[2].time, today.events[2].time, 1e-9, "the same draw back to the cushion")
			end
		end
	end)

	test("rails on bank shots: no cushion adds energy, and side spin bends the rebound exactly as today", function()
		local maxOffset = Config.Spin.MaxOffset
		local angle = math.rad(30)
		for _, power in { 0.2, 0.6, 1 } do
			for _, top in { -maxOffset, -maxOffset / 2, 0, maxOffset / 2, maxOffset } do
				for _, side in { -maxOffset, 0, maxOffset } do
					local s = {
						dirX = math.cos(angle),
						dirY = math.sin(angle),
						power = power,
						spinTop = if top ~= 0 then top else nil,
						spinSide = if side ~= 0 then side else nil,
					}
					local sim = Simulate.start({ ball(0, -5, -2) }, s, paramsWith("rails"))
					local cue = sim.balls[1]
					local seen = 0
					while not sim.done do
						local before = energy(cue)
						Simulate.step(sim, 1)
						for i = seen + 1, #sim.events do
							if sim.events[i].kind == "rail" then
								check.truthy(energy(cue) <= before + 1e-9, `power {power} top {top} side {side}`)
							end
						end
						seen = #sim.events
					end
					-- Without top or draw the rails rule never acts, so side spin's whole effect stays
					if top == 0 then
						local today = Simulate.run({ ball(0, -5, -2) }, s, paramsWith("slip"))
						local rails = Simulate.run({ ball(0, -5, -2) }, s, paramsWith("rails"))
						check.near(rails.balls[1].x, today.balls[1].x, 1e-9, "same side spin path")
						check.near(rails.balls[1].y, today.balls[1].y, 1e-9, "same side spin path")
					end
				end
			end
		end
	end)
end
