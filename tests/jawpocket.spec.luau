--!strict
-- A pocket's jaw (a cushion's rounded end) and the pocket's capture circle sit so close that a ball can touch the jaw
-- and reach the capture circle in the same physics sub-step. Whichever really came first decides: a jaw touched first
-- turns the ball away (it still drops if the bounce leaves it in the pocket), and a ball that went in first drops.
-- Exact ties drop it, as the aim indicator does. The aim indicator (Preview) is the exact geometry to compare with.
local Config = require("../src/Shared/Config")
local Geometry = require("../src/Shared/Physics/Geometry")
local Preview = require("../src/Shared/Physics/Preview")
local Simulate = require("../src/Shared/Physics/Simulate")

local T, P = Config.Table, Config.Physics
local RADIUS = T.BallRadius
local layout = Geometry.build(T)
local SPEEDS = { 5.25, 12.5, 25, 37.5 } -- the softest shot, mid, full, Power Shot's 150%

local function unit(x: number, y: number): (number, number)
	local m = math.sqrt(x * x + y * y)
	return x / m, y / m
end

-- What the cue ball, alone at (cx, cy) and aimed at (tx, ty), touches first in the simulation ("none" if it stops
-- short), and the sim at that moment
local function firstKind(cx: number, cy: number, tx: number, ty: number, speed: number): (string, Simulate.Sim)
	local dx, dy = unit(tx - cx, ty - cy)
	local sim = Simulate.start(
		{ { id = 0, x = cx, y = cy, vx = 0, vy = 0 } },
		{ dirX = dx, dirY = dy, power = 1, speed = speed }
	)
	while not Simulate.step(sim, 1) do
		if #sim.events > 0 then
			return sim.events[1].kind, sim
		end
	end
	return if #sim.events > 0 then sim.events[1].kind else "none", sim
end

-- What the aim indicator's exact geometry says it touches first
local function exactKind(cx: number, cy: number, tx: number, ty: number): string
	local dx, dy = unit(tx - cx, ty - cy)
	return Preview.firstContact({ { id = 0, x = cx, y = cy } }, dx, dy, T, layout, P).kind
end

-- How far along the path from (cx, cy) toward (tx, ty) the center first comes within `r` of (ox, oy), or nil
local function reach(cx: number, cy: number, tx: number, ty: number, ox: number, oy: number, r: number): number?
	local dx, dy = unit(tx - cx, ty - cy)
	local fx, fy = cx - ox, cy - oy
	local b = fx * dx + fy * dy
	local disc = b * b - (fx * fx + fy * fy - r * r)
	if disc <= 0 then
		return nil
	end
	local t = -b - math.sqrt(disc)
	return if t > 0 then t else nil
end

-- Every jaw (rail end) and its pocket
local jaws: { { x: number, y: number, pocket: Geometry.Pocket } } = {}
for _, rail in layout.rails do
	for _, pin in { { rail.ax, rail.ay }, { rail.bx, rail.by } } do
		local nearest, best = layout.pockets[1], math.huge
		for _, pocket in layout.pockets do
			local d = (pin[1] - pocket.x) ^ 2 + (pin[2] - pocket.y) ^ 2
			if d < best then
				nearest, best = pocket, d
			end
		end
		table.insert(jaws, { x = pin[1], y = pin[2], pocket = nearest })
	end
end

-- Scans aims at the points (x0 + k*step, y) for k = 0..count from a cue spot, at every speed: the sim's first contact
-- must match the exact geometry wherever the ball gets there. Returns how many aims had the jaw and the capture circle
-- within `near` studs of each other, jaw first and pocket first.
local function scan(
	check: any,
	cx: number,
	cy: number,
	x0: number,
	y: number,
	step: number,
	count: number,
	near: number
): (number, number)
	local jawFirst, pocketFirst = 0, 0
	for k = 0, count do
		local tx = x0 + k * step
		local exact = exactKind(cx, cy, tx, y)
		for _, speed in SPEEDS do
			local kind = firstKind(cx, cy, tx, y, speed)
			if kind ~= "none" then
				check.equal(kind, exact, `cue ({cx}, {cy}) aim ({tx}, {y}) at {speed} studs/s`)
			end
		end
		-- the nearest jaw's and pocket's distances along the path
		local tJaw, tPocket = math.huge, math.huge
		for _, jaw in jaws do
			tJaw = math.min(tJaw, reach(cx, cy, tx, y, jaw.x, jaw.y, RADIUS) or math.huge)
			tPocket =
				math.min(tPocket, reach(cx, cy, tx, y, jaw.pocket.x, jaw.pocket.y, jaw.pocket.radius) or math.huge)
		end
		if math.abs(tJaw - tPocket) < near then
			if tJaw < tPocket then
				jawFirst += 1
			else
				pocketFirst += 1
			end
		end
	end
	return jawFirst, pocketFirst
end

return function(test, check)
	test(
		"side pocket: a jaw touched just before the capture circle turns the ball away, at every legal speed",
		function()
			-- From (-4, 0) toward x = -0.0822 on the -y cushion: the jaw at (-0.355, -4) is touched a few thousandths of a
			-- stud of travel before the center enters the side pocket's circle, inside one sub-step. Before the fix the
			-- pocket won at all four speeds.
			check.equal(exactKind(-4, 0, -0.0822, -4), "rail")
			for _, speed in SPEEDS do
				check.equal(firstKind(-4, 0, -0.0822, -4, speed), "rail", `{speed} studs/s`)
			end
		end
	)

	test("corner pocket: a jaw touched just before the capture circle turns the ball away", function()
		-- Found by a random search near the corner jaws; before the fix the pocket won at the faster speeds
		local cases = {
			{ -6.4159, -0.7293, 7.7062, -3.6556, { 25, 37.5 } },
			{ 4.1277, -2.8033, 7.6239, 3.7406, { 12.5, 25, 37.5 } },
			{ 2.0796, 1.7857, -8.0229, 3.7207, { 12.5, 25, 37.5 } },
		}
		for _, c in cases do
			check.equal(exactKind(c[1], c[2], c[3], c[4]), "rail")
			for _, speed in c[5] do
				check.equal(firstKind(c[1], c[2], c[3], c[4], speed), "rail", `cue ({c[1]}, {c[2]}) at {speed}`)
			end
		end
	end)

	test("a graze that touches a jaw and leaves it within one sub-step still counts as the jaw", function()
		-- From (2, 3.2) toward (-0.319, 4) the path skims the jaw at (0.355, 4) so lightly that, at speed, the ball is
		-- already past it (or clear of it) by the end of the sub-step
		check.equal(exactKind(2, 3.2, -0.319, 4), "rail")
		for _, speed in { 12.5, 25, 37.5 } do
			check.equal(firstKind(2, 3.2, -0.319, 4, speed), "rail", `{speed} studs/s`)
		end
	end)

	test("near-simultaneous jaw and capture: side pockets, both orders, every legal speed", function()
		-- Aims across the edge of the side pocket's jaw window, every 0.0002 studs
		local jawFirst, pocketFirst = scan(check, -4, 0, -0.096, -4, 0.0002, 100, 0.03)
		check.truthy(jawFirst > 0, "the scan includes jaw-first near-ties")
		check.truthy(pocketFirst > 0, "the scan includes pocket-first near-ties")
		local j2, p2 = scan(check, 2, 3.2, -0.33, 4, 0.0004, 60, 0.03)
		check.truthy(j2 + p2 > 0, "the mirror side scan includes near-ties")
	end)

	test("near-simultaneous jaw and capture: corner pockets, both orders, every legal speed", function()
		local jawFirst, pocketFirst = scan(check, -6.4159, -0.7293, 7.68, -3.6556, 0.0005, 120, 0.03)
		local j2, p2 = scan(check, 2.0796, 1.7857, -8.06, 3.7207, 0.0005, 120, 0.03)
		check.truthy(jawFirst + j2 > 0, "the scans include jaw-first near-ties")
		check.truthy(pocketFirst + p2 > 0, "the scans include pocket-first near-ties")
	end)

	test("a ball that reaches the capture circle before the jaw drops", function()
		-- Straight at each side pocket's middle and each corner, and just inside the jaw window's pocket edge
		for _, speed in SPEEDS do
			local kind, sim = firstKind(-4, 0, 0, -4, speed)
			check.equal(kind, "pocket", `side middle, {speed}`)
			check.equal(sim.balls[1].pocket, 2, `side middle drops in pocket 2, {speed}`)
			check.equal(firstKind(-4, 0, -0.078, -4, speed), "pocket", `side, just clear of the jaw, {speed}`)
		end
		for _, speed in { 12.5, 25, 37.5 } do
			for index, pocket in layout.pockets do
				if pocket.x ~= 0 then
					local cx, cy = pocket.x - math.sign(pocket.x) * 2, pocket.y - math.sign(pocket.y) * 2
					local _, sim = firstKind(cx, cy, pocket.x, pocket.y, speed)
					check.equal(sim.balls[1].pocket, index, `corner {index} straight in, {speed}`)
				end
			end
		end
	end)

	test("cushion rebounds away from the jaws are unchanged: the same angle out, RailBounce of the speed", function()
		local dx, dy = unit(1, -1)
		local sim = Simulate.start(
			{ { id = 0, x = -3, y = 0, vx = 0, vy = 0 } },
			{ dirX = dx, dirY = dy, power = 1, speed = 25 }
		)
		while #sim.events == 0 and not Simulate.step(sim, 1) do
		end
		local b = sim.balls[1]
		check.equal(sim.events[1].kind, "rail")
		local speed = math.sqrt(b.vx * b.vx + b.vy * b.vy)
		check.near(b.vx / speed, dx, 1e-12, "x direction kept")
		check.near(b.vy / speed, -dy, 1e-12, "y direction mirrored")
		check.near(speed / sim.events[1].speed * dy * -1, P.RailBounce, 1e-3, "RailBounce of the speed")
	end)

	test(
		"a jaw hit square on sends the ball straight back at RailBounce of its speed, without sinking into the jaw",
		function()
			-- Aimed straight at the corner jaw at (-7.5192.., -4) from up the table, from the pocket's side of it so the jaw's
			-- round end is touched, not the cushion's straight face
			local jaw = jaws[1]
			check.equal(jaw.y, -T.Width / 2)
			for _, speed in SPEEDS do
				local cx, cy = jaw.x - 0.3, jaw.y + 1.5
				local dx, dy = unit(jaw.x - cx, jaw.y - cy)
				local sim = Simulate.start(
					{ { id = 0, x = cx, y = cy, vx = 0, vy = 0 } },
					{ dirX = dx, dirY = dy, power = 1, speed = speed }
				)
				local before = 0
				repeat
					local b = sim.balls[1]
					before = math.sqrt(b.vx * b.vx + b.vy * b.vy)
					Simulate.step(sim, 1)
				until #sim.events > 0 or sim.done
				local b = sim.balls[1]
				check.equal(sim.events[1].kind, "rail", `{speed}`)
				local speed2 = math.sqrt(b.vx * b.vx + b.vy * b.vy)
				check.near(b.vx / speed2, -dx, 1e-9, `straight back x, {speed}`)
				check.near(b.vy / speed2, -dy, 1e-9, `straight back y, {speed}`)
				check.near(speed2 / before, P.RailBounce, 2e-3, `RailBounce, {speed}`)
			end
		end
	)

	test("after any jaw bounce the ball never overlaps the jaw", function()
		-- A jaw bounce starts from the exact moment of touching, so the ball comes off clear of the jaw
		local worst = 0
		for _, c in { { -4, 0 }, { 0, -2.5 }, { 4, 2 }, { -6.5, -3 }, { 2, 3.2 } } do
			for _, jaw in jaws do
				for k = -20, 20 do
					local tx, ty = jaw.x + k * 0.01, jaw.y + k * 0.004
					local dx, dy = unit(tx - c[1], ty - c[2])
					local sim = Simulate.start(
						{ { id = 0, x = c[1], y = c[2], vx = 0, vy = 0 } },
						{ dirX = dx, dirY = dy, power = 1, speed = 25 }
					)
					for _ = 1, 400 do
						if Simulate.step(sim, 1) then
							break
						end
						local b = sim.balls[1]
						if not b.pocket then
							for _, j in jaws do
								worst = math.max(worst, RADIUS - math.sqrt((b.x - j.x) ^ 2 + (b.y - j.y) ^ 2))
							end
						end
					end
				end
			end
		end
		check.truthy(worst < 1e-9, `deepest overlap {worst}`)
	end)

	test("jaw shots are deterministic: repeats and any slice size give the same result", function()
		for _, aim in { { -4, 0, -0.0822, -4 }, { -6.4159, -0.7293, 7.7062, -3.6556 }, { 2, 3.2, -0.319, 4 } } do
			local dx, dy = unit(aim[3] - aim[1], aim[4] - aim[2])
			local shot = { dirX = dx, dirY = dy, power = 1, speed = 25 }
			local balls = { { id = 0, x = aim[1], y = aim[2], vx = 0, vy = 0 } }
			local whole = Simulate.run(balls, shot)
			local sliced = Simulate.start(balls, shot)
			while not Simulate.step(sliced, 7) do
			end
			local again = Simulate.run(balls, shot)
			for _, other in { sliced, again } do
				check.equal(other.balls[1].x, whole.balls[1].x)
				check.equal(other.balls[1].y, whole.balls[1].y)
				check.equal(other.balls[1].pocket, whole.balls[1].pocket)
				check.equal(#other.events, #whole.events)
			end
		end
	end)
end
