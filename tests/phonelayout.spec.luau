--!strict
-- The phone HUD's layout (Client/PhoneLayout): on phones held sideways everything fits, nothing overlaps, and
-- everything you touch is at least 44 points. Theme needs Roblox's Color3, so the sizes are read from its source.
local fs = require("@lune/fs")
local PhoneLayout = require("../src/Client/PhoneLayout")

local source = string.gsub(fs.readFile("src/Shared/Theme.luau"), "\r\n", "\n")

-- The plain numbers straight inside one of Theme's sections
local function section(name: string): { [string]: number }
	local _, from = string.find(source, `\n\t{name} = \{\n`, 1, true)
	assert(from, `Theme.{name} not found`)
	local to = string.find(source, "\n\t},", from, true)
	local numbers = {}
	for key, value in string.gmatch("\n" .. string.sub(source, from, to), "\n\t\t(%a+) = ([%d%.]+),") do
		numbers[key] = tonumber(value)
	end
	-- A missing number is an error here, never a nil passed on
	return setmetatable(numbers, {
		__index = function(_, key)
			error(`Theme.{name}.{key} not found`)
		end,
	}) :: any
end

local ui, abilities, controls = section("Ui"), section("Abilities"), section("Controls")
local phone = section("Phone")
local buttonHeight, buttonGap = string.match(source, "\n\t\tButton = { Height = (%d+), Width = %d+, Gap = (%d+)")

local sizes = {
	padding = ui.Padding,
	cardWidth = ui.CardWidth,
	cardHeight = ui.CardHeight,
	topBarGap = ui.TopBarGap,
	leaveWidth = ui.LeaveButtonWidth,
	leaveClear = ui.LeaveClear,
	meterHeight = ui.MeterHeight,
	spinIcon = ui.SpinIcon,
	spinTag = ui.SpinTag,
	slotSize = abilities.SlotSize,
	slotStack = abilities.BottomMargin + abilities.SlotSize + abilities.BarGap + abilities.BarBoxHeight,
	barWidth = abilities.BarWidth,
	hintHeight = controls.Height,
	hintGap = controls.Gap,
	hintRows = ui.HintRows,
	buttonHeight = tonumber(buttonHeight) :: number,
	buttonGap = tonumber(buttonGap) :: number,
}

-- Phones in Roblox's points, with the pixels they come from
local PHONES = {
	{ name = "1334x750", width = 667, height = 375, insetBottom = 0, topInset = 58 },
	{ name = "2400x1080", width = 960, height = 432, insetBottom = 0, topInset = 58 },
	{
		name = "2400x1080 at 3x, notch and home bar",
		width = 800 - 88,
		height = 360 - 21,
		insetBottom = 21,
		topInset = 58,
	},
	{ name = "2532x1170, notch and home bar", width = 844 - 94, height = 390 - 21, insetBottom = 21, topInset = 58 },
}

return function(test, check)
	-- Runs a check on every phone at the setting's ends and middle
	local function each(run: (layout: PhoneLayout.Layout, screen: any, name: string) -> ())
		for _, screen in PHONES do
			for _, setting in { 0.8, 1, 1.25 } do
				local full: any = table.clone(screen)
				full.uiScale = setting
				run(PhoneLayout.compute(full, phone :: any, sizes), full, `{screen.name} at {setting}`)
			end
		end
	end

	test("phone: everything you touch is at least 44 points", function()
		check.equal(phone.Target, 44)
		each(function(layout, _, name)
			check.truthy(sizes.slotSize * layout.slots * layout.uiScale >= 44, `{name}: ability square`)
			check.truthy(ui.ButtonHeight * layout.uiScale >= 44, `{name}: Leave, the gear`)
			check.truthy(ui.SpinIcon * layout.uiScale >= 44, `{name}: spin ball`)
			check.truthy(sizes.buttonHeight * layout.lobby >= 44, `{name}: lobby button height`)
			check.truthy(layout.lobbyWidth * layout.lobby >= 44, `{name}: lobby button width`)
			-- The level card opens the Profile
			local level = 76 + 1 + 52
			check.truthy(level * layout.level >= 44, `{name}: level card`)
		end)
		check.truthy(ui.ButtonHeight >= 44 and ui.LockButtonWidth >= 44, "the Lock button (ShotController, unscaled)")
	end)

	test("phone: the cards clear Roblox's buttons, the Leave button and each other", function()
		each(function(layout, screen, name)
			local scale = layout.topBar * layout.uiScale
			local reach = screen.width / 2 - (sizes.topBarGap / 2 + layout.cardWidth) * scale
			check.truthy(reach >= phone.RobloxButtons, `{name}: left card starts at {reach}`)
			check.truthy(reach >= sizes.leaveWidth * layout.uiScale + sizes.leaveClear + sizes.padding, `{name}: Leave`)
			-- Two avatars and a readable name still fit
			check.truthy(layout.cardWidth >= 200, `{name}: card {layout.cardWidth} wide`)
		end)
	end)

	test("phone: the squares, the hints and the gear share the bottom without overlapping", function()
		each(function(layout, screen, name)
			local half = sizes.barWidth / 2 * layout.slots * layout.uiScale
			local hintLeft = screen.width
				- (ui.TrayReserve - ui.TrayWidth) / 2
				- layout.hintWidth * layout.hints * layout.uiScale
			check.truthy(hintLeft >= screen.width / 2 + half, `{name}: hints start at {hintLeft}`)
			local gear = ui.Padding + ui.ButtonHeight * layout.uiScale
			check.truthy(gear <= screen.width / 2 - half, `{name}: gear`)
			-- The longest touch hint, about 300 wide before the scale
			check.truthy(layout.hintWidth >= 300, `{name}: hint row {layout.hintWidth} wide`)
			local rows = (sizes.hintRows * sizes.hintHeight + (sizes.hintRows - 1) * sizes.hintGap) * layout.hints
			check.truthy(rows * layout.uiScale + sizes.padding <= layout.bottomBand, `{name}: hint rows' height`)
		end)
	end)

	test("phone: the spin ball, the meter, its % and the gear stack down the left without overlapping", function()
		each(function(layout, screen, name)
			local free = screen.height - screen.topInset
			local top = (0.5 - sizes.meterHeight / 2) * free
			local spinTop = top - (sizes.spinIcon + sizes.spinTag + 1.5 * sizes.padding) * layout.uiScale
			check.truthy(spinTop >= -1e-6 or layout.uiScale == 1 and spinTop > -6, `{name}: spin tag at {spinTop}`)
			local percentEnd = top
				+ layout.meterHeight * free
				+ ui.Padding
				+ (ui.LargeTextSize + ui.Padding) * layout.uiScale
			local gearTop = free - ui.Padding - ui.ButtonHeight * layout.uiScale
			check.truthy(percentEnd <= gearTop, `{name}: % ends at {percentEnd}, the gear starts at {gearTop}`)
		end)
	end)

	test("phone: the table keeps its share of the height, and the setting never shrinks below 1", function()
		each(function(layout, screen, name)
			local top = sizes.padding * 2 + sizes.cardHeight * layout.topBar * layout.uiScale
			local left = screen.height + screen.insetBottom - top - layout.bottomBand
			check.truthy(left >= phone.TableShare * screen.height - 1e-6, `{name}: {left} left for the table`)
			check.truthy(layout.uiScale >= 1 and layout.uiScale <= 1.25, name)
		end)
	end)

	test("phone: the lobby's rows stay between the thumbstick and the jump button", function()
		each(function(layout, screen, name)
			local across = phone.LobbyColumns * layout.lobbyWidth + (phone.LobbyColumns - 1) * sizes.buttonGap
			-- Roblox's jump button reaches about 170 points in from the right on the largest phones
			check.truthy(across * layout.lobby <= screen.width - 2 * 160, `{name}: lobby row`)
		end)
	end)
end
