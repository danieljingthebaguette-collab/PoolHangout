--!strict
-- M27: no touch button sits over the table in the top-down view. The view (Client/TopDownView's reserves and framing)
-- is modelled here with Theme's and Config's numbers, and the buttons come from Client/TouchLayout as TouchControls
-- places them. Each button must stay off the framed table (the felt and TopDownMargin of rail round it) and a
-- fingertip (Config.Touch.FingerReach) clear of the felt, at 568x320, 812x375, 812x623 and 1024x768. The touch Emote
-- button (Client/CosmeticLooks) sits over the right of the table, so it shows only in the lobby.
local fs = require("@lune/fs")
local Config = require("../src/Shared/Config")
local MomentMaths = require("../src/Client/MomentMaths")
local TouchLayout = require("../src/Client/TouchLayout")
local Phone = require("./touchphone")

local ui, controls, abilities = Phone.ui, Phone.controls, Phone.abilities
local TOP_BAR = Phone.TOP_BAR
local T = Config.Table
local MARGIN = Config.Camera.TopDownMargin
local REACH = Config.Touch.FingerReach

local function code(path: string): string
	return (string.gsub(fs.readFile(path), "\r\n", "\n"))
end

type Box = { left: number, top: number, right: number, bottom: number }
local function overlaps(a: Box, b: Box): boolean
	return a.left < b.right and b.left < a.right and a.top < b.bottom and b.top < a.bottom
end
local function grown(box: Box, by: number): Box
	return { left = box.left - by, top = box.top - by, right = box.right + by, bottom = box.bottom + by }
end

-- TopDownView's reserves for the screen, in screen points from the real top left: left, right, top, bottom
local function reserves(screen: any, phone: any, s: number): (number, number, number, number)
	if phone then
		local hints = controls.Height * Phone.look.HintScale + 2 * Phone.look.EdgePad
		return phone.sideColumn + screen.notch,
			phone.sideColumn + screen.notch,
			phone.topBand,
			math.max(hints * s, phone.bottomBand)
	end
	local stack = ui.HintRows * controls.Height + (ui.HintRows - 1) * controls.Gap
	local hints = math.max(ui.ButtonHeight, stack) + 2 * ui.Padding
	local slots = (abilities.BottomMargin + abilities.SlotSize + abilities.BarGap + abilities.BarBoxHeight)
			* (screen.height / abilities.DesignHeight * s)
		+ ui.Padding
	return (ui.MeterReserve + ui.LockButtonWidth + ui.Padding) * s + screen.notch,
		ui.TrayReserve * s + screen.notch,
		(ui.Padding + ui.CardHeight + ui.Padding) * s,
		math.max(hints * s, slots) + screen.home
end

-- Where TopDownView's framing puts the felt, and the table with its margin, in screen points, close in (the nearest
-- it comes: far out is smaller round the same middle)
local function table(screen: any, phone: any, s: number, extra: number): (Box, Box)
	local left, right, top, bottom = reserves(screen, phone, s)
	-- The room kept over the top for the cards under the top bar (M30, Client/MomentSlot)
	top += extra
	local freeWidth, freeHeight = screen.width - left - right, screen.height - top - bottom
	-- The points per stud that fit the whole table and its margin in the free space
	local per = math.min(freeWidth / (T.Length + 2 * MARGIN), freeHeight / (T.Width + 2 * MARGIN))
	local x, y = left + freeWidth / 2, top + freeHeight / 2
	local felt = { left = x - T.Length / 2 * per, right = x + T.Length / 2 * per, top = y - T.Width / 2 * per }
	felt.bottom = y + T.Width / 2 * per
	return felt :: Box, grown(felt :: Box, MARGIN * per)
end

local SCREENS = {
	{ name = "568x320", width = 568, height = 320, notch = 0, home = 0, phone = true },
	{ name = "812x375 (notch, home bar)", width = 812, height = 375, notch = 44, home = 21, phone = true },
	{ name = "812x623", width = 812, height = 623, notch = 0, home = 0, phone = false },
	{ name = "1024x768", width = 1024, height = 768, notch = 0, home = 0, phone = false },
	-- M29: the SE-class phone and a 720p tablet
	{ name = "667x375", width = 667, height = 375, notch = 0, home = 0, phone = true },
	{ name = "1280x720", width = 1280, height = 720, notch = 0, home = 0, phone = false },
}
local SIZES: TouchLayout.Sizes = {
	meter = ui.MeterReserve,
	width = ui.LockButtonWidth,
	height = ui.ButtonHeight,
	gap = ui.Padding,
	least = Config.Touch.MinTarget,
}

return function(test, check)
	test("the touch buttons stay off the table in the top-down view", function()
		for _, screen in SCREENS do
			for _, setting in { 0.8, 1, 1.25 } do
				local phone = if screen.phone then Phone.layout(screen :: any, setting) else nil
				-- Neither a phone nor a touch tablet draws under 1 (PhoneHud)
				local s = if phone then phone.uiScale else math.max(setting, 1)
				local safe = {
					left = screen.notch,
					top = 0,
					right = screen.width - screen.notch,
					bottom = screen.height - screen.home,
				}
				local gui = { left = safe.left, top = TOP_BAR, right = safe.right, bottom = safe.bottom }
				local layout = TouchLayout.compute(
					gui,
					safe,
					SIZES,
					s,
					if phone
						then {
							top = phone.touchTop,
							width = phone.touchWidth,
							gap = phone.touchGap,
							column = phone.sideColumn,
						}
						else nil
				)
				local extra = MomentMaths.compute(Phone.momentInput({
					name = screen.name,
					width = screen.width,
					height = screen.height,
					touch = true,
					notch = screen.notch,
					home = screen.home,
				}, setting)).extraTop
				local felt, framed = table(screen, phone, s, extra)
				for name, spot in { view = layout.view, lock = layout.lock, turn = layout.turn } do
					local box = {
						left = gui.left + spot.x,
						top = gui.top + spot.y,
						right = gui.left + spot.x + layout.width,
						bottom = gui.top + spot.y + layout.height,
					}
					local where = `{screen.name} at {setting}: {name} {box.left}-{box.right} x {box.top}-{box.bottom}`
					check.truthy(not overlaps(box, framed), `{where} over the table ({framed.left}-{framed.right})`)
					check.truthy(not overlaps(box, grown(felt, REACH)), `{where} within a fingertip of the felt`)
				end
			end
		end
	end)

	test("the framing model is TopDownView's", function()
		-- The reserves moved to MomentSlot in M30; the framing stays in TopDownView
		local view = code("src/Client/MomentSlot.luau") .. code("src/Client/TopDownView.luau")
		for _, line in
			{
				"local left = Theme.Ui.MeterReserve + (if Device.isTouch() then Theme.Ui.LockButtonWidth + Theme.Ui.Padding else 0)",
				"Theme.Ui.TrayReserve * s + insetRight,",
				"(TopBar.height() + Theme.Ui.Padding) * s,",
				"math.max(Hints.bottomBand() * s, ItemSlots.reserve(viewport.Y)) + insetBottom",
				"return phone.sideColumn + insetLeft,",
				"(Config.Table.Length / 2 + margin) / (tanHalfWidth * freeWidth),",
			}
		do
			check.truthy(string.find(view, line, 1, true), line)
		end
		check.truthy(
			string.find(code("src/Client/TopBar.luau"), "return Theme.Ui.Padding + Theme.Ui.CardHeight", 1, true)
		)
		local touch = code("src/Client/TouchControls.luau")
		check.truthy(string.find(touch, "meter = ui.MeterReserve,\n\t\t\t\twidth = ui.LockButtonWidth,", 1, true))
	end)

	test("the touch Emote button shows only in the lobby", function()
		check.equal(TouchLayout.emoteShown(true, true, false, false), true, "lobby, by touch, one equipped")
		check.equal(TouchLayout.emoteShown(true, true, true, false), false, "at a table")
		check.equal(TouchLayout.emoteShown(true, true, false, true), false, "in the top-down view")
		check.equal(TouchLayout.emoteShown(true, false, false, false), false, "none equipped")
		check.equal(TouchLayout.emoteShown(false, true, false, false), false, "a mouse has G")
		local looks = code("src/Client/CosmeticLooks.luau")
		check.truthy(string.find(looks, "TouchLayout.emoteShown(", 1, true))
		-- At a table: joined (before the game), in a game (JoinedTable is cleared as it starts), or in the tutorial
		for _, line in
			{
				'player:GetAttribute("JoinedTable") ~= nil',
				'player:GetAttribute("InTutorial") == true',
				"local seated = seats ~= nil and table.find(seats, Players.LocalPlayer) ~= nil",
				'GetAttributeChangedSignal("JoinedTable"):Connect(showEmoteButton)',
				'GetAttributeChangedSignal("InTutorial"):Connect(showEmoteButton)',
			}
		do
			check.truthy(string.find(looks, line, 1, true), line)
		end
		check.truthy(
			string.find(
				code("src/Server/TableService.luau"),
				'player:SetAttribute("JoinedTable", nil)\n\t\tend\n\t\tstartMatch',
				1,
				true
			)
		)
		-- TurnStarted's fourth value is the seats
		check.truthy(
			string.find(
				code("src/Server/Match.luau"),
				"shooter ~= nil and match.ballInHand,\n\t\tseatsShown(match),",
				1,
				true
			)
		)
	end)
end
