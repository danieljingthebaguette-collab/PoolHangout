--!strict
-- Whether Power Shot's 150% pull fits on the screen in the top-down view (BUILD_PLAN Phase 5), for the worst shot: the
-- cue ball against a long rail, shooting straight across, so the pull runs down (or up) the screen's short side. On
-- phones it uses the phone HUD's real layout (Client/PhoneLayout), so it follows any change to that or to Theme.
-- `lune run tests/run touchpull` checks the claims in docs/MOBILE.md; set PRINT for the numbers.
local fs = require("@lune/fs")
local PhoneLayout = require("../src/Client/PhoneLayout")
local TouchDevice = require("../src/Client/TouchDevice")
local Config = require("../src/Shared/Config")

local PRINT = false

-- Lune can't load Theme (it has Roblox colors), so its plain numbers are read from its source
local source = string.gsub(fs.readFile("src/Shared/Theme.luau"), "\r\n", "\n")
local function section(name: string): { [string]: number }
	local _, from = string.find(source, `\n\t{name} = \{\n`, 1, true)
	assert(from, `Theme.{name} not found`)
	local to = string.find(source, "\n\t},", from, true)
	local numbers = {}
	for key, value in string.gmatch("\n" .. string.sub(source, from, to), "\n\t\t(%a+) = ([%d%.]+),") do
		numbers[key] = tonumber(value)
	end
	return setmetatable(numbers, {
		__index = function(_, key)
			error(`Theme.{name}.{key} not found`)
		end,
	}) :: any
end
local ui, abilities, controls, phoneLook = section("Ui"), section("Abilities"), section("Controls"), section("Phone")
local PAD = ui.Padding
local SLOTS = abilities.BottomMargin + abilities.SlotSize + abilities.BarGap + abilities.BarBoxHeight

-- Client/PhoneHud's SIZES
local SIZES: PhoneLayout.Sizes = {
	padding = PAD,
	cardWidth = ui.CardWidth,
	cardHeight = ui.CardHeight,
	topBarGap = ui.TopBarGap,
	leaveWidth = ui.LeaveButtonWidth,
	leaveClear = ui.LeaveClear,
	meterHeight = ui.MeterHeight,
	spinIcon = ui.SpinIcon,
	spinTag = ui.SpinTag,
	slotSize = abilities.SlotSize,
	slotStack = SLOTS,
	barWidth = abilities.BarWidth,
	buttonHeight = tonumber((string.match(source, "\n\t\tButton = { Height = (%d+)"))) :: number,
}

type Screen = { name: string, width: number, height: number, touch: boolean, notch: number, home: number }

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
}

-- Client/TopDownView's framing and reserves, at the UI scale setting `setting`. `cancelReach` is Config.Touch's.
local function measure(screen: Screen, setting: number, cancelReach: number): Fit
	local width, height = screen.width, screen.height
	local phone: PhoneLayout.Layout? = nil
	if TouchDevice.isPhone(screen.touch, width, height, Config.Touch.PhoneShortSide) then
		phone = PhoneLayout.compute({
			width = width - 2 * screen.notch,
			height = height - screen.home,
			insetBottom = screen.home,
			topInset = 58,
			uiScale = setting,
		}, phoneLook :: any, SIZES)
	end
	local s = if phone then phone.uiScale else setting
	-- TopBar.height, Hints.bottomBand and ItemSlots.reserve
	local cards = (PAD + ui.CardHeight * (if phone then phone.topBar else 1)) * s
	local rows = (ui.HintRows * controls.Height + (ui.HintRows - 1) * controls.Gap) * (if phone then phone.hints else 1)
	local hints = (math.max(ui.ButtonHeight, rows) + 2 * PAD) * s
	local slots = if phone then phone.bottomBand else SLOTS * height / 1080 * s + PAD

	local left = (ui.MeterReserve + (if screen.touch then ui.LockButtonWidth + PAD else 0)) * s + screen.notch
	local right = ui.TrayReserve * s + screen.notch
	local top, bottom = cards + PAD * s, math.max(hints, slots)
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
	return {
		perStud = perStud,
		full = pull,
		cancel = cancel,
		-- Locked: from just under the cards to the bottom edge, and from just above the ability squares to the top edge
		up = height - screen.home - cards - pull,
		down = height - slots - pull,
		table = Config.Table.Width * perStud / height,
		unlocked = math.clamp((room - cancel) / full, 0, Config.Items.PowerShotMax),
	}
end

local SCREENS: { Screen } = {
	{ name = "PC 1920 x 1080", width = 1920, height = 1080, touch = false, notch = 0, home = 0 },
	{ name = "Phone 667 x 375 (iPhone SE)", width = 667, height = 375, touch = true, notch = 0, home = 0 },
	{ name = "Phone 800 x 360 (2400 x 1080)", width = 800, height = 360, touch = true, notch = 44, home = 21 },
	{ name = "Phone 844 x 390 (iPhone 14)", width = 844, height = 390, touch = true, notch = 47, home = 21 },
	{ name = "Phone 932 x 430 (iPhone Pro Max)", width = 932, height = 430, touch = true, notch = 59, home = 21 },
	{ name = "Tablet 1024 x 768", width = 1024, height = 768, touch = true, notch = 0, home = 0 },
}

return function(test, check)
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
