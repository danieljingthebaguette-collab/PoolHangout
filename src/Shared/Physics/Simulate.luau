--!strict
--!native
-- Ball physics in table space (see ARCHITECTURE.md). The server and every client must get exactly the
-- same shot from the same inputs, so keep it deterministic: fixed time step, balls in id order with hits in
-- the order they happen, and no randomness, clock reads or trig.

local Config = require("../Config")
local Geometry = require("./Geometry")

-- `sx`, `sy`: spin, as the slip it makes where the ball meets the cloth (studs/s): its spin beyond rolling naturally
-- (Approach A, GAME_SPEC: Spin). Nil or 0 is no spin. Only the cue ball gets any, from the shot.
export type Ball = {
	id: number,
	x: number,
	y: number,
	vx: number,
	vy: number,
	pocket: number?,
	sx: number?,
	sy: number?,
	-- Side spin (english): R·ω about the vertical axis, studs/s, counter-clockwise in table space's (x, y) maths (+).
	-- Table space is mirrored on screen (from above, +x is right and +y is down), so a strike right of centre as the
	-- player sees it gives negative sz. It only acts where the ball meets a cushion, a frozen ball or a lid.
	sz: number?,
	-- A temporary ball (development: Ratio's split half): it moves and bounces like any ball, never scores, and is gone
	-- when the shot ends. Its id is Simulate.SPLIT_BASE plus the split ball's.
	temp: boolean?,
}

-- A unit direction rather than an angle, because math.sin and math.cos can round differently on
-- different devices. Power is 0–1, or up to Config.Items.PowerShotMax with Power Shot. The break gets BreakPower
-- times a normal shot's full power. `speed`, the cue ball's starting speed, is worked out once by the server
-- (Simulate.speed) and sent with the shot, since pull ^ PowerCurve can round differently on different devices.
-- `spinTop`: where the cue strikes, in ball radii above (+) or below (−) the centre, already checked against
-- Config.Spin.MaxOffset (TableFlow.readSpin). `spinSide` (right +) is checked too and comes with side spin.
export type Shot = {
	dirX: number,
	dirY: number,
	power: number,
	isBreak: boolean?,
	speed: number?,
	spinTop: number?,
	spinSide: number?,
}

-- What items change about a shot (Items.effects builds it). Empty is a normal shot. `blast`: at the cue ball's first
-- hit, the other balls near the hit ball are pushed away from it (Config.Items.BlastReach and BlastPush). `frozen`:
-- ids of balls that never move, which others bounce off like a rail. `blocked`: ids of pockets with a lid across the
-- mouth, a rail from jaw to jaw. `oil`: spots where a ball whose center is within Config.Items.OilRadius slows at
-- OilSlowdown of the normal rate. Lists rather than sets, so they survive a remote.
export type Effects = {
	blast: boolean?,
	frozen: { number }?,
	blocked: { number }?,
	oil: { { x: number, y: number } }?,
	-- Spring Pads (development: Config.Abilities.SpringPad): a stretch of cushion `rail` (an index into the layout's
	-- rails) from `from` to `to`, fractions along it, that has taken `hits` hits so far
	pads: { Pad }?,
	-- Barriers (development: Config.Abilities.Barrier): walls on the felt from (ax, ay) to (bx, by), their centre line,
	-- Barrier.Thickness thick, that have taken `hits` hits so far. Balls bounce off them like a rail.
	barriers: { Barrier }?,
	-- Vortices and Freeze Spaces (development): round areas centred on each spot, Config.Abilities.Vortex.Radius and
	-- FreezeSpace.Radius in size
	vortices: { { x: number, y: number } }?,
	spaces: { { x: number, y: number } }?,
	-- Bomb Ball (development: Config.Abilities.BombBall): at the cue ball's first hit, balls near the cue ball are pushed
	-- away from it
	bomb: boolean?,
	-- Infinite Spin (development): side spin doesn't fade on the cloth this shot (cushions still use it up)
	holdSpin: boolean?,
	-- Ratio (development: Config.Abilities.Ratio): the marked ball `id`, and how much faster it leaves the cue ball's
	-- first touch (1 when the marker was stopped off the sweet spot)
	ratio: { id: number, boost: number, share: number? }?,
}
export type Pad = { rail: number, from: number, to: number, hits: number }
export type Barrier = { ax: number, ay: number, bx: number, by: number, hits: number }
-- A barrier during a shot: its index in effects.barriers, the hits it has left, and when each ball last touched it
type Wall = { index: number, left: number, touched: { [number]: number } }

-- The server sends the params it used with each shot, so every screen matches it even while they're
-- being tuned live.
export type Params = { Table: typeof(Config.Table), Physics: typeof(Config.Physics) }

-- Something that happened during a shot, for sounds and, later, the rules. `speed` is how hard: the closing
-- speed of a ball hit, the speed into a rail, or the speed a ball dropped at.
-- A Spring Pad hit is a "rail" event too (it's on a cushion, so the rules count it as one), with `pad`, its index in
-- the shot's pads, and `broke` on the hit that breaks it.
export type Event = {
	time: number,
	kind: "ball" | "rail" | "pocket",
	id: number,
	speed: number,
	pad: number?,
	broke: boolean?,
	-- A Barrier hit (also a "rail" event): its index in the shot's barriers, with `broke` on the hit that breaks it
	wall: number?,
}

export type Sim = {
	balls: { Ball },
	params: Params,
	layout: Geometry.Layout,
	steps: number,
	done: boolean,
	events: { Event },
	-- The first ball the cue ball touched, for the rules. Nil until it touches one.
	firstHit: number?,
	effects: Effects,
	-- When and around which ball a Blast Ball went off, for its effect on screen
	blast: { time: number, id: number }?,
	-- Where and when a Bomb Ball went off (development): the cue ball's centre at its first hit
	bomb: { time: number, x: number, y: number }?,
	-- When the cue ball first touched a Ratio-marked ball (development)
	ratio: { time: number, id: number }?,
	-- Ratio's split (development, Mode "split"): waiting for the end of the sub-step, then done, with when and which ball
	split: { time: number, id: number, pending: boolean }?,
	-- From the effects: frozen balls and blocked pockets by id, and the rails, the lids included
	frozen: { [number]: boolean },
	blocked: { [number]: boolean },
	rails: { Geometry.Rail },
	-- Spring Pads by the layout rail they sit on, each with the hits it has left; empty for a shot without any
	pads: { [number]: { { index: number, from: number, to: number, left: number } } },
	hasPads: boolean,
	-- Each pad's hits at the end of the shot, in the order of effects.pads
	padHits: { number },
	-- When each ball last touched each pad, by pad index then ball id (Config.Abilities.HitGap)
	padTouched: { [number]: { [number]: number } },
	-- Barriers by the index of each rail that is one of their sides; whether there are any; each barrier's hits at the
	-- end of the shot, in the order of effects.barriers
	walls: { [number]: Wall },
	hasWalls: boolean,
	wallHits: { number },
	-- The area effects (development), and whether there are any
	vortices: { { x: number, y: number } },
	spaces: { { x: number, y: number } },
	hasAreas: boolean,
	-- Whether any ball has spin. Off, the shot runs exactly the arithmetic it did before spin existed.
	spinning: boolean,
}

local Simulate = {}

-- The cue ball's starting speed. Even the softest shot leaves at SoftestShot of full speed; the rest of the speed rises
-- with pull ^ PowerCurve. Past full power, with Power Shot, speed rises in step with the power, so 1.25 is 1.25 times
-- full speed.
-- Temporary balls' ids start here (Ball.temp): above every real ball'"'"'s, so they sort last
Simulate.SPLIT_BASE = 100

function Simulate.speed(shot: Shot, params: Params?): number
	local p: Params = params or Config
	local fullSpeed = p.Physics.FullPowerSpeed * (if shot.isBreak then p.Physics.BreakPower else 1)
	local soft = p.Physics.SoftestShot
	return if shot.power > 1
		then shot.power * fullSpeed
		else (soft + (1 - soft) * shot.power ^ p.Physics.PowerCurve) * fullSpeed
end

-- The cue ball's spin as the shot leaves (Approach A): a contact point `spinTop` radii above the centre gives an extra
-- slip of 5/2 × StrikeSpin × spinTop × speed against the shot. Topspin (+) slips backwards, so the cloth pushes the ball
-- on; backspin (−) slips forwards, so it holds it back. `spinSide` radii right of centre, as the player sees
-- it, gives side spin sz = −5/2 × StrikeSpin × spinSide × speed: negative, since table space is mirrored on screen (+y
-- is down from above), so the ball comes off a cushion to the player's right. The centre is no
-- spin: the ball rolls as it always has. Plain multiplication, so every device gets the same numbers.
function Simulate.spin(shot: Shot, speed: number, params: Params?): (number, number, number)
	local p: Params = params or Config
	local top, side = shot.spinTop or 0, shot.spinSide or 0
	-- Multiplied in this exact order: changing it changes the rounding, and every screen and the server must agree
	local slip = -2.5 * p.Physics.StrikeSpin * top * speed
	return shot.dirX * slip, shot.dirY * slip, -2.5 * p.Physics.StrikeSpin * side * speed
end

-- Works on copies, so the caller's starting balls stay as they were to send to clients.
function Simulate.start(balls: { Ball }, shot: Shot, params: Params?, effects: Effects?): Sim
	local p: Params = params or Config
	local copies: { Ball } = {}
	for i, ball in balls do
		copies[i] = table.clone(ball)
	end
	table.sort(copies, function(a: Ball, b: Ball): boolean
		return a.id < b.id
	end)
	local speed = shot.speed or Simulate.speed(shot, p)
	local spinning = false
	for _, ball in copies do
		-- Spin only ever comes from this shot's strike
		ball.sx, ball.sy, ball.sz = nil, nil, nil
		if ball.id == 0 then
			ball.vx, ball.vy = shot.dirX * speed, shot.dirY * speed
			local sx, sy, sz = Simulate.spin(shot, speed, p)
			if sx ~= 0 or sy ~= 0 then
				ball.sx, ball.sy = sx, sy
				spinning = true
			end
			if sz ~= 0 then
				ball.sz = sz
				spinning = true
			end
		end
	end
	local used: Effects = effects or {}
	local layout = Geometry.build(p.Table)
	local frozen, blocked = {}, {}
	for _, id in (used.frozen or {}) :: { number } do
		frozen[id] = true
	end
	local rails = table.clone(layout.rails)
	for _, index in (used.blocked or {}) :: { number } do
		blocked[index] = true
		table.insert(rails, Geometry.lid(p.Table, index))
	end
	local pads: { [number]: { { index: number, from: number, to: number, left: number } } } = {}
	local padHits: { number } = {}
	local hasPads = false
	for index, pad in (used.pads or {}) :: { Pad } do
		padHits[index] = pad.hits
		local left = Config.Abilities.SpringPad.Hits - pad.hits
		if left > 0 and layout.rails[pad.rail] then
			pads[pad.rail] = pads[pad.rail] or {}
			table.insert(pads[pad.rail], { index = index, from = pad.from, to = pad.to, left = left })
			hasPads = true
		end
	end
	-- Each barrier with hits left becomes four rails round its outline: two along its sides and two across its ends.
	-- The rails' rounded ends make its corners round, exactly like the cushions' jaws.
	local walls: { [number]: Wall } = {}
	local wallHits: { number } = {}
	local hasWalls = false
	local barrierConfig = Config.Abilities.Barrier
	local half = barrierConfig.Thickness * p.Table.BallRadius / 2
	for index, barrier in (used.barriers or {}) :: { Barrier } do
		wallHits[index] = barrier.hits
		local dx, dy = barrier.bx - barrier.ax, barrier.by - barrier.ay
		local length = math.sqrt(dx * dx + dy * dy)
		if barrier.hits < barrierConfig.Hits and length > 0 then
			-- (nx, ny): across it, `half` long
			local nx, ny = -dy / length * half, dx / length * half
			local wall: Wall = { index = index, left = barrierConfig.Hits - barrier.hits, touched = {} }
			local corners = {
				{ barrier.ax + nx, barrier.ay + ny },
				{ barrier.bx + nx, barrier.by + ny },
				{ barrier.bx - nx, barrier.by - ny },
				{ barrier.ax - nx, barrier.ay - ny },
			}
			for i = 1, 4 do
				local a, b = corners[i], corners[i % 4 + 1]
				table.insert(rails, { ax = a[1], ay = a[2], bx = b[1], by = b[2] })
				walls[#rails] = wall
			end
			hasWalls = true
		end
	end
	local vortices = (used.vortices or {}) :: { { x: number, y: number } }
	local spaces = (used.spaces or {}) :: { { x: number, y: number } }
	local padTouched: { [number]: { [number]: number } } = {}
	for index in padHits do
		padTouched[index] = {}
	end
	return {
		balls = copies,
		params = p,
		layout = layout,
		steps = 0,
		done = false,
		events = {},
		effects = used,
		frozen = frozen,
		blocked = blocked,
		rails = rails,
		pads = pads,
		hasPads = hasPads,
		padHits = padHits,
		padTouched = padTouched,
		walls = walls,
		hasWalls = hasWalls,
		wallHits = wallHits,
		vortices = vortices,
		spaces = spaces,
		hasAreas = #vortices > 0 or #spaces > 0,
		spinning = spinning,
	}
end

-- Blast Ball goes off around ball `hit`: every other ball still on the table within BlastReach of its center, but the
-- cue ball and frozen balls, is pushed straight away from it, at BlastPush of full-power speed if it's touching, fading
-- to nothing at the edge
local function blast(sim: Sim, hit: Ball, time: number)
	local radius = sim.params.Table.BallRadius
	local reach = Config.Items.BlastReach * radius
	local strongest = Config.Items.BlastPush * sim.params.Physics.FullPowerSpeed
	sim.blast = { time = time, id = hit.id }
	for _, ball in sim.balls do
		if ball.id == 0 or ball == hit or ball.pocket or sim.frozen[ball.id] then
			continue
		end
		local dx, dy = ball.x - hit.x, ball.y - hit.y
		local dist = math.sqrt(dx * dx + dy * dy)
		if dist >= reach or dist == 0 then
			continue
		end
		local push = strongest * math.min((reach - dist) / (reach - 2 * radius), 1)
		ball.vx += dx / dist * push
		ball.vy += dy / dist * push
	end
end

-- Bomb Ball goes off at the cue ball `cue` as it first hits `hit` (development, Config.Abilities.BombBall): every
-- other ball still on the table within Reach of the cue ball's centre, but frozen ones (and the hit ball unless
-- PushHitBall), is pushed straight away from it, at Push of full-power speed if it's touching, fading to nothing at the
-- edge. No ball leaves faster than the break's full speed, the fastest one physics step handles.
local function bomb(sim: Sim, cue: Ball, hit: Ball, time: number)
	local config = Config.Abilities.BombBall
	local radius = sim.params.Table.BallRadius
	local reach = config.Reach * radius
	local strongest = config.Push * sim.params.Physics.FullPowerSpeed
	local cap = sim.params.Physics.FullPowerSpeed * sim.params.Physics.BreakPower
	sim.bomb = { time = time, x = cue.x, y = cue.y }
	for _, ball in sim.balls do
		if ball == cue or ball.pocket or sim.frozen[ball.id] or (ball == hit and not config.PushHitBall) then
			continue
		end
		local dx, dy = ball.x - cue.x, ball.y - cue.y
		local dist = math.sqrt(dx * dx + dy * dy)
		if dist >= reach or dist == 0 then
			continue
		end
		local push = strongest * math.min((reach - dist) / (reach - 2 * radius), 1)
		ball.vx += dx / dist * push
		ball.vy += dy / dist * push
		local speed = math.sqrt(ball.vx * ball.vx + ball.vy * ball.vy)
		if speed > cap then
			ball.vx *= cap / speed
			ball.vy *= cap / speed
		end
	end
end

-- Advances the shot by up to `count` time steps. Returns true once it's over: every ball has stopped
-- or dropped, or the time cap was reached.
function Simulate.step(sim: Sim, count: number): boolean
	local balls, rails, pockets, events = sim.balls, sim.rails, sim.layout.pockets, sim.events
	local frozen, blocked = sim.frozen, sim.blocked
	local spinning, slideFriction = sim.spinning, sim.params.Physics.SlideFriction
	local railEnglish, sideDecay = sim.params.Physics.RailEnglish, sim.params.Physics.SideDecay
	local ratioMode = Config.Abilities.Ratio.Mode
	local ratioSplit = ratioMode == "split" or ratioMode == "variable"
	-- Mode "variable": the marker's stop is the share the marked ball keeps, if it's inside the allowed range
	local function splitShare(mark: { id: number, boost: number, share: number? }): number?
		local config = Config.Abilities.Ratio
		if ratioMode == "variable" then
			local share = mark.share
			return if share and share >= config.VariableMin and share <= config.VariableMax then share else nil
		end
		return if mark.boost > 1 then config.Sweet else nil
	end

	-- Side spin where `ball` meets a cushion, frozen ball or lid whose normal (towards the ball) is (nx, ny): the
	-- spinning surface slides along it at sz·(ny, −nx), and its friction gives the ball RailEnglish of that the other way,
	-- with the matching torque taking 5/2 of that share off the spin (solid sphere). Right english (negative sz) comes off
	-- to the player's right on screen.
	local function english(ball: Ball, nx: number, ny: number)
		local sz = ball.sz
		if not sz then
			return
		end
		ball.vx -= railEnglish * sz * ny
		ball.vy += railEnglish * sz * nx
		ball.sz = sz * (1 - 2.5 * railEnglish)
	end
	-- SpinHits "capped" (or "rails": at cushions, lids, frozen balls and barriers only): after a hit that changed
	-- `ball`'s velocity from (vx0, vy0), its rolling-axis spin R·ω = v − slip may be no faster than it was before, so the
	-- hit takes energy or leaves it, never adds it (docs/PHYSICS_SPIN.md).
	-- The slip is set so R·ω keeps its new direction at the old size. A ball with no slip rolls, and is left alone.
	local spinHits = sim.params.Physics.SpinHits
	local capHits = spinHits == "capped" or spinHits == "rails" -- cushions, lids, frozen balls and barriers
	local capBalls = spinHits == "capped" -- hits between moving balls too
	local function capSpin(ball: Ball, vx0: number, vy0: number)
		local sx, sy = ball.sx, ball.sy
		if not sx or not sy then
			return
		end
		local bx, by = vx0 - sx, vy0 - sy
		local ax, ay = ball.vx - sx, ball.vy - sy
		local beforeSq, afterSq = bx * bx + by * by, ax * ax + ay * ay
		if afterSq <= beforeSq then
			return
		end
		local scale = math.sqrt(beforeSq / afterSq)
		ball.sx, ball.sy = ball.vx - ax * scale, ball.vy - ay * scale
	end
	-- Spring Pads (development, Config.Abilities.SpringPad): a ball that has just bounced off the cushion where a pad
	-- still has hits left leaves faster, at Boost times its rebound speed ("double") or at FixedLaunch of full-power
	-- speed ("fixed"), never faster than MaxSpeedShare of the break's speed, so it stays inside what one physics step
	-- handles. Its direction is the cushion's bounce, spin included. The pad loses a hit, and breaks after its last.
	local pads, hasPads, padHits, padTouched = sim.pads, sim.hasPads, sim.padHits, sim.padTouched
	local walls, hasWalls, wallHits = sim.walls, sim.hasWalls, sim.wallHits
	local hitGap = Config.Abilities.HitGap
	-- A Barrier was touched: one hit for each distinct collision (a touch within HitGap of this ball's last on it is the
	-- same one), and it breaks after its last, leaving the shot from then on
	local function wallHit(ball: Ball, wall: Wall, event: Event)
		local last = wall.touched[ball.id]
		wall.touched[ball.id] = event.time
		if last and event.time - last <= hitGap then
			return
		end
		wall.left -= 1
		wallHits[wall.index] += 1
		event.wall = wall.index
		event.broke = wall.left == 0 or nil
	end
	local padConfig = Config.Abilities.SpringPad
	local padCap = sim.params.Physics.FullPowerSpeed * sim.params.Physics.BreakPower * padConfig.MaxSpeedShare
	local function launch(
		ball: Ball,
		rail: Geometry.Rail,
		onRail: { { index: number, from: number, to: number, left: number } },
		event: Event
	)
		local ex, ey = rail.bx - rail.ax, rail.by - rail.ay
		local along = ((ball.x - rail.ax) * ex + (ball.y - rail.ay) * ey) / (ex * ex + ey * ey)
		for _, pad in onRail do
			if pad.left > 0 and along >= pad.from and along <= pad.to then
				-- One collision launches once and costs one hit: a touch within HitGap of this ball's last is the same one
				local touched = padTouched[pad.index]
				local last = touched[ball.id]
				touched[ball.id] = event.time
				if last and event.time - last <= hitGap then
					return
				end
				local speed = math.sqrt(ball.vx * ball.vx + ball.vy * ball.vy)
				if speed > 0 then
					local goal = if padConfig.Launch == "fixed"
						then padConfig.FixedLaunch * sim.params.Physics.FullPowerSpeed
						else speed * padConfig.Boost
					local scale = math.min(goal, padCap) / speed
					ball.vx *= scale
					ball.vy *= scale
				end
				pad.left -= 1
				padHits[pad.index] += 1
				event.pad = pad.index
				event.broke = pad.left == 0 or nil
				return
			end
		end
	end
	local oil = (sim.effects.oil or {}) :: { { x: number, y: number } }
	local tableParams, physics = sim.params.Table, sim.params.Physics
	local radius, dt = tableParams.BallRadius, physics.TimeStep
	local diameterSq = 4 * radius * radius
	local halfLength, halfWidth = tableParams.Length / 2, tableParams.Width / 2
	local hitShare = (1 + physics.BallBounce) / 2
	local slowdown = physics.RollingSlowdown
	local oilReach = Config.Items.OilRadius * radius
	local oilReachSq = oilReach * oilReach
	-- The area effects (development: Config.Abilities.Vortex and FreezeSpace)
	local hasAreas, vortices, spaces = sim.hasAreas, sim.vortices, sim.spaces
	local vortexConfig, spaceConfig = Config.Abilities.Vortex, Config.Abilities.FreezeSpace
	local vortexReach = vortexConfig.Radius * radius
	local vortexReachSq = vortexReach * vortexReach
	local vortexPull = vortexConfig.Strength * slowdown
	local vortexLinear = vortexConfig.Falloff == "linear"
	-- Model "turn": the pull bends a ball by TurnRate (per stud travelled, at the centre) whatever its speed, instead of a
	-- fixed share of the slowdown that only slow balls feel (docs/ABILITIES.md "Vortex strength")
	local vortexTurn = if vortexConfig.Model == "turn" then vortexConfig.TurnRate else 0
	local spaceReach = spaceConfig.Radius * radius
	local spaceReachSq = spaceReach * spaceReach
	local creepSpeed = spaceConfig.CreepSpeed
	-- Whether `ball` is inside a Freeze Space and no vortex
	local function inSpace(ball: Ball): boolean
		local found = false
		for _, centre in spaces do
			local dx, dy = ball.x - centre.x, ball.y - centre.y
			if dx * dx + dy * dy < spaceReachSq then
				found = true
				break
			end
		end
		if not found then
			return false
		end
		for _, centre in vortices do
			local dx, dy = ball.x - centre.x, ball.y - centre.y
			if dx * dx + dy * dy < vortexReachSq then
				return false
			end
		end
		return true
	end
	local maxTravel = physics.MaxStepTravel * radius
	local lastStep = physics.TimeCap / dt
	-- No rail or pocket reaches farther than this onto the felt
	local edgeReach = radius
	for _, pocket in pockets do
		edgeReach = math.max(edgeReach, pocket.radius)
	end
	-- A corner pocket's lid (Geometry.lid) cuts across the corner at 45°, from jaw to jaw, CornerPocketMouth/√2 along
	-- each rail. Its middle is the part deepest onto the felt, CornerPocketMouth/(2√2) in from both edges, and a ball
	-- touching it there has its center another radius/√2 in. A side pocket's lid lies on the edge, so radius covers it.
	for index in blocked do
		local pocket = pockets[index]
		if pocket and pocket.x ~= 0 then
			edgeReach = math.max(edgeReach, (pocket.radius + radius) / math.sqrt(2))
		end
	end
	-- Barriers stand anywhere on the felt, so with any on the table every moving ball checks the rails
	if hasWalls then
		edgeReach = math.huge
	end

	-- A hit between balls `a` and `b` (`a` sorts first) in the sub-step of length `h` ending at `time`, if they overlap
	-- and are closing
	local function collide(a: Ball, b: Ball, h: number, time: number)
		local aFrozen, bFrozen = frozen[a.id], frozen[b.id]
		if a.pocket or b.pocket or (a.vx == 0 and a.vy == 0 and b.vx == 0 and b.vy == 0) or (aFrozen and bFrozen) then
			return
		end
		local dx, dy = b.x - a.x, b.y - a.y
		local distSq = dx * dx + dy * dy
		local wx, wy = a.vx - b.vx, a.vy - b.vy
		local closing = dx * wx + dy * wy
		if distSq >= diameterSq or closing <= 0 then
			return
		end

		-- Wind both balls back to the moment they touched. Resolving the hit where they already overlap would send
		-- the object ball several degrees off line on fast cut shots.
		local wSq = wx * wx + wy * wy
		local back = math.min((math.sqrt(closing * closing + wSq * (diameterSq - distSq)) - closing) / wSq, h)
		a.x -= a.vx * back
		a.y -= a.vy * back
		b.x -= b.vx * back
		b.y -= b.vy * back

		dx, dy = b.x - a.x, b.y - a.y
		local dist = math.sqrt(dx * dx + dy * dy)
		local nx, ny = dx / dist, dy / dist
		local aInto, bInto = a.vx * nx + a.vy * ny, -(b.vx * nx + b.vy * ny)
		local push = hitShare * (aInto + bInto)
		table.insert(events, { time = time, kind = "ball", id = a.id, speed = aInto + bInto })
		-- The cue ball sorts first, so in any hit it's `a`
		if a.id == 0 and not sim.firstHit then
			sim.firstHit = b.id
		end
		if aFrozen or bFrozen then
			-- A frozen ball is a wall: the other bounces off it like a rail, at the angle it came in
			local other = if aFrozen then b else a
			local mx, my = if aFrozen then nx else -nx, if aFrozen then ny else -ny
			local into = -(other.vx * mx + other.vy * my)
			local vx0, vy0 = other.vx, other.vy
			other.vx = (other.vx + 2 * into * mx) * physics.RailBounce
			other.vy = (other.vy + 2 * into * my) * physics.RailBounce
			if spinning then
				if capHits then
					capSpin(other, vx0, vy0)
				end
				english(other, mx, my)
			end
		else
			-- A ball rolling into the hit keeps Follow of the speed the hit takes away, like natural roll.
			-- Every moving ball counts as rolling, even one that was only just hit.
			local pushA = if aInto > 0 then push * (1 - physics.Follow) else push
			local pushB = if bInto > 0 then push * (1 - physics.Follow) else push
			local avx, avy, bvx, bvy = a.vx, a.vy, b.vx, b.vy
			a.vx -= pushA * nx
			a.vy -= pushA * ny
			b.vx += pushB * nx
			b.vy += pushB * ny
			if spinning and capBalls then
				capSpin(a, avx, avy)
				capSpin(b, bvx, bvy)
			end
		end

		a.x += a.vx * back
		a.y += a.vy * back
		b.x += b.vx * back
		b.y += b.vy * back
		if a.id == 0 and sim.firstHit == b.id and not sim.blast and sim.effects.blast then
			blast(sim, b, time)
		end
		if a.id == 0 and sim.firstHit == b.id and not sim.bomb and sim.effects.bomb then
			bomb(sim, a, b, time)
		end
		local mark = sim.effects.ratio
		if mark and a.id == 0 and b.id == mark.id and not sim.ratio and ratioSplit then
			-- Split mode: on the sweet spot (boost above 1) the ball splits once this sub-step is over (split, below),
			-- so the balls list doesn't grow while it's being walked
			sim.ratio = { time = time, id = b.id }
			if splitShare(mark) then
				sim.split = { time = time, id = b.id, pending = true }
			end
		elseif mark and a.id == 0 and b.id == mark.id and not sim.ratio then
			-- Ratio (development): the first time the cue ball touches the marked ball, it leaves `boost` times as fast,
			-- never faster than the break's full speed
			sim.ratio = { time = time, id = b.id }
			local cap = sim.params.Physics.FullPowerSpeed * sim.params.Physics.BreakPower
			local speed = math.sqrt(b.vx * b.vx + b.vy * b.vy)
			local scale = if speed > 0 then math.min(mark.boost, cap / speed) else 1
			if scale > 1 then
				b.vx *= scale
				b.vy *= scale
			end
		end
	end

	-- Whether `ball` touched `rail` in the sub-step of length `h`: how long ago it touched (-1 if it didn't), the rail's
	-- normal at that moment and the speed into it. The closest point is clamped to the rail's ends, so the ends are round
	-- and work as the pockets' jaws. At an end, the time is found exactly along the ball's path this sub-step, which also
	-- catches a graze that's already leaving, or that came and went within the sub-step.
	local function touch(ball: Ball, rail: Geometry.Rail, h: number): (number, number, number, number)
		local ex, ey = rail.bx - rail.ax, rail.by - rail.ay
		local along = math.clamp(((ball.x - rail.ax) * ex + (ball.y - rail.ay) * ey) / (ex * ex + ey * ey), 0, 1)
		local dx, dy = ball.x - (rail.ax + ex * along), ball.y - (rail.ay + ey * along)
		local distSq = dx * dx + dy * dy
		if distSq == 0 then
			return -1, 0, 0, 0
		end
		if distSq >= radius * radius then
			-- Clear of it now, but a jaw may have been grazed on the way: moving away from it, and the path back over this
			-- sub-step comes within a radius of it
			local vSq = ball.vx * ball.vx + ball.vy * ball.vy
			local qv = dx * ball.vx + dy * ball.vy
			if along > 0 and along < 1 or qv <= 0 then
				return -1, 0, 0, 0
			end
			local reach = qv * qv - vSq * (distSq - radius * radius)
			if reach <= 0 then
				return -1, 0, 0, 0
			end
			local back = (qv + math.sqrt(reach)) / vSq
			if back > h then
				return -1, 0, 0, 0
			end
			local tx, ty = dx - ball.vx * back, dy - ball.vy * back
			local len = math.sqrt(tx * tx + ty * ty)
			local nx, ny = tx / len, ty / len
			return back, nx, ny, -(ball.vx * nx + ball.vy * ny)
		end
		if along > 0 and along < 1 then
			local dist = math.sqrt(distSq)
			local nx, ny = dx / dist, dy / dist
			local into = -(ball.vx * nx + ball.vy * ny)
			if into <= 0 then
				return -1, 0, 0, 0
			end
			return math.min((radius - dist) / into, h), nx, ny, into
		end
		local vSq = ball.vx * ball.vx + ball.vy * ball.vy
		local qv = dx * ball.vx + dy * ball.vy
		local back = (qv + math.sqrt(qv * qv + vSq * (radius * radius - distSq))) / vSq
		if back > h then
			-- Already touching when the sub-step began: only if it's still moving in, from where it is
			if qv >= 0 then
				return -1, 0, 0, 0
			end
			back = h
		end
		local tx, ty = dx - ball.vx * back, dy - ball.vy * back
		local len = math.sqrt(tx * tx + ty * ty)
		local nx, ny = tx / len, ty / len
		local into = -(ball.vx * nx + ball.vy * ny)
		if into <= 0 then
			return -1, 0, 0, 0
		end
		return back, nx, ny, into
	end

	-- Ratio's split (development): the ball keeps Sweet of its speed, turned away from the half by the spread, and a
	-- temporary half leaves touching it on the side it'"'"'s free, with the rest of the speed turned the other way. Neither
	-- is faster than the ball was. If neither side has room (the felt'"'"'s edge, another ball or a barrier), nothing splits.
	local function splitBall(id: number): boolean
		local ball: Ball? = nil
		for _, candidate in balls do
			if candidate.id == id then
				ball = candidate
			end
		end
		if not ball or ball.pocket then
			return false
		end
		local speed = math.sqrt(ball.vx * ball.vx + ball.vy * ball.vy)
		if speed == 0 then
			return false
		end
		local ratioConfig = Config.Abilities.Ratio
		local splitRadius = sim.params.Table.BallRadius
		local spanX, spanY = sim.params.Table.Length / 2 - splitRadius, sim.params.Table.Width / 2 - splitRadius
		local ux, uy = ball.vx / speed, ball.vy / speed
		local c, s = ratioConfig.SpreadCos, ratioConfig.SpreadSin
		for sign = 1, -1, -2 do
			local px, py = -uy * sign, ux * sign
			local hx, hy = ball.x + px * 2.02 * splitRadius, ball.y + py * 2.02 * splitRadius
			local free = math.abs(hx) <= spanX and math.abs(hy) <= spanY
			for _, other in balls do
				if free and other ~= ball and not other.pocket then
					local dx, dy = other.x - hx, other.y - hy
					free = dx * dx + dy * dy >= 4 * splitRadius * splitRadius
				end
			end
			for _, wall in (sim.effects.barriers or {}) :: { Barrier } do
				if free then
					local ex, ey = wall.bx - wall.ax, wall.by - wall.ay
					local along = math.clamp(((hx - wall.ax) * ex + (hy - wall.ay) * ey) / (ex * ex + ey * ey), 0, 1)
					local dx, dy = hx - (wall.ax + ex * along), hy - (wall.ay + ey * along)
					local clear = splitRadius * (1 + Config.Abilities.Barrier.Thickness / 2)
					free = dx * dx + dy * dy >= clear * clear
				end
			end
			if free then
				local share = splitShare(sim.effects.ratio :: any) or ratioConfig.Sweet
				local keep, rest = share * speed, (1 - share) * speed
				ball.vx, ball.vy = keep * (ux * c - px * s), keep * (uy * c - py * s)
				table.insert(balls, {
					id = Simulate.SPLIT_BASE + id,
					x = hx,
					y = hy,
					vx = rest * (ux * c + px * s),
					vy = rest * (uy * c + py * s),
					temp = true,
				})
				return true
			end
		end
		return false
	end
	-- Whether moving `ball` touched a rail (a cushion, jaw, lid or standing barrier) or went into an open pocket
	-- longer ago in this sub-step of length `h` than `ago`, when it touched a ball. Exact ties keep today's order, the
	-- ball first.
	local maxPieces = physics.MaxPieces
	local function railBefore(ball: Ball, ago: number, h: number): boolean
		if
			(ball.vx == 0 and ball.vy == 0)
			or (math.abs(ball.x) < halfLength - edgeReach and math.abs(ball.y) < halfWidth - edgeReach)
		then
			return false
		end
		for index, pocket in pockets do
			local px, py = ball.x - pocket.x, ball.y - pocket.y
			local distSq = px * px + py * py
			if distSq < pocket.radius * pocket.radius and not blocked[index] then
				local vSq = ball.vx * ball.vx + ball.vy * ball.vy
				local qv = px * ball.vx + py * ball.vy
				if (qv + math.sqrt(qv * qv + vSq * (pocket.radius * pocket.radius - distSq))) / vSq > ago then
					return true
				end
			end
		end
		for railIndex, rail in rails do
			if hasWalls and walls[railIndex] and walls[railIndex].left <= 0 then
				continue
			end
			if (touch(ball, rail, h)) > ago then
				return true
			end
		end
		return false
	end
	-- Where each ball began the piece being played, to play it again in halves
	local savedX, savedY = {}, {}
	for _ = 1, count do
		if sim.done then
			break
		end
		-- A fast ball, like on the break, would move too far in one step for exact hits and could even skip past a
		-- ball or rail, so the step is split into equal sub-steps until no ball moves more than MaxStepTravel radii
		-- in one. |vx| + |vy| is never less than the speed, and needs no square root. Normal shots take one sub-step.
		local fastest = 0
		for _, ball in balls do
			fastest = math.max(fastest, math.abs(ball.vx) + math.abs(ball.vy))
		end
		local substeps = math.max(1, math.ceil(fastest * dt / maxTravel))
		local whole = dt / substeps
		local moving = false
		for k = 1, substeps do
			-- A sub-step where a ball touched a rail earlier than a ball it hit is played again in halves, until the
			-- two land in different pieces (at most MaxPieces), so the rail comes first, for the physics and for the
			-- rules (tests/railorder.spec). Every other sub-step runs whole, exactly as before.
			local pieces, part = 1, 1
			while part <= pieces do
				local h = whole / pieces
				local time = if pieces == 1
					then (sim.steps + k / substeps) * dt
					else (sim.steps + (k - 1 + part / pieces) / substeps) * dt

				for i, ball in balls do
					savedX[i], savedY[i] = ball.x, ball.y
					ball.x += ball.vx * h
					ball.y += ball.vy * h
				end
				local railFirst = false

				-- Ball hits. First, which pairs overlap and are closing after this move, and how long ago each touched.
				-- Usually none, so the hit pass is skipped, or one, which the pass in id order handles. When two or more
				-- touched in the same sub-step, they go in the order they touched, so the cue ball hits the ball it really
				-- reached first, for the rules too, and not just the one with the lower id. Exact ties go in id order.
				local touching = 0
				local firstI, firstJ, firstAgo = 0, 0, 0
				local ordered: { { number } }? = nil
				for i, a in balls do
					if a.pocket then
						continue
					end
					for j = i + 1, #balls do
						local b = balls[j]
						if
							b.pocket
							or (a.vx == 0 and a.vy == 0 and b.vx == 0 and b.vy == 0)
							or (frozen[a.id] and frozen[b.id])
						then
							continue
						end
						local dx, dy = b.x - a.x, b.y - a.y
						local distSq = dx * dx + dy * dy
						local wx, wy = a.vx - b.vx, a.vy - b.vy
						local closing = dx * wx + dy * wy
						if distSq >= diameterSq or closing <= 0 then
							continue
						end
						local wSq = wx * wx + wy * wy
						local ago =
							math.min((math.sqrt(closing * closing + wSq * (diameterSq - distSq)) - closing) / wSq, h)
						touching += 1
						if touching == 1 then
							firstI, firstJ, firstAgo = i, j, ago
						else
							if not ordered then
								ordered = { { firstAgo, firstI, firstJ } }
							end
							table.insert(ordered :: { { number } }, { ago, i, j })
						end
						if pieces < maxPieces and (railBefore(a, ago, h) or railBefore(b, ago, h)) then
							railFirst = true
						end
					end
				end
				if railFirst then
					-- Back to where this piece started, and play it again as two
					for i, ball in balls do
						ball.x, ball.y = savedX[i], savedY[i]
					end
					pieces *= 2
					part = 2 * part - 1
					continue
				end
				if ordered then
					-- The longest ago first, then by id
					table.sort(ordered, function(p: { number }, q: { number }): boolean
						if p[1] ~= q[1] then
							return p[1] > q[1]
						elseif p[2] ~= q[2] then
							return p[2] < q[2]
						end
						return p[3] < q[3]
					end)
					for _, pair in ordered do
						collide(balls[pair[2]], balls[pair[3]], h, time)
					end
				end
				-- The pass in id order: the one hit, and any hit the ones before set off this sub-step, like a ball driven
				-- into its neighbour
				if touching > 0 then
					for i, a in balls do
						if a.pocket then
							continue
						end
						for j = i + 1, #balls do
							collide(a, balls[j], h, time)
						end
					end
				end

				for _, ball in balls do
					if
						(ball.vx == 0 and ball.vy == 0)
						or (math.abs(ball.x) < halfLength - edgeReach and math.abs(ball.y) < halfWidth - edgeReach)
					then
						continue
					end

					local nearest, nearestSq = 1, math.huge
					for index, pocket in pockets do
						local px, py = ball.x - pocket.x, ball.y - pocket.y
						if px * px + py * py < nearestSq then
							nearest, nearestSq = index, px * px + py * py
						end
					end
					-- Only a pocket's opening lets a ball's center past the edge of the felt, so that drops it too. A blocked
					-- pocket's lid keeps balls out. How long ago it went in: when its center crossed into the pocket's circle,
					-- or, past the edge only, just now. -1 is not in.
					local pocketRadius = pockets[nearest].radius
					local inAgo = -1
					local vSq = ball.vx * ball.vx + ball.vy * ball.vy
					if nearestSq < pocketRadius * pocketRadius and not blocked[nearest] then
						local qv = (ball.x - pockets[nearest].x) * ball.vx + (ball.y - pockets[nearest].y) * ball.vy
						inAgo = math.min(
							(qv + math.sqrt(qv * qv + vSq * (pocketRadius * pocketRadius - nearestSq))) / vSq,
							h
						)
					elseif math.abs(ball.x) > halfLength or math.abs(ball.y) > halfWidth then
						inAgo = 0
					end
					if inAgo >= 0 then
						-- A jaw it touched before going in turns it away first, so the pocket waits for the rails below if one
						-- was touched earlier in this sub-step. Exact ties drop it, as the aim indicator does.
						local railAgo = -1
						for railIndex, rail in rails do
							if hasWalls and walls[railIndex] and walls[railIndex].left <= 0 then
								continue
							end
							railAgo = math.max(railAgo, (touch(ball, rail, h)))
						end
						if railAgo <= inAgo then
							ball.pocket = nearest
							table.insert(events, { time = time, kind = "pocket", id = ball.id, speed = math.sqrt(vSq) })
							ball.vx, ball.vy = 0, 0
							continue
						end
					end

					for railIndex, rail in rails do
						-- A broken barrier's sides are gone for the rest of the shot
						local wall = if hasWalls then walls[railIndex] else nil
						if wall and wall.left <= 0 then
							continue
						end
						local back, nx, ny, into = touch(ball, rail, h)
						if back < 0 then
							continue
						end
						-- Bounce from the point where it touched the rail, so bank shots come off true
						local event: Event = { time = time, kind = "rail", id = ball.id, speed = into }
						table.insert(events, event)
						ball.x -= ball.vx * back
						ball.y -= ball.vy * back
						local vx0, vy0 = ball.vx, ball.vy
						ball.vx = (ball.vx + 2 * into * nx) * physics.RailBounce
						ball.vy = (ball.vy + 2 * into * ny) * physics.RailBounce
						if spinning then
							if capHits then
								capSpin(ball, vx0, vy0)
							end
							english(ball, nx, ny)
						end
						if hasPads and pads[railIndex] then
							launch(ball, rail, pads[railIndex], event)
						end
						if wall then
							wallHit(ball, wall, event)
						end
						ball.x += ball.vx * back
						ball.y += ball.vy * back
					end

					-- Turned away by a jaw first: it still drops if it's in a pocket after the bounce
					if inAgo >= 0 then
						nearest, nearestSq = 1, math.huge
						for index, pocket in pockets do
							local px, py = ball.x - pocket.x, ball.y - pocket.y
							if px * px + py * py < nearestSq then
								nearest, nearestSq = index, px * px + py * py
							end
						end
						pocketRadius = pockets[nearest].radius
						if
							(nearestSq < pocketRadius * pocketRadius and not blocked[nearest])
							or math.abs(ball.x) > halfLength
							or math.abs(ball.y) > halfWidth
						then
							ball.pocket = nearest
							table.insert(events, {
								time = time,
								kind = "pocket",
								id = ball.id,
								speed = math.sqrt(ball.vx * ball.vx + ball.vy * ball.vy),
							})
							ball.vx, ball.vy = 0, 0
						end
					end
				end

				-- Spin (only when this shot has any): the cloth's friction works against the slip, at SlideFriction. The slip
				-- shrinks at 7/2 of it and the ball's speed changes by 2/7 of what the slip loses, against the slip (a solid
				-- ball, I = 2/5 mR²), until the slip is gone, exactly. So backspin holds the ball back and, once a hit has all
				-- but stopped it, draws it back; topspin carries it on. Arithmetic and one square root, in id order.
				if spinning then
					local cut = 3.5 * slideFriction * h
					-- Infinite Spin holds side spin on the cloth; only a ball that has stopped lets it go, so the shot ends
					local holdSpin = sim.effects.holdSpin == true
					local fade = if holdSpin then 0 else sideDecay * h
					local left = false
					for _, ball in balls do
						-- In a Freeze Space the cloth doesn't grip: the spin waits, as it is, until the ball leaves or creeps
						if
							hasAreas
							and spaceConfig.HoldSpin
							and not ball.pocket
							and (ball.sx or ball.sz)
							and ball.vx * ball.vx + ball.vy * ball.vy > creepSpeed * creepSpeed
							and inSpace(ball)
						then
							left = true
							continue
						end
						-- Side spin fades steadily on the cloth, to exactly zero; it goes with a ball that drops
						local sz = ball.sz
						if sz then
							if
								ball.pocket
								or math.abs(sz) <= fade
								or (holdSpin and ball.vx == 0 and ball.vy == 0 and not ball.sx)
							then
								ball.sz = nil
							else
								ball.sz = sz - (if sz > 0 then fade else -fade)
								left = true
							end
						end
						local sx, sy = ball.sx, ball.sy
						if not sx or not sy then
							continue
						end
						if ball.pocket then
							ball.sx, ball.sy = nil, nil
							continue
						end
						local slip = math.sqrt(sx * sx + sy * sy)
						local share = if slip <= cut then 1 else cut / slip
						ball.vx -= sx * share * (2 / 7)
						ball.vy -= sy * share * (2 / 7)
						if share == 1 then
							ball.sx, ball.sy = nil, nil
						else
							ball.sx, ball.sy = sx - sx * share, sy - sy * share
							left = true
						end
					end
					-- Once every slip is gone the rest of the shot runs exactly as a shot without spin, with nothing to check
					if not left then
						spinning = false
						sim.spinning = false
					end
				end

				moving = false
				for _, ball in balls do
					-- A ball still slipping keeps going: its spin will move it even from a standstill, like a drawn cue ball
					-- the hit stopped
					local slipping = spinning and ball.sx ~= nil
					if ball.vx == 0 and ball.vy == 0 then
						if slipping then
							moving = true
						end
						continue
					end
					local speed = math.sqrt(ball.vx * ball.vx + ball.vy * ball.vy)
					-- Vortices and Freeze Spaces (development). A vortex pulls a moving ball toward its centre, but the pull
					-- may only bend it or slow it, never speed it up, so it can't add energy. Inside a Freeze Space a ball
					-- doesn't slow at all, unless a vortex holds it too or it's slower than CreepSpeed, so every shot ends.
					local frictionless = false
					if hasAreas then
						local pulled = false
						for _, centre in vortices do
							local dx, dy = centre.x - ball.x, centre.y - ball.y
							local dSq = dx * dx + dy * dy
							if dSq < vortexReachSq and dSq > 0 then
								local d = math.sqrt(dSq)
								local share = if vortexLinear then 1 - d / vortexReach else 1
								local pull = (if vortexTurn > 0 then vortexTurn * speed * speed else vortexPull)
									* share
									* h
									/ d
								ball.vx += dx * pull
								ball.vy += dy * pull
								pulled = true
							end
						end
						if pulled then
							local after = math.sqrt(ball.vx * ball.vx + ball.vy * ball.vy)
							if after == 0 then
								if slipping then
									moving = true
								end
								continue
							elseif after > speed then
								ball.vx *= speed / after
								ball.vy *= speed / after
							else
								speed = after
							end
						elseif speed > creepSpeed and inSpace(ball) then
							frictionless = true
						end
					end
					-- SpeedDrag makes fast balls lose speed quicker; at 0 the slowdown is the same at every speed. On oil,
					-- one patch or several, it slows at OilSlowdown of that.
					local slow = if frictionless then 0 else (slowdown + physics.SpeedDrag * speed) * h
					for _, patch in oil do
						local ox, oy = ball.x - patch.x, ball.y - patch.y
						if ox * ox + oy * oy < oilReachSq then
							slow *= Config.Items.OilSlowdown
							break
						end
					end
					if slipping and speed - slow <= physics.StopSpeed then
						-- Not stopped yet: the rolling slowdown takes what it can, and the spin carries on next sub-step
						local scale = math.max(speed - slow, 0) / speed
						ball.vx *= scale
						ball.vy *= scale
						moving = true
					elseif speed - slow <= physics.StopSpeed then
						ball.vx, ball.vy = 0, 0
					else
						local scale = (speed - slow) / speed
						ball.vx *= scale
						ball.vy *= scale
						moving = true
					end
				end
				part += 1
			end
		end

		sim.steps += 1
		local waiting = sim.split
		if waiting and waiting.pending then
			waiting.pending = false
			if splitBall(waiting.id) then
				moving = true
			end
		end
		if not moving or sim.steps >= lastStep then
			for _, ball in balls do
				ball.vx, ball.vy = 0, 0
				if spinning then
					ball.sx, ball.sy, ball.sz = nil, nil, nil
				end
			end
			for i = #balls, 1, -1 do
				if balls[i].temp then
					table.remove(balls, i)
				end
			end
			sim.done = true
		end
	end
	return sim.done
end

-- The balls that dropped during this shot, in the order they dropped, with their pockets. Balls that were already
-- down when the shot started keep their pocket in `sim.balls` but aren't in this list.
function Simulate.dropped(sim: Sim): { { id: number, pocket: number } }
	local pockets: { [number]: number } = {}
	for _, ball in sim.balls do
		if ball.pocket then
			pockets[ball.id] = ball.pocket
		end
	end
	local dropped = {}
	for _, event in sim.events do
		if event.kind == "pocket" and event.id < Simulate.SPLIT_BASE then
			table.insert(dropped, { id = event.id, pocket = pockets[event.id] :: number })
		end
	end
	return dropped
end

-- Whether any ball, the cue ball too, touched a rail after the cue ball first touched a ball, for the rules. The cue
-- ball sorts first, so every hit it's in is logged under its id.
function Simulate.railAfterFirstHit(sim: Sim): boolean
	local hit = false
	-- Ratio's temporary half (development) counts only while Config.Abilities.Ratio.HalfCountsForRail is on
	local halves = Config.Abilities.Ratio.HalfCountsForRail
	for _, event in sim.events do
		if event.kind == "ball" and event.id == 0 then
			hit = true
		elseif hit and event.kind == "rail" and (halves or event.id < Simulate.SPLIT_BASE) then
			return true
		end
	end
	return false
end

-- Plays a whole shot at once, for tests. The game steps a shot a slice at a time instead.
function Simulate.run(balls: { Ball }, shot: Shot, params: Params?, effects: Effects?): Sim
	local sim = Simulate.start(balls, shot, params, effects)
	Simulate.step(sim, math.huge)
	return sim
end

return Simulate
