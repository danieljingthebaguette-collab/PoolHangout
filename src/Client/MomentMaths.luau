--!strict
-- Where the cards under the top bar go in the top-down view (M30, M31): Banner's line and big moments (FOUL!,
-- TIME'S UP!, callouts) and ItemName's ability card. Pure Luau, so Lune tests it (tests/bannerclear.spec). No card
-- covers the table's felt or rails at rest, or the top bar's cards, the clock or Leave. In order:
--   1. "under": under the top bar, as STYLE.md has it, at full size, when the framing leaves the room, moving the
--      table down if that costs it nothing (where the screen is wider than the table);
--   2. "beside": in the top band, the banner right of the top bar's cards and the ability card left of them, when
--      both fit at full size or a readable size (wide screens, where the table fills the height);
--   3. "under", each card shrunk to the band between the bar and the rail, down to its smallest readable size;
--   4. "under" at that smallest size, with the table moved down only as far as it needs: the only step that shrinks
--      the table.
-- The choice hangs on the screen and the UI scale, never on whether a card is up, so the table never jumps.

local MomentMaths = {}

export type Size = { w: number, h: number }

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
	clearLength: number, -- half the length and width to keep clear: the felt and its rails, studs
	clearWidth: number,
	railHeight: number, -- how far the rails' tops stand above the felt, studs
	barTop: number, -- the top bar's top and half its width, centred, in pixels
	barHalf: number,
	under: number, -- the slot under the top bar: its top
	besideLeft: number, -- where room beside the top bar ends: Roblox's own buttons at the left...
	besideRight: number, -- ...and Leave or Roblox's player list at the right
	banner: Size, -- a callout's, a foul's or a timeout's card, a result's (taller, with its tag) and the ability card, as
	result: Size, -- drawn now, at scale 1
	ability: Size,
	bannerMin: number, -- the smallest scale each may be drawn at and stay readable
	resultMin: number,
	abilityMin: number,
	gap: number, -- pixels kept between a card and the table, the bar or an edge
}

export type Place = { x: number, y: number, scale: number }

export type Slots = {
	mode: string, -- "under" or "beside"
	extraTop: number, -- pixels the top-down view keeps clear over its top reserve
	banner: Place, -- each card's top middle and its scale
	resultScale: number, -- a result's card, in the banner's place
	-- The ability card: while a banner is up too it stays in its own place, over the banner's card under the bar
	-- (stacked under it, as before M30, it reached the table)
	ability: Place,
	-- The room the banner's slot has across, centred on it, for the one-line banner's own fit
	room: number,
}

-- The table as drawn with `extra` more kept clear at the top: pixels a stud, and the top of its rails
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

-- The least extra room at the top that leaves `bottom` (a card's lowest pixel) clear of the rails, and what it costs
-- the table: the share its size shrinks by
local function reserve(input: Input, bottom: number): (number, number)
	local perStud = MomentMaths.table(input, 0)
	local extra = 0
	-- Pixel by pixel: a few hundred steps at most, only when the screen or the scale changes
	while extra < input.height do
		local _, railTop = MomentMaths.table(input, extra)
		if railTop - input.gap >= bottom then
			break
		end
		extra += 1
	end
	local shrunk = MomentMaths.table(input, extra)
	return extra, 1 - shrunk / perStud
end

function MomentMaths.compute(input: Input): Slots
	local middle = input.width / 2
	local _, railTop = MomentMaths.table(input, 0)
	local perStud = MomentMaths.table(input, 0)
	local tallest = math.max(input.banner.h, input.result.h, input.ability.h)
	local across = input.width - 2 * input.gap
	local function under(bannerScale: number, resultScale: number, abilityScale: number): Slots
		local lowest = input.under
			+ math.max(input.banner.h * bannerScale, input.result.h * resultScale, input.ability.h * abilityScale)
		return {
			mode = "under",
			extraTop = reserve(input, lowest),
			banner = { x = middle, y = input.under, scale = bannerScale },
			resultScale = resultScale,
			ability = { x = middle, y = input.under, scale = abilityScale },
			room = across,
		}
	end
	-- How far the table can move down without getting any smaller, and the band that leaves under the bar
	local free = 0
	while free < input.height do
		local shrunk = MomentMaths.table(input, free + 1)
		if shrunk < perStud * (1 - 1e-9) then
			break
		end
		free += 1
	end
	local _, freeRail = MomentMaths.table(input, free)
	local band = freeRail - input.gap - input.under
	if band >= tallest and across >= math.max(input.banner.w, input.result.w, input.ability.w) then
		return under(1, 1, 1)
	end

	-- Beside the top bar, in its band: each card as big as its room allows, and above the rails
	local high = railTop - input.gap - input.barTop
	local rightFrom = middle + input.barHalf + input.gap
	local leftTo = middle - input.barHalf - input.gap
	local rightRoom = input.besideRight - input.gap - rightFrom
	local leftRoom = leftTo - (input.besideLeft + input.gap)
	local bannerScale = math.min(1, rightRoom / input.banner.w, high / input.banner.h)
	local resultScale = math.min(1, rightRoom / input.result.w, high / input.result.h)
	local abilityScale = math.min(1, leftRoom / input.ability.w, high / input.ability.h)
	if bannerScale >= input.bannerMin and resultScale >= input.resultMin and abilityScale >= input.abilityMin then
		return {
			mode = "beside",
			extraTop = 0,
			banner = {
				x = rightFrom + math.max(input.banner.w * bannerScale, input.result.w * resultScale) / 2,
				y = input.barTop,
				scale = bannerScale,
			},
			resultScale = resultScale,
			ability = { x = leftTo - input.ability.w * abilityScale / 2, y = input.barTop, scale = abilityScale },
			room = input.banner.w * bannerScale,
		}
	end

	-- Under the bar, each card as big as the band lets it be, but never smaller than it stays readable: past that
	-- the table moves down (and shrinks) only as far as the smallest cards need
	local function fit(size: Size, least: number): number
		return math.max(math.min(1, band / size.h, across / size.w), least)
	end
	return under(
		fit(input.banner, input.bannerMin),
		fit(input.result, input.resultMin),
		fit(input.ability, input.abilityMin)
	)
end

return MomentMaths
