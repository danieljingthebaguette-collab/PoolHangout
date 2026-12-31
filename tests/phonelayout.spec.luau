--!strict
-- The phone HUD's layout (Client/PhoneLayout): on phones held sideways everything fits, nothing overlaps, and
-- everything you touch is at least 44 points. Theme needs Roblox's Color3, so the sizes are read from its source.
local fs = require("@lune/fs")
local PhoneLayout = require("../src/Client/PhoneLayout")
local TouchLayout = require("../src/Client/TouchLayout")
local Config = require("../src/Shared/Config")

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
	topBarGap = ui.TopBarGap,
	leaveClear = ui.LeaveClear,
	meterHeight = ui.MeterHeight,
	spinIcon = ui.SpinIcon,
	spinTag = ui.SpinTag,
	slotSize = abilities.SlotSize,
	hintHeight = controls.Height,
	touchHeight = ui.ButtonHeight,
	buttonHeight = tonumber(buttonHeight) :: number,
	buttonGap = tonumber(buttonGap) :: number,
}

-- Phones in Roblox's points, with the pixels they come from
local PHONES = {
	{ name = "1334x750", width = 667, height = 375, insetBottom = 0, topInset = 58 },
	{ name = "2400x1080", width = 960, height = 432, insetBottom = 0, topInset = 58 },
	{ name = "2400x1080 at 3x", width = 800, height = 360, insetBottom = 0, topInset = 58 },
	{
		name = "2400x1080 at 3x, notch and home bar",
		width = 800 - 88,
		height = 360 - 21,
		insetBottom = 21,
		topInset = 58,
	},
	{ name = "2532x1170, notch and home bar", width = 844 - 94, height = 390 - 21, insetBottom = 21, topInset = 58 },
}

-- How wide a ball is drawn in the top-down view, by TopDownView's framing
local function ballSize(layout: PhoneLayout.Layout, screen: any, left: number, right: number): number
	local t, margin = Config.Table, Config.Camera.TopDownMargin
	local across = (screen.width - left - right) / (t.Length + 2 * margin)
	local up = (screen.height + screen.insetBottom - layout.topBand - layout.bottomBand) / (t.Width + 2 * margin)
	return 2 * t.BallRadius * math.min(across, up)
end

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
			check.truthy(layout.touchWidth >= 44, `{name}: Leave and the touch buttons' width`)
			check.truthy(math.min(phone.SpinButton, phone.SpinButtonWidth) * layout.uiScale >= 44, `{name}: spin card`)
		end)
		check.truthy(ui.ButtonHeight >= 44 and ui.LockButtonWidth >= 44, "the Lock button (ShotController, unscaled)")
	end)

	test("phone: the cards clear Roblox's buttons, the Leave button and each other", function()
		each(function(layout, screen, name)
			local scale = layout.topBar * layout.uiScale
			local reach = screen.width / 2 - (sizes.topBarGap / 2 + layout.cardWidth) * scale
			check.truthy(reach >= phone.RobloxButtons, `{name}: left card starts at {reach}`)
			check.truthy(reach >= layout.sideColumn + sizes.leaveClear, `{name}: Leave`)
			-- Two avatars and a readable name still fit
			check.truthy(layout.cardWidth >= 200, `{name}: card {layout.cardWidth} wide`)
		end)
	end)

	test("phone: two hints side by side fit between the gear's column and the right one, inside their band", function()
		each(function(layout, screen, name)
			local scale = layout.hints * layout.uiScale
			local half = (2 * layout.hintWidth + controls.Gap) * scale / 2
			local hintLeft = screen.width / 2 - half
			check.truthy(hintLeft >= layout.sideColumn - 1e-6, `{name}: hints start at {hintLeft}`)
			local gear = ui.Padding + ui.ButtonHeight * layout.uiScale
			check.truthy(gear <= layout.sideColumn, `{name}: gear`)
			-- The longest touch hint, about 300 wide before the scale
			check.truthy(layout.hintWidth >= 300, `{name}: hint row {layout.hintWidth} wide`)
			local row = sizes.hintHeight * scale + phone.EdgePad
			check.truthy(row <= layout.bottomBand - screen.insetBottom, `{name}: hint row's height`)
		end)
	end)

	test("phone: Leave, the squares and the touch buttons stack down the right column without overlapping", function()
		each(function(layout, screen, name)
			local s = layout.uiScale
			local leaveEnd = phone.ColumnTop + ui.ButtonHeight * s
			check.truthy(leaveEnd < layout.slotsTop, `{name}: Leave`)
			local slots = (2 * (phone.Slot + phone.SlotGap) + phone.SlotBar) * s
			check.truthy(layout.slotsTop + slots < layout.touchTop, `{name}: squares`)
			local buttons = phone.TouchButtons * (ui.ButtonHeight * s + layout.touchGap) - layout.touchGap
			check.truthy(layout.touchTop + buttons <= screen.height, `{name}: touch buttons end on the screen`)
			check.truthy(math.max(phone.Slot * s, layout.touchWidth) <= layout.sideColumn, `{name}: column width`)
			-- In the normal view the View button is halfway down the right edge (TouchLayout), under the squares
			local view = screen.topInset + (screen.height - screen.topInset - ui.ButtonHeight * s) / 2
			check.truthy(layout.slotsTop + slots <= view, `{name}: squares end over View at {view}`)
		end)
	end)

	test("phone: nothing of the HUD's overlaps View, Lock or Cancel, or Turn", function()
		type Box = { name: string, left: number, top: number, right: number, bottom: number }
		local level = assert(string.match(source, "\n\t\tLevel = {(.-)\n\t\t},"), "Theme.ProgressUi.Level")
		local function levelSize(key: string): number
			return assert(tonumber(string.match(level, `\n\t\t\t{key} = ([%d%.]+),`)), key)
		end
		local card, moment, tip = section("AbilityCard"), section("BigMoment"), section("Tutorial")
		-- The real screen, and what a notch keeps clear at each side and the home bar below
		local screens = {
			{ name = "667x375", width = 667, height = 375, notch = 0, home = 0 },
			{ name = "800x360", width = 800, height = 360, notch = 0, home = 0 },
			{ name = "800x360, notch and home bar", width = 800, height = 360, notch = 44, home = 21 },
			{ name = "956x440", width = 956, height = 440, notch = 0, home = 0 },
			{ name = "956x440, notch and home bar", width = 956, height = 440, notch = 62, home = 21 },
		}
		for _, screen in screens do
			for _, setting in { 0.8, 1, 1.25 } do
				-- Everything below is measured inside the safe area, which the HUD's screens cover
				local wide, high = screen.width - 2 * screen.notch, screen.height - screen.home
				local topInset = 58
				local layout = PhoneLayout.compute({
					width = wide,
					height = high,
					insetBottom = screen.home,
					topInset = topInset,
					uiScale = setting,
				}, phone :: any, sizes)
				local s = layout.uiScale
				-- As TouchControls places them: on a screen that starts under Roblox's top bar
				local safe = { left = screen.notch, top = 0, right = screen.width - screen.notch, bottom = high }
				local gui = { left = safe.left, top = topInset, right = safe.right, bottom = high }
				local touch = TouchLayout.compute(
					gui,
					safe,
					{ meter = ui.MeterReserve, width = ui.LockButtonWidth, height = ui.ButtonHeight, gap = ui.Padding },
					s,
					{
						top = layout.touchTop,
						width = layout.touchWidth,
						gap = layout.touchGap,
						column = layout.sideColumn,
					}
				)
				local function button(name: string, spot: TouchLayout.Spot): Box
					local top = topInset + spot.y
					return {
						name = name,
						left = spot.x,
						top = top,
						right = spot.x + touch.width,
						bottom = top + touch.height,
					}
				end
				local function box(name: string, left: number, top: number, width: number, height: number): Box
					return { name = name, left = left, top = top, right = left + width, bottom = top + height }
				end
				local function middle(name: string, top: number, width: number, height: number): Box
					return box(name, (wide - width) / 2, top, width, height)
				end
				local column = wide - layout.sideColumn / 2
				local slot = phone.Slot * s
				local cards = (sizes.topBarGap + 2 * layout.cardWidth) * layout.topBar * s + 2 * ui.TurnHalo * s
				local hintScale = layout.hints * s
				local badgeRight = column - slot / 2 - phone.SlotGap * s
				local refusal = ui.BannerWidth / 2 * phone.BadgeScale * s -- wider than any refusal
				local moments = layout.moments * s
				local under = layout.topBand
				local tipHeight = 4 * tip.TipTextSize * phone.TipScale * s + phone.Target
				local always = {
					box(
						"Leave, or Skip",
						column - layout.touchWidth / 2,
						phone.ColumnTop,
						layout.touchWidth,
						ui.ButtonHeight * s
					),
					box(
						"the ability squares and bar",
						column - slot / 2,
						layout.slotsTop,
						slot,
						2 * (slot + phone.SlotGap * s) + phone.SlotBar * s
					),
					box(
						"a refusal",
						badgeRight - refusal,
						layout.slotsTop,
						refusal,
						abilities.BadgeHeight * phone.BadgeScale * s
					),
				}
				local above = {
					middle("the cards and the clock", 0, cards, layout.topBand),
					middle(
						"the hints",
						high - layout.bottomBand + screen.home,
						(2 * layout.hintWidth + controls.Gap) * hintScale,
						layout.bottomBand - screen.home
					),
					middle("the banner", under, ui.BannerWidth * moments, ui.BannerHeight * moments),
					middle(
						"a big moment",
						under,
						moment.Width * moments,
						(moment.Height + moment.TagHeight / 2) * moments
					),
					middle("an ability's name", under, card.Width * moments, high),
					middle("the tutorial's card", high - tipHeight, wide - 2 * phone.TipSide, tipHeight),
					box("spin, the meter and the gear", 0, 0, layout.sideColumn, high),
					box(
						"the open spin card",
						layout.sideColumn,
						0,
						(ui.SpinLarge + phone.SpinButtonWidth + 3 * ui.Padding) * s,
						high
					),
				}
				local levelScale = layout.level * s
				local levelWide, margin = levelSize("Width") * levelScale, levelSize("Margin")
				local tall = (levelSize("Height") + levelSize("Rule") + levelSize("CoinHeight")) * levelScale
				local lobby = (phone.LobbyColumns * layout.lobbyWidth + (phone.LobbyColumns - 1) * sizes.buttonGap)
					* layout.lobby
				local normal = {
					box("the level card", wide - margin - levelWide, topInset + margin, levelWide, tall),
					middle("the lobby's buttons", 0, lobby, high),
					box(
						"the View reminder",
						0,
						topInset,
						wide - layout.sideColumn - ui.Padding,
						controls.Height * hintScale + ui.Padding
					),
				}
				local function clear(buttons: { Box }, pieces: { Box })
					for _, a in buttons do
						for _, b in pieces do
							local apart = a.right <= b.left + 1e-6
								or b.right <= a.left + 1e-6
								or a.bottom <= b.top + 1e-6
								or b.bottom <= a.top + 1e-6
							check.truthy(
								apart,
								`{screen.name} at {setting}: {b.name} ({b.left}, {b.top} to {b.right}, {b.bottom}) over {a.name} ({a.left}, {a.top} to {a.right}, {a.bottom})`
							)
						end
					end
				end
				local over = {
					button("View", touch.view),
					button("Lock or Cancel", touch.lock),
					button("Turn", touch.turn),
				}
				local view = { button("View in the normal view", touch.viewNormal) }
				clear(over, always)
				clear(over, above)
				clear(view, always)
				clear(view, normal)
			end
		end
	end)

	test("phone: the cards' avatars, item strips and clock fit inside the shorter cards", function()
		local strip = (ui.CardAvatar - ui.ItemSlotGap) / 2 + ui.ItemSlotGap + ui.CardBarHeight
		local avatar = phone.CardAvatarTop + (ui.CardAvatar + strip) * phone.CardAvatarScale + ui.CardSlotGap
		check.truthy(avatar <= phone.CardHeight, `avatar and strip {avatar}`)
		check.truthy(phone.ClockDigitsHeight >= ui.ClockWarningTextSize, "the clock's biggest digits")
		check.truthy(phone.CardHeight - phone.ClockDigitsHeight >= ui.ClockTurnTextSize, "whose turn it is")
	end)

	test("phone: a ball is at least 12 points across once each side keeps only its column", function()
		each(function(layout, screen, name)
			-- The UI scale setting trades some of it away, and so does a home bar on the shortest phone
			local least = if layout.uiScale > 1 or screen.insetBottom > 0 then 11 else 12
			local ball = ballSize(layout, screen, layout.sideColumn, layout.sideColumn)
			check.truthy(ball >= least, `{name}: ball {ball}`)
		end)
	end)

	test("phone: the tutorial's card, two lines of tip, stays off the playing surface and the jump button", function()
		local tip = section("Tutorial")
		check.truthy(tip.TipTextSize * phone.TipScale >= 12, "readable")
		each(function(layout, screen, name)
			local s = phone.TipScale * layout.uiScale
			local lines = 2 * 1.2 * tip.TipTextSize -- the font's lines are under 1.2 of its size
			local card = (2 * tip.Padding + tip.StepTextSize + tip.LineGap + lines) * s + phone.EdgePad
			-- From the safe area's bottom up to the playing surface's near edge
			local perStud = ballSize(layout, screen, layout.sideColumn, layout.sideColumn)
				/ (2 * Config.Table.BallRadius)
			local free = screen.height + screen.insetBottom - layout.topBand - layout.bottomBand
			local felt = layout.bottomBand - screen.insetBottom + (free - Config.Table.Width * perStud) / 2
			check.truthy(card <= felt, `{name}: card {card} px, the felt starts {felt} up`)
			-- The jump button reaches 95 points in from the right on a small phone
			check.truthy(phone.TipSide >= 95 and screen.width - 2 * phone.TipSide >= 400, `{name}: card's width`)
		end)
	end)

	test("phone: the spin card opens short enough to stay on the screen", function()
		each(function(layout, screen, name)
			local meterTop = (0.5 - sizes.meterHeight / 2) * (screen.height - screen.topInset)
			local top = screen.topInset + meterTop - (ui.Padding + ui.SpinIcon) * layout.uiScale
			local bottom = top + (ui.SpinLarge + 2 * ui.Padding) * layout.uiScale
			check.truthy(bottom <= screen.height, `{name}: spin card ends at {bottom}`)
			check.truthy(2 * phone.SpinButton <= ui.SpinLarge, "close and Reset apart")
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
			local left = screen.height + screen.insetBottom - layout.topBand - layout.bottomBand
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
