--!strict
-- The table HUD's sizes (Client/HudMaths): the sunk-ball tray holds all 15 balls, in a small window too.
local fs = require("@lune/fs")
local HudMaths = require("../src/Client/HudMaths")

-- Theme needs Roblox's Color3, so its numbers are read from the source
local source = string.gsub(fs.readFile("src/Shared/Theme.luau"), "\r\n", "\n")
local function number(section: string, key: string): number
	local from = assert(string.find(source, `\n\t{section} = \{\n`, 1, true), section)
	return assert(tonumber(string.match(source, `\n\t\t{key} = ([%d%.]+),`, from)), `Theme.{section}.{key}`)
end

local padding = number("Ui", "Padding")
local rows = number("Ui", "HintRows")
local hints = rows * number("Controls", "Height") + (rows - 1) * number("Controls", "Gap")
local sizes = {
	padding = padding,
	leaveHeight = number("Ui", "ButtonHeight"),
	-- As Hints.bottomBand works it out on a PC
	bottomBand = math.max(number("Ui", "ButtonHeight"), hints) + 2 * padding,
	width = number("Ui", "TrayWidth"),
	gap = number("Ui", "TrayGap"),
}

return function(test, check)
	test("tray: all 15 balls fit in an 1100 x 580 window at every UI scale, big enough to read", function()
		for scale = 0.8, 1.25, 0.05 do
			local tray = HudMaths.tray(580, scale, sizes)
			local stack = 15 * tray.ball + 14 * sizes.gap + 2 * padding
			check.truthy(stack <= tray.height + 1e-6, `{stack} px of balls in {tray.height} at {scale}`)
			check.truthy(tray.ball >= 20, `balls {tray.ball} px at {scale}`)
		end
	end)

	test("tray: stays between Leave and the hints at every UI scale", function()
		for _, height in { 580, 720, 1080 } do
			for scale = 0.8, 1.25, 0.05 do
				local tray = HudMaths.tray(height, scale, sizes)
				check.truthy(tray.top >= padding + sizes.leaveHeight * scale, `under Leave at {height}, {scale}`)
				check.truthy(
					tray.top + tray.height <= height - sizes.bottomBand * scale + 1e-6,
					`over the hints at {height}, {scale}`
				)
			end
		end
	end)

	test("tray: a tall window's balls stop at the tray's width", function()
		check.near(HudMaths.tray(1080, 1, sizes).ball, 0.8 * sizes.width, 1e-9)
	end)
end
