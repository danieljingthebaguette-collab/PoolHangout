--!strict
-- Where the cards under the top bar go in the top-down view (M30): Banner's line and big moments (FOUL!, TIME'S UP!,
-- callouts) and ItemName's ability card. Pure Luau, so Lune tests it (tests/bannerclear.spec). The table's felt and
-- rails are never under a card at rest; the table keeps its size wherever it already clears. In order:
--   1. "under": under the top bar, as before, when the framing already leaves the room or moving the table down a
--      little costs at most FreeShare of its size (where the screen is wider than the table, it costs nothing);
--   2. "beside": in the top band, the banner right of the top bar's cards and the ability card left of them, when
--      both fit at a readable size;
--   3. "under" again, when it costs at most ReserveShare of the table's size;
--   4. "over": over the top bar's middle, above the table's rail, for the few seconds a card shows;
--   5. the same at the smallest readable size, with the table moved down only as far as that still needs.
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
	banner: Size, -- the big moment's card and the ability card as drawn now, at scale 1
	ability: Size,
	bannerMin: number, -- the smallest scale each may be drawn at and stay readable
	abilityMin: number,
	gap: number, -- pixels kept between a card and the table, the bar or an edge
	freeShare: number,
	reserveShare: number,
}

export type Place = { x: number, y: number, scale: number }

export type Slots = {
	mode: string, -- "under", "beside" or "over"
	extraTop: number, -- pixels the top-down view keeps clear over its top reserve
	banner: Place, -- each card's top middle and its scale
	-- The ability card: while a banner is up too it stays in its own place, over the banner's card outside "beside"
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
	local tallest = math.max(input.banner.h, input.ability.h)
	local underExtra, underCost = reserve(input, input.under + tallest)
	local function under(): Slots
		return {
			mode = "under",
			extraTop = underExtra,
			banner = { x = middle, y = input.under, scale = 1 },
			ability = { x = middle, y = input.under, scale = 1 },
			room = input.width - 2 * input.gap,
		}
	end
	if underCost <= input.freeShare then
		return under()
	end

	-- Beside the top bar, in its band: each card as big as its room allows, and above the rails
	local high = railTop - input.gap - input.barTop
	local rightFrom = middle + input.barHalf + input.gap
	local leftTo = middle - input.barHalf - input.gap
	local rightRoom = input.besideRight - input.gap - rightFrom
	local leftRoom = leftTo - (input.besideLeft + input.gap)
	local bannerScale = math.min(1, rightRoom / input.banner.w, high / input.banner.h)
	local abilityScale = math.min(1, leftRoom / input.ability.w, high / input.ability.h)
	if bannerScale >= input.bannerMin and abilityScale >= input.abilityMin then
		return {
			mode = "beside",
			extraTop = 0,
			banner = { x = rightFrom + input.banner.w * bannerScale / 2, y = input.barTop, scale = bannerScale },
			ability = { x = leftTo - input.ability.w * abilityScale / 2, y = input.barTop, scale = abilityScale },
			room = input.banner.w * bannerScale,
		}
	end

	if underCost <= input.reserveShare then
		return under()
	end

	-- Over the top bar's middle, from its top: as big as fits above the rails, and no wider than the bar
	local room = math.min(2 * input.barHalf, input.width - 2 * input.gap)
	local overBanner = math.min(1, high / input.banner.h, room / input.banner.w)
	local overAbility = math.min(1, high / input.ability.h, room / input.ability.w)
	local slots: Slots = {
		mode = "over",
		extraTop = 0,
		banner = { x = middle, y = input.barTop, scale = overBanner },
		ability = { x = middle, y = input.barTop, scale = overAbility },
		room = room,
	}
	if overBanner >= input.bannerMin and overAbility >= input.abilityMin then
		return slots
	end
	-- The smallest readable size, and the table moved down as little as that needs
	slots.banner.scale = math.max(input.bannerMin, overBanner)
	slots.ability.scale = math.max(input.abilityMin, overAbility)
	local bottom = input.barTop + math.max(input.banner.h * slots.banner.scale, input.ability.h * slots.ability.scale)
	slots.extraTop = reserve(input, bottom)
	return slots
end

return MomentMaths
