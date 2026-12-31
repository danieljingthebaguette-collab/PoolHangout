--!strict
-- The shot by touch, in plain Luau so Lune can test it (GAME_SPEC: Taking a shot). It takes a finger going down,
-- moving and lifting, in table space, and answers with what that does; Client/TouchControls feeds it and
-- ShotController does what it says, so a touch ends in the same aim, power and spot a mouse gives.
--
--   A touch near the cue ball or the cue pulls for power, and with the aim locked a touch anywhere does. So does a
--   touch on the aim line ahead of the cue ball whose first move runs straight back along it, as the mouse's best pull
--   starts "in front of the cue ball", so a shot off the near rail reaches full power without locking. Any other touch
--   turns the aim round the cue ball. Power is Shared/Pull's, the mouse's own rule, cancel zone included.
--   With ball in hand the cue ball is held: a drag moves it, and a tap puts it down, where it is or, tapped away from
--   it, at the tap. Once it's down, a tap on it picks it up again, while a drag from it still pulls.
--   On the 8, a tap on a pocket calls it. Choosing an ability's target, the finger shows what lifting it would pick.
--   One finger plays at a time: any other is ignored until it lifts, so a pinch does nothing.

local Pull = require("./Pull")

-- Distances in studs
export type Settings = {
	grab: number, -- how close to the cue ball or the cue a touch pulls
	cueBack: number, -- from the cue ball's center back to the cue's butt
	placeGrab: number, -- how close to a placed cue ball a tap picks it up
	deadZone: number, -- how close to the cue ball a finger's angle round it is too jumpy to use
	tapSlop: number, -- how far a finger may stray and still be a tap
	cancel: number,
	full: number,
	-- How far either side of the aim line ahead of the cue ball a touch is on it, and how far from straight back (in
	-- radians) its first move may run and still pull. nil or 0 leaves the line to aiming.
	line: number?,
	lineTurn: number?,
}

-- What's going on as a finger goes down
export type Context = {
	aim: number,
	locked: boolean,
	cueX: number,
	cueY: number,
	canShoot: boolean, -- your turn with the balls still
	canPlace: boolean, -- ball in hand
	holding: boolean, -- and the cue ball isn't down yet
	targeting: boolean, -- an ability is waiting for its target
	maxPower: number, -- 1, or more with Power Shot on
	pocketAt: ((x: number, y: number) -> number?)?, -- on the 8: the pocket a tap there calls
}

export type Action =
	{ kind: "turn", aim: number } -- the aim is now this
	| { kind: "pull", pull: Pull.Pull, power: number } -- pulling, this hard
	| { kind: "shoot", power: number }
	| { kind: "release" } -- the finger is done, with no shot
	| { kind: "call", pocket: number }
	| { kind: "place", x: number, y: number } -- the held cue ball goes towards here
	| { kind: "putDown" }
	| { kind: "pickUp" }
	| { kind: "hover", x: number, y: number } -- the ability's target is under the finger
	| { kind: "pick", x: number, y: number }

type Mode = "aim" | "pull" | "place" | "target"

export type Gesture = {
	settings: Settings,
	finger: any, -- whatever stands for the finger that's playing, nil with none
	mode: Mode,
	context: Context,
	pressX: number,
	pressY: number,
	tap: boolean, -- it hasn't strayed past tapSlop
	aim: number,
	angle: number?, -- the finger's last angle round the cue ball
	-- On the aim line ahead, still in a tap's wobble: its first move decides between pulling and aiming
	pending: boolean,
	pull: Pull.Pull,
	power: number,
	-- From the finger to the cue ball it's dragging
	offsetX: number,
	offsetY: number,
}

local TouchGesture = {}

function TouchGesture.new(settings: Settings): Gesture
	return {
		settings = settings,
		finger = nil,
		mode = "aim",
		context = {
			aim = 0,
			locked = false,
			cueX = 0,
			cueY = 0,
			canShoot = false,
			canPlace = false,
			holding = false,
			targeting = false,
			maxPower = 1,
		},
		pressX = 0,
		pressY = 0,
		tap = false,
		aim = 0,
		angle = nil,
		pending = false,
		pull = Pull.new(0, 0, settings.cancel, settings.full),
		power = 0,
		offsetX = 0,
		offsetY = 0,
	}
end

local function within(dx: number, dy: number, reach: number): boolean
	return dx * dx + dy * dy <= reach * reach
end

-- Whether a point is on or near the cue ball or the cue at rest
local function nearCue(settings: Settings, context: Context, x: number, y: number): boolean
	local dirX, dirY = math.cos(context.aim), math.sin(context.aim)
	-- The closest point on the line from the cue ball's center back to the cue's butt
	local back = math.clamp(-((x - context.cueX) * dirX + (y - context.cueY) * dirY), 0, settings.cueBack)
	return within(x - (context.cueX - dirX * back), y - (context.cueY - dirY * back), settings.grab)
end

-- Whether a point is on the aim line ahead of the cue ball
local function onLine(settings: Settings, context: Context, x: number, y: number): boolean
	local reach = settings.line or 0
	if reach <= 0 then
		return false
	end
	local dirX, dirY = math.cos(context.aim), math.sin(context.aim)
	local dx, dy = x - context.cueX, y - context.cueY
	return dx * dirX + dy * dirY > 0 and math.abs(dy * dirX - dx * dirY) <= reach
end

-- The finger's angle round the cue ball, or nil too close to it to be steady
local function angleOf(gesture: Gesture, x: number, y: number): number?
	local dx, dy = x - gesture.context.cueX, y - gesture.context.cueY
	return if within(dx, dy, gesture.settings.deadZone) then nil else math.atan2(dy, dx)
end

-- A finger went down at (x, y)
function TouchGesture.down(gesture: Gesture, finger: any, x: number, y: number, context: Context): { Action }
	if gesture.finger ~= nil or not (context.canShoot or context.targeting) then
		return {}
	end
	gesture.finger, gesture.context = finger, context
	gesture.pressX, gesture.pressY, gesture.tap = x, y, true
	gesture.pending = false
	if context.targeting then
		gesture.mode = "target"
		return { { kind = "hover", x = x, y = y } }
	elseif context.canPlace and context.holding then
		gesture.mode = "place"
		return {}
	elseif context.locked or nearCue(gesture.settings, context, x, y) then
		gesture.mode, gesture.power = "pull", 0
		gesture.pull = Pull.new(x, y, gesture.settings.cancel, gesture.settings.full)
		return { { kind = "pull", pull = gesture.pull, power = 0 } }
	end
	gesture.mode, gesture.aim, gesture.angle = "aim", context.aim, angleOf(gesture, x, y)
	gesture.pending = onLine(gesture.settings, context, x, y)
	return { { kind = "turn", aim = context.aim } }
end

-- A finger moved to (x, y)
function TouchGesture.move(gesture: Gesture, finger: any, x: number, y: number): { Action }
	if finger == nil or finger ~= gesture.finger then
		return {}
	end
	local context = gesture.context
	if gesture.tap and not within(x - gesture.pressX, y - gesture.pressY, gesture.settings.tapSlop) then
		gesture.tap = false
		-- The cue ball is dragged from here, so it doesn't jump by the slop
		gesture.offsetX, gesture.offsetY = context.cueX - x, context.cueY - y
	end
	if gesture.mode == "target" then
		return { { kind = "hover", x = x, y = y } }
	elseif gesture.mode == "place" then
		return if gesture.tap then {} else { { kind = "place", x = x + gesture.offsetX, y = y + gesture.offsetY } }
	elseif gesture.mode == "pull" then
		Pull.moveTo(gesture.pull, x, y, math.cos(context.aim), math.sin(context.aim))
		gesture.power = Pull.power(gesture.pull, context.maxPower)
		return { { kind = "pull", pull = gesture.pull, power = gesture.power } }
	elseif gesture.pending then
		if gesture.tap then
			-- Still a tap's wobble: nothing turns until the first move says which it is
			return {}
		end
		gesture.pending = false
		local dx, dy = x - gesture.pressX, y - gesture.pressY
		local back = -(dx * math.cos(context.aim) + dy * math.sin(context.aim))
		if back > 0 and back >= math.sqrt(dx * dx + dy * dy) * math.cos(gesture.settings.lineTurn or 0) then
			-- Straight back along the line: a pull from where it pressed, the aim where it was. The aim drag it began
			-- as is released first.
			gesture.mode, gesture.power = "pull", 0
			gesture.pull = Pull.new(gesture.pressX, gesture.pressY, gesture.settings.cancel, gesture.settings.full)
			local actions: { Action } = { { kind = "release" } }
			for _, action in TouchGesture.move(gesture, finger, x, y) do
				table.insert(actions, action)
			end
			return actions
		end
		-- Anything else aims, turning from where it pressed
		gesture.angle = angleOf(gesture, gesture.pressX, gesture.pressY)
	end
	local angle, before = angleOf(gesture, x, y), gesture.angle
	gesture.angle = angle
	if not (angle and before) then
		return {}
	end
	-- The aim turns as far as the finger swept round the cue ball, the short way round
	gesture.aim += (angle - before + math.pi) % (2 * math.pi) - math.pi
	return { { kind = "turn", aim = gesture.aim } }
end

-- What a tap does, beyond ending the touch
local function tapped(gesture: Gesture): { Action }
	local x, y, context = gesture.pressX, gesture.pressY, gesture.context
	if context.canPlace and within(x - context.cueX, y - context.cueY, gesture.settings.placeGrab) then
		return { { kind = "pickUp" } }
	end
	local pocket = if context.pocketAt then context.pocketAt(x, y) else nil
	if not pocket then
		return {}
	elseif gesture.mode == "aim" then
		-- Calling a pocket leaves the aim where it was, however the tap wobbled
		return { { kind = "turn", aim = context.aim }, { kind = "call", pocket = pocket } }
	end
	return { { kind = "call", pocket = pocket } }
end

-- A finger lifted at (x, y). `cancelled` when the phone took the touch away, like for a system swipe: nothing fires.
function TouchGesture.up(gesture: Gesture, finger: any, x: number, y: number, cancelled: boolean?): { Action }
	if finger == nil or finger ~= gesture.finger then
		return {}
	elseif cancelled then
		return TouchGesture.cancel(gesture)
	end
	-- Where it lifted counts, even if no move was reported on the way there
	local actions = TouchGesture.move(gesture, finger, x, y)
	gesture.finger = nil
	if gesture.mode == "target" then
		table.insert(actions, { kind = "pick", x = x, y = y })
		return actions
	elseif gesture.mode == "place" then
		if gesture.tap then
			local context = gesture.context
			if not within(x - context.cueX, y - context.cueY, gesture.settings.placeGrab) then
				table.insert(actions, { kind = "place", x = x, y = y })
			end
			table.insert(actions, { kind = "putDown" })
		end
	elseif gesture.mode == "pull" and gesture.power > 0 then
		table.insert(actions, { kind = "shoot", power = gesture.power })
		return actions
	elseif gesture.tap then
		for _, action in tapped(gesture) do
			table.insert(actions, action)
		end
	end
	table.insert(actions, { kind = "release" })
	return actions
end

-- Drops the touch with nothing fired, as when the Lock button, the menu or the turn ending cancels it. The finger
-- does nothing more until it lifts and goes down again.
function TouchGesture.cancel(gesture: Gesture): { Action }
	if gesture.finger == nil then
		return {}
	end
	gesture.finger = nil
	return { { kind = "release" } }
end

-- Whether what the finger is doing can still go on, given what's going on `now`: its turn may have ended, or a second
-- finger may have backed out of an ability, or started one
local function fits(gesture: Gesture, now: Context): boolean
	if gesture.mode == "target" then
		return now.targeting
	elseif now.targeting then
		return false
	elseif gesture.mode == "place" then
		return now.canPlace and now.holding
	end
	return now.canShoot
end

-- Drops the touch, with nothing fired, once what it was doing can't go on
function TouchGesture.keep(gesture: Gesture, now: Context): { Action }
	return if gesture.finger == nil or fits(gesture, now) then {} else TouchGesture.cancel(gesture)
end

-- The point of the felt (`halfLength` by `halfWidth` either side of its middle) nearest (x, y) and within `reach` of
-- it, or nil: a fingertip just over the edge means the felt beside it
function TouchGesture.onFelt(
	x: number,
	y: number,
	halfLength: number,
	halfWidth: number,
	reach: number
): (number?, number?)
	local nearX, nearY = math.clamp(x, -halfLength, halfLength), math.clamp(y, -halfWidth, halfWidth)
	if not within(x - nearX, y - nearY, reach) then
		return nil, nil
	end
	return nearX, nearY
end

-- The one of `points` nearest (x, y) and within `reach` of it, or nil: what a tap there picks
function TouchGesture.nearest(
	points: { { id: number, x: number, y: number } },
	x: number,
	y: number,
	reach: number
): number?
	local best: number?, bestSq = nil, reach * reach
	for _, point in points do
		local distSq = (point.x - x) ^ 2 + (point.y - y) ^ 2
		if distSq <= bestSq then
			best, bestSq = point.id, distSq
		end
	end
	return best
end

return TouchGesture
