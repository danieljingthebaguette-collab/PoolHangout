--!strict
-- Unlocking abilities with Coins earned by playing (docs/PROGRESSION.md): what a random unlock can give and the exact
-- chance of each, the roll itself, and the price of a direct unlock. Pure: the server passes in `r`, a random number
-- from 0 up to 1, so the result is decided before any animation plays.
--
-- A roll picks a rarity by Config.Progress.Unlock.Weights among the rarities it can still give, then one ability of
-- that rarity, each equally likely. With Duplicates "exclude" it only gives abilities the player doesn't own; with
-- "refund" it can give one they own, and gives back part of its cost.

local Config = require("../Config")
local Abilities = require("./Abilities")

local Unlock = {}

export type Owned = { [string]: boolean }
export type Chance = { id: string, chance: number }

local function settings()
	return Config.Progress.Unlock
end

-- What a roll can give the player now, each with its chance; the chances add up to 1. Empty when there's nothing
-- left to give, and then a roll isn't offered.
function Unlock.odds(owned: Owned): { Chance }
	local excluding = settings().Duplicates ~= "refund"
	local byRarity: { [string]: { string } } = {}
	local total = 0
	for _, ability in Abilities.LIST do
		if ability.live and ability.unlock == "shop" and not (excluding and owned[ability.id]) then
			local list = byRarity[ability.rarity]
			if not list then
				list = {}
				byRarity[ability.rarity] = list
				total += (settings().Weights :: any)[ability.rarity] or 0
			end
			table.insert(list, ability.id)
		end
	end
	local odds: { Chance } = {}
	if total <= 0 then
		return odds
	end
	for _, rarity in Abilities.RARITIES do
		local list = byRarity[rarity]
		if list then
			local share = ((settings().Weights :: any)[rarity] or 0) / total / #list
			for _, id in list do
				table.insert(odds, { id = id, chance = share })
			end
		end
	end
	return odds
end

-- The ability `r` lands on, or nil when there's nothing to give
function Unlock.roll(owned: Owned, r: number): string?
	local odds = Unlock.odds(owned)
	local at = 0
	for _, entry in odds do
		at += entry.chance
		if r < at then
			return entry.id
		end
	end
	-- Rounding can leave the last sliver uncovered
	return if #odds > 0 then odds[#odds].id else nil
end

-- What a direct unlock of `id` costs, or nil when it can't be bought (unknown, not live, or not sold)
function Unlock.price(id: string): number?
	local ability = Abilities.get(id)
	if not ability or not ability.live or ability.unlock ~= "shop" then
		return nil
	end
	return (settings().DirectCost :: any)[ability.rarity]
end

-- Coins given back for a duplicate from a roll
function Unlock.refund(): number
	return math.floor(settings().RollCost * settings().RefundShare)
end

return Unlock
