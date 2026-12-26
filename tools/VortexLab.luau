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

-- Stress (2026-12-26): a full rack and the cue ball, many shots, vortices where they're hardest on the physics. For
-- each spot: how much longer shots run than without the vortex, the longest any ball spent moving inside a vortex,
-- the share of shots it changed what dropped, and any shot that hit the time cap (a trap or an orbit).
local Geometry = require("../src/Shared/Physics/Geometry")
local EightBall = require("../src/Shared/Rules/EightBall")
local layout = Geometry.build(Config.Table)
local corner = layout.pockets[1]
local SPOTS: { { name: string, at: { { x: number, y: number } } } } = {
	{ name = "centre", at = { { x = 0, y = 0 } } },
	{ name = "by a corner pocket", at = { { x = corner.x * 0.85, y = corner.y * 0.7 } } },
	{ name = "on a long cushion", at = { { x = 1.5, y = Config.Table.Width / 2 - 1.2 * R } } },
	{ name = "on the rack", at = { { x = layout.rack[1].x + 2 * R, y = 0 } } },
	{ name = "two overlapping", at = { { x = -1, y = 0.5 }, { x = -1 + 3 * R, y = 0.5 } } },
}
local seed = 5
local function rand(): number
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end
-- `lune run tools/VortexLab <rate>`: the stress at another TurnRate
local stressRate = tonumber((require("@lune/process") :: any).args[1]) or Config.Abilities.Vortex.TurnRate
V.TurnRate = stressRate
print("\nstress (turn rate " .. stressRate .. ", 40 shots a spot, power 0.2-1 and breaks)")
print("spot | longer than without (mean / most) | most seconds moving inside | drops changed | time cap hit")
V.Model = "turn"
for _, spot in SPOTS do
	local extra, most, inside, changed, capped = 0, 0, 0, 0, 0
	for n = 1, 40 do
		local balls = EightBall.rack(layout, function(k: number): number
			return 1 + math.floor(rand() * k)
		end)
		local isBreak = n % 8 == 0
		local a = (rand() - 0.5) * 1.2
		local s: Simulate.Shot = {
			dirX = 1,
			dirY = if isBreak then 0 else a,
			power = if isBreak then 1 else 0.2 + rand() * 0.8,
			isBreak = isBreak,
		}
		local l = math.sqrt(1 + s.dirY * s.dirY)
		s.dirX, s.dirY = 1 / l, s.dirY / l
		local plain = Simulate.run(balls, s)
		local sim = Simulate.start(balls, s, nil, { vortices = spot.at })
		local reach = V.Radius * R
		local time: { [number]: number } = {}
		while not sim.done do
			Simulate.step(sim, 1)
			for _, b in sim.balls do
				if not b.pocket and (b.vx ~= 0 or b.vy ~= 0) then
					for _, c in spot.at do
						local dx, dy = b.x - c.x, b.y - c.y
						if dx * dx + dy * dy < reach * reach then
							time[b.id] = (time[b.id] or 0) + Config.Physics.TimeStep
							break
						end
					end
				end
			end
		end
		local d = (sim.steps - plain.steps) * Config.Physics.TimeStep
		extra += d
		most = math.max(most, d)
		for _, t in time do
			inside = math.max(inside, t)
		end
		if sim.steps >= Config.Physics.TimeCap / Config.Physics.TimeStep then
			capped += 1
		end
		local function key(x: Simulate.Sim): string
			local parts = {}
			for _, e in Simulate.dropped(x) do
				table.insert(parts, e.id .. ":" .. e.pocket)
			end
			table.sort(parts)
			return table.concat(parts, ",")
		end
		if key(plain) ~= key(sim) then
			changed += 1
		end
	end
	print(
		string.format(
			"%s | %+.2f s / %+.2f s | %.2f s | %d%% | %d",
			spot.name,
			extra / 40,
			most,
			inside,
			math.floor(100 * changed / 40 + 0.5),
			capped
		)
	)
end
V.Model, V.TurnRate = savedModel, savedRate
