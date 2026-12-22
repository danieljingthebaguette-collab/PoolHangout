--!strict
-- Where the cinematic shot camera looks while the balls roll, in table space (x along the felt's length, y across it),
-- worked out from the balls as each screen draws them. Plain numbers in and out, so Lune can test it; TopDownView
-- turns the result into a camera. Presentation only: it reads the balls, it never moves them.
--
-- Each frame `observe` gets every ball's drawn spot and whether it's showing. From the change since the last frame it
-- knows which balls move and how fast, which one just started moving (it was hit), and which just dropped from sight
-- (sunk, at that spot). `target` then weights what matters: moving balls by speed, the cue ball more, a ball just hit
-- and a pocket a ball just dropped into for a short while each, and looks a little ahead along each ball's path. It
-- returns the weighted middle and the half-size of the area to keep in frame, never smaller than a minimum (no hard
-- zoom) or bigger than the table, and the whole table for a wide shot like the break.

local ShotCamera = {}

export type Settings = {
	MovingSpeed: number, -- studs/s above which a ball counts as moving
	CueWeight: number, -- how much more the cue ball counts than an object ball moving at the same speed
	SpeedForFullWeight: number, -- studs/s at which a moving ball counts fully; slower ones count less
	HitSeconds: number, -- how long a ball that just started moving counts extra
	HitWeight: number,
	PocketSeconds: number, -- how long the spot a ball dropped from stays in frame, fading
	PocketWeight: number,
	Lookahead: number, -- seconds ahead along each moving ball's path that stay in frame
	Margin: number, -- studs kept around everything in frame
	MinHalfX: number, -- the smallest area framed: half its length and width, in studs
	MinHalfY: number,
	-- A moving ball this close to a pocket (studs) pulls the frame toward that pocket, up to this much weight
	PocketLeanDistance: number?,
	PocketLeanWeight: number?,
}

export type Pocket = { x: number, y: number }

export type Ball = { id: number, x: number, y: number, shown: boolean }

type Track = { x: number, y: number, vx: number, vy: number, shown: boolean, moving: boolean, hit: number }
type Drop = { x: number, y: number, t: number }

export type Tracker = { balls: { [number]: Track }, drops: { Drop } }

export type Frame = { x: number, y: number, halfX: number, halfY: number }

function ShotCamera.newTracker(): Tracker
	return { balls = {}, drops = {} }
end

-- One frame of the balls as drawn, `dt` seconds after the last. Ball 0 is the cue ball.
function ShotCamera.observe(tracker: Tracker, balls: { Ball }, dt: number, settings: Settings)
	for i = #tracker.drops, 1, -1 do
		local drop = tracker.drops[i]
		drop.t += dt
		if drop.t >= settings.PocketSeconds then
			table.remove(tracker.drops, i)
		end
	end
	for _, ball in balls do
		local track = tracker.balls[ball.id]
		if not track then
			tracker.balls[ball.id] =
				{ x = ball.x, y = ball.y, vx = 0, vy = 0, shown = ball.shown, moving = false, hit = math.huge }
			continue
		end
		if track.shown and not ball.shown then
			-- Just dropped from sight: it sank where it was last drawn
			table.insert(tracker.drops, { x = track.x, y = track.y, t = 0 })
		end
		local vx, vy = 0, 0
		if dt > 0 and ball.shown then
			vx, vy = (ball.x - track.x) / dt, (ball.y - track.y) / dt
		end
		local moving = ball.shown and (vx * vx + vy * vy) > settings.MovingSpeed * settings.MovingSpeed
		track.hit = if moving and not track.moving then 0 else track.hit + dt
		track.x, track.y, track.vx, track.vy, track.shown, track.moving = ball.x, ball.y, vx, vy, ball.shown, moving
	end
end

-- Whether anything is still moving or a drop is still being followed
function ShotCamera.active(tracker: Tracker): boolean
	for _, track in tracker.balls do
		if track.moving then
			return true
		end
	end
	return #tracker.drops > 0
end

local function clamp(v: number, lo: number, hi: number): number
	return math.max(lo, math.min(hi, v))
end

-- The area to keep in frame now. `tableHalfX`/`tableHalfY` are half the playing surface; `wide` frames all of it.
-- With `pockets`, a moving ball heading in close to one leans the frame toward it, so a pot plays out in the middle.
function ShotCamera.target(
	tracker: Tracker,
	settings: Settings,
	tableHalfX: number,
	tableHalfY: number,
	wide: boolean,
	pockets: { Pocket }?
): Frame
	local maxHalfX, maxHalfY = tableHalfX + settings.Margin, tableHalfY + settings.Margin
	if wide then
		return { x = 0, y = 0, halfX = maxHalfX, halfY = maxHalfY }
	end
	-- Weighted points to frame: each moving ball now and a little ahead, a ball just hit, a pocket just used
	local points: { { x: number, y: number, w: number } } = {}
	for id, track in tracker.balls do
		if not track.shown then
			continue
		end
		local w = 0
		if track.moving then
			local speed = math.sqrt(track.vx * track.vx + track.vy * track.vy)
			w = clamp(speed / settings.SpeedForFullWeight, 0.2, 1)
		end
		if track.hit < settings.HitSeconds then
			w += settings.HitWeight * (1 - track.hit / settings.HitSeconds)
		end
		if id == 0 then
			w *= settings.CueWeight
		end
		if w > 0 then
			table.insert(points, { x = track.x, y = track.y, w = w })
			if track.moving then
				local aheadX = clamp(track.x + track.vx * settings.Lookahead, -tableHalfX, tableHalfX)
				local aheadY = clamp(track.y + track.vy * settings.Lookahead, -tableHalfY, tableHalfY)
				table.insert(points, { x = aheadX, y = aheadY, w = w * 0.5 })
				-- Nearly in a pocket: lean toward it, more the closer it gets
				local reach, lean = settings.PocketLeanDistance, settings.PocketLeanWeight
				if pockets and reach and lean then
					for _, pocket in pockets do
						local dx, dy = pocket.x - track.x, pocket.y - track.y
						local d = math.sqrt(dx * dx + dy * dy)
						if d < reach then
							table.insert(points, { x = pocket.x, y = pocket.y, w = lean * (1 - d / reach) })
						end
					end
				end
			end
		end
	end
	for _, drop in tracker.drops do
		table.insert(
			points,
			{ x = drop.x, y = drop.y, w = settings.PocketWeight * (1 - drop.t / settings.PocketSeconds) }
		)
	end
	-- Nothing to follow: the cue ball, or the table's middle
	if #points == 0 then
		local cue = tracker.balls[0]
		local x, y = if cue and cue.shown then cue.x else 0, if cue and cue.shown then cue.y else 0
		return { x = x, y = y, halfX = settings.MinHalfX, halfY = settings.MinHalfY }
	end
	local sum, cx, cy = 0, 0, 0
	for _, p in points do
		sum += p.w
		cx += p.x * p.w
		cy += p.y * p.w
	end
	cx, cy = cx / sum, cy / sum
	local halfX, halfY = settings.MinHalfX, settings.MinHalfY
	for _, p in points do
		halfX = math.max(halfX, math.abs(p.x - cx) + settings.Margin)
		halfY = math.max(halfY, math.abs(p.y - cy) + settings.Margin)
	end
	halfX, halfY = math.min(halfX, maxHalfX), math.min(halfY, maxHalfY)
	-- Never look so far off the table that it leaves the frame's middle: keep the frame over the table where it fits
	cx = clamp(cx, -maxHalfX + halfX, maxHalfX - halfX)
	cy = clamp(cy, -maxHalfY + halfY, maxHalfY - halfY)
	return { x = cx, y = cy, halfX = halfX, halfY = halfY }
end

-- How far back the camera sits to fit a frame, looking down at `pitch` (radians from level) with the given tangents of
-- half its field of view across and up the screen, kept between `minDistance` and `maxDistance`. `headingX/Y` is the
-- way the camera faces across the felt, in table space (a unit vector); without it, straight across the table (+y),
-- where the frame's length runs across the screen and its width runs away from the camera.
function ShotCamera.distance(
	frame: Frame,
	pitch: number,
	tanHalfWidth: number,
	tanHalfHeight: number,
	minDistance: number,
	maxDistance: number,
	headingX: number?,
	headingY: number?
): number
	local hx, hy = headingX or 0, headingY or 1
	-- The frame's half-size across the screen and away from the camera, for this heading
	local across = frame.halfX * math.abs(hy) + frame.halfY * math.abs(hx)
	local depth = frame.halfX * math.abs(hx) + frame.halfY * math.abs(hy)
	-- In perspective, so the frame's near edge, `depth` closer to the camera, is the one that must fit: a point d along
	-- the heading from the middle sits D + d·cos(pitch) in front of the camera and d·sin(pitch) above or below its middle
	local sinP, cosP = math.sin(pitch), math.cos(pitch)
	local fitUp = depth * (sinP / tanHalfHeight + cosP)
	local fitAcross = across / tanHalfWidth + depth * cosP
	return clamp(math.max(fitAcross, fitUp), minDistance, maxDistance)
end

-- Slow motion while the cinematic camera swings down (presentation only: each screen plays the server's own simulation
-- slower, never changes it). For `age` seconds since the shot started showing: `rate` of normal speed for `hold`
-- seconds, then easing smoothly back to full speed over `ramp` seconds.
export type Slow = { rate: number, hold: number, ramp: number }

function ShotCamera.playbackRate(age: number, slow: Slow): number
	if age < slow.hold then
		return slow.rate
	end
	local t = if slow.ramp > 0 then math.min((age - slow.hold) / slow.ramp, 1) else 1
	return slow.rate + (1 - slow.rate) * t * t * (3 - 2 * t)
end

-- The slow motion a screen showing the cinematic camera plays a shot with, from Config.Camera.Shot: nil when it's off
-- (the default since 2026-12-22: easing back from slow motion to full speed drew balls that were really slowing down
-- as if they sped up, nearly 3× in half a second)
function ShotCamera.slowFor(
	settings: { SlowMotion: boolean, SlowRate: number, SlowHold: number, SlowRamp: number }
): Slow?
	if not settings.SlowMotion then
		return nil
	end
	return { rate = settings.SlowRate, hold = settings.SlowHold, ramp = settings.SlowRamp }
end

-- One drawn frame of a shot's replay: `dt` seconds of real time pass, and the shot itself moves on `dt`, or less while
-- `slow` is on. Returns the new age (real seconds since it started showing) and elapsed (shot seconds shown). Every
-- screen plays shots through this (Client/TableView), so a test can check what a player sees.
function ShotCamera.playback(age: number, elapsed: number, dt: number, slow: Slow?): (number, number)
	age += dt
	return age, elapsed + dt * (if slow then ShotCamera.playbackRate(age, slow) else 1)
end

-- How much later than normal a screen playing that slow motion finishes a shot: the time it lost, which the server
-- waits on top before sending the result, so no screen is cut off mid-shot
function ShotCamera.slowMotionDebt(slow: Slow): number
	-- The smooth ramp loses exactly half of what a flat stretch at `rate` would over the same time
	return (1 - slow.rate) * (slow.hold + slow.ramp / 2)
end

-- Moves `current` towards `target` smoothly: most of the way over about `seconds`, never faster than `maxSpeed`
function ShotCamera.approach(current: number, target: number, dt: number, seconds: number, maxSpeed: number): number
	if seconds <= 0 then
		return target
	end
	local step = (target - current) * (1 - math.exp(-dt / seconds))
	local limit = maxSpeed * dt
	return current + clamp(step, -limit, limit)
end

return ShotCamera
