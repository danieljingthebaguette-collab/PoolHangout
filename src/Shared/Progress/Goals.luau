--!strict
-- "Next up" goals (Phase 10, P17): the player's nearest clear, reachable goals, worked out only from what their record
-- really counts. Pure, so Lune tests it. No estimates of time, nothing about streaks, coming back or anything running
-- out: each goal is a count the player moves by playing or spending, shown as `current` of `target`.
--
-- API, for the UI ("Next up" card in the lobby and on the end screen):
--
--   Client: Progress.goals(): { Goals.Goal }   -- the current list, empty until both states have arrived
--           Progress.onGoals(listener: ({ Goals.Goal }) -> ())   -- called with the new list whenever it changes
--                                                                -- (and at once if a list is already there)
--   Shared: Goals.compute(input: Goals.Input): { Goal }   -- every goal there is, in KIND order (below)
--           Goals.fromRecord(record: SaveData.Record): Goals.Input   -- the same input from a saved record
--           Goals.top(goals, n): { Goal }   -- the n nearest to done (largest current / target first), ties in KIND order
--
--   Goal = {
--     kind: "level" | "box" | "achievement" | "mastery" | "collection" | "afford",
--     current: number, target: number,   -- e.g. 40 of 175 XP; never current >= target except "afford" when affordable
--     label: string,     -- a short plain name: "Level 8", "Cue Box", "First Win", "Freeze Silver", "Cues", "Walnut Cue"
--     id: string?,       -- achievement, ability, box or cosmetic id; the kind for "collection"
--     text: string?,     -- achievement: its line ("Win a real game")
--     tier: number?,     -- mastery: the tier being worked towards (1-4)
--     item: ("ability" | "cosmetic")?,   -- afford: what the cheapest unowned direct buy is
--     affordable: boolean?,              -- afford: the Coins already cover it (current = Coins, target = price)
--   }
--
-- Kinds and what they count:
--   level        XP into this level of XP the next level needs (none at the top level)
--   box          paid real games since the last free box, of games between boxes (none while boxes are off, or when
--                the next box has nothing left to give)
--   achievement  the unearned achievement closest to done (Achievements.progress)
--   mastery      the owned ability closest to its next mastery tier (none when every one is at the top)
--   collection   the cosmetic kind with the fewest still missing (owned with defaults, of every live one)
--   afford       the cheapest unowned ability or cosmetic sold directly; current = Coins held, target = its price
-- Any kind with nothing left to aim at is left out, so a record that owns everything gets few or no goals.

local Abilities = require("./Abilities")
local Achievements = require("./Achievements")
local Boxes = require("./Boxes")
local Config = require("../Config")
local Cosmetics = require("./Cosmetics")
local DailyShop = require("./DailyShop")
local Levels = require("./Levels")
local Mastery = require("./Mastery")
local SaveData = require("../SaveData")
local Unlock = require("./Unlock")

local Goals = {}

export type Kind = "level" | "box" | "achievement" | "mastery" | "collection" | "afford"
export type Goal = {
	kind: Kind,
	current: number,
	target: number,
	label: string,
	id: string?,
	text: string?,
	tier: number?,
	item: ("ability" | "cosmetic")?,
	affordable: boolean?,
}
-- What the goals are worked out from: the record's own counts (a client builds it from the states the server sends)
export type Input = {
	coins: number,
	xp: number,
	paidGames: number,
	-- Achievements.progress's rows: each achievement's value, goal and whether it's earned
	achievements: { { id: string, value: number, goal: number, done: boolean } },
	mastery: { [string]: number },
	abilities: { string },
	-- Owned cosmetic ids (defaults needn't be listed: everyone owns them)
	cosmetics: { string },
}

Goals.KINDS = { "level", "box", "achievement", "mastery", "collection", "afford" } :: { Kind }

local function count(value: unknown): number
	return if type(value) == "number"
			and value == value
			and math.abs(value) ~= math.huge
		then math.max(0, math.floor(value))
		else 0
end

function Goals.fromRecord(record: SaveData.Record): Input
	local level = (Levels.of(record.xp))
	return {
		coins = record.coins,
		xp = record.xp,
		paidGames = record.stats.paidGames,
		achievements = Achievements.progress({
			realGames = record.stats.realGames,
			realWins = record.stats.realWins,
			pots = record.stats.pots,
			level = level,
		}, record.achievements),
		mastery = record.mastery,
		abilities = record.abilities,
		cosmetics = record.cosmetics,
	}
end

local function levelGoal(input: Input): Goal?
	if not Config.Progress.Xp.Enabled then
		return nil
	end
	local level, into, need = Levels.of(count(input.xp))
	if need <= 0 then
		return nil
	end
	return { kind = "level", current = into, target = need, label = `Level {level + 1}` }
end

local function boxGoal(input: Input, owned: { [string]: boolean }): Goal?
	local every = Config.Progress.Boxes.GamesPerBox
	if every <= 0 then
		return nil
	end
	local games = count(input.paidGames)
	-- The last game that gave a box and the next one (FirstBoxAt can put one before the first `every`)
	local last = 0
	for g = games, 1, -1 do
		if Boxes.earned(g) then
			last = g
			break
		end
	end
	local nextAt = games + 1
	while not Boxes.earned(nextAt) do
		nextAt += 1
	end
	local boxId = Boxes.earned(nextAt) :: string
	local box = Boxes.get(boxId)
	if not box or #Boxes.odds(boxId, owned) == 0 then
		return nil
	end
	return { kind = "box", current = games - last, target = nextAt - last, label = box.name, id = boxId }
end

local function achievementGoal(input: Input): Goal?
	if not Config.Progress.Achievements.Enabled then
		return nil
	end
	local best: Goal? = nil
	local bestShare = -1
	for _, row in input.achievements do
		local achievement = Achievements.get(row.id)
		if achievement and not row.done and row.goal > 0 then
			local share = math.min(count(row.value), row.goal) / row.goal
			if share > bestShare then
				bestShare = share
				best = {
					kind = "achievement",
					current = math.min(count(row.value), row.goal),
					target = row.goal,
					label = achievement.name,
					id = achievement.id,
					text = achievement.text,
				}
			end
		end
	end
	return best
end

local function masteryGoal(input: Input): Goal?
	local settings = Config.Progress.Mastery
	if not settings.Enabled then
		return nil
	end
	local best: Goal? = nil
	local bestShare = -1
	for _, ability in Abilities.LIST do
		if ability.live and table.find(input.abilities, ability.id) then
			local tier, into, need = Mastery.tier(count(input.mastery[ability.id]))
			if need > 0 then
				local share = into / need
				if share > bestShare then
					bestShare = share
					best = {
						kind = "mastery",
						current = into,
						target = need,
						label = `{ability.name} {settings.TierNames[tier + 1] or ""}`,
						id = ability.id,
						tier = tier + 1,
					}
				end
			end
		end
	end
	return best
end

local function collectionGoal(owned: { [string]: boolean }): Goal?
	local best: Goal? = nil
	local fewest = math.huge
	for _, kind in Cosmetics.KINDS do
		local have, total = 0, 0
		for _, cosmetic in Cosmetics.ofKind(kind) do
			if cosmetic.live then
				total += 1
				if Cosmetics.owns(owned, cosmetic.id) then
					have += 1
				end
			end
		end
		local missing = total - have
		if missing > 0 and missing < fewest then
			fewest = missing
			best = {
				kind = "collection",
				current = have,
				target = total,
				label = (Cosmetics.KIND_NAMES :: any)[kind] or kind,
				id = kind,
			}
		end
	end
	return best
end

local function affordGoal(input: Input, owned: { [string]: boolean }): Goal?
	local best: Goal? = nil
	local consider = function(item: "ability" | "cosmetic", id: string, name: string, price: number?)
		if price and (best == nil or price < (best :: Goal).target) then
			best = {
				kind = "afford",
				current = count(input.coins),
				target = price,
				label = name,
				id = id,
				item = item,
				affordable = count(input.coins) >= price,
			}
		end
	end
	for _, ability in Abilities.LIST do
		if not table.find(input.abilities, ability.id) then
			consider("ability", ability.id, ability.name, Unlock.price(ability.id))
		end
	end
	for _, cosmetic in Cosmetics.LIST do
		if not Cosmetics.owns(owned, cosmetic.id) then
			consider("cosmetic", cosmetic.id, cosmetic.name, DailyShop.price(cosmetic.id))
		end
	end
	return best
end

-- Every goal there is for `input`, in KIND order; a kind with nothing left to aim at is left out
function Goals.compute(input: Input): { Goal }
	local owned = SaveData.owned(input.cosmetics)
	local goals: { Goal } = {}
	local function add(goal: Goal?)
		if goal then
			table.insert(goals, goal)
		end
	end
	add(levelGoal(input))
	add(boxGoal(input, owned))
	add(achievementGoal(input))
	add(masteryGoal(input))
	add(collectionGoal(owned))
	add(affordGoal(input, owned))
	return goals
end

-- The `n` goals nearest to done: the largest current / target first (an affordable buy counts as done), ties in KIND
-- order
function Goals.top(goals: { Goal }, n: number): { Goal }
	local ranked = table.clone(goals)
	local order: { [string]: number } = {}
	for i, kind in Goals.KINDS do
		order[kind] = i
	end
	local function share(goal: Goal): number
		return if goal.target > 0 then math.min(goal.current / goal.target, 1) else 0
	end
	table.sort(ranked, function(a: Goal, b: Goal): boolean
		local sa, sb = share(a), share(b)
		if sa ~= sb then
			return sa > sb
		end
		return order[a.kind] < order[b.kind]
	end)
	local out = {}
	for i = 1, math.min(n, #ranked) do
		out[i] = ranked[i]
	end
	return out
end

return Goals
