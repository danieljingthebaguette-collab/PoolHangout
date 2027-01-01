--!strict
-- M22: every tappable piece added since M18 (U17-U20: the shared confirm, the reveals' buttons, the end screen with its
-- Next up rows and welcome line, the shop and Inventory tabs and filters) measured as a phone draws it, from Theme and
-- the panels' own scale (Client/KitMaths.menuScale), at the UI scale setting's smallest, 80%. PhoneLayout never draws a
-- phone under 1 (so touch targets keep their size), which this checks too. Sizes are read from Theme's source, as in
-- phonelayout.spec. Pieces below 44 points that only UI's files can fix are listed in KNOWN with the request they went
-- out in (M22's report, REQUESTS): the test fails if one gets fixed, so the list stays true.
local fs = require("@lune/fs")
local KitMaths = require("../src/Client/KitMaths")
local TouchLayout = require("../src/Client/TouchLayout")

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

local function code(path: string): string
	return (string.gsub(fs.readFile(path), "\r\n", "\n"))
end

local menu, phone, motion = section("Menu"), section("Phone"), section("Motion")
local rowButtonX = tonumber(string.match(source, "\n\t\tRowButton = Vector2%.new%((%d+), %d+%)")) :: number
local TARGET = phone.Target
local SETTING = 0.8
-- Roblox's top bar on a phone: a panel's screen starts under it; the reveal's ignores it
local TOP = 58
local SCREENS = {
	{ name = "667x375", width = 667, height = 375 },
	{ name = "568x320", width = 568, height = 320 },
	-- 812 x 375 with its notch and home bar left out (M29)
	{ name = "812x375", width = 812 - 88, height = 375 - 21 },
}

-- As Panel.touch: a panel's button, tab or row on a phone
local function touch(size: number): number
	return math.max(size, phone.MenuTarget)
end

-- The scale a panel `width` wide is drawn at (Panel.shell's fit), the setting lifted to 1 as PhoneLayout does. On a
-- phone Panel.new lays a panel out no wider than Theme.Phone.MenuWidth (U24)
local function panelScale(screen: any, width: number): number
	local laid = math.min(width, phone.MenuWidth)
	return KitMaths.menuScale(screen.width, screen.height - TOP, math.max(SETTING, 1), laid, menu :: any)
end

-- The reward card's own fit on a phone (RewardReveal.buildCard): drawn smaller when taller than the screen allows.
-- Its smallest content: every line on one line, as a box reveal's new item has them (icon, tag, name, kind, the
-- collection, the item's line, the footer, the buttons) with the stack's gaps, and the card's padding as fit counts it.
local function revealFit(screen: any, progress: boolean): number
	local pieces = { phone.RevealIcon, menu.RevealTagHeight, menu.RevealNameSize, menu.RevealRaritySize }
	if progress then
		table.insert(pieces, menu.RevealProgressSize + 8 + menu.Gap / 2)
	end
	table.insert(pieces, menu.RevealLineSize)
	table.insert(pieces, menu.RevealLineSize)
	table.insert(pieces, touch(48)) -- the buttons' row: Panel.touch(menu.ButtonHeight)
	local content = (#pieces - 1) * menu.Gap
	for _, size in pieces do
		content += size
	end
	local tall = content + 4 * menu.AbilitiesIntroPadding
	return math.min(1, screen.height * menu.ScreenShare / tall)
end

-- What each piece is drawn at: `high` and `wide` points on `screen`
type Case = { name: string, high: (screen: any) -> number, wide: (screen: any) -> number }
local function inPanel(name: string, width: number, height: number, across: number): Case
	return {
		name = name,
		high = function(screen: any): number
			return touch(height) * panelScale(screen, width)
		end,
		wide = function(screen: any): number
			return across * panelScale(screen, width)
		end,
	}
end

local tabsShop = (math.min(menu.ShopWidth, phone.MenuWidth) - 2 * menu.Padding) / 6 - menu.TabStripPadding
local tabsInventory = (math.min(menu.InventoryWidth, phone.MenuWidth) - 2 * menu.Padding) / 6 - menu.TabStripPadding
local CASES: { Case } = {
	inPanel("Shop tab", menu.ShopWidth, menu.TabHeight, tabsShop),
	inPanel("Shop buy (Panel.confirm)", menu.ShopWidth, menu.ShopBuyHeight, menu.ShopBuyWidth),
	inPanel("Inventory kind tab", menu.InventoryWidth, menu.TabHeight, tabsInventory),
	inPanel("Inventory filter", menu.InventoryWidth, menu.FilterHeight, menu.FilterWidth),
	inPanel("Inventory Equip", menu.InventoryWidth, 48, rowButtonX),
	inPanel("Abilities filter", menu.CollectionWidth, menu.FilterHeight, menu.FilterWidth),
	inPanel("End screen button", menu.EndWidth, 48, phone.EndButtonWidth),
	{
		name = "Reveal Skip",
		high = function(): number
			return TARGET -- on the reveal's own screen, unscaled
		end,
		wide = function(): number
			return rowButtonX
		end,
	},
	{
		name = "Box reveal Equip and Close",
		high = function(screen: any): number
			-- RewardReveal's fit raises the buttons so they're at least Target on screen (U24)
			return math.max(touch(48) * revealFit(screen, true), TARGET)
		end,
		wide = function(screen: any): number
			return rowButtonX * revealFit(screen, true)
		end,
	},
	{
		name = "Ability reveal buttons",
		high = function(screen: any): number
			return math.max(touch(48) * revealFit(screen, false), TARGET)
		end,
		wide = function(screen: any): number
			return rowButtonX * revealFit(screen, false)
		end,
	},
}

-- Below 44 today, in UI's files: sent as requests in M22
local KNOWN: { [string]: boolean } = {
	-- (empty: U24 fixed the Shop's and the Inventory's targets and the box reveal's buttons)
}

return function(test, check)
	test("a phone never draws the UI under 1, so 80% keeps every target its size", function()
		check.truthy(string.find(code("src/Client/PhoneLayout.luau"), "math.clamp(screen.uiScale, 1,", 1, true))
		check.truthy(string.find(code("src/Client/PhoneHud.luau"), "UiScale.setBounds(1, most)", 1, true))
	end)

	test("every new tappable piece is at least 44 points on a phone, or a known request", function()
		for _, screen in SCREENS do
			for _, case in CASES do
				local key = `{case.name} {screen.name}`
				local high, wide = case.high(screen), case.wide(screen)
				local ok = high >= TARGET and wide >= TARGET
				if KNOWN[key] then
					check.equal(ok, false, `{key} reaches 44 now ({high} x {wide}): take it off KNOWN`)
				else
					check.truthy(ok, `{key}: {high} x {wide} points`)
				end
			end
		end
	end)

	test(
		"the end screen fits a phone: its three buttons inside the card, first in it, and the card on screen",
		function()
			local row = 3 * phone.EndButtonWidth + 2 * (2 * menu.Gap)
			local inside = menu.EndWidth - 2 * menu.Padding
			-- With the body scrolling, its bar takes ScrollBar; the centred row may then reach that far into the padding
			check.truthy(row <= inside, `{row} wide in {inside}`)
			check.truthy(row - (inside - menu.ScrollBar) <= 2 * menu.Padding, "never past the card's edge")
			local endScreen = code("src/Client/EndScreen.luau")
			check.truthy(
				string.find(endScreen, "local decide = if phone then -3 else 4", 1, true)
					and string.find(endScreen, "buttons.LayoutOrder = decide", 1, true),
				"buttons first"
			)
			-- Next up's rows and the welcome line are words, not buttons, and sit after the buttons
			check.truthy(string.find(endScreen, "goals.LayoutOrder = 11", 1, true))
			check.truthy(string.find(endScreen, "welcome.LayoutOrder = 9", 1, true))
			-- The card never grows past ScreenShare of the screen; a tall body scrolls (Panel.shell's fit)
			check.truthy(
				string.find(
					code("src/Client/Panel.luau"),
					"body.ScrollingEnabled = top + contentHeight > tallest",
					1,
					true
				)
			)
			for _, screen in SCREENS do
				local s = panelScale(screen, menu.EndWidth)
				check.truthy(
					menu.EndWidth * s <= screen.width * menu.ScreenShare + 0.001,
					`{screen.name}: the card's width`
				)
			end
		end
	)

	test("a press where a springing card is about to be is the card's, never the table's", function()
		-- A card 400 x 300 at rest, centred at (300, 200), drawn at the spring's smallest share
		local from = motion.OpenFrom
		local drawn = { x = 300 - 200 * from, y = 200 - 150 * from, width = 400 * from, height = 300 * from }
		local grow = 1 / from
		-- Just inside the resting edge, outside what's drawn: Roblox doesn't count it as on the card
		check.truthy(TouchLayout.covered(300 + 199, 200, { drawn }, grow), "right edge")
		check.truthy(TouchLayout.covered(300, 200 - 149, { drawn }, grow), "top edge")
		check.truthy(TouchLayout.covered(300 - 199, 200 + 149, { drawn }, grow), "a corner")
		check.equal(TouchLayout.covered(300 + 205, 200, { drawn }, grow), false, "past the card: the table's")
		check.equal(TouchLayout.covered(10, 10, {}, grow), false, "no card")
		-- At rest the grown box only reaches a little past it
		local rest = { x = 100, y = 50, width = 400, height = 300 }
		check.equal(TouchLayout.covered(100 + 400 * (1 + (grow - 1) / 2) + 1, 200, { rest }, grow), false)
		-- TouchControls asks before a touch can begin an aim or a pull
		local controls = code("src/Client/TouchControls.luau")
		local began = string.find(controls, "began = function(input: InputObject, gameProcessed: boolean)", 1, true)
		local asks = string.find(controls, "TouchLayout.covered(input.Position.X", 1, true)
		local down = string.find(controls, "TouchGesture.down(gesture", 1, true)
		check.truthy(began and asks and down and began < asks and asks < down, "checked before the gesture starts")
	end)

	test(
		"the plain Shift cue cycle colours the pieces found at painting, not the cue's descendants each frame",
		function()
			local looks = code("src/Client/CosmeticLooks.luau")
			local from = string.find(looks, 'animate("shift", function', 1, true)
			assert(from, "the shift step")
			local to = string.find(looks, "\n\t\tend)", from, true)
			local step = string.sub(looks, from, to)
			check.equal(string.find(step, "GetDescendants", 1, true), nil)
			check.truthy(string.find(step, "shift.parts", 1, true))
		end
	)
	-- M25: the lobby panels pinned at their top (U27, Theme.Menu.TopShare and BottomShare). A panel's ScreenGui keeps
	-- Roblox's default insets (under the top bar, inside the notch and above the home bar, the gui area phonelayout.spec
	-- models), so its room is the safe area less the top bar. The card's header, close button and tab row must be on
	-- that room when it opens, and its bottom inside it, on phones with and without a notch.
	test("a pinned panel's header, close button and tabs sit in the safe area under the top bar", function()
		local panelCode = code("src/Client/Panel.luau")
		local made = string.match(panelCode, "function Panel%.new%(.-\nend\n") :: string
		check.truthy(made, "Panel.new")
		check.equal(string.find(made, "IgnoreGuiInset", 1, true), nil, "a panel's screen starts under the top bar")
		check.equal(string.find(made, "ScreenInsets", 1, true), nil, "a panel's screen keeps the safe insets")
		check.truthy(string.find(made, "pinTop = true", 1, true))
		local shown = {
			{ name = "568x320", width = 568, height = 320, notch = 0, home = 0 },
			{ name = "812x375, notch and home bar", width = 812, height = 375, notch = 44, home = 21 },
		}
		local widths = {
			Shop = menu.ShopWidth,
			Inventory = menu.InventoryWidth,
			Abilities = menu.CollectionWidth,
			Profile = menu.CollectionWidth,
			Play = menu.PlayWidth,
			Settings = menu.SettingsWidth,
		}
		for _, screen in shown do
			local roomX = screen.width - 2 * screen.notch
			local roomY = screen.height - TOP - screen.home
			for panelName, full in widths do
				local width = math.min(full, phone.MenuWidth)
				local s = KitMaths.menuScale(roomX, roomY, math.max(SETTING, 1), width, menu :: any)
				local close, header = KitMaths.touchHeader(menu.Close, menu.Header, TARGET, s)
				local centre, tallest = KitMaths.pinned(roomY, 0, menu :: any)
				local top = centre -- a card 0 tall: its top
				local where = `{screen.name} {panelName}`
				-- Its top under the top bar, its sides inside the notch, its tallest bottom above the home bar
				check.truthy(top >= 0, `{where}: top {top}`)
				check.truthy(width * s <= roomX + 1e-6, `{where}: {width * s} wide in {roomX}`)
				check.truthy(top + tallest <= roomY + 1e-6, `{where}: bottom {top + tallest} of {roomY}`)
				-- The close button a thumb's size, inside the header and the card's right edge
				check.truthy(close * s >= TARGET - 1e-6, `{where}: close {close * s} pt`)
				check.truthy(close + menu.CloseMargin <= width, `{where}: close inside the card`)
				check.truthy(close <= header, `{where}: close inside the header`)
				-- The first row (the tab strip on the Shop and the Inventory) shows whole under the header at opening,
				-- before any scroll, and is a thumb's height
				local strip = touch(menu.TabHeight) + 2 * menu.TabStripPadding
				check.truthy(
					header + menu.Padding + strip <= tallest / s + 1e-6,
					`{where}: tabs end at {(header + menu.Padding + strip) * s} of {tallest} pt`
				)
				check.truthy(touch(menu.TabHeight) * s >= TARGET - 1e-6, `{where}: tabs {touch(menu.TabHeight) * s} pt`)
				-- And the room left under them for the rest, which scrolls
				check.truthy(tallest - (header + menu.Padding + strip) * s >= 2 * TARGET, `{where}: room to scroll`)
			end
		end
	end)
	-- M29: tablets by touch (1024x768, 1280x720). Not phones, so no phone width and no phone scale; PhoneHud keeps
	-- the UI scale at 1 or more by touch, and the panel's size floor (Panel.touch) must reach them too
	test("a tablet's panel buttons and tabs are a thumb's size, or the known request", function()
		check.truthy(
			string.find(
				code("src/Client/PhoneHud.luau"),
				"UiScale.setBounds(if Device.isTouch() then 1 else nil, nil)",
				1,
				true
			),
			"touch tablets never draw under 1"
		)
		local panelCode = code("src/Client/Panel.luau")
		-- Known (REQUESTS in M29): Panel.touch only floors sizes on phones
		local phoneOnly = string.find(
			panelCode,
			"return if PhoneHud.get() then math.max(size, Theme.Phone.MenuTarget) else size",
			1,
			true
		) ~= nil
		local function floor(size: number): number
			return if phoneOnly then size else math.max(size, phone.MenuTarget)
		end
		local worst = math.huge
		for _, screen in { { width = 1024, height = 768 }, { width = 1280, height = 720 } } do
			for _, setting in { 0.8, 1, 1.25 } do
				for _, case in
					{
						{ menu.ShopWidth, menu.TabHeight },
						{ menu.ShopWidth, menu.ShopBuyHeight },
						{ menu.InventoryWidth, menu.TabHeight },
						{ menu.InventoryWidth, menu.FilterHeight },
						{ menu.InventoryWidth, 48 },
						{ menu.CollectionWidth, menu.FilterHeight },
						{ menu.EndWidth, 48 },
					}
				do
					local s = KitMaths.menuScale(
						screen.width,
						screen.height - TOP,
						math.max(setting, 1),
						case[1],
						menu :: any
					)
					worst = math.min(worst, floor(case[2]) * s)
				end
			end
		end
		if phoneOnly then
			check.truthy(worst < TARGET, `the smallest is {worst} pt now: take the known request off`)
		else
			check.truthy(worst >= TARGET, `the smallest is {worst} pt`)
		end
	end)
end
