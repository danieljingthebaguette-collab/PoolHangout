--!strict
-- The shot by touch: every phone rule in GAME_SPEC "Taking a shot"
local Config = require("../src/Shared/Config")
local Pull = require("../src/Shared/Pull")
local TouchGesture = require("../src/Shared/TouchGesture")

local R = Config.Table.BallRadius
local SETTINGS: TouchGesture.Settings = {
	grab = Config.Aim.GrabRadius * R,
	cueBack = 10,
	placeGrab = Config.Aim.PlaceGrabRadius * R,
	deadZone = Config.Aim.DragDeadZone * R,
	tapSlop = 0.3,
	cancel = Config.Shot.CancelRadius * R,
	full = Config.Shot.FullPullDistance,
}
local CANCEL, FULL = SETTINGS.cancel, SETTINGS.full
-- With the aim line ahead of the cue ball able to pull, as Client/TouchControls sets it up
local LINE: TouchGesture.Settings = table.clone(SETTINGS)
LINE.line = 0.4
LINE.lineTurn = math.rad(Config.Touch.LineAngle)

-- The cue ball at the middle, aiming along +x, unlocked, your turn, unless `changes` says otherwise
local function context(changes: { [string]: any }?): TouchGesture.Context
	local result: any = {
		aim = 0,
		locked = false,
		cueX = 0,
		cueY = 0,
		canShoot = true,
		canPlace = false,
		holding = false,
		targeting = false,
		maxPower = 1,
	}
	for key, value in changes or {} do
		result[key] = value
	end
	return result
end

local function find(actions: { any }, kind: string): any
	for _, action in actions do
		if action.kind == kind then
			return action
		end
	end
	return nil
end

return function(test, check)
	-- A finger down at (x, y), and the gesture it started
	local function press(x: number, y: number, changes: { [string]: any }?): (TouchGesture.Gesture, { any })
		local gesture = TouchGesture.new(SETTINGS)
		return gesture, TouchGesture.down(gesture, "one", x, y, context(changes))
	end

	test("unlocked, a touch near the cue ball pulls", function()
		local _, actions = press(0, R)
		check.truthy(find(actions, "pull"))
	end)

	test("unlocked, a touch near the cue pulls, but the same distance past the ball aims", function()
		local _, behind = press(-8, SETTINGS.grab * 0.9)
		check.truthy(find(behind, "pull"), "on the cue")
		local _, ahead = press(8, 0)
		check.truthy(find(ahead, "turn"), "in front")
		check.equal(find(ahead, "pull"), nil)
	end)

	test("unlocked, a drag elsewhere turns the aim as far as it sweeps round the cue ball", function()
		local gesture = press(3, 0, { aim = 0.5 })
		local actions = TouchGesture.move(gesture, "one", 0, 3)
		check.near(find(actions, "turn").aim, 0.5 + math.pi / 2, 1e-9)
		actions = TouchGesture.up(gesture, "one", 0, 3)
		check.equal(find(actions, "shoot"), nil, "aiming never shoots")
		check.truthy(find(actions, "release"))
	end)

	test("the aim turns the short way across the angle's seam", function()
		local gesture = press(-3, 0.1, { aim = 1 })
		local actions = TouchGesture.move(gesture, "one", -3, -0.1)
		check.near(find(actions, "turn").aim, 1 + 2 * math.atan2(0.1, 3), 1e-9)
	end)

	test("a finger crossing the cue ball doesn't jump the aim", function()
		local gesture = press(3, 0)
		check.equal(#TouchGesture.move(gesture, "one", 0.01, 0), 0)
		check.equal(#TouchGesture.move(gesture, "one", -3, 0), 0, "the angle starts over on the far side")
		check.near(find(TouchGesture.move(gesture, "one", 0, -3), "turn").aim, math.pi / 2, 1e-9)
	end)

	test("locked, a pull starts anywhere and the aim holds still", function()
		local gesture, actions = press(5, 3, { locked = true, aim = 0.3 })
		check.truthy(find(actions, "pull"))
		actions = TouchGesture.move(gesture, "one", 2, 1)
		check.equal(find(actions, "turn"), nil)
	end)

	test("a pull's power is the mouse's for the same movement, at any angle", function()
		for _, aim in { 0, 1, 2.5, -2 } do
			for _, back in { 0.2, CANCEL + 0.5, CANCEL + 3, CANCEL + FULL, 20 } do
				local dirX, dirY = math.cos(aim), math.sin(aim)
				local mouse = Pull.new(4, 1, CANCEL, FULL)
				Pull.moveTo(mouse, 4 - dirX * back, 1 - dirY * back, dirX, dirY)
				local gesture = press(4, 1, { locked = true, aim = aim })
				local actions = TouchGesture.move(gesture, "one", 4 - dirX * back, 1 - dirY * back)
				check.equal(find(actions, "pull").power, Pull.power(mouse), `aim {aim}, back {back}`)
			end
		end
	end)

	test("sideways movement adds no power, and pushing at the ball lowers it to 0", function()
		local gesture = press(5, 0, { locked = true })
		local half = CANCEL + FULL / 2
		check.near(find(TouchGesture.move(gesture, "one", 5 - half, 2), "pull").power, 0.5, 1e-9)
		check.equal(find(TouchGesture.move(gesture, "one", 7, 0), "pull").power, 0)
	end)

	test("Power Shot fills past 100%, and nothing does without it", function()
		local max = Config.Items.PowerShotMax
		local gesture = press(5, 0, { locked = true, maxPower = max })
		check.equal(find(TouchGesture.move(gesture, "one", 5 - CANCEL - FULL * max, 0), "pull").power, max)
		gesture = press(5, 0, { locked = true })
		check.equal(find(TouchGesture.move(gesture, "one", 5 - CANCEL - FULL * max, 0), "pull").power, 1)
	end)

	test("letting go shoots with the power where the finger lifted", function()
		local gesture = press(5, 0, { locked = true })
		-- No move reported before the lift
		local actions = TouchGesture.up(gesture, "one", 5 - CANCEL - FULL / 4, 0)
		check.near(find(actions, "shoot").power, 0.25, 1e-9)
	end)

	test("letting go back inside the cancel zone fires nothing", function()
		local gesture = press(5, 0, { locked = true })
		local actions = TouchGesture.move(gesture, "one", 0, 0)
		check.truthy(find(actions, "pull").power > 0)
		actions = TouchGesture.move(gesture, "one", 5 - CANCEL / 2, 0)
		check.equal(find(actions, "pull").power, 0)
		check.equal(find(actions, "pull").pull.left, true, "the hint reads this to say Cancel")
		actions = TouchGesture.up(gesture, "one", 5 - CANCEL / 2, 0)
		check.equal(find(actions, "shoot"), nil)
		check.truthy(find(actions, "release"))
	end)

	test("a cancelled pull fires nothing, even when its finger lifts later", function()
		local gesture = press(5, 0, { locked = true })
		TouchGesture.move(gesture, "one", 0, 0)
		check.truthy(find(TouchGesture.cancel(gesture), "release"))
		check.equal(#TouchGesture.move(gesture, "one", -2, 0), 0)
		check.equal(#TouchGesture.up(gesture, "one", -2, 0), 0)
	end)

	test("a touch the phone takes away fires nothing", function()
		local gesture = press(5, 0, { locked = true })
		TouchGesture.move(gesture, "one", 0, 0)
		check.equal(find(TouchGesture.up(gesture, "one", 0, 0, true), "shoot"), nil)
	end)

	test("a second finger is ignored, so a pinch does nothing", function()
		local gesture = press(3, 0)
		check.equal(#TouchGesture.down(gesture, "two", 0, 0, context()), 0)
		check.equal(#TouchGesture.move(gesture, "two", -5, 0), 0)
		check.equal(#TouchGesture.up(gesture, "two", -5, 0), 0)
		check.truthy(find(TouchGesture.move(gesture, "one", 0, 3), "turn"), "the first finger carries on")
		TouchGesture.up(gesture, "one", 0, 3)
		check.equal(#TouchGesture.move(gesture, "two", 4, 4), 0, "still ignored once the first lifts")
	end)

	test("a touch does nothing when it isn't your shot", function()
		local gesture, actions = press(0, 0, { canShoot = false })
		check.equal(#actions, 0)
		check.equal(#TouchGesture.up(gesture, "one", -5, 0), 0)
	end)

	test("ball in hand: a drag moves the held cue ball with the finger and leaves it held", function()
		local gesture = press(4, 2, { canPlace = true, holding = true })
		TouchGesture.move(gesture, "one", 3, 2)
		local actions = TouchGesture.move(gesture, "one", 1, 3)
		check.near(find(actions, "place").x, -2, 1e-9, "as far as the finger went since the drag began")
		check.near(find(actions, "place").y, 1, 1e-9)
		actions = TouchGesture.up(gesture, "one", 1, 3)
		check.equal(find(actions, "putDown"), nil)
		check.equal(find(actions, "shoot"), nil)
	end)

	test("ball in hand: a tap puts it down, there or where it is", function()
		local held = { canPlace = true, holding = true, cueX = 1, cueY = 1 }
		local actions = TouchGesture.up(press(1, 1.1, held), "one", 1, 1.1)
		check.equal(find(actions, "place"), nil, "tapped on the ball, it stays")
		check.truthy(find(actions, "putDown"))
		actions = TouchGesture.up(press(5, -2, held), "one", 5, -2)
		check.equal(find(actions, "place").x, 5)
		check.truthy(find(actions, "putDown"))
	end)

	test("ball in hand, put down: a tap on it picks it up, a drag from it still shoots", function()
		local down = { canPlace = true }
		check.truthy(find(TouchGesture.up(press(0, R, down), "one", 0, R), "pickUp"))
		local actions = TouchGesture.up(press(0, 0, down), "one", -CANCEL - 1, 0)
		check.equal(find(actions, "pickUp"), nil)
		check.truthy(find(actions, "shoot"))
	end)

	test("without ball in hand a tap on the cue ball does nothing", function()
		local actions = TouchGesture.up(press(0, 0), "one", 0, 0)
		check.equal(#actions, 2)
		check.equal(find(actions, "pull").power, 0)
		check.truthy(find(actions, "release"))
	end)

	test("on the 8, a tap on a pocket calls it and leaves the aim alone", function()
		local function pocketAt(x: number, _y: number): number?
			return if x > 6 then 3 else nil
		end
		local changes = { pocketAt = pocketAt, aim = 0.7 }
		local gesture = press(8, 4, changes)
		local actions = TouchGesture.up(gesture, "one", 8.1, 3.9)
		check.equal(find(actions, "call").pocket, 3)
		local aim
		for _, action in actions do
			aim = if action.kind == "turn" then (action :: any).aim else aim
		end
		check.equal(aim, 0.7, "the last word on the aim")
		check.equal(find(TouchGesture.up(press(3, 3, changes), "one", 3, 3), "call"), nil, "not on a pocket")
	end)

	test("on the 8, a drag from a pocket aims or pulls instead of calling", function()
		local changes = {
			pocketAt = function(): number?
				return 1
			end,
		}
		check.equal(find(TouchGesture.up(press(8, 4, changes), "one", 4, 4), "call"), nil)
		changes = { pocketAt = changes.pocketAt, locked = true } :: any
		local actions = TouchGesture.up(press(8, 4, changes), "one", 4, 4)
		check.equal(find(actions, "call"), nil)
		check.truthy(find(actions, "shoot"))
		check.equal(find(TouchGesture.up(press(8, 4, changes), "one", 8, 4), "call").pocket, 1, "locked, a tap calls")
	end)

	test("choosing a target: the finger previews, lifting picks, and it never shoots", function()
		local gesture, actions = press(1, 1, { targeting = true, locked = true, canShoot = false })
		check.equal(find(actions, "hover").x, 1)
		check.equal(find(TouchGesture.move(gesture, "one", 4, 2), "hover").x, 4)
		actions = TouchGesture.up(gesture, "one", 5, 2)
		check.equal(find(actions, "pick").x, 5)
		check.equal(find(actions, "shoot"), nil)
	end)

	test("choosing a target: a touch the phone takes away picks nothing", function()
		local gesture = press(1, 1, { targeting = true })
		check.equal(find(TouchGesture.up(gesture, "one", 1, 1, true), "pick"), nil)
	end)

	-- The touch is dropped, and its lift then does nothing
	local function dropped(gesture: TouchGesture.Gesture, now: { [string]: any }, why: string)
		check.truthy(find(TouchGesture.keep(gesture, context(now)), "release"), why)
		check.equal(gesture.finger, nil, why)
		check.equal(#TouchGesture.up(gesture, "one", 3, 3), 0, `{why}: its lift`)
	end

	test("the turn ending mid-drag drops every kind of touch, and lifting later does nothing", function()
		dropped(press(0, 0), { canShoot = false }, "pull")
		dropped(press(5, 5), { canShoot = false }, "aim")
		local inHand = { canPlace = true, holding = true }
		dropped(press(5, 5, inHand), { canShoot = false }, "place")
		dropped(press(5, 5, { targeting = true }), {}, "target")
	end)

	test("a second finger starting or backing out of an ability drops the first finger's touch", function()
		dropped(press(5, 5), { targeting = true }, "aiming, then an ability")
		dropped(
			press(5, 5, { canPlace = true, holding = true }),
			{ canPlace = true, holding = true, targeting = true },
			"placing, then an ability"
		)
		dropped(press(5, 5, { targeting = true }), { canPlace = true, holding = true }, "Cancel while choosing")
	end)

	test("a touch that still fits what's going on is kept, and no touch is nothing to drop", function()
		for _, now in { {}, { locked = true }, { canPlace = true, holding = true }, { targeting = true } } do
			local gesture = press(5, 5, now)
			check.equal(#TouchGesture.keep(gesture, context(now)), 0)
			check.equal(gesture.finger, "one")
		end
		check.equal(#TouchGesture.keep(TouchGesture.new(SETTINGS), context({ canShoot = false })), 0)
	end)

	test("two fingers: the second changes nothing, down, moving or lifting, and the first still shoots", function()
		local gesture = press(0, 0, { locked = true })
		check.equal(#TouchGesture.down(gesture, "two", 4, 4, context()), 0)
		check.equal(#TouchGesture.move(gesture, "two", -5, 0), 0)
		check.equal(#TouchGesture.up(gesture, "two", -5, 0), 0)
		local shot = find(TouchGesture.up(gesture, "one", -(CANCEL + FULL / 2), 0), "shoot")
		check.near(shot.power, 0.5, 1e-9)
	end)

	test("the phone taking a touch away leaves the next finger free to play", function()
		local gesture = press(0, 0)
		TouchGesture.up(gesture, "one", -3, 0, true)
		check.equal(gesture.finger, nil)
		check.truthy(find(TouchGesture.down(gesture, "two", 0, 0, context()), "pull"))
	end)

	test("a spot on the felt: a finger just over the edge means the felt beside it, further off nothing", function()
		local x, y = TouchGesture.onFelt(3, -2, 8, 4, 1)
		check.equal(x, 3)
		check.equal(y, -2)
		x, y = TouchGesture.onFelt(8.5, 4.5, 8, 4, 1)
		check.equal(x, 8)
		check.equal(y, 4)
		check.equal(TouchGesture.onFelt(8.9, 4.9, 8, 4, 1), nil, "past the corner by more than a fingertip")
		check.equal(TouchGesture.onFelt(0, -5.1, 8, 4, 1), nil)
	end)

	-- Aiming along +x from the middle: the aim line ahead runs along y = 0 at x > 0
	local function onLine(x: number, y: number, changes: { [string]: any }?): (TouchGesture.Gesture, { any })
		local gesture = TouchGesture.new(LINE)
		return gesture, TouchGesture.down(gesture, "one", x, y, context(changes))
	end

	test("unlocked, on the aim line ahead, a first move straight back pulls with the mouse's power", function()
		local gesture, actions = onLine(6, 0.2)
		check.equal(find(actions, "pull"), nil, "nothing is decided as it goes down")
		check.equal(#TouchGesture.move(gesture, "one", 5.9, 0.2), 0, "nor in a tap's wobble")
		actions = TouchGesture.move(gesture, "one", 6 - CANCEL - FULL / 2, 0.3)
		check.equal(actions[1].kind, "release", "the aim drag it began as goes first")
		check.near(find(actions, "pull").power, 0.5, 1e-9)
		check.equal(find(actions, "turn"), nil, "the aim holds")
		check.near(find(TouchGesture.up(gesture, "one", 6 - CANCEL - FULL, 0.3), "shoot").power, 1, 1e-9)
	end)

	test("on the aim line, Power Shot's 150% is reached the same way", function()
		local max = Config.Items.PowerShotMax
		local gesture = onLine(7, 0, { maxPower = max })
		local actions = TouchGesture.up(gesture, "one", 7 - CANCEL - FULL * max - 1, 0)
		check.equal(find(actions, "shoot").power, max)
	end)

	test("on the aim line, a first move sideways or at a slant still aims", function()
		for _, to in { { 6, 1.5 }, { 6, -1.5 }, { 5, 1 }, { 7, 0 } } do
			local gesture = onLine(6, 0)
			local actions = TouchGesture.move(gesture, "one", to[1], to[2])
			check.equal(find(actions, "pull"), nil, `to {to[1]}, {to[2]}`)
			if to[2] ~= 0 then
				check.truthy(find(actions, "turn"), "turning from where it pressed")
				check.truthy(math.abs(find(actions, "turn").aim) > 0.1)
			end
			check.equal(find(TouchGesture.up(gesture, "one", to[1] - 5, to[2]), "shoot"), nil, "and never shoots")
		end
	end)

	test("off the aim line, or behind the cue ball, a move straight back aims as before", function()
		-- Behind: past the cue's butt, 10 back
		for _, at in { { 6, 0.6 }, { -12, 0 } } do
			local gesture = onLine(at[1], at[2])
			check.equal(find(TouchGesture.move(gesture, "one", at[1] - 3, at[2]), "pull"), nil)
			check.equal(find(TouchGesture.up(gesture, "one", at[1] - 6, at[2]), "shoot"), nil)
		end
	end)

	test("on the aim line, a tap is still a tap: on the 8 it calls the pocket and never shoots", function()
		local changes = {
			pocketAt = function(): number?
				return 2
			end,
		}
		local actions = TouchGesture.up(onLine(7, 0, changes), "one", 7.05, 0)
		check.equal(find(actions, "call").pocket, 2)
		check.equal(find(actions, "shoot"), nil)
	end)

	-- Accidental input (docs/MOBILE.md "Accidental input")
	test("a second finger on the aim line while one pulls changes nothing", function()
		local gesture = onLine(6, 0)
		TouchGesture.move(gesture, "one", 6 - CANCEL - FULL / 2, 0)
		check.equal(#TouchGesture.down(gesture, "two", 7, 0, context()), 0)
		check.equal(#TouchGesture.move(gesture, "two", 0, 0), 0)
		check.equal(#TouchGesture.up(gesture, "two", 0, 0), 0)
		check.near(find(TouchGesture.up(gesture, "one", 6 - CANCEL - FULL / 2, 0), "shoot").power, 0.5, 1e-9)
	end)

	test("Lock tapped mid-pull, or an ability starting, drops the pull: lifting fires nothing", function()
		local gesture = onLine(6, 0)
		TouchGesture.move(gesture, "one", 6 - CANCEL - FULL, 0)
		check.truthy(find(TouchGesture.cancel(gesture), "release"), "Lock")
		check.equal(#TouchGesture.up(gesture, "one", 6 - CANCEL - FULL, 0), 0)
		gesture = onLine(6, 0)
		TouchGesture.move(gesture, "one", 6 - CANCEL - FULL, 0)
		check.truthy(find(TouchGesture.keep(gesture, context({ targeting = true })), "release"), "an ability")
		check.equal(#TouchGesture.up(gesture, "one", 6 - CANCEL - FULL, 0), 0)
	end)

	test("a finger still deciding on the aim line is dropped when the turn ends, and never pulls after", function()
		local gesture = onLine(6, 0)
		check.truthy(find(TouchGesture.keep(gesture, context({ canShoot = false })), "release"))
		check.equal(#TouchGesture.move(gesture, "one", 6 - CANCEL - FULL, 0), 0)
		check.equal(#TouchGesture.up(gesture, "one", 6 - CANCEL - FULL, 0), 0)
	end)

	test("a tap picks the nearest point within a finger's reach, or nothing", function()
		local points = { { id = 4, x = 0, y = 0 }, { id = 9, x = 1, y = 0 }, { id = 2, x = 5, y = 5 } }
		check.equal(TouchGesture.nearest(points, 0.6, 0, 1), 9)
		check.equal(TouchGesture.nearest(points, 0.4, 0, 1), 4)
		check.equal(TouchGesture.nearest(points, 1, 0, 0), 9, "right on it")
		check.equal(TouchGesture.nearest(points, 3, 3, 1), nil)
	end)
end
