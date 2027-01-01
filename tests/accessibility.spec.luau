--!strict
-- M25: an accessibility pass from the source, phones first.
-- (1) Text on screen at 568 x 320, each size times the scale its screen draws it at, against 11 points.
-- (2) The rarity words' contrast on every cream surface they sit on (revealcontrast.spec covers Theme.Menu.RarityText
--     itself; this checks which colour each tile uses).
-- (3) Reduced motion and the effects level reach the game-feel moments and the reveals.
-- (4) The photosensitive rule for FeelBudget's screen flashes.
-- Sizes and colours are read from Theme's source (Theme needs Roblox to load). What only UI's files can fix is listed
-- in KNOWN with its request (M25's report); a test fails when one is fixed, so the list stays true.
local fs = require("@lune/fs")
local KitMaths = require("../src/Client/KitMaths")
local EffectBudget = require("../src/Shared/EffectBudget")

local theme = string.gsub(fs.readFile("src/Shared/Theme.luau"), "\r\n", "\n")
local function code(path: string): string
	return (string.gsub(fs.readFile(path), "\r\n", "\n"))
end

-- A number by its path in Theme ("Menu.ShopTagSize", "ProgressUi.EndRewards.TagSize"), each level one tab deeper
local function num(path: string): number
	local at = 1
	local parts = string.split(path, ".")
	for depth, key in parts do
		local tabs = string.rep("\t", depth)
		if depth < #parts then
			local _, finish = string.find(theme, "\n" .. tabs .. key .. " = {\n", at, true)
			assert(finish, `Theme.{path}: {key} not found`)
			at = finish
		else
			local value = string.match(theme, "\n" .. tabs .. key .. " = ([%d%.]+)", at)
			return (assert(tonumber(value), `Theme.{path} not found`))
		end
	end
	error("empty path")
end

local LEAST = 11
-- 568 x 320 under Roblox's 58-point top bar; panels at most Theme.Phone.MenuWidth wide (Panel.new)
local ROOM_X, ROOM_Y = 568, 320 - 58
local MENU =
	{ DesignHeight = num("Menu.DesignHeight"), MinScale = num("Menu.MinScale"), ScreenShare = num("Menu.ScreenShare") }
local function panel(width: number): number
	return KitMaths.menuScale(ROOM_X, ROOM_Y, 1, math.min(width, num("Phone.MenuWidth")), MENU)
end
local WIDE = panel(num("Menu.ShopWidth")) -- the Shop and the Inventory (760 on a phone)
local NARROW = panel(num("Menu.CollectionWidth")) -- Abilities and Profile; Play, Settings and the end screen match

type Text = { path: string, scale: number, where: string }
local TEXTS: { Text } = {
	{ path = "Menu.BandTextSize", scale = WIDE, where = "a band's name, in every panel" },
	{ path = "Menu.FilterTextSize", scale = WIDE, where = "Inventory filters" },
	{ path = "Menu.ShopOddsSize", scale = WIDE, where = "Shop odds" },
	{ path = "Menu.ShopSoonSize", scale = WIDE, where = "Shop price box" },
	{ path = "Menu.ShopCountdownSize", scale = WIDE, where = "the daily countdown" },
	{ path = "Menu.ShopKindSize", scale = WIDE, where = "a Shop tile's kind" },
	{ path = "Menu.ShopNoteTagSize", scale = WIDE, where = "the Shop's money note tag" },
	{ path = "Menu.ShopTagSize", scale = WIDE, where = "a Shop preview's kind tag" },
	{ path = "Menu.RarityTagSize", scale = WIDE, where = "a Shop tile's rarity" },
	{ path = "Menu.InventoryNameSize", scale = WIDE, where = "an Inventory tile's name" },
	{ path = "Menu.InventoryNewSize", scale = WIDE, where = "an Inventory tile's NEW tag" },
	{ path = "Menu.ToggleTextSize", scale = NARROW, where = "Settings' ON/OFF" },
	{ path = "Menu.PlayTagTextSize", scale = NARROW, where = "the Play panel's table tags" },
	{ path = "Menu.LoadoutKeySize", scale = NARROW, where = "the Abilities loadout key" },
	{ path = "Menu.EndColumnSize", scale = NARROW, where = "the end screen's column names" },
	{ path = "Menu.Ribbon.ReasonSize", scale = NARROW, where = "an end screen award's reason" },
	{ path = "ProgressUi.EndRewards.TagSize", scale = NARROW, where = "the end screen rewards' tags" },
	{ path = "ProgressUi.EndRewards.TextSize", scale = NARROW, where = "the end screen rewards' lines" },
	{ path = "ProgressUi.Mastery.TagSize", scale = NARROW, where = "a mastery row's tag" },
	{ path = "ProgressUi.Profile.TileNameSize", scale = NARROW, where = "a Profile tile's name" },
	{ path = "ProgressUi.Profile.MasteryTextSize", scale = NARROW, where = "the Profile's mastery lines" },
	{ path = "ProgressUi.Level.BadgeLabelSize", scale = num("Phone.LevelScale"), where = "the level card's LEVEL" },
	{ path = "ProgressUi.NextUp.MinTextSize", scale = num("Phone.LevelScale"), where = "Next up, shrunk to fit" },
	{ path = "Controls.TextSize", scale = num("Phone.HintScale"), where = "a hint's words" },
	{ path = "Controls.KeyTextSize", scale = num("Phone.HintScale"), where = "a hint's key word" },
	{ path = "Ui.ClockTurnTextSize", scale = num("Phone.TopBarScale"), where = "whose turn, under the clock" },
	{ path = "Ui.CardNameMinTextSize", scale = num("Phone.TopBarScale"), where = "a top bar name, shrunk to fit" },
	{ path = "Tutorial.StepTextSize", scale = num("Phone.TipScale"), where = "the tip card's STEP 2 OF 8" },
	{ path = "Tutorial.TipTextSize", scale = num("Phone.TipScale"), where = "the tip itself" },
}
-- Under 11 points on a 568 x 320 phone today: requests to UI in M25
local KNOWN_SMALL: { [string]: boolean } = {
	["Menu.ShopKindSize"] = true,
	["Menu.ShopNoteTagSize"] = true,
	["Menu.ShopTagSize"] = true,
	["Menu.RarityTagSize"] = true,
	["Menu.InventoryNameSize"] = true,
	["Menu.InventoryNewSize"] = true,
	["Menu.ToggleTextSize"] = true,
	["Menu.PlayTagTextSize"] = true,
	["Menu.EndColumnSize"] = true,
	["ProgressUi.EndRewards.TagSize"] = true,
	["ProgressUi.Mastery.TagSize"] = true,
	["ProgressUi.Level.BadgeLabelSize"] = true,
	["ProgressUi.NextUp.MinTextSize"] = true,
	["Controls.KeyTextSize"] = true,
	["Ui.ClockTurnTextSize"] = true,
	["Ui.CardNameMinTextSize"] = true,
	["Tutorial.StepTextSize"] = true,
}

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
local function ratio(a: { number }, b: { number }): number
	local x, y = luminance(a), luminance(b)
	return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
end

return function(test, check)
	test("text on a 568 x 320 phone is at least 11 points, or a known request", function()
		for _, text in TEXTS do
			local shown = num(text.path) * text.scale
			if KNOWN_SMALL[text.path] then
				check.truthy(shown < LEAST, `{text.path} ({text.where}) is {shown} pt now: take it off KNOWN_SMALL`)
			else
				check.truthy(shown >= LEAST - 1e-6, `{text.path} ({text.where}): {shown} pt`)
			end
		end
	end)

	test("rarity words on a cream tile use RarityText; the bright Rarity colours only on dark", function()
		local band = rgb(assert(string.match(theme, "local KIT_BAND = ([^\n]+)")))
		local dark = rgb(assert(string.match(theme, "local KIT_DARK = ([^\n]+)")))
		local bright = assert(string.match(theme, "\n\t\tRarity = (%b{})"))
		for name, colour in string.gmatch(bright, "(%a+) = (Color3%.fromRGB%b())") do
			check.truthy(ratio(rgb(colour), dark) >= 4.5, `{name} on a dark tag`)
			check.truthy(ratio(rgb(colour), band) < 4.5, `{name} on cream would be unreadable, so it must not be`)
		end
		-- The Inventory's detail and the reveal card use the dark words
		check.truthy(
			string.find(code("src/Client/InventoryPanel.luau"), "(menu.RarityText :: any)[cosmetic.rarity]", 1, true)
		)
		check.truthy(string.find(code("src/Client/RewardReveal.luau"), "(menu.RarityText :: any)[rarity]", 1, true))
		-- The Abilities panel's tag is on dark
		local abilities = code("src/Client/AbilitiesPanel.luau")
		check.truthy(string.find(abilities, "tag.BackgroundColor3 = colors.Dark", 1, true))
		-- Known: the Shop tile and the ability shop row put the bright colour on a Band card (requests in M25)
		check.truthy(
			string.find(
				code("src/Client/CosmeticShop.luau"),
				"menu.RarityTagSize, (menu.Rarity :: any)[cosmetic.rarity])",
				1,
				true
			),
			"CosmeticShop's tile: fixed? move it to the RarityText checks above"
		)
		check.truthy(
			string.find(
				code("src/Client/AbilityShop.luau"),
				"menu.RarityTagSize,\n\t\t\t\t(menu.Rarity :: any)[ability.rarity]",
				1,
				true
			),
			"AbilityShop's row: fixed? move it to the RarityText checks above"
		)
		-- ...and the ability shop's odds lines on their Band box
		local _, brightUses =
			string.gsub(code("src/Client/AbilityShop.luau"), "%(menu%.Rarity :: any%)%[ability%.rarity%]", "")
		check.equal(brightUses, 2, "AbilityShop's odds or row fixed? move it to the RarityText checks above")
	end)

	test("Reduced motion and the effects level reach the game-feel moments and the reveals", function()
		local feel = code("src/Client/GameFeel.luau")
		-- The foul pulse and the end-of-game glow are screen flashes: screenFlashes (off with Reduced motion, reduced
		-- flashing and minimal) and the shared flash count
		local _, pulses = string.gsub(feel, "\n%s*edgePulse%(", "")
		local _, gated = string.gsub(feel, "FeelBudget%.screenFlash%(%) then\n%s*edgePulse%(", "")
		check.truthy(pulses >= 2 and gated == pulses, `{gated} of {pulses} edge pulses go through screenFlash`)
		check.truthy(string.find(feel, "if FeelBudget.reduced() or not FeelBudget.begin(seconds) then", 1, true))
		-- FeelBudget's caps, slots and flashes are EffectLevel's (Shake hands them in)
		local shake = code("src/Client/Shake.luau")
		for _, hook in { "caps = EffectLevel.caps", "begin = EffectLevel.begin", "flash = EffectLevel.flash" } do
			check.truthy(string.find(shake, hook, 1, true), hook)
		end
		check.truthy(
			string.find(
				code("src/Client/FeelBudget.luau"),
				"return hooks.caps().screenFlashes and hooks.flash()",
				1,
				true
			)
		)
		-- The reveals: Reduced motion goes straight to the card, so the chest's bob, shakes and flash never play
		local reward = code("src/Client/RewardReveal.luau")
		check.truthy(
			string.find(reward, "run = function(step: (Reveal) -> ())\n\t\t\tif RewardReveal.reduced() then", 1, true)
		)
		-- Known: the box's cream flash (80% of the view) and its beams and halo ignore the effects level and the
		-- reduced flashing switch (request in M25): BoxReveal never asks EffectLevel
		check.equal(
			string.find(code("src/Client/BoxReveal.luau"), "EffectLevel", 1, true),
			nil,
			"fixed? assert it here"
		)
		-- RevealSlot is only which reveal holds the screen: nothing in it moves
		local slot = code("src/Client/RevealSlot.luau")
		check.equal(string.find(slot, "Tween", 1, true), nil)
		check.equal(string.find(slot, "Heartbeat", 1, true), nil)
	end)

	test("screen flashes never pass 3 a second, whatever rate is asked", function()
		for _, rate in { 1, 2, 3, 10 } do
			local flashes = EffectBudget.flashes()
			local worst = 0
			local times: { number } = {}
			-- Asked every frame at 60 fps for 5 seconds
			for frame = 0, 300 do
				local now = frame / 60
				if flashes.allow(now, rate) then
					table.insert(times, now)
				end
			end
			for i, at in times do
				local inSecond = 0
				for j = i, #times do
					if times[j] - at < 1 then
						inSecond += 1
					end
				end
				worst = math.max(worst, inSecond)
			end
			check.truthy(worst <= math.min(rate, 3), `rate {rate}: {worst} in a second`)
		end
	end)
end
