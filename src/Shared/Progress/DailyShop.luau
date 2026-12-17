--!strict
-- The daily shop (docs/PROGRESSION.md: Daily shop): Config.Progress.Cosmetics.DailyCount cosmetics a day, worked out
-- from the UTC day's number alone, so every server shows the same offers all day and a client can't change them. The
-- server checks a purchase against today's offers when it arrives. Prices are the cosmetic's usual price: no fake
-- discounts, and no "last chance" pressure beyond the honest time left. Pure, so Lune tests it.

local Config = require("../Config")
local Cosmetics = require("./Cosmetics")

local DailyShop = {}

export type Offer = { id: string, price: number }

local DAY = 86400

-- The UTC day number of `unix` seconds
function DailyShop.day(unix: number): number
	return unix // DAY
end

-- When day `day`'s offers end and the next day's begin, in unix seconds
function DailyShop.endsAt(day: number): number
	return (day + 1) * DAY
end

-- What cosmetic `id` costs bought directly, or nil if it isn't sold
function DailyShop.price(id: string): number?
	local cosmetic = Cosmetics.get(id)
	if not cosmetic or not cosmetic.live or cosmetic.source ~= "shop" then
		return nil
	end
	return (Config.Progress.Cosmetics.Price :: any)[cosmetic.rarity]
end

-- A number from 0 up to 1 for step `n` of day `day`: whole numbers kept under 2^53 at every step (MINSTD), so it's
-- exact, and the same on every server
local MOD = 2147483647
local function shuffle(day: number, n: number): number
	local x = (day * 7919 + n * 104729 + 1) % MOD
	for _ = 1, 4 do
		x = (x * 48271) % MOD
	end
	return x / MOD
end

-- Day `day`'s offers, in the order shown
function DailyShop.offers(day: number): { Offer }
	local pool = {}
	for _, cosmetic in Cosmetics.LIST do
		if DailyShop.price(cosmetic.id) then
			table.insert(pool, cosmetic.id)
		end
	end
	local offers: { Offer } = {}
	local count = math.min(Config.Progress.Cosmetics.DailyCount, #pool)
	for n = 1, count do
		local index = math.floor(shuffle(day, n) * #pool) + 1
		local id = table.remove(pool, index) :: string
		table.insert(offers, { id = id, price = DailyShop.price(id) :: number })
	end
	return offers
end

-- Whether `id` is in day `day`'s offers
function DailyShop.has(day: number, id: string): boolean
	for _, offer in DailyShop.offers(day) do
		if offer.id == id then
			return true
		end
	end
	return false
end

return DailyShop
