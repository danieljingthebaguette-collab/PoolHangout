--!strict
-- When the cue ball touches two balls in the same physics sub-step, the one it really reached first is hit first and is
-- the first ball hit for the rules, whatever the ids. The cue ball starts at (-2, y) heading +x at two balls at (2, 0)
-- and (2, D + gap), so the travel to each contact has an exact answer to compare with.
local Config = require("../src/Shared/Config")
local EightBall = require("../src/Shared/Rules/EightBall")
local Simulate = require("../src/Shared/Physics/Simulate")

local RADIUS = Config.Table.BallRadius
local D = 2 * RADIUS
local SPEEDS = { 5.25, 12.5, 25, 37.5 } -- the softest shot, mid, full, Power Shot's 150%

local function ball(id: number, x: number, y: number): Simulate.Ball
	return { id = id, x = x, y = y, vx = 0, vy = 0 }
end

-- The two-ball layout: `lowerId` at (2, 0), `upperId` at (2, D + gap), the cue ball at (-2, y)
local function layout(lowerId: number, upperId: number, y: number, gap: number): { Simulate.Ball }
	return { ball(0, -2, y), ball(lowerId, 2, 0), ball(upperId, 2, D + gap) }
end

-- Which ball the straight path from (-2, y) reaches first, from the exact travel to each contact, or nil on a tie
local function exactFirst(lowerId: number, upperId: number, y: number, gap: number): number?
	local toLower = 4 - math.sqrt(D * D - y * y)
	local toUpper = 4 - math.sqrt(D * D - (D + gap - y) ^ 2)
	if toLower == toUpper then
		return nil
	end
	return if toLower < toUpper then lowerId else upperId
end

-- Runs the shot only until the cue ball's first hit
local function firstHit(balls: { Simulate.Ball }, speed: number): number?
	local sim = Simulate.start(balls, { dirX = 1, dirY = 0, power = 1, speed = speed })
	while not sim.firstHit and not Simulate.step(sim, 1) do
	end
	return sim.firstHit
end

-- What the rules decide for side A, on `group`, for a shot whose first ball was `first`, with a rail after it
local function foulFor(group: EightBall.Group, first: number?): EightBall.Foul?
	local balls = {}
	for id = 0, 15 do
		table.insert(balls, ball(id, 0, 0))
	end
	local other: EightBall.Group = if group == "solids" then "stripes" else "solids"
	return EightBall.resolveShot({ A = group, B = other }, "A", {
		isBreak = false,
		firstHit = first,
		dropped = {},
		railAfterHit = true,
		balls = balls,
		calledPocket = nil,
	}).foul
end

return function(test, check)
	-- On these the stripe's contact comes 0.0035 studs of travel before the solid's, well inside one sub-step at 25
	-- studs/s, so the old pass in id order hit the solid first.
	test("a stripe touched just before a solid is the first ball hit, and fouls a player on solids", function()
		local y = 0.217 -- nearer the ball at (2, 0)
		check.equal(exactFirst(11, 3, y, 0), 11)
		local first = firstHit(layout(11, 3, y, 0), 25)
		check.equal(first, 11)
		check.equal(foulFor("solids", first), "wrongBall")
		check.equal(foulFor("stripes", first), nil)
	end)

	test("a solid touched just before a stripe is the first ball hit, and fouls a player on stripes", function()
		local y = 0.217
		check.equal(exactFirst(3, 11, y, 0), 3)
		local first = firstHit(layout(3, 11, y, 0), 25)
		check.equal(first, 3)
		check.equal(foulFor("stripes", first), "wrongBall")
		check.equal(foulFor("solids", first), nil)
	end)

	test("swapping the ids of the same layout swaps the first ball hit", function()
		for _, y in { 0.2170, 0.2230 } do
			local a = firstHit(layout(3, 11, y, 0), 25)
			local b = firstHit(layout(11, 3, y, 0), 25)
			check.equal(a, exactFirst(3, 11, y, 0), `ids 3/11, y {y}`)
			check.equal(b, exactFirst(11, 3, y, 0), `ids 11/3, y {y}`)
			check.truthy(a ~= b, `the swap changes which id is first, y {y}`)
		end
	end)

	test("the order the balls are listed in changes nothing", function()
		local y = 0.223
		local forward = Simulate.run(layout(3, 11, y, 0), { dirX = 1, dirY = 0, power = 1, speed = 25 })
		local listed = layout(3, 11, y, 0)
		local reversed = { listed[3], listed[2], listed[1] }
		local backward = Simulate.run(reversed, { dirX = 1, dirY = 0, power = 1, speed = 25 })
		check.equal(backward.firstHit, forward.firstHit)
		check.equal(#backward.events, #forward.events)
		for i, b in forward.balls do
			check.equal(backward.balls[i].x, b.x, `ball {b.id} x`)
			check.equal(backward.balls[i].y, b.y, `ball {b.id} y`)
		end
	end)

	test("near-simultaneous contacts: the exact first ball at every legal speed, both id orders", function()
		for _, speed in SPEEDS do
			for _, gap in { 0, 0.01, 0.03 } do
				local wrong = 0
				for k = 0, 80 do
					-- across the band where both balls are reached within one sub-step
					local y = (D + gap) / 2 - 0.02 + k * 0.0005
					for _, ids in { { 3, 11 }, { 11, 3 } } do
						local exact = exactFirst(ids[1], ids[2], y, gap)
						if exact and firstHit(layout(ids[1], ids[2], y, gap), speed) ~= exact then
							wrong += 1
						end
					end
				end
				check.equal(wrong, 0, `speed {speed}, gap {gap}`)
			end
		end
	end)

	test("a truly simultaneous contact: both balls are hit, the lower id counts first, every time", function()
		-- The path runs exactly between the two balls, so both contacts come at the same instant
		local gap = 0.01
		local y = (D + gap) / 2
		check.equal(exactFirst(3, 11, y, gap), nil, "an exact tie")
		local runs = {}
		for _, ids in { { 3, 11 }, { 11, 3 } } do
			local sim = Simulate.run(layout(ids[1], ids[2], y, gap), { dirX = 1, dirY = 0, power = 1, speed = 25 })
			check.equal(sim.firstHit, 3, "the lower id counts as first")
			local moved = 0
			for _, b in sim.balls do
				if b.id ~= 0 and (b.x ~= 2 or (b.y ~= 0 and b.y ~= D + gap)) then
					moved += 1
				end
			end
			check.equal(moved, 2, "both balls were hit")
			table.insert(runs, sim)
		end
		local again = Simulate.run(layout(3, 11, y, gap), { dirX = 1, dirY = 0, power = 1, speed = 25 })
		for i, b in runs[1].balls do
			check.equal(again.balls[i].x, b.x, `repeat, ball {b.id} x`)
			check.equal(again.balls[i].y, b.y, `repeat, ball {b.id} y`)
		end
	end)

	test("the first ball hit reaches the foul rules: a near-tie decides wrong ball or legal", function()
		-- A player on solids: legal when the solid is truly first, a foul when the stripe is
		for _, speed in SPEEDS do
			check.equal(foulFor("solids", firstHit(layout(3, 11, 0.217, 0), speed)), nil, `solid first, {speed}`)
			check.equal(
				foulFor("solids", firstHit(layout(11, 3, 0.217, 0), speed)),
				"wrongBall",
				`stripe first, {speed}`
			)
		end
	end)

	test("ordinary single hits are unchanged: head-on and a cut", function()
		-- Head-on: the cue ball keeps (1 - BallBounce) / 2 of its speed and the object ball goes straight on
		local sim = Simulate.start({ ball(0, -2, 0), ball(1, 0, 0) }, { dirX = 1, dirY = 0, power = 1, speed = 25 })
		local before = 0
		repeat
			before = sim.balls[1].vx
			Simulate.step(sim, 1)
		until sim.firstHit or sim.done
		local cue, object = sim.balls[1], sim.balls[2]
		check.near(cue.vx / before, (1 - Config.Physics.BallBounce) / 2, 1e-3, "cue ball keeps")
		check.near(object.vx / before, (1 + Config.Physics.BallBounce) / 2, 1e-3, "object ball gets")
		check.equal(object.vy, 0, "straight on")
		-- A cut: the object ball leaves along the line of centers at the moment of contact
		local b = 0.2
		local cut = Simulate.start({ ball(0, -2, b), ball(1, 0, 0) }, { dirX = 1, dirY = 0, power = 1, speed = 25 })
		while not cut.firstHit and not Simulate.step(cut, 1) do
		end
		local contactX = -math.sqrt(D * D - b * b)
		local nx, ny = -contactX / D, -b / D
		local o = cut.balls[2]
		local speed = math.sqrt(o.vx * o.vx + o.vy * o.vy)
		check.near(o.vx / speed, nx, 1e-9, "cut direction x")
		check.near(o.vy / speed, ny, 1e-9, "cut direction y")
	end)
end
