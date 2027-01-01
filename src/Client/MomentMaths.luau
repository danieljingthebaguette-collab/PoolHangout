--!strict
-- Where the cards under the top bar go in the top-down view (M30-M32): Banner's line and big moments (FOUL!,
-- TIME'S UP!, callouts, results) and ItemName's ability card. Pure Luau, so Lune tests it (tests/bannerclear.spec).
-- No card covers the table's felt or its pockets' mouths at rest, or the top bar's cards, the clock or Leave.
-- In order:
--   1. "under": under the top bar, as STYLE.md has it, at full size, when the framing leaves the room, moving the
--      table down if that costs it nothing (where the screen is wider than the table);
--   2. "beside": in the top band, the banner right of the top bar's cards and the ability card left of them, when
--      all fit at a readable size (wide screens, where the table fills the height);
--   3. "under", each card shrunk to the band between the bar and the table, down to its smallest readable size;
--   4. "under" at that smallest size, with the table moved down only as far as it needs: the only step that shrinks
--      the table.
-- Where the full cards would shrink the table, their compact forms (a title and one short line; the ability's name
-- without its description) go through the same steps, and whichever shrinks the table less is used.
-- The choice hangs on the screen and the UI scale, never on whether a card is up, so the table never jumps.

local MomentMaths = {}

export type Size = { w: number, h: number }

-- One card as drawn now at scale 1, and the smallest scale it stays readable at
export type Card = { w: number, h: number, least: number }

-- The cards: a callout's, a foul's or a timeout's ("banner"), a result's ("result"), the one-line banner ("line"),
-- all in the banner's place, and the ability card ("ability")
export type Cards = { banner: Card, result: Card, line: Card, ability: Card }

export type Input = {
	width: number,
	height: number,
	-- TopDownView's reserves: what the framing keeps clear at each edge, in pixels
	left: number,
	right: number,
	top: number,
	bottom: number,
	tanHalf: number, -- tan of half the top-down view's vertical field of view
	fitLength: number, -- half the length and width the framing fits between the reserves, studs
	fitWidth: number,
	clearLength: number, -- half the length and width to keep clear: the felt and its pockets' mouths, studs
	clearWidth: number,
	railHeight: number, -- how far the rails' tops stand above the felt, studs
	barTop: number, -- the top bar's top and half its width, centred, in pixels
	barHalf: number,
	under: number, -- the slot under the top bar: its top
	besideLeft: number, -- where room beside the top bar ends: Roblox's own buttons at the left...
	besideRight: number, -- ...and Leave or Roblox's player list at the right
	cards: Cards,
	compact: Cards,
	gap: number, -- pixels kept between a card and the table, the bar or an edge
}

export type Place = { x: number, y: number }

export type Scales = { banner: number, result: number, line: number, ability: number }

export type Slots = {
	mode: string, -- "under" or "beside"
	compact: boolean, -- the compact forms of the cards
	extraTop: number, -- pixels the top-down view keeps clear over its top reserve
	-- The banner's place (its top middle) and the ability card's: while a banner is up too, the ability card stays in its
	-- own place, over the banner's card under the bar (stacked under it, as before M30, it reached the table)
	banner: Place,
	ability: Place,
	scales: Scales, -- each card's
}

-- The table as drawn with `extra` more kept clear at the top: pixels a stud, and the top of the area kept clear
function MomentMaths.table(input: Input, extra: number): (number, number)
	local top = input.top + extra
	local tanWidth = input.tanHalf * input.width / input.height
	local above = math.max(
		input.fitLength / (tanWidth * (1 - (input.left + input.right) / input.width)),
		input.fitWidth / (input.tanHalf * (1 - (top + input.bottom) / input.height))
	)
	local perStud = input.height / (2 * above * input.tanHalf)
	local middle = top + (input.height - top - input.bottom) / 2
	-- The rails' tops stand nearer the camera than the felt, so they're drawn a little farther out
	local lift = above / math.max(above - input.railHeight, 1e-3)
	return perStud, middle - input.clearWidth * perStud * lift
end

-- The least extra room at the top that leaves `bottom` (a card's lowest pixel) clear of the table
local function reserve(input: Input, bottom: number): number
	local extra = 0
	-- Pixel by pixel: a few hundred steps at most, only when the screen or the scale changes
	while extra < input.height do
		local _, clearTop = MomentMaths.table(input, extra)
		if clearTop - input.gap >= bottom then
			break
		end
		extra += 1
	end
	return extra
end

local NAMES = { "banner", "result", "line", "ability" }

-- The steps above for one set of cards
local function place(input: Input, cards: Cards, compact: boolean): Slots
	local middle = input.width / 2
	local perStud, clearTop = MomentMaths.table(input, 0)
	local across = input.width - 2 * input.gap
	local all = cards :: any
	local function under(scales: { [string]: number }): Slots
		local lowest = 0
		for _, name in NAMES do
			lowest = math.max(lowest, all[name].h * scales[name])
		end
		return {
			mode = "under",
			compact = compact,
			extraTop = reserve(input, input.under + lowest),
			banner = { x = middle, y = input.under },
			ability = { x = middle, y = input.under },
			scales = scales :: any,
		}
	end
	-- How far the table can move down without getting any smaller, and the band that leaves under the bar
	local free = 0
	while free < input.height do
		if MomentMaths.table(input, free + 1) < perStud * (1 - 1e-9) then
			break
		end
		free += 1
	end
	local _, freeTop = MomentMaths.table(input, free)
	local band = freeTop - input.gap - input.under
	local fits = true
	for _, name in NAMES do
		if all[name].h > band or all[name].w > across then
			fits = false
		end
	end
	if fits then
		return under({ banner = 1, result = 1, line = 1, ability = 1 })
	end

	-- Beside the top bar, in its band: each card as big as its room allows, and above the table
	local high = clearTop - input.gap - input.barTop
	local rightFrom = middle + input.barHalf + input.gap
	local leftTo = middle - input.barHalf - input.gap
	local rightRoom = input.besideRight - input.gap - rightFrom
	local leftRoom = leftTo - (input.besideLeft + input.gap)
	local beside: { [string]: number } = {}
	local readable = true
	for _, name in NAMES do
		local card = all[name]
		local room = if name == "ability" then leftRoom else rightRoom
		beside[name] = math.min(1, room / card.w, high / card.h)
		readable = readable and beside[name] >= card.least
	end
	if readable then
		local wide = 0
		for _, name in { "banner", "result", "line" } do
			wide = math.max(wide, all[name].w * beside[name])
		end
		return {
			mode = "beside",
			compact = compact,
			extraTop = 0,
			banner = { x = rightFrom + wide / 2, y = input.barTop },
			ability = { x = leftTo - cards.ability.w * beside.ability / 2, y = input.barTop },
			scales = beside :: any,
		}
	end

	-- Under the bar, each card as big as the band lets it be, but never smaller than it stays readable: past that
	-- the table moves down (and shrinks) only as far as the smallest cards need
	local shrunk: { [string]: number } = {}
	for _, name in NAMES do
		local card = all[name]
		shrunk[name] = math.max(math.min(1, band / card.h, across / card.w), card.least)
	end
	return under(shrunk)
end

-- The full and compact cards from Theme's numbers: `big` is Theme.BigMoment, `ability` Theme.AbilityCard, `ui`
-- Theme.Ui; `drawn` the scale the HUD draws them at now. A card's smallest scale keeps its smaller words at
-- BigMoment.SlotMinText. (Plain numbers only, so the specs can pass Theme's as they read them.)
function MomentMaths.cards(big: any, ability: any, ui: any, drawn: number): (Cards, Cards)
	local least = big.SlotMinText / drawn
	local line: Card = {
		w = ui.BannerWidth * drawn,
		h = ui.BannerHeight * drawn,
		least = least / (ui.BannerHeight - ui.Padding),
	}
	local full: Cards = {
		banner = { w = big.CalloutWidth * drawn, h = big.CalloutHeight * drawn, least = least / big.ReasonSize },
		-- A result's taller card, with its tag's half over it
		result = { w = big.Width * drawn, h = (big.Height + big.TagHeight / 2) * drawn, least = least / big.ReasonSize },
		line = line,
		ability = { w = ability.Width * drawn, h = ability.Height * drawn, least = least / ability.LineSize },
	}
	local callout: Card = {
		w = big.CompactWidth * drawn,
		h = big.CompactHeight * drawn,
		least = least / math.min(big.CompactTitleSize, big.CompactReasonSize),
	}
	local compact: Cards = {
		banner = callout,
		result = callout,
		line = line,
		ability = {
			w = ability.CompactWidth * drawn,
			h = ability.CompactHeight * drawn,
			least = least / ability.CompactNameSize,
		},
	}
	return full, compact
end

function MomentMaths.compute(input: Input): Slots
	local full = place(input, input.cards, false)
	local before = MomentMaths.table(input, 0)
	if MomentMaths.table(input, full.extraTop) >= before * (1 - 1e-9) then
		return full
	end
	local compact = place(input, input.compact, true)
	return if MomentMaths.table(input, compact.extraTop) > MomentMaths.table(input, full.extraTop)
		then compact
		else full
end

return MomentMaths
