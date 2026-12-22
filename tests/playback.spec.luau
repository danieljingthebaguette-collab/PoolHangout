--!strict
-- What a player sees of a shot: every screen replays the server's simulation through ShotCamera.playback
-- (Client/TableView). Found 2026-12-22: with the cinematic camera's slow motion, a ball drawn at 35% speed for 0.7 s
-- was then drawn speeding back up to 100% over 0.6 s, so a ball that was really slowing down looked as if it sped up.
-- These check the drawn motion itself, frame by frame, with the real physics.
local Config = require("../src/Shared/Config")
local Geometry = require("../src/Shared/Physics/Geometry")
local ShotCamera = require("../src/Shared/ShotCamera")
local Simulate = require("../src/Shared/Physics/Simulate")

local layout = Geometry.build(Config.Table)
local STEP = Config.Physics.TimeStep

-- A lone cue ball rolled the whole length of the table, from beside the foot rail, drawn at `fps` with `slow` (nil = none). Returns how far it moves on
-- screen each frame until its first rail (so nothing but friction changes its speed), and the most physics steps one
-- frame ran.
local function drawn(fps: number, slow: ShotCamera.Slow?, power: number): ({ number }, number)
	local startX = Config.Table.Length / 2 - 2 * Config.Table.BallRadius
	local sim = Simulate.start({ { id = 0, x = startX, y = 0, vx = 0, vy = 0 } }, {
		dirX = -1,
		dirY = 0,
		power = power,
	})
	local dt = 1 / fps
	local age, elapsed = 0, 0
	local moves: { number } = {}
	local most = 0
	local lastX = sim.balls[1].x
	for _ = 1, fps * 10 do
		age, elapsed = ShotCamera.playback(age, elapsed, dt, slow)
		local steps = math.floor(elapsed / STEP) - sim.steps
		most = math.max(most, steps)
		local done = Simulate.step(sim, steps)
		if #sim.events > 0 or done then
			break
		end
		table.insert(moves, lastX - sim.balls[1].x)
		lastX = sim.balls[1].x
	end
	return moves, most
end

-- How much faster the ball is ever drawn than it was earlier: 1 means it never speeds up. Frames land on whole physics
-- steps, so one frame can run a step more than the next: it compares 0.1 s spans, each against the slowest before it.
local function worstGrowth(moves: { number }): number
	local worst, slowest = 1, math.huge
	local span = 6
	for i = 1, #moves - span + 1, span do
		local sum = 0
		for k = i, i + span - 1 do
			sum += moves[k]
		end
		if slowest < math.huge and slowest > 0 then
			worst = math.max(worst, sum / slowest)
		end
		slowest = math.min(slowest, sum)
	end
	return worst
end

return function(test, check)
	test("the default shot camera draws a rolling ball that only ever slows down", function()
		local slow = ShotCamera.slowFor(Config.Camera.Shot)
		for _, power in { 0.3, 0.6, 0.9 } do
			local moves = drawn(60, slow, power)
			check.truthy(#moves > 30, `power {power}: rolled long enough to judge`)
			check.truthy(
				worstGrowth(moves) <= 1.015,
				`power {power}: never drawn speeding up (beyond one physics step of rounding)`
			)
		end
	end)

	test("slow motion, if turned back on, is the speed-up players saw", function()
		local slow = { rate = 0.35, hold = 0.7, ramp = 0.6 }
		local moves = drawn(60, slow, 0.6)
		check.truthy(worstGrowth(moves) > 2, "easing back to full speed draws the ball over twice as fast as it was")
		check.truthy(ShotCamera.slowFor({ SlowMotion = false, SlowRate = 0.35, SlowHold = 0.7, SlowRamp = 0.6 }) == nil)
		check.truthy(ShotCamera.slowFor({ SlowMotion = true, SlowRate = 0.35, SlowHold = 0.7, SlowRamp = 0.6 }) ~= nil)
	end)

	test("no catch-up bursts: each frame runs only the physics steps its own time covers, at any frame rate", function()
		for _, fps in { 30, 60, 144 } do
			local moves, most = drawn(fps, nil, 1)
			check.truthy(#moves > 10, `{fps} fps: drew frames`)
			check.truthy(most <= math.ceil(1 / fps / STEP) + 1, `{fps} fps: at most one frame's worth of steps`)
		end
	end)

	test("the same shot ends in the same place whatever the frame rate or slow motion", function()
		local function finalX(fps: number, slow: ShotCamera.Slow?): number
			local sim = Simulate.start({ { id = 0, x = layout.headLineX, y = 0, vx = 0, vy = 0 } }, {
				dirX = 1,
				dirY = 0.3,
				power = 0.8,
			})
			local age, elapsed = 0, 0
			for _ = 1, fps * 60 do
				age, elapsed = ShotCamera.playback(age, elapsed, 1 / fps, slow)
				if Simulate.step(sim, math.floor(elapsed / STEP) - sim.steps) then
					break
				end
			end
			return sim.balls[1].x
		end
		local reference = finalX(60, nil)
		check.equal(finalX(30, nil), reference, "30 fps")
		check.equal(finalX(144, nil), reference, "144 fps")
		check.equal(finalX(60, { rate = 0.35, hold = 0.7, ramp = 0.6 }), reference, "with slow motion")
	end)
end
