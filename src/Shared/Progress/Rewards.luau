--!strict
-- The Coins each player earns from a finished game (docs/PROGRESSION.md). Pure, so Lune tests it; Server/Progression
-- gathers the facts and pays once per game.
--
-- Win or lose, a player who stayed to the end and really played earns Coins for finishing, plus a few for their own
-- balls sunk; the winning side earns a bonus on top. Nobody earns anything from:
-- * a game with Coach or any other bot in it (testing),
-- * a game decided in under MinGameSeconds (a quick forfeit or an arranged loss),
-- * a game someone left (Leave, a disconnect) within ForfeitMinSeconds, except that a player who stayed and really
--   played is paid AbandonShare of a finished game ("abandoned", no win bonus), at most AbandonDaily times a day, so an
--   opponent leaving can't deny them everything and an arranged quick forfeit still earns next to nothing,
-- * a game they left before the end, or took fewer than MinShots shots in (idling).
-- The win bonus needs the losing side to have played too, so throwing a game pays the winner less. Games against the
-- same opponents pay in full RepeatLimit times in RepeatWindowSeconds, then RepeatShare, and match Coins stop at
-- DailyCap a day.
-- A repeat that was a real game (Rewards.quality: long enough, enough shots on both sides, nobody left) pays
-- RepeatQualityShare instead, so friends playing each other aren't treated as farming; only quick or one-sided repeats
-- drop to RepeatShare (docs/PROGRESSION.md "Playing with friends").

local Config = require("../Config")

local Rewards = {}

export type Side = "A" | "B"
export type Seat = {
	id: number,
	side: Side,
	-- Shots this player took, and their own group's balls they sank on shots that weren't fouls
	shots: number,
	sunk: number,
	-- Still in the game when it was decided
	present: boolean,
}
export type Game = {
	seconds: number,
	winner: Side?,
	seats: { Seat },
	-- A bot (Coach) played a seat
	bot: boolean,
	-- Every seat was still in the game when it was decided (no Leave, disconnect or removal)
	allPresent: boolean?,
}
-- What this player has already earned today, and how many games against these same opponents they've had lately
-- `paidGames`: games that paid this player before (record.stats.paidGames), for the new-player proposal
export type History = { earnedToday: number, repeats: number, abandonedToday: number?, paidGames: number? }
-- `pots`: the own balls this reward counted (the player's own, or with Coins.TeamPots their side's in 2v2), which XP
-- counts too
export type Reward = { coins: number, why: { string }, pots: number }

-- Whether a game was a real one for the repeat rule: every seat stayed to the end, it lasted QualitySeconds, and
-- either each side took QualityShots shots or it was decided on the 8 (a quick legal win is a real game too). An arranged game between two accounts can still meet it, but only by taking
-- about as long as a real game, so it earns no faster than playing, and the daily cap still holds.
function Rewards.quality(game: Game): boolean
	local c = Config.Progress.Coins
	local sideShots: { [string]: number } = { A = 0, B = 0 }
	for _, seat in game.seats do
		sideShots[seat.side] += seat.shots
	end
	return game.allPresent ~= false
		and game.seconds >= c.QualitySeconds
		and ((sideShots.A >= c.QualityShots and sideShots.B >= c.QualityShots) or game.winner ~= nil)
end

function Rewards.forGame(game: Game, history: { [number]: History }): { [number]: Reward }
	local c = Config.Progress.Coins
	local result: { [number]: Reward } = {}
	local sideShots: { [string]: number } = { A = 0, B = 0 }
	for _, seat in game.seats do
		sideShots[seat.side] += seat.shots
	end
	local real = c.RepeatQuality and Rewards.quality(game)
	-- Proposals for Daniel, each off by default (docs/PROGRESSION.md "Balance proposals, P15"):
	-- FewShotsPay: in a real-length game nobody left, one shot is enough to have played, so a player the other side
	-- (or a 2v2 teammate) ran the table on isn't treated as idle, and the winner keeps the win bonus
	local minShots = if c.FewShotsPay
			and game.allPresent ~= false
			and game.seconds >= c.QualitySeconds
		then math.min(1, c.MinShots)
		else c.MinShots
	-- TeamPots: in 2v2 each player counts their side's own balls, so a 2v2 game pays about what a 1v1 game does
	local sidePots: { [string]: number } = { A = 0, B = 0 }
	local sideSeats: { [string]: number } = { A = 0, B = 0 }
	for _, seat in game.seats do
		sidePots[seat.side] += math.max(0, seat.sunk)
		sideSeats[seat.side] += 1
	end
	for _, seat in game.seats do
		local why: { string } = {}
		local coins = 0
		local pots = if c.TeamPots and sideSeats[seat.side] > 1 then sidePots[seat.side] else seat.sunk
		pots = math.clamp(math.floor(pots), 0, c.PotCap)
		if game.bot then
			table.insert(why, "bot")
		elseif game.seconds < c.MinGameSeconds then
			table.insert(why, "short")
		elseif not seat.present then
			table.insert(why, "left")
		elseif seat.shots < minShots then
			table.insert(why, "idle")
		elseif game.allPresent == false and game.seconds < c.ForfeitMinSeconds then
			-- Someone left early. The leaver gets nothing (above); a player who stayed and played gets a share of a
			-- finished game a few times a day, never the win bonus, so a quick forfeit is never worth arranging
			local past: History = history[seat.id] or { earnedToday = 0, repeats = 0 }
			if (past.abandonedToday or 0) >= c.AbandonDaily then
				table.insert(why, "short")
			else
				coins = math.floor((c.Complete + pots * c.PerPot) * c.AbandonShare)
				table.insert(why, "abandoned")
				if past.repeats >= c.RepeatLimit then
					coins = math.floor(coins * c.RepeatShare)
					table.insert(why, "repeat")
				end
				coins = math.min(coins, math.max(0, c.DailyCap - past.earnedToday))
			end
		else
			coins = c.Complete + pots * c.PerPot
			table.insert(why, "complete")
			local loser: Side = if game.winner == "A" then "B" else "A"
			if game.winner == seat.side and sideShots[loser] >= minShots then
				coins += c.Win
				table.insert(why, "win")
			elseif game.winner == seat.side then
				-- Won, but the other side barely played: the end screen says why there's no bonus
				table.insert(why, "noWinBonus")
			else
				-- Proposal, 0 (off) by default: a little more for finishing a game you lost
				coins += c.LossBonus
			end
			local past: History = history[seat.id] or { earnedToday = 0, repeats = 0 }
			-- Proposal, off by default: a player's first NewPlayerGames paid games each pay NewPlayerBonus more, counted
			-- by games played, never by time, so nothing runs out while they're away
			if c.NewPlayerGames > 0 and (past.paidGames or 0) < c.NewPlayerGames then
				coins += c.NewPlayerBonus
				-- "welcome": the end screen can say where the extra Coins came from (P17)
				table.insert(why, "welcome")
			end
			if past.repeats >= c.RepeatLimit then
				-- "repeatReal": a real game against the same people (Levels and the end screen read it)
				coins = math.floor(coins * (if real then c.RepeatQualityShare else c.RepeatShare))
				table.insert(why, if real then "repeatReal" else "repeat")
			end
			local room = math.max(0, c.DailyCap - past.earnedToday)
			if coins > room then
				coins = room
				table.insert(why, "cap")
			end
		end
		result[seat.id] = { coins = coins, why = why, pots = pots }
	end
	return result
end

-- The UTC day a time falls on, for the daily cap and the daily shop
-- How many recent games (within `window` seconds of `now`) were against any of the same opponents, so rotating one
-- player in or out of a 2v2 group doesn't reset the repeat rule. Drops entries older than the window from `list`,
-- then adds this game, keeping at most `keep` entries (the newest) when given. `list` holds { opponents = ids, at = time }
function Rewards.repeats(
	list: { { opponents: { number }, at: number } },
	opponents: { number },
	now: number,
	window: number,
	keep: number?
): number
	local count = 0
	for i = #list, 1, -1 do
		local entry = list[i]
		if now - entry.at > window then
			table.remove(list, i)
		else
			for _, id in opponents do
				if table.find(entry.opponents, id) then
					count += 1
					break
				end
			end
		end
	end
	table.insert(list, { opponents = table.clone(opponents), at = now })
	while keep and #list > keep do
		table.remove(list, 1)
	end
	return count
end

-- Whether a reward's reasons (`why`) are a real finished game ("complete"), the games that count as paid for free
-- boxes: an early-forfeit share ("abandoned") pays Coins but isn't one
function Rewards.real(why: { string }): boolean
	return table.find(why, "complete") ~= nil
end

function Rewards.day(unixSeconds: number): number
	return math.floor(unixSeconds / 86400)
end

return Rewards
