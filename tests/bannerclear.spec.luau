--!strict
-- M30: the cards under the top bar (Client/Banner's line and big moments, Client/ItemName's ability card) never cover
-- the table's felt or rails at rest in the top-down view, and the table keeps its size wherever it already cleared.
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

local function cardRect(at: MomentMaths.Place, size: MomentMaths.Size, scale: number?): Rect
	local k = scale or at.scale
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

return function(test, check)
	for _, screen in SCREENS do
		for _, setting in { 0.8, 1, 1.25 } do
			local name = `{screen.name} at {setting}`
			local input = Phone.momentInput(screen, setting)
			local slots = MomentMaths.compute(input)
			local before = MomentMaths.table(input, 0)
			local after = MomentMaths.table(input, slots.extraTop)
			local felt = tableRect(input, slots.extraTop)
			local bannerCard = cardRect(slots.banner, input.banner)
			local resultCard = cardRect(slots.banner, input.result, slots.resultScale)
			local abilityCard = cardRect(slots.ability, input.ability)
			local line = (input :: any).line
			local lineScale = math.min(slots.banner.scale, slots.room / line.w)
			local lineCard = cardRect(slots.banner, line, lineScale)
			if PRINT then
				print(
					string.format(
						"%-22s %-6s felt %4.0f -> %4.0f px (%+.1f%%) extra %3d  banner %.2f ability %.2f  banner bottom %5.1f rail top %5.1f",
						name,
						slots.mode,
						Config.Table.Length * before,
						Config.Table.Length * after,
						(after / before - 1) * 100,
						slots.extraTop,
						slots.banner.scale,
						slots.ability.scale,
						bannerCard.y + bannerCard.h,
						felt.y
					)
				)
			end
			test(`no card covers the felt or its rails at rest: {name}`, function()
				check.truthy(not intersects(bannerCard, felt), "the big moment's card")
				check.truthy(not intersects(resultCard, felt), "a result's card")
				check.truthy(not intersects(abilityCard, felt), "the ability card")
				check.truthy(not intersects(lineCard, felt), "the one-line banner")
			end)
			test(`no card covers the top bar's cards, the clock or Leave: {name}`, function()
				local hud = (input :: any).hud
				for what, rect in { cards = hud.cards, clock = hud.clock, leave = hud.leave } do
					check.truthy(not intersects(bannerCard, rect), `the big moment's card over the {what}`)
					check.truthy(not intersects(resultCard, rect), `a result's card over the {what}`)
					check.truthy(not intersects(abilityCard, rect), `the ability card over the {what}`)
					check.truthy(not intersects(lineCard, rect), `the one-line banner over the {what}`)
				end
			end)
			test(`the table only shrinks once the cards are at their smallest readable size: {name}`, function()
				check.truthy(after <= before + 1e-9, "never grows")
				local shrunk = 1 - after / before
				if shrunk > 1e-9 then
					check.equal(slots.mode, "under")
					check.truthy(
						math.abs(slots.banner.scale - input.bannerMin) < 1e-9
							or math.abs(slots.resultScale - input.resultMin) < 1e-9
							or math.abs(slots.ability.scale - input.abilityMin) < 1e-9,
						"a card not at its smallest"
					)
					local lowest = slots.banner.y
						+ math.max(
							input.banner.h * slots.banner.scale,
							input.result.h * slots.resultScale,
							input.ability.h * slots.ability.scale
						)
					local _, railTop = MomentMaths.table(input, slots.extraTop - 1)
					check.truthy(railTop - input.gap < lowest, "a pixel less would reach the cards")
				end
			end)
			test(`every card stays readable and on screen: {name}`, function()
				check.truthy(slots.banner.scale >= input.bannerMin - 1e-9, `banner {slots.banner.scale}`)
				check.truthy(slots.ability.scale >= input.abilityMin - 1e-9, `ability {slots.ability.scale}`)
				check.truthy(slots.resultScale >= input.resultMin - 1e-9, `result {slots.resultScale}`)
				for _, rect in { bannerCard, resultCard, abilityCard, lineCard } do
					check.truthy(rect.x >= 0 and rect.x + rect.w <= screen.width and rect.y >= 0, "on screen")
				end
			end)
			if slots.mode == "beside" then
				test(`beside the top bar, the cards keep clear of it, Leave and Roblox's buttons: {name}`, function()
					local barLeft, barRight = screen.width / 2 - input.barHalf, screen.width / 2 + input.barHalf
					check.truthy(bannerCard.x >= barRight and bannerCard.x + bannerCard.w <= input.besideRight)
					check.truthy(
						resultCard.x >= barRight - 1e-6 and resultCard.x + resultCard.w <= input.besideRight + 1e-6
					)
					check.truthy(lineCard.x >= barRight - 1e-6 and lineCard.x + lineCard.w <= input.besideRight + 1e-6)
					check.truthy(abilityCard.x + abilityCard.w <= barLeft and abilityCard.x >= input.besideLeft)
				end)
			end
		end
	end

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
		local item = code("src/Client/ItemName.luau")
		check.truthy(string.find(item, "local at = MomentSlot.get().ability", 1, true))
		check.equal(string.find(item, "Banner.reach", 1, true), nil, "never stacked under the banner")
	end)
end
