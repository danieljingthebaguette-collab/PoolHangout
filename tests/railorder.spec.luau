--!strict
-- A rail and a ball touched in the same physics sub-step go in the order they really happened, for the physics and for
-- the foul rules. Astra's fixture (docs/PHYSICS_SPIN.md "Rail before ball"): the cue ball grazes the right cushion
-- 0.0012 studs before it reaches the 1, both inside one 1/960 s sub-step. The old pass ran every ball hit before any
-- rail, so it logged ball then rail and passed a shot that really fouls (no rail after the first hit).
local Config = require("../src/Shared/Config")
local Simulate = require("../src/Shared/Physics/Simulate")

local POWER = 0.05

local function fixture(sx: number, sy: number): ({ Simulate.Ball }, Simulate.Shot)
	return {
		{ id = 0, x = 7.7366 * sx, y = -3.45312 * sy, vx = 0, vy = 0 },
		{ id = 1, x = 7.755 * sx, y = -2.8 * sy, vx = 0, vy = 0 },
		{ id = 8, x = 0, y = 0, vx = 0, vy = 0 },
	}, { dirX = 0.2 * sx, dirY = math.sqrt(0.96) * sy, power = POWER }
end

-- The physics numbers with the time step divided by `divisor`, for a finer reference
local function finer(divisor: number): Simulate.Params
	local physics = table.clone(Config.Physics) :: any
	physics.TimeStep /= divisor
	return { Table = Config.Table, Physics = physics }
end

-- The first two contacts' kinds, whether a rail came after the first hit, and the final positions
local function summary(sim: Simulate.Sim): (string, boolean)
	local kinds = {}
	for _, event in sim.events do
		if #kinds < 2 and (event.kind == "ball" or event.kind == "rail") then
			table.insert(kinds, event.kind)
		end
	end
	return table.concat(kinds, " "), Simulate.railAfterFirstHit(sim)
end

return function(test, check)
	test("a rail grazed just before the first ball counts before it, in all four mirror images", function()
		for _, sx in { 1, -1 } do
			for _, sy in { 1, -1 } do
				local balls, shot = fixture(sx, sy)
				local order, after = summary(Simulate.run(balls, shot))
				check.equal(order, "rail ball", `mirror {sx},{sy}: contact order`)
				check.equal(after, false, `mirror {sx},{sy}: no rail after the hit, so a foul`)
			end
		end
	end)

	test("production agrees with a 16 times finer step: order, foul and where the balls end", function()
		for _, sx in { 1, -1 } do
			for _, sy in { 1, -1 } do
				local balls, shot = fixture(sx, sy)
				local sim = Simulate.run(balls, shot)
				local fineBalls, fineShot = fixture(sx, sy)
				local fine = Simulate.run(fineBalls, fineShot, finer(16))
				local order, after = summary(sim)
				local fineOrder, fineAfter = summary(fine)
				check.equal(order, fineOrder, "order")
				check.equal(after, fineAfter, "rail after the hit")
				for i, b in sim.balls do
					local f = fine.balls[i]
					local near = math.abs(b.x - f.x) < 0.02 and math.abs(b.y - f.y) < 0.02
					check.truthy(near, `ball {b.id} ends near the fine run`)
				end
			end
		end
	end)

	test("a pocket's jaw grazed just before a ball comes first: no false scratch", function()
		-- Found in a sweep near the top-right corner: the jaw comes 0.0005 s before the 3, in one sub-step. The old
		-- pass hit the 3 first, and the cue ball went on to scratch; every finer step (2 to 32 times) touches the jaw
		-- first and keeps the cue ball up.
		local function balls(): { Simulate.Ball }
			return {
				{ id = 0, x = 6.731721, y = 3.52547, vx = 0, vy = 0 },
				{ id = 3, x = 7.580488, y = 3.383379, vx = 0, vy = 0 },
			}
		end
		local shot = { dirX = 0.932362, dirY = 0.361526, power = 0.766236 }
		local sim = Simulate.run(balls(), shot)
		check.equal(sim.events[1].kind, "rail", "the jaw first")
		check.equal(sim.balls[1].pocket, nil, "no scratch")
		local fine = Simulate.run(balls(), shot, finer(16))
		check.equal(fine.balls[1].pocket, nil, "the fine run agrees")
	end)

	test("controls: clear of the rail it hits the ball first, and a clear rail-first shot is unchanged", function()
		-- 0.05 studs farther from the cushion: it reaches the 1 well before the rail
		local balls, shot = fixture(1, 1)
		balls[1].x -= 0.05
		local order = summary(Simulate.run(balls, shot))
		check.equal(order:sub(1, 4), "ball", "ball first")
		-- 0.05 studs nearer the 1's line: the rail comes first by a wide margin, at both step sizes
		local railBalls, railShot = fixture(1, 1)
		railBalls[1].y -= 0.05
		local fineBalls, fineShot = fixture(1, 1)
		fineBalls[1].y -= 0.05
		local coarse = summary(Simulate.run(railBalls, railShot))
		check.equal(coarse, summary(Simulate.run(fineBalls, fineShot, finer(16))), "same")
	end)
end
