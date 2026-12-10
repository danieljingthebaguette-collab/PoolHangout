--!strict
-- The cinematic shot camera's framing (Shared/ShotCamera.luau): what it keeps in frame and how it moves. Presentation
-- only, but it must never lose the action off screen, zoom hard, or jump.
local Config = require("../src/Shared/Config")
local ShotCamera = require("../src/Shared/ShotCamera")

local settings = Config.Camera.Shot :: any
local HALF_X, HALF_Y = Config.Table.Length / 2, Config.Table.Width / 2
local DT = 1 / 60

local function ball(id: number, x: number, y: number, shown: boolean?): ShotCamera.Ball
	return { id = id, x = x, y = y, shown = shown ~= false }
end

-- A tracker that has seen `before` and then `after` one frame later
local function seen(before: { ShotCamera.Ball }, after: { ShotCamera.Ball }): ShotCamera.Tracker
	local tracker = ShotCamera.newTracker()
	ShotCamera.observe(tracker, before, 0, settings)
	ShotCamera.observe(tracker, after, DT, settings)
	return tracker
end

local function inFrame(frame: ShotCamera.Frame, x: number, y: number): boolean
	return math.abs(x - frame.x) <= frame.halfX + 1e-9 and math.abs(y - frame.y) <= frame.halfY + 1e-9
end

return function(test, check)
	test("a lone rolling cue ball is framed, with room ahead of it", function()
		local tracker = seen({ ball(0, -4, 0), ball(1, 4, 1) }, { ball(0, -4 + 0.2, 0), ball(1, 4, 1) })
		local frame = ShotCamera.target(tracker, settings, HALF_X, HALF_Y, false)
		check.truthy(inFrame(frame, -3.8, 0), "cue ball in frame")
		check.truthy(frame.x > -3.8, "the frame leans the way the ball rolls")
		check.truthy(
			frame.halfX >= settings.MinHalfX and frame.halfY >= settings.MinHalfY,
			"never tighter than the minimum"
		)
	end)

	test("every moving ball stays in frame when two roll apart", function()
		local tracker = seen(
			{ ball(0, 0, 0), ball(1, 0.5, 0), ball(2, 7, 3.5) },
			{ ball(0, -0.1, 0.1), ball(1, 0.8, -0.2), ball(2, 7, 3.5) }
		)
		local frame = ShotCamera.target(tracker, settings, HALF_X, HALF_Y, false)
		check.truthy(inFrame(frame, -0.1, 0.1), "cue ball")
		check.truthy(inFrame(frame, 0.8, -0.2), "object ball")
	end)

	test("balls at rest don't pull the frame", function()
		local still = { ball(0, 2, 0), ball(5, -7, -3.5), ball(6, 7, 3.5) }
		local tracker = seen(still, { ball(0, 2.2, 0), ball(5, -7, -3.5), ball(6, 7, 3.5) })
		local frame = ShotCamera.target(tracker, settings, HALF_X, HALF_Y, false)
		check.truthy(frame.halfX < HALF_X, "not the whole table for one ball rolling")
	end)

	test("a ball just sunk keeps its pocket in frame for a moment, then lets go", function()
		local tracker = seen({ ball(0, 0, 0), ball(3, 7.6, 3.6) }, { ball(0, 0, 0), ball(3, 7.6, 3.6, false) })
		check.truthy(ShotCamera.active(tracker), "following the drop")
		local frame = ShotCamera.target(tracker, settings, HALF_X, HALF_Y, false)
		check.truthy(inFrame(frame, 7.6, 3.6), "the pocket's spot is in frame")
		for _ = 1, math.ceil(settings.PocketSeconds / DT) + 1 do
			ShotCamera.observe(tracker, { ball(0, 0, 0), ball(3, 7.6, 3.6, false) }, DT, settings)
		end
		check.truthy(not ShotCamera.active(tracker), "done once nothing moves and the drop has faded")
	end)

	test("the frame never reaches past the table", function()
		local tracker = seen({ ball(0, -7.9, -3.9) }, { ball(0, -8.5, -4.5) })
		local frame = ShotCamera.target(tracker, settings, HALF_X, HALF_Y, false)
		check.truthy(frame.x - frame.halfX >= -(HALF_X + settings.Margin) - 1e-9, "left edge")
		check.truthy(frame.y - frame.halfY >= -(HALF_Y + settings.Margin) - 1e-9, "near edge")
	end)

	test("a wide shot frames the whole table", function()
		local frame = ShotCamera.target(ShotCamera.newTracker(), settings, HALF_X, HALF_Y, true)
		check.equal(frame.x, 0)
		check.equal(frame.y, 0)
		check.near(frame.halfX, HALF_X + settings.Margin, 1e-9)
		check.near(frame.halfY, HALF_Y + settings.Margin, 1e-9)
	end)

	test("the camera distance stays between its limits", function()
		local tiny = { x = 0, y = 0, halfX = 0.1, halfY = 0.1 }
		local huge = { x = 0, y = 0, halfX = 100, halfY = 100 }
		local t = math.tan(math.rad(settings.FieldOfView / 2))
		local pitch = math.rad(settings.Pitch)
		check.equal(
			ShotCamera.distance(tiny, pitch, t * 16 / 9, t, settings.MinDistance, settings.MaxDistance),
			settings.MinDistance
		)
		check.equal(
			ShotCamera.distance(huge, pitch, t * 16 / 9, t, settings.MinDistance, settings.MaxDistance),
			settings.MaxDistance
		)
	end)

	test("a ball about to drop leans the frame toward its pocket", function()
		-- A side pocket, so the frame's middle has room to move along the table's length
		local pockets = { { x = 0, y = HALF_Y } }
		-- Ball 1 rolling toward the side pocket from the left; the cue ball at rest
		local function frameX(x: number, lean: boolean): number
			local tracker = seen(
				{ ball(0, -6, 0), ball(1, x - 0.1, HALF_Y - 0.3) },
				{ ball(0, -6, 0), ball(1, x, HALF_Y - 0.3) }
			)
			return ShotCamera.target(tracker, settings, HALF_X, HALF_Y, false, if lean then pockets else nil).x
		end
		local near, nearAlone = frameX(-0.7, true), frameX(-0.7, false)
		local nearer, nearerAlone = frameX(-0.3, true), frameX(-0.3, false)
		check.truthy(near > nearAlone, "near a pocket, the frame moves toward it")
		check.truthy(
			math.abs(nearer) < math.abs(nearerAlone),
			"still closer to the pocket as the ball gets right to it"
		)
		check.equal(frameX(-4, true), frameX(-4, false), "far from every pocket, no lean")
	end)

	test("the distance fits the frame along the camera's heading", function()
		-- A long, thin frame: 6 along the table's length, 1 across it
		local frame = { x = 0, y = 0, halfX = 6, halfY = 1 }
		local t = math.tan(math.rad(30))
		local pitch = math.rad(25)
		-- Facing across the table (the default): the length runs across the screen
		local across = ShotCamera.distance(frame, pitch, t * 16 / 9, t, 0, 1000)
		check.near(across, ShotCamera.distance(frame, pitch, t * 16 / 9, t, 0, 1000, 0, 1), 1e-12, "default heading")
		check.near(across, 6 / (t * 16 / 9) + 1 * math.cos(pitch), 1e-9)
		-- Facing down the table: the length runs away from the camera, foreshortened, and the width across
		local along = ShotCamera.distance(frame, pitch, t * 16 / 9, t, 0, 1000, 1, 0)
		check.near(
			along,
			math.max(1 / (t * 16 / 9) + 6 * math.cos(pitch), 6 * (math.sin(pitch) / t + math.cos(pitch))),
			1e-9
		)
		-- A diagonal sits in between, and a mirrored heading gives the same distance
		local diagonal = ShotCamera.distance(frame, pitch, t * 16 / 9, t, 0, 1000, math.sqrt(0.5), math.sqrt(0.5))
		check.near(
			diagonal,
			ShotCamera.distance(frame, pitch, t * 16 / 9, t, 0, 1000, -math.sqrt(0.5), math.sqrt(0.5)),
			1e-12
		)
	end)

	test(
		"in perspective, every corner of the frame lands on screen, even low and close (the break's whole table)",
		function()
			local tanUp = math.tan(math.rad(settings.FieldOfView / 2))
			local tanAcross = tanUp * 16 / 9
			local frame = { x = 0, y = 0, halfX = HALF_X + settings.Margin, halfY = HALF_Y + settings.Margin }
			for _, degrees in { 20, settings.Pitch, 60, 85 } do
				local pitch = math.rad(degrees)
				for _, heading in { { 1, 0 }, { 0, 1 }, { math.sqrt(0.5), -math.sqrt(0.5) } } do
					local hx, hy = heading[1], heading[2]
					local d = ShotCamera.distance(frame, pitch, tanAcross, tanUp, 0, math.huge, hx, hy)
					for _, corner in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
						local px, py = corner[1] * frame.halfX, corner[2] * frame.halfY
						-- Along the heading (away from the camera) and across it (the screen's right)
						local away, side = px * hx + py * hy, px * -hy + py * hx
						local ahead = d + away * math.cos(pitch)
						check.truthy(ahead > 0, "in front of the camera")
						check.truthy(
							math.abs(away * math.sin(pitch)) / ahead <= tanUp + 1e-9,
							`fits up and down at {degrees}°`
						)
						check.truthy(math.abs(side) / ahead <= tanAcross + 1e-9, `fits across at {degrees}°`)
					end
				end
			end
		end
	)

	test(
		"slow motion: starts slow, eases back to full speed without a jump, and its debt is the time it lost",
		function()
			local slow = { rate = 0.4, hold = 0.4, ramp = 0.7 }
			check.equal(ShotCamera.playbackRate(0, slow), 0.4, "slow from the start")
			check.equal(ShotCamera.playbackRate(0.39, slow), 0.4)
			check.equal(ShotCamera.playbackRate(5, slow), 1, "full speed after")
			-- No jumps: neighbouring frames never differ by more than a small step, and it only speeds up
			local last = ShotCamera.playbackRate(0, slow)
			for i = 1, 200 do
				local now = ShotCamera.playbackRate(i / 120, slow)
				check.truthy(now >= last - 1e-12, "never slows down again")
				check.truthy(now - last < 0.02, "no jump")
				last = now
			end
			-- The debt is the time lost: the integral of (1 - rate)
			local lost, dt = 0, 1 / 2000
			for i = 0, 4000 do
				lost += (1 - ShotCamera.playbackRate(i * dt, slow)) * dt
			end
			check.near(ShotCamera.slowMotionDebt(slow), lost, 1e-3)
			check.near(ShotCamera.slowMotionDebt({ rate = 1, hold = 1, ramp = 1 }), 0, 1e-12, "no slow motion, no debt")
		end
	)

	test("easing never jumps: capped by the speed limit, and it settles on the target", function()
		local v = ShotCamera.approach(0, 100, DT, settings.PanSeconds, settings.MaxPanSpeed)
		check.truthy(v <= settings.MaxPanSpeed * DT + 1e-9, "one frame moves at most the speed limit")
		local x = 0
		for _ = 1, 600 do
			x = ShotCamera.approach(x, 3, DT, settings.PanSeconds, settings.MaxPanSpeed)
		end
		check.near(x, 3, 1e-3, "settles")
		check.equal(ShotCamera.approach(1, 5, DT, 0, 1), 5, "zero seconds goes straight there")
	end)
end
