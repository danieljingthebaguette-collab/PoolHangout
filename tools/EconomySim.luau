--!strict
-- Pool! economy estimate: Coins per game and per hour against the placeholder prices (docs/PROGRESSION.md).
-- Run it in Studio through the MCP (Edit, execute_luau with this file's body): it reads Config there, so a changed
-- number only needs a rerun. What it assumes about play (game length, balls sunk, win rate) is a parameter below,
-- not a measurement: replace them with playtest numbers when there are some.

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local progress = Config.Progress
local coins = progress.Coins

local GAME_MINUTES = 4 -- GAME_SPEC: a game lasts 3-5 minutes
local BETWEEN_MINUTES = 1 -- joining, the coin flip, the end screen
local PLAYERS = 4000
local rng = Random.new(7)
local out = {}
local function say(text: string)
	table.insert(out, text)
end

-- A winner sank all 7 of their group; a loser 0-6, more often a few than none
local function gameCoins(won: boolean): number
	local pots = if won then 7 else math.min(6, math.floor((rng:NextNumber() + rng:NextNumber()) * 3.5))
	return coins.Complete + math.min(pots, coins.PotCap) * coins.PerPot + (if won then coins.Win else 0)
end
local function mean(rate: number): number
	local total = 0
	for _ = 1, PLAYERS do
		total += gameCoins(rng:NextNumber() < rate)
	end
	return total / PLAYERS
end

local perGameMinutes = GAME_MINUTES + BETWEEN_MINUTES
say(
	`Coins: Complete {coins.Complete}, Win +{coins.Win}, {coins.PerPot} a pot up to {coins.PotCap}, daily cap {coins.DailyCap}; {perGameMinutes} min a game (assumed)`
)
say("win rate | Coins a game | Coins an hour | hours to the daily cap")
for _, rate in { 0.3, 0.5, 0.7 } do
	local perGame = mean(rate)
	local perHour = perGame * 60 / perGameMinutes
	say(string.format("  %3d%%   | %6.1f | %5.0f | %4.1f", rate * 100, perGame, perHour, coins.DailyCap / perHour))
end
say("session | games | Coins (50% wins, capped) | free boxes")
for _, minutes in { 20, 45, 90 } do
	local games = math.floor(minutes / perGameMinutes)
	local earned = 0
	for _ = 1, games do
		earned += gameCoins(rng:NextNumber() < 0.5)
	end
	say(
		string.format(
			"  %3d min | %2d | %4.0f | %.1f",
			minutes,
			games,
			math.min(earned, coins.DailyCap),
			games / progress.Boxes.GamesPerBox
		)
	)
end
local m = mean(0.5)
say(string.format("Costs in games at 50%% wins (%.1f Coins a game):", m))
say(string.format("  a random ability (%d): %.1f", progress.Unlock.RollCost, progress.Unlock.RollCost / m))
for _, rarity in { "Common", "Uncommon", "Rare", "Epic" } do
	local direct = progress.Unlock.DirectCost[rarity]
	local cosmetic = progress.Cosmetics.Price[rarity]
	say(
		string.format(
			"  %s: chosen ability %d (%.1f), cosmetic %d (%.1f)",
			rarity,
			direct,
			direct / m,
			cosmetic,
			cosmetic / m
		)
	)
end
return table.concat(out, "\n")
