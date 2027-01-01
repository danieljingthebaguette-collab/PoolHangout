--!strict
-- The five launch abilities in combination (P27, docs/ABILITY_ACCEPTANCE.md): every pair of Power Shot, Blast Ball,
-- Freeze, Oil Slick and Pocket Block, and all five at once, over the same 24 seeded shots. GAME_SPEC allows effects from
-- both sides at once and Power Shot with Blast Ball in one turn, so each pair can really meet on a table. Each shot
-- must end by slowing (no endless motion on oil), never pass the break's full speed, add no speed beyond its launch
-- (Blast Ball's push aside), keep every ball finite and on the felt or in a pocket, keep a frozen ball exactly still
-- and out of the pockets, drop nothing into a blocked pocket, and play the same twice. tests/combos.spec does this for
-- the storyboard abilities; until now no spec put the launch abilities together.
local Config = require("../src/Shared/Config")
local Simulate = require("../src/Shared/Physics/Simulate")

local T, P = Config.Table, Config.Physics
local LAST_STEP = P.TimeCap / P.TimeStep
local CAP = P.FullPowerSpeed * P.BreakPower

type Setup = { effects: Simulate.Effects, power: number?, launches: boolean? }
type Part = (balls: { Simulate.Ball }, k: number, setup: Setup) -> ()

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

-- Each ability's part of a setup
local PARTS: { [string]: Part } = {
	["Power Shot"] = function(_, k, setup)
		setup.power = 1 + (Config.Items.PowerShotMax - 1) * ((k % 5) + 1) / 5
	end,
	["Blast Ball"] = function(_, _, setup)
		setup.effects.blast = true
		setup.launches = true
	end,
	["Freeze"] = function(balls, k, setup)
		-- The cue ball's target half the time, so the cue ball really meets it
		setup.effects.frozen = { balls[2 + (if k % 2 == 0 then k % 15 else (k + 5) % 15)].id }
	end,
	["Oil Slick"] = function(balls, k, setup)
		local cue, target = balls[1], balls[2 + k % 15]
		setup.effects.oil = { { x = (cue.x + target.x) / 2, y = (cue.y + target.y) / 2 } }
	end,
	["Pocket Block"] = function(_, k, setup)
		setup.effects.blocked = { 1 + k % 6 }
	end,
}
local NAMES = { "Power Shot", "Blast Ball", "Freeze", "Oil Slick", "Pocket Block" }

local function setupFor(names: { string }, balls: { Simulate.Ball }, k: number): Setup
	local setup: Setup = { effects = {} }
	for _, name in names do
		PARTS[name](balls, k, setup)
	end
	return setup
end

local function shotFor(balls: { Simulate.Ball }, k: number, setup: Setup): Simulate.Shot
	local cue, target = balls[1], balls[2 + k % 15]
	local dx, dy = target.x - cue.x, target.y - cue.y
	local len = math.sqrt(dx * dx + dy * dy)
	return { dirX = dx / len, dirY = dy / len, power = setup.power or (0.3 + (k % 7) / 10) }
end

local function play(balls: { Simulate.Ball }, k: number, setup: Setup): (Simulate.Sim, number, number)
	local shot = shotFor(balls, k, setup)
	local sim = Simulate.start(balls, shot, nil, setup.effects)
	local fastestSq = 0
	while not sim.done and sim.steps < LAST_STEP do
		Simulate.step(sim, 1)
		for _, ball in sim.balls do
			fastestSq = math.max(fastestSq, ball.vx * ball.vx + ball.vy * ball.vy)
		end
	end
	return sim, math.sqrt(fastestSq), Simulate.speed(shot)
end

local function fingerprint(sim: Simulate.Sim): string
	local parts = {}
	for _, ball in sim.balls do
		table.insert(parts, string.format("%d:%.17g,%.17g,%s", ball.id, ball.x, ball.y, tostring(ball.pocket)))
	end
	return table.concat(parts, ";")
end

local function copyOf(balls: { Simulate.Ball }): { Simulate.Ball }
	local out = {}
	for i, ball in balls do
		out[i] = table.clone(ball)
	end
	return out
end

return function(test, check)
	local combos: { { string } } = {}
	for i = 1, #NAMES do
		for j = i + 1, #NAMES do
			table.insert(combos, { NAMES[i], NAMES[j] })
		end
	end
	table.insert(combos, table.clone(NAMES))

	for _, names in combos do
		local title = table.concat(names, " + ")
		test("launch abilities together: " .. title, function()
			seed = 11
			for k = 0, 23 do
				local balls = scattered()
				local start = copyOf(balls)
				local setup = setupFor(names, balls, k)
				local sim, fastest, launch = play(balls, k, setup)
				local label = `{title}, shot {k}`
				check.truthy(sim.done and sim.steps < LAST_STEP, `{label}: ended by slowing ({sim.steps} steps)`)
				check.truthy(fastest <= CAP + 1e-9, `{label}: never past the break's speed ({fastest})`)
				if not setup.launches then
					check.truthy(fastest <= launch * 1.06 + 1e-9, `{label}: adds no speed ({fastest}, launch {launch})`)
				end
				local frozen = setup.effects.frozen or {}
				local blocked = setup.effects.blocked or {}
				for _, ball in sim.balls do
					check.truthy(ball.x == ball.x and ball.y == ball.y, `{label}: ball {ball.id} finite`)
					if ball.pocket then
						check.truthy(
							table.find(blocked, ball.pocket) == nil,
							`{label}: ball {ball.id} dropped into a blocked pocket`
						)
					else
						check.truthy(
							math.abs(ball.x) <= T.Length / 2 and math.abs(ball.y) <= T.Width / 2,
							`{label}: ball {ball.id} on the felt`
						)
					end
					if table.find(frozen, ball.id) then
						local before = start[ball.id + 1]
						check.truthy(
							ball.x == before.x and ball.y == before.y and not ball.pocket,
							`{label}: frozen ball {ball.id} still`
						)
					end
				end
				local again = Simulate.run(start, shotFor(start, k, setup), nil, setup.effects)
				check.equal(fingerprint(again), fingerprint(sim), `{label}: plays the same twice`)
			end
		end)
	end
end
