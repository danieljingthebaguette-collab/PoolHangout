--!strict
-- M28: every touch hint fits its label with no "…", measured with tests/textwidth (Roboto's advances, erring wide).
-- The hints are read from the source (ShotController's HINTS.touch and pick lines, AbilityInput's TOUCH_HINTS, the
-- pull's cancel row and the View reminder), and each row's room is Client/Hints': a phone's hintWidth from its layout
-- (568x320, 812x375 with a notch), Theme.Controls.TouchWidth on a tablet (812x623, 1024x768). A row is the name, its
-- key box and their margins, as Hints.hintRow lays it out.
local fs = require("@lune/fs")
local TextWidth = require("./textwidth")
local Phone = require("./touchphone")

local function code(path: string): string
	return (string.gsub(fs.readFile(path), "\r\n", "\n"))
end
local theme = code("src/Shared/Theme.luau")
local function controls(key: string): number
	local block = assert(string.match(theme, "\n\tControls = (%b{})"), "Theme.Controls")
	return assert(tonumber(string.match(block, "\n\t\t" .. key .. " = ([%d%.]+)")), `Theme.Controls.{key}`)
end
local C = {
	Padding = controls("Padding"),
	KeyInset = controls("KeyInset"),
	KeyBox = controls("KeyBox"),
	TextSize = controls("TextSize"),
	KeyTextSize = controls("KeyTextSize"),
	Width = controls("Width"),
	TouchWidth = controls("TouchWidth"),
}

-- Every { name, key } pair in a block of source
local function pairsIn(block: string, into: { { string } })
	for name, key in string.gmatch(block, '{ "([^"]+)", "([^"]+)" }') do
		table.insert(into, { name, key })
	end
end
local function hints(): { { string } }
	local list: { { string } } = {}
	local shot = code("src/Client/ShotController.luau")
	pairsIn(assert(string.match(shot, "\n\ttouch = (%b{})"), "HINTS.touch"), list)
	pairsIn(assert(string.match(shot, "\n\tcancel = (%b{})"), "HINTS.cancel"), list)
	-- The pick lines: each PICK_TEXT with "Tap", then Back
	local picks = assert(string.match(shot, "local PICK_TEXT: { %[string%]: string } = (%b{})"), "PICK_TEXT")
	for text in string.gmatch(picks, '= "([^"]+)"') do
		table.insert(list, { text, "Tap" })
	end
	table.insert(list, { "Back", "Tap Cancel" })
	local input = code("src/Client/AbilityInput.luau")
	pairsIn(assert(string.match(input, "local TOUCH_HINTS = (%b{})"), "TOUCH_HINTS"), list)
	-- The normal view's reminder, by touch
	table.insert(list, { "Watch from above", "View" })
	return list
end
-- How wide a row must be for `name` and `key` (Hints.hintRow): padding, the name, the gap, the key box, its inset
local function needs(name: string, key: string): number
	local box = math.max(C.KeyBox, TextWidth.measure(key, C.KeyTextSize) + C.Padding)
	return C.Padding + TextWidth.measure(name, C.TextSize) + C.Padding + box + C.KeyInset
end

return function(test, check)
	test("every touch hint fits its row on phones and tablets", function()
		local list = hints()
		local shot = code("src/Client/ShotController.luau")
		check.truthy(
			string.find(shot, 'HINTS.touch.picking[kind] = { { text, "Tap" }, { "Back", "Tap Cancel" } }', 1, true),
			"the pick lines are read as they're built"
		)
		check.truthy(#list >= 15, `{#list} touch hints read`)
		local rooms = {}
		for _, screen in
			{
				{ name = "568x320", width = 568, height = 320, touch = true, notch = 0, home = 0 },
				{ name = "812x375 (notch, home bar)", width = 812, height = 375, touch = true, notch = 44, home = 21 },
			}
		do
			for _, setting in { 0.8, 1, 1.25 } do
				table.insert(
					rooms,
					{ name = `{screen.name} at {setting}`, width = Phone.layout(screen, setting).hintWidth }
				)
			end
		end
		table.insert(rooms, { name = "tablets (812x623, 1024x768)", width = C.TouchWidth })
		for _, entry in list do
			local wide = needs(entry[1], entry[2])
			for _, room in rooms do
				check.truthy(
					wide <= room.width,
					`"{entry[1]} · {entry[2]}" needs {wide}, {room.name} has {room.width}`
				)
			end
		end
	end)

	test("GAME_SPEC's phone hint is the one the game shows", function()
		local shot = code("src/Client/ShotController.luau")
		check.truthy(string.find(shot, '{ "Pull anywhere", "Tap Lock" }', 1, true))
		check.truthy(string.find(code("docs/GAME_SPEC.md"), '"Pull anywhere · Tap Lock"', 1, true))
		-- The long one no longer fits a tablet's row, which is why it changed
		check.truthy(needs("Lock aim to pull from anywhere", "Tap Lock") > C.TouchWidth)
	end)

	test("Hints gives touch rows the touch width, off a phone", function()
		local source = code("src/Client/Hints.luau")
		check.truthy(
			string.find(
				source,
				"return if phone then phone.hintWidth elseif Device.isTouch() then C.TouchWidth else C.Width",
				1,
				true
			)
		)
		local _, sized = string.gsub(source, "UDim2%.fromOffset%(rowWidth%(%), C%.Height%)", "")
		check.truthy(sized >= 3, "every row, the reminder's too")
		check.equal(string.find(source, "UDim2.fromOffset(C.Width, C.Height)", 1, true), nil)
	end)

	test("a tablet's touch column stays clear of the ability squares", function()
		local abilities = Phone.abilities
		local ui = Phone.ui
		for _, screen in { { 812, 623 }, { 1024, 768 }, { 1366, 1024 } } do
			for _, s in { 0.8, 1, 1.25 } do
				local squares = abilities.BarWidth * (screen[2] / abilities.DesignHeight * s)
				local squaresRight = screen[1] / 2 + squares / 2
				local columnLeft = screen[1] - (ui.TrayReserve - ui.TrayWidth) / 2 - C.TouchWidth * s
				check.truthy(
					columnLeft >= squaresRight,
					`{screen[1]}x{screen[2]} at {s}: {columnLeft} < {squaresRight}`
				)
			end
		end
	end)
end
