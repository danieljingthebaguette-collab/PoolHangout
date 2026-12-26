--!strict
-- XP and levels (Shubhan's marathon brief, Daniel agreed to build it behind a flag; every number is a placeholder in
-- Config.Progress.Xp). Pure, so Lune tests it. XP comes only from real games, under the same anti-farming rules as
-- Coins (Rewards.forGame's reasons): nothing for a game with Coach, a short one, one you left or sat out; the repeat
-- rule cuts it too. There's no daily cap, since XP buys nothing. Levels are for show: they unlock nothing.

local Config = require("../Config")

local Levels = {}

-- The XP a finished game gives one player, from their Coins reward's reasons (`why`), the balls they sank on shots
-- that weren't fouls, and whether their side won
function Levels.forGame(why: { string }, sunk: number, won: boolean): number
	local x = Config.Progress.Xp
	if not x.Enabled or not table.find(why, "complete") then
		return 0
	end
	local xp = x.Complete + math.min(math.max(0, math.floor(sunk)), x.PotCap) * x.PerPot
	if won and table.find(why, "win") then
		xp += x.Win
	end
	if table.find(why, "repeat") then
		xp = math.floor(xp * Config.Progress.Coins.RepeatShare)
	elseif table.find(why, "repeatReal") then
		xp = math.floor(xp * Config.Progress.Coins.RepeatQualityShare)
	end
	return xp
end

-- XP needed to go from `level` to the next: LevelBase, plus LevelStep for each level already passed
function Levels.toNext(level: number): number
	local x = Config.Progress.Xp
	return x.LevelBase + x.LevelStep * (level - 1)
end

-- The level a total of `xp` reaches (from 1, at most MaxLevel), the XP into it, and the XP that level needs (0 at the
-- top level)
function Levels.of(xp: number): (number, number, number)
	local x = Config.Progress.Xp
	local level, left = 1, math.max(0, math.floor(xp))
	while level < x.MaxLevel and left >= Levels.toNext(level) do
		left -= Levels.toNext(level)
		level += 1
	end
	return level, left, if level < x.MaxLevel then Levels.toNext(level) else 0
end

return Levels
