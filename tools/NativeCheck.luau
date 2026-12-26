--!strict
-- A fingerprint of every ball's final place over a fixed set of 40 breaks, 40 shots and 40 item shots, and how long the
-- physics took.
-- Simulate.luau runs native on servers and Android but as bytecode everywhere else, so results must match exactly:
-- after changing the physics, run this in Lune (lune run tools/NativeCheck), then the same body on a Studio server
-- with a Server execute_luau (requiring the modules from ReplicatedStorage.Shared), and compare the fingerprints.
-- 2026-12-26, after SpinHits, the capped-spin candidates and Ratio's variable split: the five fingerprints are unchanged
-- (829713278, 1768186774, 1656673147, 1356624346, 440575062), and a sixth covers the SpinHits "rails" candidate,
-- 592203427 over 127,495 steps, in both Lune and native on a Studio server.
-- 2026-12-19, the storyboard's placements (development: Barriers, Vortex, Freeze Space, Spring Pads): the three
-- fingerprints above are unchanged, and a fourth covers 40 placement shots. It depends on Config.Abilities' provisional
-- numbers, so it changes whenever they're tuned; what matters is that Lune, a native Studio server and a client agree.
-- With Vortex Radius 5 and Strength 0.8 it was 1885492930 in all three (134,452 steps); with today's 4 and 0.3 it is
-- 692757477 (134,085 steps) in Lune.
-- 2026-12-25, Vortex Model "turn" at TurnRate 1 (development): placements 1356624346 (126,597 steps) in Lune; the other
-- four unchanged. "slow" gives 692757477 again.
-- 2026-12-03, side spin's sign fixed to the screen (right english comes off to the player's right): the side spin
-- shots at the very end give 1656673147 over 179,403 steps in both Lune and native on a Studio server (476851848
-- before the fix); both fingerprints below are unchanged.
-- 2026-12-03, spin Stage A/B: the spin-free shots are unchanged (829713278 over 434,499 steps), and the spin shots at the
-- end have their own fingerprint, 1768186774 over 169,388 steps, in both Lune and native on a Studio server.
-- 2026-11-29, a jaw touched before a pocket's capture turns the ball away: 829713278 over 434,499 steps in both Lune
-- and native on a Studio server. Before that, hits within a sub-step in contact order: 1590552256 over 434,492.
-- The 2026-11-17 value below doesn't reproduce: that day's unchanged code gives 1495418499 over
-- 435,701 steps in both. (2026-11-17, with the item shots: 1579840315; 2026-11-12, breaks and shots only:
-- 1716332278 over 295,933 steps.)
local Config = require("../src/Shared/Config")
local Geometry = require("../src/Shared/Physics/Geometry")
local Simulate = require("../src/Shared/Physics/Simulate")
local params = { Table = Config.Table, Physics = Config.Physics }
local layout = Geometry.build(Config.Table)
local seed = 12345
local function rnd()
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end
local function rack()
	local balls = { { id = 0, x = layout.headLineX, y = 0, vx = 0, vy = 0 } }
	for id, spot in layout.rack do
		table.insert(balls, { id = id, x = spot.x, y = spot.y, vx = 0, vy = 0 })
	end
	return balls
end
local function scattered()
	local balls = {}
	for id = 0, 15 do
		table.insert(balls, {
			id = id,
			x = (rnd() - 0.5) * (Config.Table.Length - 2),
			y = (rnd() - 0.5) * (Config.Table.Width - 2),
			vx = 0,
			vy = 0,
		})
	end
	return balls
end
local parts, sum, steps, simMs = {}, 0, 0, 0
local function record(sim)
	steps += sim.steps
	for _, b in sim.balls do
		local s = string.format("%d:%.17g,%.17g,%s;", b.id, b.x, b.y, tostring(b.pocket))
		for i = 1, #s do
			sum = (sum * 31 + string.byte(s, i)) % 2147483647
		end
	end
end
local apex = layout.rack[1]
local t0 = os.clock()
for k = 1, 40 do
	local dy = (rnd() - 0.5) * 0.2
	local dx, dyy = apex.x - layout.headLineX, apex.y + dy
	local len = math.sqrt(dx * dx + dyy * dyy)
	local t = os.clock()
	local sim = Simulate.run(rack(), { dirX = dx / len, dirY = dyy / len, power = 1, isBreak = true }, params)
	simMs += (os.clock() - t) * 1000
	record(sim)
end
for k = 1, 40 do
	local angle = rnd() * 2 * math.pi
	local balls = scattered()
	local t = os.clock()
	local sim =
		Simulate.run(balls, { dirX = math.cos(angle), dirY = math.sin(angle), power = 0.2 + rnd() * 0.8 }, params)
	simMs += (os.clock() - t) * 1000
	record(sim)
end
-- Item shots, 8 of each, aimed so the item comes into play: Power Shot at 150%, Blast Ball at a ball, the cue ball at a
-- frozen ball, an oil patch under the cue ball, and the cue ball at a blocked pocket
for k = 0, 39 do
	local balls = scattered()
	local cue, target = balls[1], balls[2 + k % 15]
	local kind = k % 5
	local x, y, power, effects = target.x, target.y, 0.2 + rnd() * 0.8, {}
	if kind == 0 then
		power = Config.Items.PowerShotMax
	elseif kind == 1 then
		effects = { blast = true }
	elseif kind == 2 then
		effects = { frozen = { target.id } }
	elseif kind == 3 then
		effects = { oil = { { x = cue.x, y = cue.y } } }
	else
		local pocket = 1 + k % 6
		x, y = layout.pockets[pocket].x, layout.pockets[pocket].y
		effects = { blocked = { pocket } }
	end
	local dx, dyy = x - cue.x, y - cue.y
	local len = math.sqrt(dx * dx + dyy * dyy)
	local t = os.clock()
	local sim = Simulate.run(balls, { dirX = dx / len, dirY = dyy / len, power = power }, params, effects)
	simMs += (os.clock() - t) * 1000
	record(sim)
end
local ms = simMs
print(string.format("lune: fingerprint %d, %d steps, %.0f ms", sum, steps, ms))

-- Spin shots, after everything above so its fingerprint never changes: 40 shots at a ball with a contact point from
-- full draw to full follow, and 8 breaks with spin. Their own fingerprint.
sum, steps, simMs = 0, 0, 0
local maxOffset = Config.Spin.MaxOffset
for k = 0, 39 do
	local balls = scattered()
	local cue, target = balls[1], balls[2 + k % 15]
	local dx, dyy = target.x - cue.x, target.y - cue.y
	local len = math.sqrt(dx * dx + dyy * dyy)
	local top = (rnd() * 2 - 1) * maxOffset
	local t = os.clock()
	local sim =
		Simulate.run(balls, { dirX = dx / len, dirY = dyy / len, power = 0.2 + rnd() * 0.8, spinTop = top }, params)
	simMs += (os.clock() - t) * 1000
	record(sim)
end
for k = 1, 8 do
	local dy = (rnd() - 0.5) * 0.2
	local dx, dyy = apex.x - layout.headLineX, apex.y + dy
	local len = math.sqrt(dx * dx + dyy * dyy)
	local top = (rnd() * 2 - 1) * maxOffset
	local t = os.clock()
	local sim =
		Simulate.run(rack(), { dirX = dx / len, dirY = dyy / len, power = 1, isBreak = true, spinTop = top }, params)
	simMs += (os.clock() - t) * 1000
	record(sim)
end
print(string.format("lune: spin fingerprint %d, %d steps, %.0f ms", sum, steps, simMs))

-- Side and combined spin (stages C and D), after everything above so neither fingerprint above ever changes: 40 shots
-- at a ball with a contact point anywhere in the allowed circle, 8 of them with a frozen ball and a lid, and 8 breaks.
sum, steps, simMs = 0, 0, 0
local function contact(): (number, number)
	local top, side = (rnd() * 2 - 1) * maxOffset, (rnd() * 2 - 1) * maxOffset
	local r = math.sqrt(top * top + side * side)
	if r > maxOffset then
		top, side = top * maxOffset / r, side * maxOffset / r
	end
	return top, side
end
for k = 0, 39 do
	local balls = scattered()
	local cue, target = balls[1], balls[2 + k % 15]
	local dx, dyy = target.x - cue.x, target.y - cue.y
	local len = math.sqrt(dx * dx + dyy * dyy)
	local top, side = contact()
	local effects = if k % 5 == 0 then { frozen = { balls[2 + (k + 3) % 15].id }, blocked = { 1 + k % 6 } } else nil
	local t = os.clock()
	local sim = Simulate.run(
		balls,
		{ dirX = dx / len, dirY = dyy / len, power = 0.2 + rnd() * 0.8, spinTop = top, spinSide = side },
		params,
		effects
	)
	simMs += (os.clock() - t) * 1000
	record(sim)
end
for k = 1, 8 do
	local dy = (rnd() - 0.5) * 0.2
	local dx, dyy = apex.x - layout.headLineX, apex.y + dy
	local len = math.sqrt(dx * dx + dyy * dyy)
	local top, side = contact()
	local t = os.clock()
	local sim = Simulate.run(
		rack(),
		{ dirX = dx / len, dirY = dyy / len, power = 1, isBreak = true, spinTop = top, spinSide = side },
		params
	)
	simMs += (os.clock() - t) * 1000
	record(sim)
end
print(string.format("lune: side spin fingerprint %d, %d steps, %.0f ms", sum, steps, simMs))

-- The storyboard's placements (development), after everything above so no fingerprint above ever changes: 40 shots with
-- Barriers, Vortices, Freeze Spaces and Spring Pads on the table in turn, some with spin, so their arithmetic is
-- compared native against bytecode too. Barriers stand where no ball is, as Placement requires.
sum, steps, simMs = 0, 0, 0
for k = 0, 39 do
	local balls = scattered()
	local cue, target = balls[1], balls[2 + k % 15]
	local dx, dyy = target.x - cue.x, target.y - cue.y
	local len = math.sqrt(dx * dx + dyy * dyy)
	local mx, my = (cue.x + target.x) / 2, (cue.y + target.y) / 2
	local kind = k % 4
	local effects
	if kind == 0 then
		-- A short wall across the line between them, if it touches no ball; else across the table's middle
		local wall = {
			ax = mx - dyy / len * 0.4,
			ay = my + dx / len * 0.4,
			bx = mx + dyy / len * 0.4,
			by = my - dx / len * 0.4,
			hits = k % 8 == 0 and 1 or 0,
		}
		effects = { barriers = { wall } }
	elseif kind == 1 then
		effects = { vortices = { { x = mx, y = my } } }
	elseif kind == 2 then
		effects = { spaces = { { x = cue.x, y = cue.y } }, vortices = { { x = target.x, y = target.y } } }
	else
		effects = { pads = { { rail = 1 + k % 6, from = 0.3, to = 0.6, hits = 0 } }, spaces = { { x = mx, y = my } } }
	end
	local top, side = 0, 0
	if k % 3 == 0 then
		top, side = contact()
	end
	local t = os.clock()
	local sim = Simulate.run(
		balls,
		{ dirX = dx / len, dirY = dyy / len, power = 0.2 + rnd() * 0.8, spinTop = top, spinSide = side },
		params,
		effects
	)
	simMs += (os.clock() - t) * 1000
	record(sim)
end
print(string.format("lune: placements fingerprint %d, %d steps, %.0f ms", sum, steps, simMs))

-- The enhancers (development: Bomb Ball and Infinite Spin), after everything above: 24 shots at a ball, alternately
-- with a bomb and with held side spin
sum, steps, simMs = 0, 0, 0
for k = 0, 23 do
	local balls = scattered()
	local cue, target = balls[1], balls[2 + k % 15]
	local dx, dyy = target.x - cue.x, target.y - cue.y
	local len = math.sqrt(dx * dx + dyy * dyy)
	local top, side = contact()
	local effects = if k % 2 == 0 then { bomb = true } else { holdSpin = true }
	local t = os.clock()
	local sim = Simulate.run(
		balls,
		{ dirX = dx / len, dirY = dyy / len, power = 0.2 + rnd() * 0.8, spinTop = top, spinSide = side },
		params,
		effects
	)
	simMs += (os.clock() - t) * 1000
	record(sim)
end
print(string.format("lune: enhancers fingerprint %d, %d steps, %.0f ms", sum, steps, simMs))

-- 2026-12-26: the SpinHits "rails" candidate (docs/PHYSICS_SPIN.md), after everything above so no fingerprint above
-- ever changes: 40 shots with top or draw and side spin into cushions and balls, on a copy of the physics numbers
sum, steps, simMs = 0, 0, 0
local railsPhysics = table.clone(Config.Physics) :: any
railsPhysics.SpinHits = "rails"
local railsParams = { Table = Config.Table, Physics = railsPhysics }
for k = 0, 39 do
	local balls = scattered()
	local cue, target = balls[1], balls[2 + k % 15]
	local dx, dyy = target.x - cue.x, target.y - cue.y
	local len = math.sqrt(dx * dx + dyy * dyy)
	local top, side = (rnd() * 2 - 1) * maxOffset * 0.7, (rnd() * 2 - 1) * maxOffset * 0.7
	local t = os.clock()
	local sim = Simulate.run(
		balls,
		{ dirX = dx / len, dirY = dyy / len, power = 0.2 + rnd() * 0.8, spinTop = top, spinSide = side },
		railsParams
	)
	simMs += (os.clock() - t) * 1000
	record(sim)
end
print(string.format("lune: SpinHits rails fingerprint %d, %d steps, %.0f ms", sum, steps, simMs))
