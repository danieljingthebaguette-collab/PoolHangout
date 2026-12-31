--!strict
-- Cosmetic boxes (docs/PROGRESSION.md: Boxes): what each box can hold, the exact chance of each item, and the pick
-- itself. Pure: the server passes in `r`, a random number from 0 up to 1, so the result is decided (and saved) before
-- the opening plays. Boxes are earned by playing or bought with earned Coins; nothing here touches Robux.
--
-- A box picks a rarity by Config.Progress.Boxes.Weights among the rarities it can still give, then one item of that
-- rarity, each equally likely. With Duplicates "exclude" it only gives items the player doesn't own.

local Config = require("../Config")
local Cosmetics = require("./Cosmetics")
local Abilities = require("./Abilities")

local Boxes = {}

export type Box = {
	id: string,
	name: string,
	line: string,
	-- The kinds of cosmetic it can hold
	kinds: { string },
	-- Coins to buy one in the shop, or nil if it can only be earned
	price: number?,
	-- The client's box look (Client/BoxModel), by name
	look: string,
}
export type Chance = { id: string, chance: number }

Boxes.LIST = {
	{
		id = "cueBox",
		name = "Cue Box",
		line = "One cue you don't have yet",
		kinds = { "cue" },
		price = 200,
		look = "cue",
	},
	{
		id = "ballBox",
		name = "Ball Box",
		line = "One ball set you don't have yet",
		kinds = { "balls" },
		price = 200,
		look = "balls",
	},
	{
		id = "styleBox",
		name = "Style Box",
		line = "A shot effect, a victory or an emote",
		kinds = { "effect", "victory", "emote" },
		price = 150,
		look = "style",
	},
} :: { Box }

-- The order free boxes are earned in, round and round
Boxes.ORDER = { "styleBox", "cueBox", "ballBox" }

local byId: { [string]: Box } = {}
for _, box in Boxes.LIST do
	byId[box.id] = box
end

function Boxes.get(id: unknown): Box?
	return if type(id) == "string" then byId[id] else nil
end

-- What box `id` can give a player owning `owned` now, each with its chance; the chances add up to 1. Empty when it
-- has nothing left to give.
function Boxes.odds(id: string, owned: { [string]: boolean }): { Chance }
	local box = byId[id]
	local odds: { Chance } = {}
	if not box then
		return odds
	end
	local settings = Config.Progress.Boxes
	local excluding = settings.Duplicates ~= "refund"
	local byRarity: { [string]: { string } } = {}
	local total = 0
	for _, cosmetic in Cosmetics.LIST do
		if
			cosmetic.live
			and cosmetic.source ~= "default"
			and table.find(box.kinds, cosmetic.kind)
			and not (excluding and owned[cosmetic.id])
		then
			local list = byRarity[cosmetic.rarity]
			if not list then
				list = {}
				byRarity[cosmetic.rarity] = list
				total += (settings.Weights :: any)[cosmetic.rarity] or 0
			end
			table.insert(list, cosmetic.id)
		end
	end
	if total <= 0 then
		return odds
	end
	for _, rarity in Abilities.RARITIES do
		local list = byRarity[rarity]
		if list then
			local share = ((settings.Weights :: any)[rarity] or 0) / total / #list
			for _, cosmetic in list do
				table.insert(odds, { id = cosmetic, chance = share })
			end
		end
	end
	return odds
end

-- The item `r` lands on in box `id`, or nil when it has nothing to give
function Boxes.pick(id: string, owned: { [string]: boolean }, r: number): string?
	local odds = Boxes.odds(id, owned)
	local at = 0
	for _, entry in odds do
		at += entry.chance
		if r < at then
			return entry.id
		end
	end
	return if #odds > 0 then odds[#odds].id else nil
end

-- Coins given back for a box that gave a duplicate, or had nothing left to give
function Boxes.refund(id: string): number
	local box = byId[id]
	local price = if box and box.price then box.price else 0
	return math.floor(price * Config.Progress.Boxes.RefundShare)
end

-- The box earned after a player's `games`th paid game, or nil if this game doesn't earn one
function Boxes.earned(games: number): string?
	local every = Config.Progress.Boxes.GamesPerBox
	-- FirstBoxAt (a proposal, 0 = off): one extra box early, the first in ORDER, then the usual schedule goes on
	-- from the next box in ORDER
	local first = Config.Progress.Boxes.FirstBoxAt
	local early = first > 0 and first < every
	if early and games == first then
		return Boxes.ORDER[1]
	end
	if every <= 0 or games <= 0 or games % every ~= 0 then
		return nil
	end
	local index = (games // every - 1 + (if early then 1 else 0)) % #Boxes.ORDER + 1
	return Boxes.ORDER[index]
end

return Boxes
