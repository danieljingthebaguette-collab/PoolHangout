--!strict
-- For the touch specs: the phone HUD's real layout (Client/PhoneLayout) with Theme's sizes, as Client/PhoneHud feeds it.
-- Lune can't load Theme (it has Roblox colors), so its plain numbers are read from its source.
local fs = require("@lune/fs")
local PhoneLayout = require("../src/Client/PhoneLayout")

export type Screen = { name: string, width: number, height: number, touch: boolean, notch: number, home: number }

local source = string.gsub(fs.readFile("src/Shared/Theme.luau"), "\r\n", "\n")

-- The plain numbers straight inside one of Theme's sections; a missing one is an error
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

local Phone = { TOP_BAR = 58 }
Phone.section = section
Phone.ui, Phone.abilities, Phone.controls, Phone.look =
	section("Ui"), section("Abilities"), section("Controls"), section("Phone")
local ui = Phone.ui

local SIZES: PhoneLayout.Sizes = {
	padding = ui.Padding,
	cardWidth = ui.CardWidth,
	topBarGap = ui.TopBarGap,
	leaveClear = ui.LeaveClear,
	meterHeight = ui.MeterHeight,
	spinIcon = ui.SpinIcon,
	spinTag = ui.SpinTag,
	slotSize = Phone.abilities.SlotSize,
	hintHeight = Phone.controls.Height,
	touchHeight = ui.ButtonHeight,
	buttonHeight = tonumber((string.match(source, "\n\t\tButton = { Height = (%d+)"))) :: number,
}

-- The layout on `screen`, its notch kept clear at both sides, at the UI scale setting `setting`
function Phone.layout(screen: Screen, setting: number): PhoneLayout.Layout
	return PhoneLayout.compute({
		width = screen.width - 2 * screen.notch,
		height = screen.height - screen.home,
		insetBottom = screen.home,
		topInset = Phone.TOP_BAR,
		uiScale = setting,
	}, Phone.look :: any, SIZES)
end

-- In points, held sideways
Phone.PHONES = {
	{ name = "Phone 568 x 320 (iPhone 5, the smallest)", width = 568, height = 320, touch = true, notch = 0, home = 0 },
	{ name = "Phone 667 x 375 (iPhone SE)", width = 667, height = 375, touch = true, notch = 0, home = 0 },
	{ name = "Phone 812 x 375 (iPhone X)", width = 812, height = 375, touch = true, notch = 44, home = 21 },
	{ name = "Phone 800 x 360 (2400 x 1080)", width = 800, height = 360, touch = true, notch = 44, home = 21 },
	{ name = "Phone 844 x 390 (iPhone 14)", width = 844, height = 390, touch = true, notch = 47, home = 21 },
	{ name = "Phone 932 x 430 (iPhone Pro Max)", width = 932, height = 430, touch = true, notch = 59, home = 21 },
} :: { Screen }

-- For the M30 specs (bannerclear, touchpull): where Client/MomentSlot puts the cards under the top bar.
local Config = require("../src/Shared/Config")
local MomentMaths = require("../src/Client/MomentMaths")
local TouchDevice = require("../src/Client/TouchDevice")
local PAD = Phone.ui.Padding
local big, card = section("BigMoment"), section("AbilityCard")
local abilities, controls, phoneLook = Phone.abilities, Phone.controls, Phone.look
local SLOTS = abilities.BottomMargin + abilities.SlotSize + abilities.BarGap + abilities.BarBoxHeight
local LIST = assert(tonumber(string.match(source, "PlayerListClearance = (%d+)")), "PlayerListClearance")

-- MomentSlot.get's input on `screen` at the UI scale setting `setting`, with Roblox's player list shown on a PC
function Phone.momentInput(screen: Phone.Screen, setting: number): MomentMaths.Input
	local width, height = screen.width, screen.height
	local isPhone = TouchDevice.isPhone(screen.touch, width, height, Config.Touch.PhoneShortSide)
	local left, right, top, bottom, s, moments, barHalf, barTop, under, besideRight
	-- The top bar's cards (their glow left out), the clock between them and Leave, as drawn, for bannerclear
	local hud: { [string]: { x: number, y: number, w: number, h: number } } = {}
	if isPhone then
		local phone = Phone.layout(screen, setting)
		s, moments = phone.uiScale, phone.moments
		left, right = phone.sideColumn + screen.notch, phone.sideColumn + screen.notch
		-- TopBar.height() is topBand / uiScale - Padding; MomentSlot.reserves adds the padding and the scale back
		local barHeight = phone.topBand / phone.uiScale - PAD
		top = (barHeight + PAD) * s
		bottom = phone.bottomBand
		under = barHeight * s + PAD
		local scale = s * phone.topBar
		barHalf = ui.TopBarGap / 2 * scale + (phone.cardWidth + ui.TurnHalo) * scale
		barTop = phoneLook.EdgePad
		besideRight = width - (phone.sideColumn + screen.notch)
		local cardHeight = phoneLook.CardHeight * scale
		hud.cards = { x = width / 2 - barHalf, y = barTop, w = 2 * barHalf, h = cardHeight }
		local clock = (ui.TopBarGap - 2 * ui.ClockPlateGap) * scale
		hud.clock = { x = width / 2 - clock / 2, y = barTop, w = clock, h = cardHeight }
		-- On a phone Leave heads the right column, over the ability squares
		hud.leave = { x = besideRight, y = 0, w = phone.sideColumn, h = phone.slotsTop }
	else
		-- A touch tablet never draws under 1 (PhoneHud); a PC takes the whole setting
		s, moments = if screen.touch then math.max(setting, 1) else setting, 1
		left = (ui.MeterReserve + (if screen.touch then ui.LockButtonWidth + PAD else 0)) * s
		right = ui.TrayReserve * s
		top = (PAD + ui.CardHeight + PAD) * s
		local below = SLOTS * height / 1080 * s + PAD
		local rows = ui.HintRows * controls.Height + (ui.HintRows - 1) * controls.Gap
		bottom = math.max((math.max(ui.ButtonHeight, rows) + 2 * PAD) * s, below) + screen.home
		under = (PAD + ui.CardHeight) * s + PAD
		local gapHalf = ui.TopBarGap / 2 * s
		local room = (width / 2 - gapHalf - PAD) / s - ui.LeaveButtonWidth - ui.LeaveClear
		barHalf = gapHalf + (math.max(math.floor(math.min(ui.CardWidth, room)), 1) + ui.TurnHalo) * s
		barTop = PAD
		besideRight = width - math.max(PAD + ui.LeaveButtonWidth * s + ui.LeaveClear, if screen.touch then 0 else LIST)
		hud.cards = { x = width / 2 - barHalf, y = PAD, w = 2 * barHalf, h = ui.CardHeight * s }
		local clock = (ui.TopBarGap - 2 * ui.ClockPlateGap) * s
		hud.clock = { x = width / 2 - clock / 2, y = PAD, w = clock, h = (ui.CardHeight + PAD) * s }
		hud.leave =
			{ x = width - PAD - ui.LeaveButtonWidth * s, y = PAD, w = ui.LeaveButtonWidth * s, h = ui.ButtonHeight * s }
	end
	local drawn = s * moments
	return {
		width = width,
		height = height,
		left = left,
		right = right,
		top = top,
		bottom = bottom,
		tanHalf = math.tan(math.rad(Config.Camera.TopDownFieldOfView / 2)),
		fitLength = Config.Table.Length / 2 + Config.Camera.TopDownMargin,
		fitWidth = Config.Table.Width / 2 + Config.Camera.TopDownMargin,
		clearLength = Config.Table.Length / 2 + big.SlotRail,
		clearWidth = Config.Table.Width / 2 + big.SlotRail,
		railHeight = big.SlotRailTop,
		barTop = barTop,
		barHalf = barHalf,
		under = under,
		besideLeft = math.max(phoneLook.RobloxButtons, screen.notch),
		besideRight = besideRight,
		banner = { w = big.CalloutWidth * drawn, h = big.CalloutHeight * drawn },
		result = { w = big.Width * drawn, h = (big.Height + big.TagHeight / 2) * drawn },
		ability = { w = card.Width * drawn, h = card.Height * drawn },
		bannerMin = big.SlotMinText / (big.ReasonSize * drawn),
		resultMin = big.SlotMinText / (big.ReasonSize * drawn),
		abilityMin = big.SlotMinText / (card.LineSize * drawn),
		gap = big.SlotGap,
		-- For the one-line banner's check, and the HUD's
		line = { w = ui.BannerWidth * drawn, h = ui.BannerHeight * drawn },
		hud = hud,
	} :: any
end

return Phone
