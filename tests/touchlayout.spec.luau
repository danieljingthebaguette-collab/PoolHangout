--!strict
-- The touch buttons stay clear of a notch on either side, of each other and of the meter, big enough for a thumb
local TouchLayout = require("../src/Client/TouchLayout")
local Phone = require("./touchphone")

-- Theme.Ui's MeterReserve, LockButtonWidth, ButtonHeight and Padding (Lune can't load Theme)
-- and Config.Touch.MinTarget, as Client/TouchControls passes them
local Config = require("../src/Shared/Config")
local SIZES: TouchLayout.Sizes = { meter = 72, width = 80, height = 44, gap = 8, least = Config.Touch.MinTarget }
local TOP_BAR = 58
local JUMP = 90 -- Roblox's jump button on a phone: its top is this far above the bottom, at the right
local SCREENS = {
	{ name = "667 x 375, no notch", width = 667, height = 375, notch = 0, home = 0 },
	{ name = "800 x 360", width = 800, height = 360, notch = 30, home = 0 },
	{ name = "844 x 390", width = 844, height = 390, notch = 47, home = 21 },
	{ name = "932 x 430", width = 932, height = 430, notch = 59, home = 21 },
	-- Tablets: the column beside the meter, as on PC
	{ name = "tablet 1024 x 768", width = 1024, height = 768, notch = 0, home = 0 },
	{ name = "tablet 1366 x 1024", width = 1366, height = 1024, notch = 0, home = 20 },
}

type Box = { name: string, left: number, top: number, right: number, bottom: number }

return function(test, check)
	-- The buttons showing, in order
	local function names(touch: boolean, targeting: boolean, cancels: boolean, turns: boolean): string
		local shown = TouchLayout.shown(touch, targeting, cancels, turns)
		local list = {}
		for _, name in { "view", "lock", "cancel", "turn" } do
			if (shown :: any)[name] then
				table.insert(list, name)
			end
		end
		return table.concat(list, " ")
	end
	test("Lock, or Cancel and Turn while an ability has the table; no Cancel while its use bar fills", function()
		check.equal(names(true, false, false, false), "view lock")
		check.equal(names(true, true, true, false), "view cancel", "picked, or being placed")
		check.equal(names(true, true, true, true), "view cancel turn", "a Barrier being placed")
		check.equal(names(true, true, false, false), "view", "the use bar filling")
		check.equal(names(false, true, true, true), "", "none by mouse")
	end)

	test("tablets are touch but not phones, so they get the column beside the meter", function()
		local TouchDevice = require("../src/Client/TouchDevice")
		for _, size in { { 1024, 768 }, { 768, 1024 }, { 1366, 1024 }, { 1024, 1366 } } do
			check.equal(TouchDevice.isPhone(true, size[1], size[2], Config.Touch.PhoneShortSide), false)
			check.equal(TouchDevice.isTouch("Touch", true, false), true)
		end
		check.equal(TouchDevice.isPhone(true, 568, 320, Config.Touch.PhoneShortSide), true, "the smallest phone")
	end)

	test("the touch buttons are never under a thumb's 44 px, even at the 80% UI scale", function()
		local gui = { left = 0, top = 58, right = 1024, bottom = 768 }
		local layout = TouchLayout.compute(gui, gui, SIZES, 0.8)
		check.truthy(layout.width >= 44 and layout.height >= 44, `{layout.width} x {layout.height}`)
		local without = table.clone(SIZES)
		without.least = nil
		check.truthy(TouchLayout.compute(gui, gui, without, 0.8).height < 44, "it was, without the floor")
	end)

	test("the small spin ball's touch area is never under 44 px on the screen, at any UI scale", function()
		local drawn = 44 -- Theme.Ui.SpinIcon
		for _, scale in { 0.8, 1, 1.25 } do
			local size = TouchLayout.hitSize(drawn, drawn * scale, Config.Touch.MinTarget)
			check.truthy(size * scale >= Config.Touch.MinTarget - 1e-9, `at {scale}: {size * scale} px`)
			check.truthy(size >= drawn, "never smaller than the ball")
		end
		check.equal(TouchLayout.hitSize(drawn, 0, 44), 44, "before it's measured")
	end)

	-- On a phone: the right column, with the phone HUD's real sizes
	for _, screen in Phone.PHONES do
		for _, setting in { 0.8, 1, 1.25 } do
			-- Whether the buttons' ScreenGui already keeps off the notch and the home bar, or runs under them
			for _, kept in { true, false } do
				test(
					`right column: {screen.name} at {setting}, {if kept then "inside" else "under"} the notch`,
					function()
						local phone = Phone.layout(screen, setting)
						local safe = {
							left = screen.notch,
							top = 0,
							right = screen.width - screen.notch,
							bottom = screen.height - screen.home,
						}
						local gui = {
							left = if kept then safe.left else 0,
							top = Phone.TOP_BAR,
							right = if kept then safe.right else screen.width,
							bottom = if kept then safe.bottom else screen.height,
						}
						local layout = TouchLayout.compute(gui, safe, SIZES, phone.uiScale, {
							top = phone.touchTop,
							width = phone.touchWidth,
							gap = phone.touchGap,
							column = phone.sideColumn,
						})
						check.truthy(layout.width >= 44 and layout.height >= 44, "a thumb's size")
						local squaresEnd = phone.touchTop - phone.touchGap
						local before = squaresEnd
						local over = layout.turnOverView
						for _, spot in { layout.view, layout.lock, if over then nil else layout.turn } do
							local top = gui.top + spot.y
							check.truthy(top >= before + phone.touchGap - 1e-6, "under what's above it")
							before = top + layout.height
						end
						check.truthy(before <= safe.bottom, `the column ends at {before}`)
						if over then
							-- On the smallest phones Turn takes View's place in the column (beside Lock is over the
							-- table, tests/touchclear.spec), and View hides while it shows
							check.equal(layout.turn.x, layout.view.x)
							check.equal(layout.turn.y, layout.view.y)
							local shown = TouchLayout.shown(true, true, true, true, true)
							check.truthy(shown.turn and shown.cancel and not shown.view)
							check.truthy(
								TouchLayout.shown(true, true, true, false, true).view,
								"View back for the rest"
							)
						else
							check.equal(layout.turn.x, layout.lock.x, "Turn under Lock")
						end
						for _, spot in { layout.view, layout.viewNormal } do
							local left = gui.left + spot.x
							check.truthy(left >= safe.right - phone.sideColumn, "inside the column, off the table")
							check.truthy(left + layout.width <= safe.right, "off the notch")
						end
						local normal = gui.top + layout.viewNormal.y
						check.truthy(normal >= squaresEnd, `the normal view's View at {normal}, under the squares`)
						check.truthy(normal + layout.height <= screen.height - JUMP, "above the jump button")
					end
				)
			end
		end
	end

	for _, screen in SCREENS do
		for _, side in { "left", "right", "both" } do
			for _, scale in { 0.8, 1, 1.25 } do
				-- Whether Roblox already keeps the ScreenGui off the notch, or it runs under it
				for _, kept in { true, false } do
					test(`{screen.name}, notch {side}, UI {scale}, {if kept then "inside" else "under"} it`, function()
						local safe = {
							left = if side ~= "right" then screen.notch else 0,
							top = 0,
							right = screen.width - (if side ~= "left" then screen.notch else 0),
							bottom = screen.height - screen.home,
						}
						local gui = {
							left = if kept then safe.left else 0,
							top = TOP_BAR,
							right = if kept then safe.right else screen.width,
							bottom = if kept then safe.bottom else screen.height,
						}
						local layout = TouchLayout.compute(gui, safe, SIZES, scale)
						check.truthy(layout.width >= 44 and layout.height >= 44, "a thumb's size")
						local function box(name: string, spot: TouchLayout.Spot): Box
							return {
								name = name,
								left = gui.left + spot.x,
								top = gui.top + spot.y,
								right = gui.left + spot.x + layout.width,
								bottom = gui.top + spot.y + layout.height,
							}
						end
						local column = { box("View", layout.view), box("Lock", layout.lock), box("Turn", layout.turn) }
						local normal = box("View in the normal view", layout.viewNormal)
						for _, each in { column[1], column[2], column[3], normal } do
							check.truthy(
								each.left >= safe.left and each.right <= safe.right,
								`{each.name} off the notch`
							)
							check.truthy(
								each.top >= gui.top and each.bottom <= safe.bottom,
								`{each.name} on the screen`
							)
						end
						check.truthy(column[1].bottom <= column[2].top and column[2].bottom <= column[3].top, "apart")
						check.truthy(column[2].left >= safe.left + SIZES.meter * scale, "clear of the meter")
						check.truthy(normal.bottom <= screen.height - JUMP, "above the jump button")
					end)
				end
			end
		end
	end
end
