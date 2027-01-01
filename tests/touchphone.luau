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

return Phone
