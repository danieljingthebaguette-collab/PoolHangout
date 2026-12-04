--!strict
-- Spin calibration lab (development only, GAME_SPEC: Spin). Runs a fixed set of shots through the real physics and
-- prints what spin does to them, so provisional numbers can be compared before and after a change, and against
-- measurements from 8 Ball Duels recordings. Nothing here changes Config.
--
--   lune run tools/SpinLab                                   today's Config
--   lune run tools/SpinLab StrikeSpin=1.2 SlideFriction=5    try other values (Physics.*, or MaxOffset)
--   lune run tools/SpinLab RailEnglish=0.3 SideDecay=2 only=cushion
--
-- Overridable: StrikeSpin, SlideFriction, RailEnglish, SideDecay (Config.Physics) and MaxOffset (Config.Spin); any
-- other Config.Physics number by name too. only=<word> runs just the sections whose name contains it.
-- Distances are studs (the table is 16 × 8), angles degrees. "Right" is the player's right on screen.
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
	else
		error(
			`unknown setting "{arg}" (try StrikeSpin=1.2, SlideFriction=5, RailEnglish=0.3, SideDecay=2, MaxOffset=0.6)`
		)
	end
end
local params = { Table = Config.Table, Physics = physics }
local R = Config.Table.BallRadius

local function section(name: string, about: string): boolean
	if only and not string.find(string.lower(name), string.lower(only), 1, true) then
		return false
	end
	print(`\n== {name} ==\n{about}`)
	return true
end

-- Steps a shot one sub-step at a time, noting where the cue ball is at its first ball contact, at each cushion, and
-- where it was when the next thing happened to it after that contact (another hit, a cushion, a pocket) or it stopped:
-- `after`, with `stoppedBy` saying which, so a ball coming back off a cushion can't spoil a follow or draw reading
type Run = {
	sim: Simulate.Sim,
	contact: { x: number, y: number }?,
	rails: { { x: number, y: number } },
	after: { x: number, y: number }?,
	stoppedBy: string,
}
local function run(balls: { Simulate.Ball }, shot: Simulate.Shot, effects: Simulate.Effects?): Run
	local sim = Simulate.start(balls, shot, params, effects)
	local result: Run = { sim = sim, contact = nil, rails = {}, after = nil, stoppedBy = "rest" }
	local seen = 0
	local function cue(): Simulate.Ball
		return sim.balls[1]
	end
	while not Simulate.step(sim, 1) do
		for i = seen + 1, #sim.events do
			local event = sim.events[i] :: any
			if event.id == 0 then
				local at = { x = cue().x, y = cue().y }
				if result.contact and not result.after then
					result.after, result.stoppedBy = at, event.kind
				end
				if event.kind == "ball" and not result.contact then
					result.contact = at
				elseif event.kind == "rail" then
					table.insert(result.rails, at)
				end
			end
		end
		seen = #sim.events
	end
	if result.contact and not result.after then
		result.after = { x = cue().x, y = cue().y }
	end
	return result
end

local function ball(id: number, x: number, y: number): Simulate.Ball
	return { id = id, x = x, y = y, vx = 0, vy = 0 }
end

local function shot(dx: number, dy: number, power: number, top: number?, side: number?): Simulate.Shot
	local l = math.sqrt(dx * dx + dy * dy)
	-- Clamped to the circle, like the selector and the server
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

local function fmt(n: number): string
	return string.format("%+6.2f", n)
end

print(
	string.format(
		"SpinLab: StrikeSpin %g, SlideFriction %g, RailEnglish %g, SideDecay %g, MaxOffset %g (FullPowerSpeed %g)",
		physics.StrikeSpin,
		physics.SlideFriction,
		physics.RailEnglish,
		physics.SideDecay,
		maxOffset,
		physics.FullPowerSpeed
	)
)

local OFFSETS = { -1, -0.5, 0, 0.5, 1 } -- shares of MaxOffset: full draw ... full follow
local POWERS = { 0.3, 0.6, 1 }

-- A full, straight hit along the diagonal into corner pocket 6 (8, 4), the object ball at (2, 1), so it drops and never
-- comes back. `gap` studs between the balls' centres.
local UX, UY = 2 / math.sqrt(5), 1 / math.sqrt(5)
local function straight(gap: number, power: number, top: number): (number, string)
	local r = run({ ball(0, 2 - gap * UX, 1 - gap * UY), ball(1, 2, 1) }, shot(UX, UY, power, top))
	if not (r.contact and r.after) then
		return 0 / 0, "miss"
	end
	return (r.after.x - r.contact.x) * UX + (r.after.y - r.contact.y) * UY, r.stoppedBy
end
local MARK: { [string]: string } = { rest = " ", rail = "|", pocket = "*", ball = "o", miss = "?" }

-- 1–3: how far the cue ball travels past (+) or back from (−) where it touched the object ball, along the shot
if
	section(
		"follow and draw",
		"Full straight hit, 3 studs to the object ball. Cue ball's travel after contact (+ on, − back) until it stops or next touches something, by contact point (rows) and power (columns)."
	)
then
	print("  top/MaxOffset   power " .. table.concat(POWERS, "    power "))
	for _, share in OFFSETS do
		local cells = {}
		for _, power in POWERS do
			local travel, stopped = straight(3, power, share * maxOffset)
			table.insert(cells, fmt(travel) .. MARK[stopped])
		end
		print(string.format("  %+5.2f          %s", share, table.concat(cells, "      ")))
	end
	print("  (| reached a cushion, * went in the pocket, o hit a ball: the ball was still going)")
end

-- 4: long-distance draw decay: the same full draw from farther and farther away
if
	section(
		"draw decay",
		"Full draw (top = −MaxOffset) at power 0.6, the object ball farther and farther away. Backspin fades as the ball slides, so draw weakens."
	)
then
	for _, gap in { 0.5, 1, 2, 3, 4, 5 } do
		local travel, stopped = straight(gap, 0.6, -maxOffset)
		print(string.format("  %g studs: draws back %.2f studs%s", gap, -travel, MARK[stopped]))
	end
end

-- 5: cushion rebounds with side spin. Into the long cushion at 0° (straight) and 30°; the rebound angle from the
-- cushion's normal, with + to the player's right.
if
	section(
		"cushion",
		"Into a long cushion at power 0.4. Angle off the cushion from its normal, + to the player's right; with no spin it mirrors the way in."
	)
then
	for _, into in { 0, 30 } do
		local cells = {}
		for _, share in OFFSETS do
			local a = math.rad(into)
			-- Up the table (+y on the felt) from the middle, angled toward +x
			local r = run({ ball(0, -5, 0) }, shot(math.sin(a), math.cos(a), 0.4, nil, share * maxOffset))
			local angle = 0 / 0
			if #r.rails >= 1 then
				-- Direction between the first cushion and a moment later: take the ball's path to its next stop point
				local hit = r.rails[1]
				local c = r.sim.balls[1]
				local endX, endY = c.x, c.y
				if #r.rails >= 2 then
					endX, endY = r.rails[2].x, r.rails[2].y
				end
				local dx, dy = endX - hit.x, endY - hit.y
				-- Coming back down (−y): facing −y on screen the player's right is +x... measured against the incoming
				-- shooter's view (facing +y), the player's right is −x
				angle = math.deg(math.atan2(-dx, -dy))
			end
			table.insert(cells, string.format("%+6.1f°", angle))
		end
		print(
			string.format(
				"  in at %2d°  side/MaxOffset −1: %s  −0.5: %s  0: %s  +0.5: %s  +1: %s",
				into,
				cells[1],
				cells[2],
				cells[3],
				cells[4],
				cells[5]
			)
		)
	end
	print("  (with no spin, in at 30° comes back at −30°: mirrored, toward the left of the way in)")
end

-- 6: combined spin: follow or draw with side, into the long cushion at 30°, and where the ball stops
if
	section(
		"combined",
		"Follow or draw with side spin, into the long cushion at 30°, power 0.5. Where the cue ball stops."
	)
then
	for _, pair in { { 0, 0 }, { 0.7, 0.7 }, { 0.7, -0.7 }, { -0.7, 0.7 }, { -0.7, -0.7 } } do
		local a = math.rad(30)
		local r = run({ ball(0, -5, 0) }, shot(math.sin(a), math.cos(a), 0.5, pair[1] * maxOffset, pair[2] * maxOffset))
		local c = r.sim.balls[1]
		print(
			string.format(
				"  top %+.1f side %+.1f (×MaxOffset): stops at %s, %s after %d cushion(s)",
				pair[1],
				pair[2],
				fmt(c.x),
				fmt(c.y),
				#r.rails
			)
		)
	end
end

-- 7: angled hits: the cue ball's final heading after a 30° and a 45° cut, by contact point. With no spin it leaves
-- along the tangent line (90° from the object ball's path, nudged slightly forward); follow bends it forward, draw back.
if
	section(
		"cut",
		"Cut shots at power 0.6, the object ball 2 studs away. The cue ball's heading after the hit, from the shot line. With no spin it leaves near the tangent line (90° − the cut), nudged a little forward; follow bends it forward (smaller), draw back (larger)."
	)
then
	for _, cut in { 30, 45 } do
		local cells = {}
		for _, share in OFFSETS do
			local a = math.rad(cut)
			-- The object ball sits so the cue ball hits it with its center offset sideways by 2R·sin(cut)
			local ox, oy = -2, 2 * R * math.sin(a)
			local r = run({ ball(0, -4, 0), ball(1, ox, oy) }, shot(1, 0, 0.6, share * maxOffset))
			local heading = 0 / 0
			if r.contact then
				local c = r.sim.balls[1]
				local stopX, stopY = c.x, c.y
				if #r.rails >= 1 then
					stopX, stopY = r.rails[1].x, r.rails[1].y
				end
				heading = math.deg(math.atan2(math.abs(stopY - r.contact.y), stopX - r.contact.x))
			end
			table.insert(cells, string.format("%5.1f°", heading))
		end
		print(
			string.format(
				"  %d° cut   top/MaxOffset −1: %s  −0.5: %s  0: %s  +0.5: %s  +1: %s",
				cut,
				cells[1],
				cells[2],
				cells[3],
				cells[4],
				cells[5]
			)
		)
	end
end
