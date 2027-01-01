--!strict
-- A box's chances, one line per rarity (Client/OddsLines, U31)
local OddsLines = require("../src/Client/OddsLines")

return function(test, check)
	test("one line per rarity, in the rarities' order, with its share and its items", function()
		local lines = OddsLines.lines({
			{ name = "Neon Set", rarity = "Rare", chance = 0.15 },
			{ name = "Maple", rarity = "Common", chance = 0.2 },
			{ name = "Walnut", rarity = "Common", chance = 0.2 },
			{ name = "Pastel", rarity = "Common", chance = 0.2 },
			{ name = "Stardust", rarity = "Uncommon", chance = 0.25 },
		})
		check.equal(#lines, 3)
		check.equal(lines[1], "Common 60%: Maple, Walnut, Pastel")
		check.equal(lines[2], "Uncommon 25%: Stardust")
		check.equal(lines[3], "Rare 15%: Neon Set")
	end)

	test("unequal items in a rarity keep their own chances, and fractions show one decimal", function()
		local lines = OddsLines.lines({
			{ name = "Sparks", rarity = "Epic", chance = 0.025 },
			{ name = "Comet", rarity = "Epic", chance = 0.05 },
		})
		check.equal(lines[1], "Epic 7.5%: Sparks 2.5%, Comet 5%")
		check.equal(OddsLines.percent(1 / 3), "33.3%")
		check.equal(#OddsLines.lines({}), 0)
	end)
end
