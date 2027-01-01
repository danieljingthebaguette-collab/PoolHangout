--!strict
-- The rarity words on cream cards (Theme.Menu.RarityText, U27) read at body-text contrast: at least 4.5:1 against the
-- kit's Band, the reveal card's colour, checked from Theme's source (Theme needs Roblox's Color3 to load).
local fs = require("@lune/fs")

local theme = string.gsub(fs.readFile("src/Shared/Theme.luau"), "\r\n", "\n")

local function rgb(text: string): { number }
	local r, g, b = string.match(text, "Color3%.fromRGB%((%d+),%s*(%d+),%s*(%d+)%)")
	assert(r and g and b, "no colour in " .. text)
	return { tonumber(r) :: number, tonumber(g) :: number, tonumber(b) :: number }
end

local function luminance(c: { number }): number
	local function channel(v: number): number
		local s = v / 255
		return if s <= 0.03928 then s / 12.92 else ((s + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * channel(c[1]) + 0.7152 * channel(c[2]) + 0.0722 * channel(c[3])
end

return function(test, check)
	test("each rarity's words read on the reveal card at 4.5:1 or more", function()
		local band = rgb(assert(string.match(theme, "local KIT_BAND = ([^\n]+)")))
		local block = assert(string.match(theme, "RarityText = (%b{})"), "no RarityText")
		local count = 0
		for name, colour in string.gmatch(block, "(%a+) = (Color3%.fromRGB%b())") do
			local a, b = luminance(band), luminance(rgb(colour))
			local ratio = (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05)
			check.truthy(ratio >= 4.5, `{name} is {ratio}:1`)
			count += 1
		end
		check.equal(count, 4)
	end)
end
