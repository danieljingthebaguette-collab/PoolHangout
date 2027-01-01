--!strict
-- M30-M32: the cards under the top bar (Client/Banner's line and big moments, Client/ItemName's ability card) never cover
-- the table's felt or its pockets' mouths at rest in the top-down view, and the table keeps its size wherever it already cleared.
-- Client/MomentMaths decides; this feeds it as Client/MomentSlot does, from Theme's numbers and the phone layout.
-- Set PRINT for the numbers.
local fs = require("@lune/fs")
local Config = require("../src/Shared/Config")
local MomentMaths = require("../src/Client/MomentMaths")
local Phone = require("./touchphone")

local PRINT = false

type Rect = { x: number, y: number, w: number, h: number }

local function code(path: string): string
	return (string.gsub(fs.readFile(path), "\r\n", "\n"))
end

-- The felt and its rails on screen with `extra` kept clear at the top
local function tableRect(input: MomentMaths.Input, extra: number): Rect
	local perStud, railTop = MomentMaths.table(input, extra)
	local tanWidth = input.tanHalf * input.width / input.height
	local above = math.max(
		input.fitLength / (tanWidth * (1 - (input.left + input.right) / input.width)),
		input.fitWidth / (input.tanHalf * (1 - (input.top + extra + input.bottom) / input.height))
	)
	local lift = above / (above - input.railHeight)
	local across = input.left + (input.width - input.left - input.right) / 2
	local half = input.clearLength * perStud * lift
	return { x = across - half, y = railTop, w = 2 * half, h = 2 * input.clearWidth * perStud * lift }
end

local function cardRect(at: MomentMaths.Place, size: MomentMaths.Card, k: number): Rect
	return { x = at.x - size.w * k / 2, y = at.y, w = size.w * k, h = size.h * k }
end

local function intersects(a: Rect, b: Rect): boolean
	return math.min(a.x + a.w, b.x + b.w) > math.max(a.x, b.x) and math.min(a.y + a.h, b.y + b.h) > math.max(a.y, b.y)
end

local SCREENS: { Phone.Screen } = {
	{ name = "PC 1920x1080", width = 1920, height = 1080, touch = false, notch = 0, home = 0 },
	{ name = "PC 1366x768", width = 1366, height = 768, touch = false, notch = 0, home = 0 },
	{ name = "PC 812x623", width = 812, height = 623, touch = false, notch = 0, home = 0 },
	{ name = "Phone 667x375", width = 667, height = 375, touch = true, notch = 0, home = 0 },
	{ name = "Phone 812x375", width = 812, height = 375, touch = true, notch = 44, home = 21 },
	{ name = "Phone 568x320", width = 568, height = 320, touch = true, notch = 0, home = 0 },
	{ name = "Tablet 1024x768", width = 1024, height = 768, touch = true, notch = 0, home = 0 },
	{ name = "Tablet 1366x1024", width = 1366, height = 1024, touch = true, notch = 0, home = 20 },
}

local NAMES = { "banner", "result", "line", "ability" }

return function(test, check)
	for _, screen in SCREENS do
		for _, setting in { 0.8, 1, 1.25 } do
			local name = `{screen.name} at {setting}`
			local input = Phone.momentInput(screen, setting)
			local slots = MomentMaths.compute(input)
			local cards = if slots.compact then input.compact else input.cards
			local before = MomentMaths.table(input, 0)
			local after = MomentMaths.table(input, slots.extraTop)
			local felt = tableRect(input, slots.extraTop)
			local rects: { [string]: Rect } = {}
			for _, card in NAMES do
				local at = if card == "ability" then slots.ability else slots.banner
				rects[card] = cardRect(at, (cards :: any)[card], (slots.scales :: any)[card])
			end
			if PRINT then
				print(
					string.format(
						"%-24s %-6s %-7s felt %4.0f -> %4.0f (%+.1f%%) extra %3d  banner %.2f ability %.2f",
						name,
						slots.mode,
						if slots.compact then "compact" else "full",
						Config.Table.Length * before,
						Config.Table.Length * after,
						(after / before - 1) * 100,
						slots.extraTop,
						slots.scales.banner,
						slots.scales.ability
					)
				)
			end
			test(`no card covers the felt or its pockets' mouths at rest: {name}`, function()
				for card, rect in rects do
					check.truthy(not intersects(rect, felt), card)
				end
			end)
			test(`no card covers the top bar's cards, the clock or Leave: {name}`, function()
				local hud = (input :: any).hud
				for what, area in { cards = hud.cards, clock = hud.clock, leave = hud.leave } do
					for card, rect in rects do
						check.truthy(not intersects(rect, area), `{card} over the {what}`)
					end
				end
			end)
			test(`the table only shrinks once the cards are at their smallest readable size: {name}`, function()
				check.truthy(after <= before + 1e-9, "never grows")
				if 1 - after / before > 1e-9 then
					check.equal(slots.mode, "under")
					local smallest = false
					local lowest = 0
					for _, card in NAMES do
						local c = (cards :: any)[card]
						local k = (slots.scales :: any)[card]
						smallest = smallest or math.abs(k - c.least) < 1e-9
						lowest = math.max(lowest, c.h * k)
					end
					check.truthy(smallest, "a card not at its smallest")
					local _, clearTop = MomentMaths.table(input, slots.extraTop - 1)
					check.truthy(clearTop - input.gap < slots.banner.y + lowest, "a pixel less would reach the cards")
				end
			end)
			test(`every card stays readable and on screen: {name}`, function()
				for card, rect in rects do
					local k = (slots.scales :: any)[card]
					check.truthy(k >= (cards :: any)[card].least - 1e-9, `{card} {k}`)
					check.truthy(rect.x >= 0 and rect.x + rect.w <= screen.width and rect.y >= 0, `{card} on screen`)
				end
			end)
			if slots.mode == "beside" then
				test(`beside the top bar, the cards keep clear of Leave and Roblox's buttons: {name}`, function()
					for card, rect in rects do
						if card == "ability" then
							check.truthy(rect.x >= input.besideLeft - 1e-6, card)
						else
							check.truthy(rect.x + rect.w <= input.besideRight + 1e-6, card)
						end
					end
				end)
			end
		end
	end

	-- M32's target: at UI 1 no phone, and no 1366 x 768 screen, loses more than 3% of its table
	test("at UI 1, phones and 1366 x 768 keep at least 97% of their table", function()
		for _, screen in { SCREENS[2], SCREENS[4], SCREENS[5], SCREENS[6] } do
			local input = Phone.momentInput(screen, 1)
			local slots = MomentMaths.compute(input)
			local shrunk = 1 - MomentMaths.table(input, slots.extraTop) / MomentMaths.table(input, 0)
			check.truthy(shrunk <= 0.03 + 1e-9, `{screen.name}: {shrunk * 100}%`)
		end
	end)

	-- Where the screen is wider than the table, the room under the bar is free: the table only moves down
	test("tablets and wide PCs keep their table's size", function()
		for _, screen in { SCREENS[1], SCREENS[7], SCREENS[8] } do
			for _, setting in { 0.8, 1, 1.25 } do
				local input = Phone.momentInput(screen, setting)
				local slots = MomentMaths.compute(input)
				check.equal(MomentMaths.table(input, slots.extraTop), MomentMaths.table(input, 0))
			end
		end
	end)

	test("the compact cards only show where the full ones would shrink the table", function()
		for _, screen in SCREENS do
			for _, setting in { 0.8, 1, 1.25 } do
				local input = Phone.momentInput(screen, setting)
				local slots = MomentMaths.compute(input)
				if slots.compact then
					input.compact = input.cards
					local full = MomentMaths.compute(input)
					check.truthy(
						MomentMaths.table(input, full.extraTop) < MomentMaths.table(input, 0),
						`{screen.name} at {setting}`
					)
				end
			end
		end
	end)

	test("the cards always sit under the top bar, 8 px below its cards, unless beside it", function()
		for _, screen in SCREENS do
			for _, setting in { 0.8, 1, 1.25 } do
				local input = Phone.momentInput(screen, setting)
				local slots = MomentMaths.compute(input)
				if slots.mode ~= "beside" then
					check.equal(slots.mode, "under")
					check.equal(slots.banner.y, input.under)
					check.equal(slots.ability.y, input.under)
				end
			end
		end
	end)

	test("the top-down view, the banner and the ability card all read MomentSlot", function()
		local view = code("src/Client/TopDownView.luau")
		check.truthy(string.find(view, "padTop += MomentSlot.get().extraTop", 1, true), "the framing")
		check.truthy(string.find(view, "local reserves = MomentSlot.reserves", 1, true), "one set of reserves")
		-- The shot camera's views keep their reserves: only the top-down framing adds the room
		local _, count = string.gsub(view, "MomentSlot.get%(%)", "")
		check.equal(count, 1)
		local banner = code("src/Client/Banner.luau")
		check.truthy(string.find(banner, "local slots = MomentSlot.get()", 1, true))
		check.truthy(string.find(banner, "MomentSlot.onChanged(place)", 1, true))
		check.truthy(string.find(banner, "big.setCompact(slots.compact)", 1, true), "the compact big moments")
		local item = code("src/Client/ItemName.luau")
		check.truthy(string.find(item, "local slots = MomentSlot.get()", 1, true))
		check.truthy(string.find(item, "layout(slots.compact)", 1, true), "the compact ability card")
		check.equal(string.find(item, "Banner.reach", 1, true), nil, "never stacked under the banner")
	end)
end
