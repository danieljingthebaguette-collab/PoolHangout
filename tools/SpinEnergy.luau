--!strict
-- Spin energy lab (development only, GAME_SPEC: Spin; docs/PHYSICS_SPIN.md). Steps fixed shots through the real
-- physics one sub-step at a time and reports, per unit mass, what the strike gives the cue ball and where the energy
-- goes: translational KE ½v², rotational KE ½·(2/5)·(Rω)² (a solid ball, I = 2/5 mR²), with Rω = v − slip for the
-- rolling-axis spin (Approach A keeps the slip, the contact point's velocity) and sz for side spin. Beside each, what a
-- real ball struck at the same point would do (the textbook impulse model, the strike speed matched). Nothing here
-- changes Config.
--
--   lune run tools/SpinEnergy                    today's Config
--   lune run tools/SpinEnergy StrikeSpin=1       an alternative calibration (any Config.Physics number, or MaxOffset)
--   lune run tools/SpinEnergy only=free          one section: free, side, hit, rail, audit
local process = require("@lune/process")

local Config = require("../src/Shared/Config")
local Simulate = require("../src/Shared/Physics/Simulate")

local physics = table.clone(Config.Physics) :: any
local maxOffset = Config.Spin.MaxOffset
local only: string? = nil
for _, arg in process.args do
	local key, value = string.match(arg, "^(%w+)=(.+)$")
	if key == "only" then
		only = value
	elseif key == "MaxOffset" and tonumber(value) then
		maxOffset = tonumber(value) :: number
	elseif key and tonumber(value) and physics[key] ~= nil then
		physics[key] = tonumber(value)
	elseif key and type(physics[key]) == "string" then
		physics[key] = value
	else
		error(`unknown setting "{arg}"`)
	end
end
local params = { Table = Config.Table, Physics = physics }
-- A table big enough that a ball rolls out its spin before any cushion: pockets and rails far away
local bigTable = table.clone(Config.Table) :: any
bigTable.Length, bigTable.Width = 2000, 1000
local bigParams = { Table = bigTable, Physics = physics }

local function section(name: string, about: string): boolean
	if only and not string.find(string.lower(name), string.lower(only), 1, true) then
		return false
	end
	print(`\n== {name} ==\n{about}`)
	return true
end

type Energy = { trans: number, rot: number, side: number }
local function energy(ball: Simulate.Ball): Energy
	local vx, vy = ball.vx, ball.vy
	local sx, sy = ball.sx or 0, ball.sy or 0
	local wx, wy = vx - sx, vy - sy -- R·ω about the rolling axis, as a velocity
	local sz = ball.sz or 0
	return {
		trans = 0.5 * (vx * vx + vy * vy),
		rot = 0.2 * (wx * wx + wy * wy),
		side = 0.2 * sz * sz,
	}
end
local function total(e: Energy): number
	return e.trans + e.rot + e.side
end

local function shot(dx: number, dy: number, power: number, top: number?, side: number?): Simulate.Shot
	local l = math.sqrt(dx * dx + dy * dy)
	local t, s = top or 0, side or 0
	local r = math.sqrt(t * t + s * s)
	if r > maxOffset then
		t, s = t * maxOffset / r, s * maxOffset / r
	end
	return {
		dirX = dx / l,
		dirY = dy / l,
		power = power,
		spinTop = if t ~= 0 then t else nil,
		spinSide = if s ~= 0 then s else nil,
	}
end

local function ball(id: number, x: number, y: number): Simulate.Ball
	return { id = id, x = x, y = y, vx = 0, vy = 0 }
end

local POWERS = { 0.3, 0.6, 1 }
local OFFSETS = { -1, -0.5, 0, 0.5, 1 } -- shares of MaxOffset: full draw … full follow

print(
	string.format(
		"SpinEnergy: SpinHits %s, StrikeSpin %g, SlideFriction %g, RollingSlowdown %g, MaxOffset %g, FullPowerSpeed %g",
		physics.SpinHits,
		physics.StrikeSpin,
		physics.SlideFriction,
		physics.RollingSlowdown,
		maxOffset,
		physics.FullPowerSpeed
	)
)

-- 1. Free roll: the cue ball alone on a huge table
if
	section(
		"free",
		"The cue ball alone, rolling out its spin. v0: strike speed; slip0: contact slip (+ forward); E: energy per unit\n"
			.. "mass at the strike (trans + rot); tRoll: seconds until it rolls; vRoll: speed then; peak: fastest; lost:\n"
			.. "share of the strike's energy the cloth took by tRoll (sliding plus rolling friction); dist: studs to stop.\n"
			.. "real vRoll: a real ball struck there with the same v0 (5/7·(1+top)·v0, rolling friction ignored)"
	)
then
	print("power  top    v0     slip0   Etrans  Erot    tRoll  vRoll  vRoll/v0 peak/v0 lost   dist    real vRoll/v0")
	for _, power in POWERS do
		for _, share in OFFSETS do
			local top = share * maxOffset
			local sim = Simulate.start({ ball(0, -900, 0) }, shot(1, 0, power, top), bigParams)
			local cue = sim.balls[1]
			local v0 = math.sqrt(cue.vx * cue.vx + cue.vy * cue.vy)
			local slip0 = cue.sx or 0 -- along the shot: + is the contact point sliding forward (draw)
			local e0 = energy(cue)
			local peak, tRoll, vRoll, eRoll = v0, 0, v0, total(e0)
			local rolled = cue.sx == nil
			local steps = 0
			while not Simulate.step(sim, 1) do
				steps += 1
				local speed = math.sqrt(cue.vx * cue.vx + cue.vy * cue.vy)
				peak = math.max(peak, speed)
				if not rolled and cue.sx == nil then
					rolled = true
					tRoll, vRoll, eRoll = (sim.steps * physics.TimeStep), speed, total(energy(cue))
				end
			end
			local dist = cue.x + 900
			print(
				string.format(
					"%4.1f  %+5.2f  %5.2f  %+6.2f  %6.1f  %6.1f  %5.2f  %+6.2f  %+6.3f   %6.3f  %4.0f%%  %6.1f  %+6.3f",
					power,
					top,
					v0,
					slip0,
					e0.trans,
					e0.rot,
					tRoll,
					vRoll,
					vRoll / v0,
					peak / v0,
					100 * (1 - eRoll / total(e0)),
					dist,
					5 / 7 * (1 + top)
				)
			)
		end
	end
	print(
		"\nNeutral reference: Approach A starts a centre hit already rolling (no stun), so a real centre hit (5/7 = 0.714)\n"
			.. "is not the comparison; the spin's effect is vRoll minus the neutral vRoll at the same power. Real ball:\n"
			.. "(5/7)·top·v0 more than a centre hit; this model: (5/7)·StrikeSpin·top·v0."
	)
end

-- 2. Side spin alone
if
	section(
		"side",
		"Full right english, no top or draw: the side spin's R·ω (sz), its energy, and how long it lasts on the cloth.\n"
			.. "Side spin never moves the ball by itself (no massé): trans energy should only fall as for a neutral shot"
	)
then
	print("power  v0     sz0     Eside  tSide  vAtStop-neutral")
	for _, power in POWERS do
		local sim = Simulate.start({ ball(0, -900, 0) }, shot(1, 0, power, 0, maxOffset), bigParams)
		local cue = sim.balls[1]
		local v0 = math.sqrt(cue.vx * cue.vx + cue.vy * cue.vy)
		local sz0 = cue.sz or 0
		local e0 = energy(cue)
		local tSide = 0
		while not Simulate.step(sim, 1) do
			if tSide == 0 and cue.sz == nil then
				tSide = (sim.steps * physics.TimeStep)
			end
		end
		local neutral = Simulate.start({ ball(0, -900, 0) }, shot(1, 0, power), bigParams)
		Simulate.step(neutral, math.huge)
		print(
			string.format(
				"%4.1f  %5.2f  %+6.2f  %5.1f  %5.2f  %+.4f",
				power,
				v0,
				sz0,
				e0.side,
				tSide,
				cue.x - neutral.balls[1].x
			)
		)
	end
end

-- 3. Into an object ball: follow and draw after a full hit, and the energy over the collision
if
	section(
		"hit",
		"A full straight hit on an object ball 3 studs away (big table). E before: the system just before contact;\n"
			.. "E after: just after; cueRoll: the cue ball's speed once it rolls again (+ follow, − draw); real: a real\n"
			.. "ball's rolling speed after a full hit with that spin left (−(2/7)·slip at contact, rolling part kept)"
	)
then
	print("power  top    vHit   slipHit  Ebefore  Eafter  cueRoll  cueRoll/vHit  objV/vHit")
	for _, power in POWERS do
		for _, share in OFFSETS do
			local top = share * maxOffset
			local sim = Simulate.start({ ball(0, -900, 0), ball(1, -897, 0) }, shot(1, 0, power, top), bigParams)
			local cue, obj = sim.balls[1], sim.balls[2]
			local before, vHit, slipHit
			local after
			local cueRoll: number? = nil
			local hit = false
			local seen = 0
			local last = { e = 0, v = 0, s = 0 }
			while not Simulate.step(sim, 1) do
				if not hit then
					for i = seen + 1, #sim.events do
						if (sim.events[i] :: any).kind == "ball" then
							hit = true
						end
					end
					seen = #sim.events
					if hit then
						before, vHit, slipHit = last.e, last.v, last.s
						after = total(energy(cue)) + total(energy(obj))
					else
						last = {
							e = total(energy(cue)) + total(energy(obj)),
							v = cue.vx,
							s = cue.sx or 0,
						}
					end
				elseif cueRoll == nil and cue.sx == nil then
					cueRoll = cue.vx
				end
			end
			if hit then
				local objV = math.max(obj.vx, 0)
				print(
					string.format(
						"%4.1f  %+5.2f  %5.2f  %+7.2f  %7.1f  %7.1f  %+7.2f  %+8.3f      %6.3f",
						power,
						top,
						vHit,
						slipHit,
						before,
						after,
						cueRoll or 0,
						(cueRoll or 0) / vHit,
						objV
					)
				)
			end
		end
	end
	print("(objV/vHit is 0 when the object ball has rolled to rest; the column is only a sanity check)")
end

-- 4. Into a cushion: what spin does to the rebound
if
	section(
		"rail",
		"Straight into the end cushion from 2 studs (real table), and at 30 degrees with side spin. vIn: speed into the\n"
			.. "cushion; vOut: just after; peakOut: the fastest it goes afterwards before the next event; real peakOut: a real\n"
			.. "ball with that spin (ω kept through the bounce, then rolling: 5/7·vOut − 2/7·Rω, along the rebound)"
	)
then
	print("power  top    side   vIn    vOut   peakOut  peak/vOut  real peakOut")
	for _, power in POWERS do
		for _, spin in { { 0, 0 }, { -1, 0 }, { -0.5, 0 }, { 0.5, 0 }, { 1, 0 }, { 0, 1 } } do
			local top, side = spin[1] * maxOffset, spin[2] * maxOffset
			local angle = if side ~= 0 then math.rad(30) else 0
			local sim = Simulate.start(
				{ ball(0, 6, 0) },
				shot(math.cos(angle), math.sin(angle), power, top, side),
				params
			)
			local cue = sim.balls[1]
			local seen = 0
			local vIn, vOut, peak, wIn = 0, 0, 0, 0
			local phase = 0
			local last = { v = 0, w = 0 }
			while not Simulate.step(sim, 1) do
				local speed = math.sqrt(cue.vx * cue.vx + cue.vy * cue.vy)
				local event: string? = nil
				for i = seen + 1, #sim.events do
					event = (sim.events[i] :: any).kind
				end
				seen = #sim.events
				if phase == 0 then
					if event == "rail" then
						vIn, wIn = last.v, last.w
						vOut, peak, phase = speed, speed, 1
					else
						last = { v = speed, w = cue.vx - (cue.sx or 0) }
					end
				elseif phase == 1 then
					if event then
						phase = 2
					else
						peak = math.max(peak, speed)
					end
				end
			end
			-- Real: the bounce keeps ω; the rebound runs along −x, so rolling-axis R·ω along the rebound is −wIn
			local real = 5 / 7 * vOut + 2 / 7 * (-wIn)
			print(
				string.format(
					"%4.1f  %+5.2f  %+5.2f  %5.2f  %5.2f  %6.2f   %6.3f     %6.2f",
					power,
					top,
					side,
					vIn,
					vOut,
					peak,
					peak / math.max(vOut, 1e-9),
					math.max(real, 0)
				)
			)
		end
	end
end

-- 5. Energy audit: across many shots, spin must never add energy after the strike
if
	section(
		"audit",
		"Every sub-step of 600 seeded shots on the real table (5 object balls placed apart, random spin and power): each\n"
			.. "rise in the balls' total energy from one sub-step to the next, by what happened in that sub-step. 'none'\n"
			.. "or 'rail' above rounding would mean the cloth or a cushion adds energy; 'ball' is the hit rule (see notes)"
	)
then
	local R = Config.Table.BallRadius
	for _, spun in { false, true } do
		local seed = 11
		local function rand(): number
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end
		local rises: { [string]: { count: number, worst: number, sum: number } } = {}
		local starts, ends = 0, 0
		for _ = 1, 600 do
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
			local a = rand() * 2 * math.pi
			local top, side = rand() * 2 - 1, rand() * 2 - 1
			local s = shot(math.cos(a), math.sin(a), 0.2 + rand() * 0.8, if spun then top else 0, if spun then side else 0)
			local sim = Simulate.start(balls, s, params)
			local function systemEnergy(): number
				local e = 0
				for _, b in sim.balls do
					if not b.pocket then
						e += total(energy(b))
					end
				end
				return e
			end
			local prev = systemEnergy()
			starts += prev
			local pocketed, seen = 0, 0
			while not Simulate.step(sim, 1) do
				local count = 0
				for _, b in sim.balls do
					if b.pocket then
						count += 1
					end
				end
				local kind = "none"
				for i = seen + 1, #sim.events do
					local k = (sim.events[i] :: any).kind
					if k == "ball" or (k == "rail" and kind ~= "ball") then
						kind = k
					end
				end
				seen = #sim.events
				local now = systemEnergy()
				if count == pocketed and now - prev > 1e-9 then
					local r = rises[kind] or { count = 0, worst = 0, sum = 0 }
					rises[kind] = r
					r.count += 1
					r.sum += now - prev
					r.worst = math.max(r.worst, now - prev)
				end
				prev, pocketed = now, count
			end
			ends += prev
		end
		print(if spun then "with spin:" else "no spin:")
		for _, kind in { "none", "rail", "ball" } do
			local r = rises[kind]
			print(
				string.format(
					"  %-4s rises %5d, largest %8.3f, all together %.1f%% of the strikes' energy",
					kind,
					if r then r.count else 0,
					if r then r.worst else 0,
					if r then 100 * r.sum / starts else 0
				)
			)
		end
	end
end
