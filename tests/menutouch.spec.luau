--!strict
-- The menus on a phone (Client/Panel, KitMaths.menuScale, Theme.Phone): every button, tab and tile in a panel is at
-- least 44 points as drawn, and the rows of them still fit their card. Theme needs Roblox's Color3, so its numbers are
-- read from its source.
local fs = require("@lune/fs")
local KitMaths = require("../src/Client/KitMaths")
local function readCode(path: string): string
	return (string.gsub(fs.readFile(path), "\r\n", "\n"))
end

local source = string.gsub(fs.readFile("src/Shared/Theme.luau"), "\r\n", "\n")
local function number(section: string, key: string): number
	local from = assert(string.find(source, `\n\t{section} = \{\n`, 1, true), section)
	return assert(tonumber(string.match(source, `\n\t\t{key} = ([%d%.]+),`, from)), `Theme.{section}.{key}`)
end
local function menu(key: string): number
	return number("Menu", key)
end
local function phone(key: string): number
	return number("Phone", key)
end
-- A Vector2's X and Y
local function pair(key: string): (number, number)
	local x, y = string.match(source, `\n\t\t{key} = Vector2%.new%((%d+), (%d+)%)`)
	return assert(tonumber(x), key), assert(tonumber(y), key)
end

local LOOK = {
	DesignHeight = menu("DesignHeight"),
	MinScale = menu("MinScale"),
	ScreenShare = menu("ScreenShare"),
}
local SCREENS = {
	{ name = "568 x 320", width = 568, height = 320 },
	{ name = "667 x 375", width = 667, height = 375 },
	{ name = "812 x 375 with a notch and home bar", width = 724, height = 354 },
	{ name = "800 x 360", width = 800, height = 360 },
	{ name = "800 x 360 with a notch and home bar", width = 712, height = 339 },
	{ name = "960 x 432", width = 960, height = 432 },
}
local PANELS = {
	Play = menu("PlayWidth"),
	Shop = menu("ShopWidth"),
	Inventory = menu("InventoryWidth"),
	Collection = menu("CollectionWidth"),
	Settings = menu("SettingsWidth"),
	End = menu("EndWidth"),
}
local TARGET = phone("Target")
local TALL = phone("MenuTarget")
local WIDEST = phone("MenuWidth")

return function(test, check)
	local function each(run: (scale: number, panel: string, name: string) -> ())
		for _, screen in SCREENS do
			for panel, width in PANELS do
				-- The narrower screen under Roblox's top bar is the panel's own; on a phone Panel.new lays it out no
				-- wider than Theme.Phone.MenuWidth (U24)
				local scale = KitMaths.menuScale(screen.width, screen.height - 58, 1, math.min(width, WIDEST), LOOK)
				run(scale, panel, `{panel} at {screen.name}`)
			end
		end
	end
	local function scaleOf(width: number, screen: any): number
		return KitMaths.menuScale(screen.width, screen.height - 58, 1, math.min(width, WIDEST), LOOK)
	end

	test("menus on a phone: every button, tab and row is at least 44 points tall", function()
		each(function(scale, _, name)
			check.truthy(TALL * scale >= TARGET, `{name}: {TALL * scale}`)
		end)
	end)

	test("menus on a phone: and at least 44 points wide", function()
		local join, row = pair("PlayJoin"), pair("RowButton")
		local pad, gap, strip = menu("Padding"), menu("Gap"), menu("TabStripPadding")
		for _, screen in SCREENS do
			local play, shop = scaleOf(PANELS.Play, screen), scaleOf(PANELS.Shop, screen)
			local inventory, collection = scaleOf(PANELS.Inventory, screen), scaleOf(PANELS.Collection, screen)
			local widths = {
				Join = join * play,
				["Quick Play 2v2"] = ((PANELS.Play - 2 * pad) * (1 - menu("PlayQuickShare")) - gap) * play,
				["a Shop tab, of six"] = ((PANELS.Shop - 2 * pad) / 6 - 2 * strip) * shop,
				["a Shop card's buy button"] = ((PANELS.Shop - 2 * pad) / menu("ShopDailyColumns") - 26) * shop,
				["an Inventory filter"] = menu("FilterWidth") * inventory,
				["an Inventory tile"] = menu("InventoryTile") * inventory,
				Equip = row * inventory,
				["a loadout square"] = menu("LoadoutSlot") * collection,
				["an ability's button"] = row * collection,
				["a setting's choice"] = menu("ChoiceWidth") * scaleOf(PANELS.Settings, screen),
				["a setting's toggle"] = math.max(menu("ToggleWidth"), TALL) * scaleOf(PANELS.Settings, screen),
				["an end screen button"] = phone("EndButtonWidth") * scaleOf(PANELS.End, screen),
			}
			for what, wide in widths do
				check.truthy(wide >= TARGET, `{what} at {screen.name}: {wide}`)
			end
		end
	end)

	test("menus on a phone: the taller buttons still fit their rows and cards", function()
		local pad, gap = menu("Padding"), menu("Gap")
		check.truthy(
			3 * phone("EndButtonWidth") + 2 * 2 * gap <= PANELS.End - 2 * pad,
			"the end screen's three buttons"
		)
		-- A box's card: Open over Buy, beside its words
		check.truthy(2 * TALL + gap / 2 <= menu("ShopWideHeight") - 2 * menu("ShopCardPadding"), "a box's two buttons")
	end)

	test("menus on a phone: a reveal's card fits the screen with thumb-sized buttons", function()
		-- buildCard's pieces, with a line of words on two lines; the font's lines are under 1.2 of its size
		local words = menu("RevealNewSize")
			+ menu("RevealNameSize")
			+ menu("RevealRaritySize")
			+ 3 * menu("RevealLineSize")
		local tall = 4 * menu("AbilitiesIntroPadding") + phone("RevealIcon") + 1.2 * words + TALL + 6 * menu("Gap")
		for _, screen in SCREENS do
			local scale = math.min(1, screen.height * LOOK.ScreenShare / tall)
			-- RewardReveal's fit raises the buttons so they stay Target on screen however small the card is (U24)
			local buttons = math.max(TALL * scale, TARGET)
			check.truthy(buttons >= TARGET, `{screen.name}: buttons {buttons}`)
			check.truthy(
				string.find(
					readCode("src/Client/RewardReveal.luau"),
					"math.ceil(Theme.Phone.Target / math.max(fitted, 0.01))",
					1,
					true
				),
				"the reveal's buttons keep Target on screen"
			)
			check.truthy(tall * scale <= screen.height, screen.name)
		end
	end)

	test("menus on a phone: no panel sizes a button by its PC height alone", function()
		local files = {
			"Panel",
			"PlayPanel",
			"ShopPanel",
			"CosmeticShop",
			"InventoryPanel",
			"AbilitiesPanel",
			"SettingsPanel",
			"EndScreen",
		}
		local heights = {
			"ButtonHeight",
			"TabHeight",
			"FilterHeight",
			"ChoiceHeight",
			"PlayQuickHeight",
			"PlayQuickSecondHeight",
			"PlayJoin%.Y",
			"RowButton%.Y",
		}
		for _, file in files do
			local code = fs.readFile(`src/Client/{file}.luau`)
			for _, height in heights do
				local all = select(2, string.gsub(code, `menu%.{height}%f[%W]`, ""))
				local grown = select(2, string.gsub(code, `Panel%.touch%(menu%.{height}%)`, ""))
				check.equal(grown, all, `{file}: menu.{height}`)
			end
		end
	end)
end
