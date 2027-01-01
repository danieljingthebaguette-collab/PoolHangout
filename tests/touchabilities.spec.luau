--!strict
-- M26: every ability that takes a target or a place, by touch. Each path is driven with simulated fingers through
-- Shared/TouchGesture, the same gesture Client/TouchControls feeds, and ends in the payload ShotController sends:
--   the 5 launch items: tap (or drag and let go) → a "pick" → touchTarget → Remotes.UseItem:FireServer(slot, target)
--   the storyboard abilities: a "pick" → AbilityInput.click(touchPlace(x, y)) → ActivateAbility(slot) while selected,
--     then PlaceAbility({ x, y, turn }) while placing
-- The mouse path sends the same remote with the same payload from pickTarget or AbilityInput.click(x, y). ShotController
-- can't load in Lune, so its three target functions are modelled here, and a source check keeps each model true to it.
-- Finger reach (Config.Touch.FingerReach, 24 points round a touch) is the one deliberate difference: a fingertip just
-- off a ball or a pocket still means it, where the mouse needs Config.Items.PickRadius. Every payload a touch makes is
-- one the server's own check (Items.use, Items.place) answers exactly as it answers the mouse's.
local fs = require("@lune/fs")
local Config = require("../src/Shared/Config")
local Geometry = require("../src/Shared/Physics/Geometry")
local Items = require("../src/Shared/Items")
local Placement = require("../src/Shared/Placement")
local MomentMaths = require("../src/Client/MomentMaths")
local PhoneLayout = require("../src/Client/PhoneLayout")
local TouchGesture = require("../src/Shared/TouchGesture")
local TouchLayout = require("../src/Client/TouchLayout")
local Phone = require("./touchphone")

local T = Config.Table
local R = T.BallRadius
local POCKETS = Geometry.build(T).pockets

local function code(path: string): string
	return (string.gsub(fs.readFile(path), "\r\n", "\n"))
end
local SHOT = code("src/Client/ShotController.luau")
local INPUT = code("src/Client/AbilityInput.luau")
local CONTROLS = code("src/Client/TouchControls.luau")

-- Theme's plain numbers in one section (Theme needs Roblox to load)
local theme = string.gsub(fs.readFile("src/Shared/Theme.luau"), "\r\n", "\n")
local function section(name: string): { [string]: number }
	local _, from = string.find(theme, `\n\t{name} = \{\n`, 1, true)
	assert(from, `Theme.{name} not found`)
	local to = string.find(theme, "\n\t},", from, true)
	local numbers = {}
	for key, value in string.gmatch("\n" .. string.sub(theme, from, to), "\n\t\t(%a+) = ([%d%.]+),") do
		numbers[key] = tonumber(value)
	end
	return numbers
end

-- Points per stud in the top-down view on a phone, by TopDownView's framing (as phonelayout.spec's ballSize)
local function perStud(screen: any): (number, any)
	local ui, abilities, controls, phone = section("Ui"), section("Abilities"), section("Controls"), section("Phone")
	local buttonHeight = tonumber(string.match(theme, "\n\t\tButton = { Height = (%d+)")) :: number
	local layout = PhoneLayout.compute(screen, phone :: any, {
		padding = ui.Padding,
		cardWidth = ui.CardWidth,
		topBarGap = ui.TopBarGap,
		leaveClear = ui.LeaveClear,
		meterHeight = ui.MeterHeight,
		spinIcon = ui.SpinIcon,
		spinTag = ui.SpinTag,
		slotSize = abilities.SlotSize,
		hintHeight = controls.Height,
		touchHeight = ui.ButtonHeight,
		buttonHeight = buttonHeight,
	})
	local margin = Config.Camera.TopDownMargin
	-- The room kept over the top for the cards under the top bar (M30, Client/MomentSlot)
	local extra = MomentMaths.compute(Phone.momentInput({
		name = "",
		width = screen.width,
		height = screen.height + screen.insetBottom,
		touch = true,
		notch = 0,
		home = screen.insetBottom,
	}, screen.uiScale)).extraTop
	local across = (screen.width - 2 * layout.sideColumn) / (T.Length + 2 * margin)
	local up = (screen.height + screen.insetBottom - layout.topBand - extra - layout.bottomBand)
		/ (T.Width + 2 * margin)
	return math.min(across, up), layout
end
local SMALL = { width = 568, height = 320, insetBottom = 0, topInset = 58, uiScale = 1 }
local PER_STUD = perStud(SMALL)
-- TouchControls' reach: the mouse's own distance, or a fingertip's if that's more
local function reach(least: number): number
	return math.max(least, Config.Touch.FingerReach / PER_STUD)
end

-- A rack's worth of balls, none the last of its group
local function balls(): { { id: number, x: number, y: number } }
	return {
		{ id = 0, x = -4, y = 0 },
		{ id = 1, x = 2, y = 1 },
		{ id = 2, x = 3, y = -1.5 },
		{ id = 3, x = -2, y = 2.5 },
		{ id = 8, x = 4, y = 0 },
		{ id = 9, x = 1, y = -2 },
		{ id = 10, x = -1, y = -3 },
		{ id = 11, x = 5, y = 3 },
	}
end
local function pocketPoints(): { { id: number, x: number, y: number } }
	local list = {}
	for index, pocket in POCKETS do
		table.insert(list, { id = index, x = pocket.x, y = pocket.y })
	end
	return list
end

-- ShotController's mouse pickTarget: the first pocket within PocketPickRadius (pocketAt), a point on the felt, or the
-- nearest ball within PickRadius
local function mouseTarget(kind: string, x: number, y: number): any
	if kind == "pocket" then
		for index, pocket in POCKETS do
			if (x - pocket.x) ^ 2 + (y - pocket.y) ^ 2 <= (Config.Aim.PocketPickRadius * R) ^ 2 then
				return index
			end
		end
		return nil
	elseif kind == "spot" then
		return if math.abs(x) <= T.Length / 2 and math.abs(y) <= T.Width / 2 then { x = x, y = y } else nil
	end
	return TouchGesture.nearest(balls(), x, y, Config.Items.PickRadius * R)
end
-- ShotController's touchTarget
local function touchTarget(kind: string, x: number, y: number): any
	if kind == "ball" then
		return TouchGesture.nearest(balls(), x, y, reach(Config.Items.PickRadius * R))
	elseif kind == "pocket" then
		return TouchGesture.nearest(pocketPoints(), x, y, reach(Config.Aim.PocketPickRadius * R))
	end
	local sx, sy = TouchGesture.onFelt(x, y, T.Length / 2, T.Width / 2, reach(0))
	return if sx and sy then { x = sx, y = sy } else nil
end
-- ShotController's touchPlace: the point, or the nearest ball's centre for an ability that goes on a ball (Ratio)
local function touchPlace(wantsBall: boolean, x: number, y: number): (number, number)
	if wantsBall then
		local id = TouchGesture.nearest(balls(), x, y, reach(Config.Items.PickRadius * R))
		for _, ball in balls() do
			if ball.id == id then
				return ball.x, ball.y
			end
		end
	end
	return x, y
end

-- A finger going down at `from`, moving through `path` and lifting at its last point, while an ability waits
local SETTINGS: TouchGesture.Settings = {
	grab = 0.5,
	cueBack = 5,
	placeGrab = 0.66,
	deadZone = 0.2,
	tapSlop = 0.2,
	cancel = 0.5,
	full = 6,
}
local function context(targeting: boolean): TouchGesture.Context
	return {
		aim = 0,
		locked = false,
		cueX = -4,
		cueY = 0,
		canShoot = true,
		canPlace = false,
		holding = false,
		targeting = targeting,
		maxPower = 1,
	}
end
local function finger(path: { { number } }): { TouchGesture.Action }
	local gesture = TouchGesture.new(SETTINGS)
	local all: { TouchGesture.Action } = {}
	local id = {}
	for _, action in TouchGesture.down(gesture, id, path[1][1], path[1][2], context(true)) do
		table.insert(all, action)
	end
	for i = 2, #path - 1 do
		for _, action in TouchGesture.move(gesture, id, path[i][1], path[i][2]) do
			table.insert(all, action)
		end
	end
	local last = path[#path]
	for _, action in TouchGesture.up(gesture, id, last[1], last[2]) do
		table.insert(all, action)
	end
	return all
end
-- The one pick a finger made, or nil; anything but hovers and the pick is a failure
local function picked(actions: { TouchGesture.Action }): (number?, number?)
	local x, y = nil, nil
	for _, action in actions do
		if action.kind == "pick" then
			assert(x == nil, "two picks")
			x, y = (action :: any).x, (action :: any).y
		else
			assert(action.kind == "hover", `a {action.kind} while targeting`)
		end
	end
	return x, y
end

local function deepEqual(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

-- The server's answer to using `item` in slot 1 with `target`, by seat 1
local function serverUse(item: Items.Item, target: any): (any, string?)
	local state = Items.new(2)
	Items.give(state, 1, item)
	local used, checked, why = Items.use(state, 1, 1, target, balls() :: any, T, function()
		return 0
	end)
	return if used then checked else nil, why
end

return function(test, check)
	test("ShotController's touch targets are the ones modelled here", function()
		-- The same remote with the same arguments on both paths
		local _, uses = string.gsub(SHOT, "Remotes%.UseItem:FireServer%(picking%.slot, target%)", "")
		check.equal(uses, 2, "the mouse's and the touch's UseItem")
		check.truthy(
			string.find(SHOT, 'action.kind == "pick" and not abilities.click(touchPlace(action.x, action.y))', 1, true)
		)
		check.truthy(string.find(SHOT, "if abilities.click(x, y) then", 1, true), "the mouse's click")
		for _, line in
			{
				"return TouchGesture.nearest(shownBalls() :: any, x, y, touch.reach(Config.Items.PickRadius * radius))",
				"return TouchGesture.nearest(pockets, x, y, touch.reach(Config.Aim.PocketPickRadius * radius))",
				"TouchGesture.onFelt(x, y, size.Length / 2, size.Width / 2, touch.reach(0))",
				"local id = TouchGesture.nearest(balls :: any, x, y, touch.reach(Config.Items.PickRadius * radius))",
				"local reach = Config.Aim.PocketPickRadius * radius",
				"local best: number?, bestSq = nil, (Config.Items.PickRadius * radius) ^ 2",
			}
		do
			check.truthy(string.find(SHOT, line, 1, true), line)
		end
		check.truthy(string.find(CONTROLS, "return math.max(least, studs(Config.Touch.FingerReach))", 1, true))
		-- AbilityInput sends the same PlaceAbility whoever clicked: it never asks which input it was
		check.truthy(string.find(INPUT, "Remotes.PlaceAbility:FireServer({ x = x, y = y, turn = sent })", 1, true))
		check.truthy(string.find(INPUT, "Remotes.ActivateAbility:FireServer(slot)", 1, true))
		-- Every target kind is covered below
		local kinds = {}
		for _, kind in Items.TARGETS do
			kinds[kind] = (kinds[kind] or 0) + 1
		end
		check.truthy(
			kinds.ball and kinds.spot and kinds.pocket and kinds.cushion and kinds.free and kinds.area and kinds.mark
		)
	end)

	test("a tap, or a drag let go, while an ability waits is one pick where the finger lifts", function()
		local x, y = picked(finger({ { 1, 1 } }))
		check.equal(x, 1)
		check.equal(y, 1)
		x, y = picked(finger({ { 0, 0 }, { 1, 0.5 }, { 2, 1 }, { 3, -1 } }))
		check.equal(x, 3, "the preview follows the finger, and lifting places")
		check.equal(y, -1)
		-- A turn that ends under the finger, or Cancel, drops it with nothing picked
		local gesture = TouchGesture.new(SETTINGS)
		local id = {}
		TouchGesture.down(gesture, id, 1, 1, context(true))
		local kept = TouchGesture.keep(gesture, context(false))
		check.equal(#kept, 1)
		check.equal(kept[1].kind, "release")
		check.equal(#TouchGesture.up(gesture, id, 1, 1), 0, "its lift does nothing")
		-- A second finger is ignored while the first is down
		gesture = TouchGesture.new(SETTINGS)
		TouchGesture.down(gesture, id, 1, 1, context(true))
		check.equal(#TouchGesture.down(gesture, {}, 2, 2, context(true)), 0)
		-- And the phone taking the touch away (a system swipe) picks nothing
		local cancelled = TouchGesture.up(gesture, id, 1, 1, true)
		check.equal(#cancelled, 1)
		check.equal(cancelled[1].kind, "release")
	end)

	test("Freeze: on the ball the mouse picks, the same id; a fingertip just off it still means it", function()
		for _, ball in balls() do
			local x, y = picked(finger({ { ball.x + 0.1 * R, ball.y } }))
			local touch, mouse =
				touchTarget("ball", x :: number, y :: number), mouseTarget("ball", ball.x + 0.1 * R, ball.y)
			check.equal(touch, mouse, `ball {ball.id}`)
			local a, whyA = serverUse("freeze", touch)
			local b, whyB = serverUse("freeze", mouse)
			check.truthy(deepEqual(a, b) and whyA == whyB, `ball {ball.id}: the server answers both alike`)
		end
		-- Just past the mouse's PickRadius, within a fingertip
		local off = Config.Items.PickRadius * R + 0.5 * (reach(0) - Config.Items.PickRadius * R)
		check.truthy(reach(0) > Config.Items.PickRadius * R, "a fingertip reaches further than the mouse here")
		check.equal(mouseTarget("ball", 2 + off, 1), nil)
		check.equal(touchTarget("ball", 2 + off, 1), 1)
		check.equal(serverUse("freeze", touchTarget("ball", 2 + off, 1)), 1)
		-- The cue ball and the 8 go to the server, which says why not, as for the mouse
		local _, why = serverUse("freeze", touchTarget("ball", -4, 0))
		check.equal(why, "Can't freeze the cue ball")
		_, why = serverUse("freeze", touchTarget("ball", 4, 0))
		check.equal(why, "Can't freeze the 8")
	end)

	test("Oil Slick: on the felt the same spot; just over the edge, the felt beside it", function()
		for _, spot in { { 0, 0 }, { 3.2, -2.1 }, { -7.9, 3.9 } } do
			local x, y = picked(finger({ spot }))
			local touch, mouse = touchTarget("spot", x :: number, y :: number), mouseTarget("spot", spot[1], spot[2])
			check.truthy(deepEqual(touch, mouse), `{spot[1]}, {spot[2]}`)
			check.truthy(deepEqual(serverUse("oilSlick", touch), serverUse("oilSlick", mouse)))
		end
		-- Half a fingertip over the long cushion: the mouse has nothing, the finger the felt's edge, which the server takes
		local over = T.Width / 2 + reach(0) / 2
		check.equal(mouseTarget("spot", 1, over), nil)
		local touch = touchTarget("spot", 1, over)
		check.truthy(deepEqual(touch, { x = 1, y = T.Width / 2 }))
		check.truthy(deepEqual(serverUse("oilSlick", touch), { x = 1, y = T.Width / 2 }))
		check.equal(touchTarget("spot", 1, T.Width / 2 + 2 * reach(0)), nil, "past a fingertip: nothing")
	end)

	test("Pocket Block: on each pocket the same index as the mouse; the nearest within a fingertip", function()
		for index, pocket in POCKETS do
			local x, y = picked(finger({ { pocket.x, pocket.y } }))
			local touch = touchTarget("pocket", x :: number, y :: number)
			check.equal(touch, index)
			check.equal(mouseTarget("pocket", pocket.x, pocket.y), index)
			check.equal(serverUse("pocketBlock", touch), index)
		end
		-- A fingertip along the rail from a side pocket, past the mouse's reach, still blocks it
		local middles = 0
		for index, pocket in POCKETS do
			if math.abs(pocket.x) < 1 then
				middles += 1
				local off = (reach(Config.Aim.PocketPickRadius * R) + Config.Aim.PocketPickRadius * R) / 2
				local near = touchTarget("pocket", pocket.x + off, pocket.y)
				check.equal(near, index)
			end
		end
		check.equal(middles, 2, "both side pockets")
	end)

	test(
		"Spring Pad, Barriers, Vortex and Freeze Space: PlaceAbility gets the finger's point, as the mouse's",
		function()
			for _, spot in { { 0, 0 }, { 6, 3.5 }, { -5, -3.9 }, { 7.5, 0 } } do
				local x, y = picked(finger({ { spot[1] - 1, spot[2] }, spot }))
				local tx, ty = touchPlace(false, x :: number, y :: number)
				check.equal(tx, spot[1])
				check.equal(ty, spot[2])
				-- The same payload, so the server's snap and checks are the mouse's
				local padTouch, padMouse = Placement.cushion(T, tx, ty), Placement.cushion(T, spot[1], spot[2])
				check.truthy(deepEqual(padTouch, padMouse), "Spring Pad")
				for turn = 0, Config.Abilities.Barrier.Turns - 1 do
					check.truthy(
						deepEqual(
							Placement.barrier(T, tx, ty, turn, balls()),
							Placement.barrier(T, spot[1], spot[2], turn, balls())
						),
						`Barrier at turn {turn}`
					)
				end
				for _, area in { Config.Abilities.Vortex, Config.Abilities.FreezeSpace } do
					local clear = (area :: any).PocketClearance or 0
					check.truthy(
						deepEqual(
							Placement.area(T, tx, ty, area.Radius, clear),
							Placement.area(T, spot[1], spot[2], area.Radius, clear)
						),
						"Vortex and Freeze Space"
					)
				end
			end
			-- A Barrier's Turn button steps the same turn as R or the wheel, round all of Barrier.Turns
			check.truthy(
				string.find(
					INPUT,
					"turnStep = function()\n\t\t\tif input.turns() then\n\t\t\t\tturn = (turn + 1) % Config.Abilities.Barrier.Turns",
					1,
					true
				)
			)
			check.truthy(
				string.find(
					INPUT,
					"turn = (turn + 1) % Config.Abilities.Barrier.Turns\n\t\t\tend\n\t\tend)\n\t)",
					1,
					true
				),
				"R"
			)
			check.truthy(string.find(SHOT, "turn = abilities.turnStep,", 1, true))
		end
	)

	test("Ratio: the marked ball is the mouse's, and a fingertip off it still marks it", function()
		for _, ball in balls() do
			local x, y = picked(finger({ { ball.x + 0.5 * R, ball.y - 0.5 * R } }))
			local tx, ty = touchPlace(true, x :: number, y :: number)
			local touchMark, touchWhy = Items.markSpot(balls() :: any, T, { x = tx, y = ty, turn = 0.5 })
			local mouseMark, mouseWhy =
				Items.markSpot(balls() :: any, T, { x = ball.x + 0.5 * R, y = ball.y - 0.5 * R, turn = 0.5 })
			check.truthy(deepEqual(touchMark, mouseMark) and touchWhy == mouseWhy, `ball {ball.id}`)
		end
		local off = (reach(Config.Abilities.Ratio.PickRadius * R) + Config.Abilities.Ratio.PickRadius * R) / 2
		local tx, ty = touchPlace(true, 2 + off, 1)
		check.equal(tx, 2)
		check.equal(ty, 1)
		local mark = Items.markSpot(balls() :: any, T, { x = tx, y = ty, turn = 0.5 })
		check.equal(mark and mark.id, 1)
		check.equal(Items.markSpot(balls() :: any, T, { x = 2 + off, y = 1, turn = 0.5 }), nil, "the mouse there: none")
	end)

	test("selecting, backing out and cancelling by touch", function()
		-- While selected, any tap on the table activates, as the mouse's click; Cancel shows and puts it back
		check.truthy(
			string.find(INPUT, 'if state == "selected" then\n\t\t\t\tRemotes.ActivateAbility:FireServer(slot)', 1, true)
		)
		check.truthy(string.find(INPUT, 'return state == "selected" or state == "placing"', 1, true), "canCancel")
		-- While the server answers or the use bar fills, a tap is taken and does nothing
		check.truthy(string.find(INPUT, 'return state ~= "idle"\n\t\tend,\n\t\tcancel', 1, true))
		-- The Cancel button backs out of placing with CancelAbility (the mouse's right-click), or drops a launch item's
		-- pick (the mouse's same key again), which has nothing on the server to cancel
		check.truthy(
			string.find(
				SHOT,
				"back = function()\n\t\t\tif not abilities.cancel() then\n\t\t\t\tpicking, refusal = nil, nil",
				1,
				true
			)
		)
		check.truthy(
			string.find(INPUT, 'elseif state == "placing" then\n\t\t\t\tRemotes.CancelAbility:FireServer()', 1, true)
		)
		-- Cancel shows while there's something to back out of, Turn only for a Barrier, Lock gives way to them
		check.truthy(string.find(SHOT, "picking ~= nil or abilities.canCancel(),\n\t\t\tabilities.turns()", 1, true))
		local shown = TouchLayout.shown(true, true, true, true)
		check.truthy(shown.cancel and shown.turn and not shown.lock)
		shown = TouchLayout.shown(true, true, false, false)
		check.truthy(not shown.cancel and not shown.turn and not shown.lock, "the use bar filling: no Cancel yet")
		-- A turn starting, or leaving the view, backs out on the server too
		check.truthy(
			string.find(
				INPUT,
				'reset = function()\n\t\t\tif state == "placing" then\n\t\t\t\tRemotes.CancelAbility:FireServer()',
				1,
				true
			)
		)
		check.truthy(
			string.find(
				SHOT,
				"-- By touch, a finger still down from before does nothing in the new turn\n\t\t\ttouch.cancel()",
				1,
				true
			)
		)
	end)

	test("a tap on the HUD never reaches the table", function()
		-- Buttons (the ability squares, Cancel, Turn, Lock, View, Leave) mark the touch processed, and a processed
		-- touch is dropped; so is one on a card still springing open
		check.truthy(string.find(CONTROLS, "if gameProcessed or not Device.isTouch() then\n\t\t\t\treturn", 1, true))
		check.truthy(
			string.find(CONTROLS, "if TouchLayout.covered(input.Position.X, input.Position.Y, cardsOnScreen()", 1, true)
		)
		check.truthy(string.find(code("src/Client/ItemSlots.luau"), 'Instance.new("TextButton")', 1, true))
		for _, path in
			{
				"src/Client/ShotClock.luau",
				"src/Client/Tray.luau",
				"src/Client/TopBar.luau",
				"src/Client/PowerMeter.luau",
			}
		do
			check.truthy(string.find(code(path), ".Active = true", 1, true), path)
		end
		-- The hints along the bottom aren't buttons, so a tap on them reaches the table. The view keeps TopDownMargin of
		-- rail round the felt above them: a tap there must be out of a fingertip's reach of every target
		for _, screen in
			{
				SMALL,
				{ width = 812 - 88, height = 375 - 21, insetBottom = 21, topInset = 58, uiScale = 1 },
				{ width = 667, height = 375, insetBottom = 0, topInset = 58, uiScale = 1.25 },
			}
		do
			local points = perStud(screen)
			local fingertip = Config.Touch.FingerReach / points
			local band = T.Width / 2 + Config.Camera.TopDownMargin -- the hints' top edge, in table studs
			local where = `{screen.width}x{screen.height}`
			check.truthy(
				band - T.Width / 2 > fingertip,
				`{where}: the felt's edge {(band - T.Width / 2) * points} pt off`
			)
			check.truthy(band - (T.Width / 2 - R) > math.max(fingertip, Config.Items.PickRadius * R), `{where}: balls`)
			for index, pocket in POCKETS do
				local gap = band - math.abs(pocket.y)
				local least = math.max(fingertip, Config.Aim.PocketPickRadius * R)
				check.truthy(gap > least, `{where}: pocket {index} {gap * points} pt off, reach {least * points}`)
			end
		end
	end)
end
