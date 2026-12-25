--!strict
-- Ability mastery (Shubhan's marathon brief, Daniel agreed to build it behind a flag; numbers are placeholders in
-- Config.Progress.Mastery). Pure, so Lune tests it. Each ability's uses are counted from real games only (the Coins
-- rules call the game "complete": not with Coach, not short, left or idle), at most PerGameCap a game, and reach a
-- tier at each count in Tiers. Tiers are for show; they unlock nothing and never change how an ability works.

local Abilities = require("./Abilities")
local Config = require("../Config")

local Mastery = {}

-- The tier `uses` reaches (0 to #Tiers), the uses into it, and the uses the next tier needs (0 at the top)
function Mastery.tier(uses: number): (number, number, number)
	local tiers = Config.Progress.Mastery.Tiers
	local tier = 0
	for i, need in tiers do
		if uses >= need then
			tier = i
		end
	end
	local from = if tier == 0 then 0 else tiers[tier]
	local nextAt = tiers[tier + 1]
	return tier, uses - from, if nextAt then nextAt - from else 0
end

-- Adds one game's ability uses to `mastery` (ability id → uses), only for a real game, only for known abilities,
-- capped per game. Returns the abilities that reached a new tier, as { id, tier }
function Mastery.countGame(
	mastery: { [string]: number },
	why: { string },
	used: { [string]: number }
): { { id: string, tier: number } }
	local raised = {}
	if not Config.Progress.Mastery.Enabled or not table.find(why, "complete") then
		return raised
	end
	local cap = Config.Progress.Mastery.PerGameCap
	for id, count in used do
		if not Abilities.get(id) or type(count) ~= "number" then
			continue
		end
		local before = mastery[id] or 0
		local after = before + math.clamp(math.floor(count), 0, cap)
		mastery[id] = after
		local was, now = Mastery.tier(before), Mastery.tier(after)
		if now > was then
			table.insert(raised, { id = id, tier = now })
		end
	end
	return raised
end

return Mastery
