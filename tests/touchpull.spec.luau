--!strict
-- Whether Power Shot's 150% pull fits on the screen in the top-down view (BUILD_PLAN Phase 5), for the worst shot: the
-- cue ball against a long rail, shooting straight across, so the pull runs down (or up) the screen's short side. On
-- phones it uses the phone HUD's real layout (Client/PhoneLayout), so it follows any change to that or to Theme.
-- `lune run tests/run touchpull` checks the claims in docs/MOBILE.md; set PRINT for the numbers.
local TouchDevice = require("../src/Client/TouchDevice")
local Config = require("../src/Shared/Config")
local TouchGesture = require("../src/Shared/TouchGesture")
local MomentMaths = require("../src/Client/MomentMaths")
local Phone = require("./touchphone")

local PRINT = false

local ui, abilities, controls = Phone.ui, Phone.abilities, Phone.controls
local PAD = ui.Padding
local SLOTS = abilities.BottomMargin + abilities.SlotSize + abilities.BarGap + abilities.BarBoxHeight

-- Pixels: a stud, the whole pull, the cancel zone, and the room to spare for the pull up and down the screen; the
-- share of the height the felt takes; and `unlocked`, the most power without locking the aim
type Fit = {
	perStud: number,
	full: number,
	cancel: number,
	up: number,
	down: number,
	table: number,
	unlocked: number,
	-- Studs down the screen from the table's middle: the top and bottom of where a finger can go, and the top of the
	-- ability squares (on a phone, the hints), and the screen's own top
	topEdge: number,
	bottomEdge: number,
	belowEdge: number,
	screenTop: number,
	-- Studs across the screen from the table's middle: the safe area's left and right edges, where a finger can go, and
	-- the framed table's ends (the felt and TopDownMargin of rail)
	leftEdge: number,
	rightEdge: number,
	tableEnd: number,
	-- The finger's sizes in studs, as Client/TouchControls works them out
	settings: TouchGesture.Settings,
}

-- Client/TopDownView's framing and reserves, at the UI scale setting `setting`. `cancelReach` is Config.Touch's.
local function measure(screen: Phone.Screen, setting: number, cancelReach: number): Fit
	local width, height = screen.width, screen.height
	local touch = screen.touch
	local left, right, cards, top, below, bottom
	if TouchDevice.isPhone(touch, width, height, Config.Touch.PhoneShortSide) then
		local phone = Phone.layout(screen, setting)
		left, right = phone.sideColumn + screen.notch, phone.sideColumn + screen.notch
		cards, top = phone.topBand, phone.topBand
		below, bottom = phone.bottomBand, phone.bottomBand
	else
		-- TopBar.height, Hints.bottomBand and ItemSlots.reserve; a touch tablet never draws under 1 (PhoneHud)
		local s = if touch then math.max(setting, 1) else setting
		left = (ui.MeterReserve + (if touch then ui.LockButtonWidth + PAD else 0)) * s
		right = ui.TrayReserve * s
		cards = (PAD + ui.CardHeight) * s
		top = cards + PAD * s
		below = SLOTS * height / 1080 * s + PAD
		local rows = ui.HintRows * controls.Height + (ui.HintRows - 1) * controls.Gap
		bottom = math.max((math.max(ui.ButtonHeight, rows) + 2 * PAD) * s, below)
	end
	-- The room kept over the top for the cards under the top bar (M30, Client/MomentSlot)
	top += MomentMaths.compute(Phone.momentInput(screen, setting)).extraTop
	local tanHeight = math.tan(math.rad(Config.Camera.TopDownFieldOfView / 2))
	local tanWidth = tanHeight * width / height
	local margin = Config.Camera.TopDownMargin
	local above = math.max(
		(Config.Table.Length / 2 + margin) / (tanWidth * (1 - (left + right) / width)),
		(Config.Table.Width / 2 + margin) / (tanHeight * (1 - (top + bottom) / height))
	)
	local perStud = height / (2 * above * tanHeight)
	local radius = Config.Table.BallRadius
	local cancel = Config.Shot.CancelRadius * radius * perStud
	if screen.touch then
		cancel = math.max(cancel, cancelReach, Config.Touch.TapSlop)
	end
	local full = Config.Shot.FullPullDistance * perStud
	local pull = cancel + full * Config.Items.PowerShotMax
	-- From the table's middle down to where a finger can still go, above the home bar: the table is centred between
	-- the reserves. Unlocked, a touch pulls from `grab` ahead of the cue ball at most.
	local toBottom = bottom + (height - top - bottom) / 2 - screen.home
	local grab = math.max(Config.Aim.GrabRadius * radius * perStud, Config.Touch.FingerReach)
	local room = toBottom - (Config.Table.Width / 2 - radius) * perStud + grab
	local middle = top + (height - top - bottom) / 2
	local across = left + (width - left - right) / 2
	local slop = Config.Touch.TapSlop / perStud
	return {
		perStud = perStud,
		full = pull,
		cancel = cancel,
		-- Locked: from just under the cards to the bottom edge, and from just above the ability squares (on a phone, the
		-- hints) to the top edge
		up = height - screen.home - cards - pull,
		down = height - below - pull,
		table = Config.Table.Width * perStud / height,
		unlocked = math.clamp((room - cancel) / full, 0, Config.Items.PowerShotMax),
		topEdge = (cards - middle) / perStud,
		bottomEdge = (height - screen.home - middle) / perStud,
		belowEdge = (height - below - middle) / perStud,
		screenTop = -middle / perStud,
		leftEdge = (screen.notch - across) / perStud,
		rightEdge = (width - screen.notch - across) / perStud,
		tableEnd = Config.Table.Length / 2 + margin,
		settings = {
			grab = grab / perStud,
			cueBack = 10,
			placeGrab = math.max(Config.Aim.PlaceGrabRadius * radius, Config.Touch.FingerReach / perStud),
			deadZone = Config.Aim.DragDeadZone * radius,
			tapSlop = slop,
			cancel = cancel / perStud,
			full = Config.Shot.FullPullDistance,
			line = Config.Touch.LineReach / perStud,
			lineTurn = math.rad(Config.Touch.LineAngle),
		},
	}
end

local SCREENS: { Phone.Screen } = {
	{ name = "PC 1920 x 1080", width = 1920, height = 1080, touch = false, notch = 0, home = 0 },
	{ name = "Tablet 1024 x 768", width = 1024, height = 768, touch = true, notch = 0, home = 0 },
	{ name = "Tablet 1280 x 720", width = 1280, height = 720, touch = true, notch = 0, home = 0 },
	{ name = "Tablet 1366 x 1024", width = 1366, height = 1024, touch = true, notch = 0, home = 20 },
}
table.move(Phone.PHONES, 1, #Phone.PHONES, #SCREENS + 1, SCREENS)

-- The worst shot by touch: the cue ball against the near long rail, shooting straight across the screen, `up` or down
-- it. The finger presses at `from` and drags straight back to `to` (studs down the screen from the table's middle) in
-- small steps, then lifts. The power it shoots with, or 0 when it never shoots.
local function shoot(fit: Fit, up: boolean, locked: boolean, max: number, from: number, to: number): number
	local rail = Config.Table.Width / 2 - Config.Table.BallRadius
	local gesture = TouchGesture.new(fit.settings)
	local context: TouchGesture.Context = {
		aim = if up then -math.pi / 2 else math.pi / 2,
		locked = locked,
		cueX = 0,
		cueY = if up then rail else -rail,
		canShoot = true,
		canPlace = false,
		holding = false,
		targeting = false,
		maxPower = max,
	}
	TouchGesture.down(gesture, "finger", 0, from, context)
	local steps = 40
	for step = 1, steps - 1 do
		TouchGesture.move(gesture, "finger", 0, from + (to - from) * step / steps)
	end
	for _, action in TouchGesture.up(gesture, "finger", 0, to) do
		if action.kind == "shoot" then
			return (action :: any).power
		end
	end
	return 0
end

-- The same along the table: the cue ball against a short rail, shooting straight along the length, `right` or left
-- across the screen; the finger presses at `from` and drags to `to` (studs across the screen from the table's middle)
local function shootAlong(fit: Fit, right: boolean, locked: boolean, max: number, from: number, to: number): number
	local rail = Config.Table.Length / 2 - Config.Table.BallRadius
	local gesture = TouchGesture.new(fit.settings)
	local context: TouchGesture.Context = {
		aim = if right then 0 else math.pi,
		locked = locked,
		cueX = if right then -rail else rail,
		cueY = 0,
		canShoot = true,
		canPlace = false,
		holding = false,
		targeting = false,
		maxPower = max,
	}
	TouchGesture.down(gesture, "finger", from, 0, context)
	local steps = 40
	for step = 1, steps - 1 do
		TouchGesture.move(gesture, "finger", from + (to - from) * step / steps, 0)
	end
	for _, action in TouchGesture.up(gesture, "finger", to, 0) do
		if action.kind == "shoot" then
			return (action :: any).power
		end
	end
	return 0
end

return function(test, check)
	-- Every touch screen, at every UI scale: full power and Power Shot's 150%, the aim locked and not
	for _, screen in SCREENS do
		if not screen.touch then
			continue
		end
		for _, setting in { 0.8, 1, 1.25 } do
			local fit = measure(screen, setting, Config.Touch.CancelReach)
			local edge = 1 / fit.perStud -- a pixel in
			for _, max in { 1, Config.Items.PowerShotMax } do
				for _, locked in { true, false } do
					local how = `{if locked then "locked" else "unlocked, from the aim line"}, {max * 100}%`
					test(`near rail, shooting up the screen, {how}: {screen.name} at {setting}`, function()
						local power = shoot(fit, true, locked, max, fit.topEdge + edge, fit.bottomEdge - edge)
						check.equal(power, max)
					end)
					test(`near rail, shooting down the screen, {how}: {screen.name} at {setting}`, function()
						local power = shoot(fit, false, locked, max, fit.belowEdge - edge, fit.screenTop + edge)
						check.equal(power, max)
					end)
					-- M29: the short rails, pulling across the screen. The press is on the table's far end (on the aim
					-- line near the far rail when unlocked), never on the columns' buttons, and the drag runs to the
					-- safe area's edge
					test(`near a short rail, shooting right, {how}: {screen.name} at {setting}`, function()
						local power = shootAlong(fit, true, locked, max, fit.tableEnd - edge, fit.leftEdge + edge)
						check.equal(power, max)
					end)
					test(`near a short rail, shooting left, {how}: {screen.name} at {setting}`, function()
						local power = shootAlong(fit, false, locked, max, -fit.tableEnd + edge, fit.rightEdge - edge)
						check.equal(power, max)
					end)
				end
			end
		end
	end

	for _, screen in SCREENS do
		for _, setting in { 0.8, 1, 1.25 } do
			if PRINT then
				for _, reach in { 0, Config.Touch.CancelReach } do
					local fit = measure(screen, setting, reach)
					print(
						string.format(
							"%-33s %3.0f%% floor %2d | %4.1f px/stud, felt %2.0f%% | cancel %4.1f | 150%% %3.0f px | spare up %3.0f down %3.0f | unlocked %3.0f%%",
							screen.name,
							setting * 100,
							reach,
							fit.perStud,
							fit.table * 100,
							fit.cancel,
							fit.full,
							fit.up,
							fit.down,
							fit.unlocked * 100
						)
					)
				end
			end
			test(`with the aim locked a 150% pull fits: {screen.name} at {setting}`, function()
				local fit = measure(screen, setting, Config.Touch.CancelReach)
				check.truthy(fit.up > 0, `shooting up the screen: {fit.up}`)
				check.truthy(fit.down > 0, `shooting down the screen: {fit.down}`)
			end)
			if screen.touch then
				test(`a tap's wobble never leaves the cancel zone: {screen.name} at {setting}`, function()
					check.truthy(measure(screen, setting, Config.Touch.CancelReach).cancel > Config.Touch.TapSlop)
				end)
			end
		end
	end
	test("the touch cancel zone changes nothing on PC", function()
		local pc = SCREENS[1]
		check.equal(measure(pc, 1, 0).full, measure(pc, 1, Config.Touch.CancelReach).full)
	end)
end
