--!strict
-- `lune run tools/VortexLab`: identical shots past one Vortex at several strengths (Config.Abilities.Vortex.Strength,
-- a share of the cloth's slowdown), so a provisional strength can be chosen from numbers (docs/ABILITIES.md "Vortex
-- strength"). A lone cue ball rolls along +x past a vortex at (0, 0), starting `offset` ball radii to the side, at a
-- slow, medium and fast speed. For each it reports how far the ball ended up bent toward the centre (in ball widths),
-- its speed as it leaves (as a share of the speed it would have had with no vortex), whether it stopped inside the
-- vortex ("held"), and the shot's length, so a strength that traps balls or drags shots out shows up. Only the pure
-- physics runs: nothing here changes Config on disk.
local Config = require("../src/Shared/Config")
local Simulate = require("../src/Shared/Physics/Simulate")

local R = Config.Table.BallRadius
local V = Config.Abilities.Vortex
local STRENGTHS = { 0.3, 0.7, 1, 2, 4 }
local TURN_RATES = { 0.5, 1, 1.5, 2, 3 } -- Model "turn", per stud travelled at the centre
local OFFSETS = { 1, 2, 3 } -- ball radii from the centre line
local SPEEDS = { 4, 10, 20 } -- studs/s: a soft roll, a medium shot, a hard one (full power is 25)

type Result = { bend: number, keep: number, held: boolean, seconds: number }

-- One shot: the cue ball starts 10 ball radii before the vortex, `offset` radii to the side, heading +x
local function shot(offset: number, speed: number, vortex: boolean): Result
	local y0 = offset * R
	local sim = Simulate.start(
		{ { id = 0, x = -10 * R, y = y0, vx = 0, vy = 0 } },
		{ dirX = 1, dirY = 0, power = 1, speed = speed },
		nil,
		if vortex then { vortices = { { x = 0, y = 0 } } } else nil
	)
	local ball = sim.balls[1]
	local steps = 0
	local exitSpeed: number? = nil
	local reach = V.Radius * R
	local wasInside = false
	while not sim.done and not ball.pocket do
		Simulate.step(sim, 1)
		steps += 1
		local inside = ball.x * ball.x + ball.y * ball.y < reach * reach
		if wasInside and not inside and not exitSpeed then
			exitSpeed = math.sqrt(ball.vx * ball.vx + ball.vy * ball.vy)
		end
		wasInside = wasInside or inside
		-- Stop once it's well past the vortex, or after it has stopped
		if ball.x > reach + 4 * R then
			break
		end
	end
	local held = ball.x * ball.x + ball.y * ball.y < reach * reach and sim.done
	return {
		bend = (y0 - ball.y) / (2 * R),
		keep = exitSpeed or 0,
		held = held,
		seconds = steps * Config.Physics.TimeStep,
	}
end

local saved, savedModel, savedRate = V.Strength, V.Model, V.TurnRate
print("Vortex: radius " .. V.Radius .. " ball radii, falloff " .. V.Falloff)
print("strength | speed | offset | bend (ball widths) | exit speed vs none | held | seconds")
for _, strength in STRENGTHS do
	V.Strength, V.Model = strength, "slow"
	for _, speed in SPEEDS do
		for _, offset in OFFSETS do
			local plain = shot(offset, speed, false)
			local pulled = shot(offset, speed, true)
			local base = shot(offset, speed, false)
			local share = if pulled.keep > 0 and base.keep > 0
				then string.format("%.2f", pulled.keep / base.keep)
				else (if pulled.keep == 0 then "-" else "n/a")
			print(
				string.format(
					"%.1f | %d | %d | %.2f | %s | %s | %.2f (no vortex %.2f)",
					strength,
					speed,
					offset,
					pulled.bend,
					share,
					if pulled.held then "yes" else "no",
					pulled.seconds,
					plain.seconds
				)
			)
		end
	end
end
V.Strength, V.Model, V.TurnRate = saved, savedModel, savedRate

-- The "turn" model: the same shots
print("")
print("turn rate | speed | offset | bend (ball widths) | exit speed vs none | held | seconds")
for _, rate in TURN_RATES do
	V.Model, V.TurnRate = "turn", rate
	for _, speed in SPEEDS do
		for _, offset in OFFSETS do
			local plain = shot(offset, speed, false)
			local pulled = shot(offset, speed, true)
			print(
				string.format(
					"%.1f | %d | %d | %.2f | %s | %s | %.2f (no vortex %.2f)",
					rate,
					speed,
					offset,
					pulled.bend,
					if pulled.keep > 0 and plain.keep > 0 then string.format("%.2f", pulled.keep / plain.keep) else "-",
					if pulled.held then "yes" else "no",
					pulled.seconds,
					plain.seconds
				)
			)
		end
	end
end
V.Strength, V.Model, V.TurnRate = saved, savedModel, savedRate
