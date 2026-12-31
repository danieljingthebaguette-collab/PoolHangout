--!strict
-- Achievements (Shubhan's marathon brief, Daniel agreed to build them behind a flag; the list and every number are
-- placeholders in Config.Progress.Achievements). Pure, so Lune tests it. Each is a goal on one counter: real games
-- finished or won, own balls sunk (all counted only for games the Coins rules call "complete"), or the XP level.
-- Reaching it pays its Coins once; the record keeps the ids earned, so nothing pays twice.

local Config = require("../Config")
local Ledger = require("./Ledger")
local SaveData = require("../SaveData")

local Achievements = {}

export type Achievement = { id: string, name: string, text: string, stat: string, goal: number, coins: number }
export type Counters = { realGames: number, realWins: number, pots: number, level: number }

Achievements.LIST = Config.Progress.Achievements.List :: { Achievement }

function Achievements.get(id: string): Achievement?
	for _, achievement in Achievements.LIST do
		if achievement.id == id then
			return achievement
		end
	end
	return nil
end

-- The achievements these counters reach that aren't in `earned` yet, in list order. Nothing while the flag is off
function Achievements.newlyEarned(counters: Counters, earned: { string }): { Achievement }
	local found: { Achievement } = {}
	if not Config.Progress.Achievements.Enabled then
		return found
	end
	for _, achievement in Achievements.LIST do
		local value = (counters :: any)[achievement.stat]
		if type(value) == "number" and value >= achievement.goal and not table.find(earned, achievement.id) then
			table.insert(found, achievement)
		end
	end
	return found
end

-- How far along each is, for the UI: { id, value, goal, done }
function Achievements.progress(
	counters: Counters,
	earned: { string }
): { { id: string, value: number, goal: number, done: boolean } }
	local out = {}
	for _, achievement in Achievements.LIST do
		local value = (counters :: any)[achievement.stat]
		table.insert(out, {
			id = achievement.id,
			value = math.min(if type(value) == "number" then value else 0, achievement.goal),
			goal = achievement.goal,
			done = table.find(earned, achievement.id) ~= nil,
		})
	end
	return out
end

-- Counts a finished game for the achievement counters, only when the Coins rules call it "complete" (`why` from
-- Rewards.forGame): not with Coach, not short, left or idle. `sunk` is the balls this player sank on shots that
-- weren't fouls
function Achievements.countGame(record: SaveData.Record, why: { string }, sunk: number, won: boolean)
	if not table.find(why, "complete") then
		return
	end
	record.stats.realGames += 1
	-- A real win needs the win bonus's own test ("win" in `why`): a win the other side barely played ("noWinBonus")
	-- is still a real game for the winner, but not a real win, or an idle second account would farm First Win and
	-- Ten Wins (P15, 2026-12-31)
	if won and table.find(why, "win") then
		record.stats.realWins += 1
	end
	record.stats.pots += math.clamp(math.floor(sunk), 0, 15)
end

-- Pays every achievement the record has now reached and not earned before, once each (the ledger id is per player
-- and achievement, and the id is kept in record.achievements). Returns the ones earned now
function Achievements.award(record: SaveData.Record, userId: number, level: number, now: number): { Achievement }
	local counters: Counters = {
		realGames = record.stats.realGames,
		realWins = record.stats.realWins,
		pots = record.stats.pots,
		level = level,
	}
	local earned = Achievements.newlyEarned(counters, record.achievements)
	for _, achievement in earned do
		table.insert(record.achievements, achievement.id)
		Ledger.pay(record, ("achievement:%d:%s"):format(userId, achievement.id), achievement.coins, "achievement", now)
	end
	return earned
end

return Achievements
