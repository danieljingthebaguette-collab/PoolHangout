--!strict
-- The storyboard abilities in combination (development, docs/ABILITIES.md "Combinations"): each pair the matrix lists,
-- over the same 24 seeded shots, must end on its own (no endless movement or trapped balls), never move a ball faster
-- than the break's full speed, never add speed unless the combination has something that launches (Spring Pad, Bomb
-- Ball, Ratio), leave every ball on the felt or in a pocket, keep frozen balls still and play the same twice.
local Config = require("../src/Shared/Config")
local Geometry = require("../src/Shared/Physics/Geometry")
local Simulate = require("../src/Shared/Physics/Simulate")

local T, P = Config.Table, Config.Physics
local LAST_STEP = P.TimeCap / P.TimeStep
local CAP = P.FullPowerSpeed * P.BreakPower
local layout = Geometry.build(T)

type Setup = {
	effects: Simulate.Effects,
	power: number?,
	top: number?,
	side: number?,
	launches: boolean?,
}
type Combo = { name: string, make: (balls: { Simulate.Ball }, k: number) -> Setup }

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
local function middle(balls: { Simulate.Ball }, k: number): (number, number)
	local cue, target = balls[1], balls[2 + k % 15]
	return (cue.x + target.x) / 2, (cue.y + target.y) / 2
end
-- A short wall across the cue ball's line to its target, half way along
local function wall(balls: { Simulate.Ball }, k: number): Simulate.Barrier
	local cue, target = balls[1], balls[2 + k % 15]
	local dx, dy = target.x - cue.x, target.y - cue.y
	local len = math.sqrt(dx * dx + dy * dy)
	local mx, my = (cue.x + target.x) / 2, (cue.y + target.y) / 2
	return {
		ax = mx - dy / len * 0.4,
		ay = my + dx / len * 0.4,
		bx = mx + dy / len * 0.4,
		by = my - dx / len * 0.4,
		hits = 0,
	}
end
local function pad(k: number): Simulate.Pad
	return { rail = 1 + k % #layout.rails, from = 0.3, to = 0.6, hits = 0 }
end
local function full(): (number, number)
	local m = Config.Spin.MaxOffset
	return m * (rnd() * 2 - 1), m * (rnd() * 2 - 1)
end

local COMBOS: { Combo } = {
	{
		name = "Spring Pad + 200% Shot",
		make = function(_, k)
			return {
				effects = { pads = { pad(k), pad(k + 3) } },
				power = Config.Abilities.DoubleShot.Max,
				launches = true,
			}
		end,
	},
	{
		name = "Spring Pad + Infinite Spin",
		make = function(_, k)
			local top, side = full()
			return { effects = { pads = { pad(k) }, holdSpin = true }, top = top, side = side, launches = true }
		end,
	},
	{
		name = "Vortex + Barriers",
		make = function(balls, k)
			local mx, my = middle(balls, k)
			return { effects = { vortices = { { x = mx, y = my } }, barriers = { wall(balls, k + 1) } } }
		end,
	},
	{
		name = "Vortex + Freeze Space",
		make = function(balls, k)
			local mx, my = middle(balls, k)
			return { effects = { vortices = { { x = mx, y = my } }, spaces = { { x = mx + 0.3, y = my } } } }
		end,
	},
	{
		name = "Bomb Ball + Barriers",
		make = function(balls, k)
			return { effects = { bomb = true, barriers = { wall(balls, k) } }, launches = true }
		end,
	},
	{
		name = "Freeze Space + Infinite Spin",
		make = function(balls, k)
			local top, side = full()
			return {
				effects = { spaces = { { x = balls[1].x, y = balls[1].y } }, holdSpin = true },
				top = top,
				side = side,
			}
		end,
	},
	{
		name = "every placement at once",
		make = function(balls, k)
			local mx, my = middle(balls, k)
			return {
				effects = {
					pads = { pad(k) },
					barriers = { wall(balls, k) },
					vortices = { { x = mx, y = my } },
					spaces = { { x = -mx, y = -my } },
				},
				launches = true,
			}
		end,
	},
	{
		name = "every enhancer at once (200% Shot, Bomb Ball, Infinite Spin)",
		make = function(_, _k)
			local top, side = full()
			return {
				effects = { bomb = true, holdSpin = true },
				power = Config.Abilities.DoubleShot.Max,
				top = top,
				side = side,
				launches = true,
			}
		end,
	},
	{
		name = "the five items under placements (Freeze, Oil Slick, Pocket Block + Vortex, Barrier)",
		make = function(balls, k)
			local mx, my = middle(balls, k)
			return {
				effects = {
					frozen = { balls[2 + (k + 5) % 15].id },
					oil = { { x = balls[1].x, y = balls[1].y } },
					blocked = { 1 + k % 6 },
					vortices = { { x = mx, y = my } },
					barriers = { wall(balls, k + 2) },
				},
			}
		end,
	},
	{
		name = "Ratio + Vortex",
		make = function(balls, k)
			local mx, my = middle(balls, k)
			return {
				effects = {
					ratio = { id = balls[2 + k % 15].id, boost = Config.Abilities.Ratio.Boost },
					vortices = { { x = mx, y = my } },
				},
				launches = true,
			}
		end,
	},
}

local function shotFor(balls: { Simulate.Ball }, k: number, setup: Setup): Simulate.Shot
	local cue, target = balls[1], balls[2 + k % 15]
	local dx, dy = target.x - cue.x, target.y - cue.y
	local len = math.sqrt(dx * dx + dy * dy)
	return {
		dirX = dx / len,
		dirY = dy / len,
		power = setup.power or (0.3 + (k % 7) / 10),
		spinTop = setup.top,
		spinSide = setup.side,
	}
end

-- One shot, stepped one step at a time so the fastest any ball ever moved is known
local function play(balls: { Simulate.Ball }, k: number, setup: Setup): (Simulate.Sim, number, number)
	local shot = shotFor(balls, k, setup)
	local sim = Simulate.start(balls, shot, nil, setup.effects)
	local launch = Simulate.speed(shot)
	local fastestSq = 0
	while not sim.done and sim.steps < LAST_STEP do
		Simulate.step(sim, 1)
		for _, ball in sim.balls do
			fastestSq = math.max(fastestSq, ball.vx * ball.vx + ball.vy * ball.vy)
		end
	end
	return sim, math.sqrt(fastestSq), launch
end

local function fingerprint(sim: Simulate.Sim): string
	local parts = {}
	for _, ball in sim.balls do
		table.insert(parts, string.format("%d:%.17g,%.17g,%s", ball.id, ball.x, ball.y, tostring(ball.pocket)))
	end
	return table.concat(parts, ";")
end

return function(test, check)
	for _, combo in COMBOS do
		test("ability combination: " .. combo.name, function()
			seed = 7
			for k = 0, 23 do
				local balls = scattered()
				local setup = combo.make(balls, k)
				local copy = table.clone(balls)
				for i, ball in copy do
					copy[i] = table.clone(ball)
				end
				local sim, fastest, launch = play(balls, k, setup)
				local label = `{combo.name}, shot {k}`
				check.truthy(sim.done and sim.steps < LAST_STEP, `{label}: ended by slowing ({sim.steps} steps)`)
				check.truthy(fastest <= CAP + 1e-9, `{label}: never past the break's speed ({fastest})`)
				-- The plain shot is only played when the launch alone doesn't settle it: the bound is never under launch × 1.06
				if not setup.launches and fastest > launch * 1.06 + 1e-9 then
					-- No faster than the same shot with no abilities: spin already speeds a ball up (follow after the strike,
					-- side spin off a cushion), so the bound is that shot's fastest, or the launch, plus a little
					local _, plain =
						play(balls, k, { effects = {}, power = setup.power, top = setup.top, side = setup.side })
					local bound = math.max(plain, launch) * 1.06
					check.truthy(
						fastest <= bound + 1e-9,
						`{label}: adds no speed ({fastest}, plain {plain}, launch {launch})`
					)
				end
				local frozen = setup.effects.frozen
				for _, ball in sim.balls do
					check.truthy(ball.x == ball.x and ball.y == ball.y, `{label}: ball {ball.id} finite`)
					if not ball.pocket then
						check.truthy(
							math.abs(ball.x) <= T.Length / 2 and math.abs(ball.y) <= T.Width / 2,
							`{label}: ball {ball.id} on the felt`
						)
					end
					if frozen and table.find(frozen, ball.id) then
						local before = copy[ball.id + 1]
						check.truthy(ball.x == before.x and ball.y == before.y, `{label}: frozen ball {ball.id} still`)
					end
				end
				-- The same shot again, from the same starting copy, lands every ball in the same place. In one go this time:
				-- how it's stepped mustn't matter either. make() draws new random spin for some combos, so only those without
				-- spin are played again (it's still called for them, to keep the later shots' draws)
				local repeated = combo.make(copy, k)
				if setup.top == nil then
					local again = Simulate.run(copy, shotFor(copy, k, repeated), nil, repeated.effects)
					check.equal(fingerprint(again), fingerprint(sim), `{label}: plays the same twice`)
				end
			end
		end)
	end
end
