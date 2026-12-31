--!strict
-- Pool! economy simulation (docs/PROGRESSION.md "Economy simulation"). Run with `lune run tools/EconomySim`.
-- It plays simulated players through the game's own pure rules: Rewards.forGame (Coins, the repeat rule, the daily
-- cap), Levels (XP), Achievements, Mastery, Boxes.earned and the Ledger's buys and box openings, on a SaveData record,
-- so a changed Config number or rule only needs a rerun. What it assumes about play (game length, win rate, balls
-- sunk, how many opponents, how long a day's session is, what the player buys) is the PROFILES table below: guesses
-- to replace with playtest numbers.
--
-- Every profile spends greedily: the cheapest ability it can unlock, then the cheapest cosmetic, and opens every box
-- it earns at once. That is the fastest anyone collects; real players take longer.

local Abilities = require("../src/Shared/Progress/Abilities")
local Achievements = require("../src/Shared/Progress/Achievements")
local Boxes = require("../src/Shared/Progress/Boxes")
local Config = require("../src/Shared/Config")
local Cosmetics = require("../src/Shared/Progress/Cosmetics")
local Ledger = require("../src/Shared/Progress/Ledger")
local Levels = require("../src/Shared/Progress/Levels")
local Mastery = require("../src/Shared/Progress/Mastery")
local Rewards = require("../src/Shared/Progress/Rewards")
local SaveData = require("../src/Shared/SaveData")
local Unlock = require("../src/Shared/Progress/Unlock")

type Profile = {
	name: string,
	minutesPerDay: number, -- one session a day
	gameMinutes: number, -- a game, from the break to the 8
	betweenMinutes: number, -- joining, the coin flip, the end screen
	winRate: number,
	potsWon: number, -- own balls sunk in a game won (7 to win, fewer if the other side fouls on the 8)
	potsLost: number, -- mean own balls sunk in a game lost
	opponents: number, -- distinct opponents met in turn: 1 is one friend every game
	usesPerGame: number, -- abilities used a game, spread over the loadout
	leaveShare: number, -- share of games the player leaves before the end (pays nothing)
	-- Optional, for the social and farming profiles (defaults: 12 shots a side, nobody leaves, no 2v2, one server)
	shotsMine: number?, -- the player's shots a game
	shotsTheirs: number?, -- the other side's shots a game
	opponentLeaves: number?, -- share of games the other side forfeits (Leave) before the end: allPresent false
	team: boolean?, -- 2v2 with a fixed group of four: two of the other three are the opponents, rotating
	hopEvery: number?, -- moves to a new server after this many games (resets the repeat list unless PersistRepeats)
	leaveMinutes: number?, -- how far into a game the other side leaves, when it does (default: the game's length)
	-- P15 personas (all optional)
	runOverShare: number?, -- share of lost games the other side ran the table on: the player took only 2 shots
	teamSunk: number?, -- 2v2 (team): the teammate's own balls sunk a game, so TeamPots can be compared
	cosmeticsFirst: boolean?, -- spends on cosmetics before abilities (a collector)
}

local PROFILES: { Profile } = {
	{
		name = "casual",
		minutesPerDay = 30,
		gameMinutes = 5,
		betweenMinutes = 1.5,
		winRate = 0.4,
		potsWon = 6.5,
		potsLost = 2.5,
		opponents = 1000,
		usesPerGame = 1.5,
		leaveShare = 0.1,
	},
	{
		name = "regular",
		minutesPerDay = 90,
		gameMinutes = 4.5,
		betweenMinutes = 1,
		winRate = 0.5,
		potsWon = 6.8,
		potsLost = 3.5,
		opponents = 1000,
		usesPerGame = 2,
		leaveShare = 0.05,
	},
	{
		name = "skilled",
		minutesPerDay = 90,
		gameMinutes = 4,
		betweenMinutes = 1,
		winRate = 0.65,
		potsWon = 7,
		potsLost = 4.5,
		opponents = 1000,
		usesPerGame = 2.5,
		leaveShare = 0.03,
	},
	{
		name = "one friend",
		minutesPerDay = 60,
		gameMinutes = 4.5,
		betweenMinutes = 1,
		winRate = 0.5,
		potsWon = 6.8,
		potsLost = 3.5,
		opponents = 1,
		usesPerGame = 2,
		leaveShare = 0,
	},
	{
		name = "friend group",
		minutesPerDay = 60,
		gameMinutes = 4.5,
		betweenMinutes = 1,
		winRate = 0.5,
		potsWon = 6.8,
		potsLost = 3.5,
		opponents = 3,
		usesPerGame = 2,
		leaveShare = 0,
	},
	{
		name = "four friends 2v2",
		minutesPerDay = 60,
		gameMinutes = 5.5,
		betweenMinutes = 1,
		winRate = 0.5,
		potsWon = 3.5,
		potsLost = 1.8,
		opponents = 3,
		usesPerGame = 1.5,
		leaveShare = 0,
		shotsMine = 7,
		shotsTheirs = 14,
		team = true,
	},
	{
		name = "rotating strangers, hopping servers",
		minutesPerDay = 60,
		gameMinutes = 4.5,
		betweenMinutes = 1,
		winRate = 0.5,
		potsWon = 6.8,
		potsLost = 3.5,
		opponents = 1000,
		usesPerGame = 2,
		leaveShare = 0,
		hopEvery = 3,
	},
	{
		-- The other side forfeits as soon as a game can pay (61 s): an arranged quick win, over and over
		name = "quick forfeits by a friend",
		minutesPerDay = 60,
		gameMinutes = 1.02,
		betweenMinutes = 0.5,
		winRate = 1,
		potsWon = 1,
		potsLost = 0,
		opponents = 1,
		usesPerGame = 0,
		leaveShare = 0,
		shotsMine = 3,
		shotsTheirs = 3,
		opponentLeaves = 1,
	},
	{
		-- The same arranged forfeits, hopping to a new server after every 3 (the daily forfeit cap's weak spot)
		name = "quick forfeits, hopping servers",
		minutesPerDay = 60,
		gameMinutes = 1.02,
		betweenMinutes = 0.5,
		winRate = 1,
		potsWon = 1,
		potsLost = 0,
		opponents = 1,
		usesPerGame = 0,
		leaveShare = 0,
		shotsMine = 3,
		shotsTheirs = 3,
		opponentLeaves = 1,
		hopEvery = 3,
	},
	{
		-- Two accounts of one person: the main always wins, as fast as a game can be called real (2.5 min, 6 shots a
		-- side), hopping servers to dodge the repeat rule
		name = "alt account, real-length games, hopping",
		minutesPerDay = 120,
		gameMinutes = 2.55,
		betweenMinutes = 0.5,
		winRate = 1,
		potsWon = 7,
		potsLost = 0,
		opponents = 1,
		usesPerGame = 0,
		leaveShare = 0,
		shotsMine = 8,
		shotsTheirs = 6,
		hopEvery = 3,
	},
	{
		-- An ordinary player whose opponent leaves 2 minutes in, one game in four (rage quits, disconnects, griefing)
		name = "regular, opponents leave early 1 in 4",
		minutesPerDay = 90,
		gameMinutes = 5,
		betweenMinutes = 0.5,
		winRate = 0.5,
		potsWon = 7,
		potsLost = 3,
		opponents = 1000,
		usesPerGame = 2,
		leaveShare = 0.03,
		opponentLeaves = 0.25,
		leaveMinutes = 2,
	},
	{
		-- A strong player who often runs out quickly: short games, few shots for the other side
		name = "skilled, quick legal wins",
		minutesPerDay = 90,
		gameMinutes = 3,
		betweenMinutes = 0.5,
		winRate = 0.75,
		potsWon = 7,
		potsLost = 3,
		opponents = 1000,
		usesPerGame = 2,
		leaveShare = 0.02,
		shotsMine = 10,
		shotsTheirs = 4,
	},
}

-- A small seeded generator with Random's two methods (Lune has no Random)
type Random = { NextNumber: (Random) -> number, NextInteger: (Random, number, number) -> number }
local function newRandom(seed: number): Random
	local state = seed * 7919 + 1
	local function nextNumber(): number
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
	return {
		NextNumber = function(_self: Random): number
			return nextNumber()
		end,
		NextInteger = function(_self: Random, low: number, high: number): number
			return low + math.floor(nextNumber() * (high - low + 1))
		end,
	}
end

local CHECKPOINTS = { 0.25, 0.5, 1, 3, 5, 10, 25, 50, 100 } -- hours played
local RUNS = 200 -- players per profile; the tables show their mean
local DAY = 86400
local START = 1_800_000_000 -- a UTC midnight-aligned start doesn't matter: each session starts at 18:00 UTC

local out: { string } = {}
local function say(text: string)
	table.insert(out, text)
end

-- Every cosmetic that can be bought directly, cheapest first, with its price
local shopCosmetics: { { id: string, price: number } } = {}
for _, cosmetic in Cosmetics.LIST do
	if cosmetic.source == "shop" then
		table.insert(
			shopCosmetics,
			{ id = cosmetic.id, price = (Config.Progress.Cosmetics.Price :: any)[cosmetic.rarity] }
		)
	end
end
table.sort(shopCosmetics, function(a, b)
	return a.price < b.price
end)
local cosmeticsTotal, defaults = 0, 0
for _, cosmetic in Cosmetics.LIST do
	cosmeticsTotal += 1
	if cosmetic.source == "default" then
		defaults += 1
	end
end
-- Abilities a player can unlock today (live, from the shop), cheapest first
local shopAbilities: { { id: string, price: number } } = {}
local storyboardCost = 0
for _, ability in Abilities.LIST do
	local price = Unlock.price(ability.id)
	if price and ability.live then
		table.insert(shopAbilities, { id = ability.id, price = price })
	elseif not ability.live then
		storyboardCost += (Config.Progress.Unlock.DirectCost :: any)[ability.rarity] or 0
	end
end
table.sort(shopAbilities, function(a, b)
	return a.price < b.price
end)

type Snapshot = {
	earned: number,
	held: number,
	level: number,
	achievements: number,
	abilities: number,
	cosmetics: number,
	boxes: number,
	masteryTop: number,
	capped: number,
	repeatGames: number,
	games: number,
	xp: number,
	boxesEarned: number, -- free boxes given so far (opened at once, so `boxes` held is about 0)
}
type Milestones = { [string]: number? }

local function roundPots(mean: number, rng: Random): number
	local whole = math.floor(mean)
	return math.clamp(whole + (if rng:NextNumber() < mean - whole then 1 else 0), 0, 7)
end

-- One simulated player: plays sessions day by day until the last checkpoint, noting the checkpoints and when milestones fall
local function play(profile: Profile, rng: Random, checkpoints: { number }?): ({ Snapshot }, Milestones)
	local points = checkpoints or CHECKPOINTS
	local record = SaveData.new()
	local boxesEarned = 0
	local recent: { { opponents: { number }, at: number } } = {}
	local snapshots: { Snapshot } = {}
	local milestones: Milestones = {}
	local earned, capped, repeatGames, games = 0, 0, 0, 0
	local played = 0 -- minutes
	local nextCheck = 1
	local nextOpponent = 0
	local tx = 0
	local perGame = profile.gameMinutes + profile.betweenMinutes
	local day = 0
	local function mark(name: string)
		if milestones[name] == nil then
			milestones[name] = played / 60
		end
	end
	local function snapshot()
		local top = 0
		for _, uses in record.mastery do
			top = math.max(top, (Mastery.tier(uses)))
		end
		local boxesHeld = 0
		for _, held in record.boxes do
			boxesHeld += held
		end
		table.insert(snapshots, {
			earned = earned,
			held = record.coins,
			level = (Levels.of(record.xp)),
			achievements = #record.achievements,
			abilities = #record.abilities,
			cosmetics = #record.cosmetics + defaults,
			boxes = boxesHeld,
			masteryTop = top,
			capped = capped,
			repeatGames = repeatGames,
			games = games,
			xp = record.xp,
			boxesEarned = boxesEarned,
		})
	end
	while nextCheck <= #points do
		local sessionStart = START + day * DAY + 18 * 3600
		local sessionMinutes = 0
		while sessionMinutes + perGame <= profile.minutesPerDay and nextCheck <= #points do
			local now = sessionStart + math.floor(sessionMinutes * 60)
			sessionMinutes += perGame
			played += perGame
			games += 1
			nextOpponent = nextOpponent % profile.opponents + 1
			local opponent = 1_000_000 + nextOpponent
			-- 2v2 in a group of four: the two of the other three who aren't the teammate this game
			local opponents = { opponent }
			if profile.team then
				opponents = {}
				for other = 1, 3 do
					if other ~= nextOpponent then
						table.insert(opponents, 1_000_000 + other)
					end
				end
			end
			-- A new server forgets this player's recent games, unless the record keeps them
			if profile.hopEvery and games % profile.hopEvery == 1 and not Config.Progress.Coins.PersistRepeats then
				table.clear(recent)
				-- ...and today's early-forfeit count, which only the record keeps with PersistRepeats or PersistForfeits
				if not Config.Progress.Coins.PersistForfeits then
					record.daily.abandoned = nil
				end
			end
			local theyLeave = rng:NextNumber() < (profile.opponentLeaves or 0)
			local won = rng:NextNumber() < profile.winRate
			local present = rng:NextNumber() >= profile.leaveShare
			local sunk = roundPots(if won then profile.potsWon else profile.potsLost, rng)
			-- Run over: the other side cleared the table and the player took only 2 shots
			local shotsMine = profile.shotsMine or 12
			if not won and rng:NextNumber() < (profile.runOverShare or 0) then
				shotsMine = 2
				sunk = math.min(sunk, 1)
			end
			local seats: { Rewards.Seat } = {
				{ id = 1, side = "A", shots = shotsMine, sunk = sunk, present = present },
				{ id = opponent, side = "B", shots = profile.shotsTheirs or 12, sunk = 3, present = not theyLeave },
			}
			if profile.team then
				-- The teammate, for TeamPots: their own balls this game
				table.insert(seats, {
					id = 2,
					side = "A",
					shots = profile.shotsMine or 12,
					sunk = roundPots(profile.teamSunk or sunk, rng),
					present = true,
				})
			end
			local repeats = Rewards.repeats(
				recent,
				opponents,
				now,
				Config.Progress.Coins.RepeatWindowSeconds,
				Config.Progress.Coins.RecentKept
			)
			local reward = Rewards.forGame({
				seconds = (if theyLeave and profile.leaveMinutes then profile.leaveMinutes else profile.gameMinutes)
					* 60,
				winner = if won then "A" else "B",
				bot = false,
				allPresent = present and not theyLeave,
				seats = seats,
			}, {
				[1] = {
					earnedToday = Ledger.earnedToday(record, now),
					repeats = repeats,
					abandonedToday = Ledger.abandonedToday(record, now),
					paidGames = record.stats.paidGames,
				},
			})[1]
			if table.find(reward.why, "cap") then
				capped += 1
			end
			if table.find(reward.why, "repeat") or table.find(reward.why, "repeatReal") then
				repeatGames += 1
			end
			-- The same steps as Server/Progression's payout
			if present then
				record.stats.games += 1
				if won then
					record.stats.wins += 1
				end
			end
			tx += 1
			if reward.coins > 0 and Ledger.pay(record, `game:{tx}`, reward.coins, "match", now) then
				earned += reward.coins
				-- Only real games count as paid (Server/Progression)
				if Rewards.real(reward.why) then
					record.stats.paidGames += 1
					local box = Boxes.earned(record.stats.paidGames)
					if box and Ledger.giveBox(record, box, `earned:{tx}`, now) then
						boxesEarned += 1
						mark("first box")
					end
				end
			end
			local length = (if theyLeave and profile.leaveMinutes then profile.leaveMinutes else profile.gameMinutes)
				* 60
			local xp = Levels.forGame(reward.why, reward.pots, won, length, Ledger.xpToday(record, now))
			record.xp += xp
			Ledger.noteGame(record, xp, table.find(reward.why, "abandoned") ~= nil, now)
			Achievements.countGame(record, reward.why, sunk, won)
			local used: { [string]: number } = {}
			local uses = math.floor(profile.usesPerGame + rng:NextNumber())
			for _ = 1, uses do
				local id = record.loadout[rng:NextInteger(1, #record.loadout)]
				used[id] = (used[id] or 0) + 1
			end
			Mastery.countGame(record.mastery, reward.why, used)
			local before = record.coins
			Achievements.award(record, 1, (Levels.of(record.xp)), now)
			earned += record.coins - before
			-- Spend: open boxes, then the cheapest ability, then the cheapest cosmetic it can afford
			for boxId, held in record.boxes do
				for _ = 1, held do
					tx += 1
					local opened = Ledger.openBox(record, boxId, rng:NextNumber(), `open:{tx}`, now)
					if opened then
						mark("first box item")
					end
				end
			end
			local function buyAbilities()
				for _, offer in shopAbilities do
					tx += 1
					if Ledger.buyAbility(record, offer.id, `buy:{tx}`, now) then
						mark("first ability unlock")
					end
				end
			end
			local function buyCosmetics()
				for _, offer in shopCosmetics do
					tx += 1
					if
						record.coins >= offer.price
						and Ledger.buyCosmetic(record, offer.id, offer.price, `c:{tx}`, now)
					then
						mark("first cosmetic bought")
					end
				end
			end
			-- A collector buys cosmetics first; everyone else abilities first
			if profile.cosmeticsFirst then
				buyCosmetics()
				buyAbilities()
			else
				buyAbilities()
				buyCosmetics()
			end
			local allAbilities = true
			for _, offer in shopAbilities do
				allAbilities = allAbilities and table.find(record.abilities, offer.id) ~= nil
			end
			if allAbilities then
				mark("every live ability")
			end
			if #record.cosmetics + defaults >= cosmeticsTotal then
				mark("every cosmetic")
			end
			for _, kind in Cosmetics.KINDS do
				local all = true
				for _, cosmetic in Cosmetics.ofKind(kind) do
					all = all and (cosmetic.source == "default" or table.find(record.cosmetics, cosmetic.id) ~= nil)
				end
				if all then
					mark(`every {kind}`)
				end
			end
			if earned >= storyboardCost then
				mark("Coins for the 9 storyboard abilities")
			end
			for tier = 1, #Config.Progress.Mastery.Tiers do
				for _, uses2 in record.mastery do
					if Mastery.tier(uses2) >= tier then
						mark(`a mastery tier {tier}`)
					end
				end
			end
			while nextCheck <= #points and played / 60 >= points[nextCheck] do
				snapshot()
				nextCheck += 1
			end
		end
		day += 1
	end
	return snapshots, milestones
end

local MILESTONES = {
	"first ability unlock",
	"first cosmetic bought",
	"first box",
	"every live ability",
	"every cue",
	"every balls",
	"every effect",
	"every victory",
	"every emote",
	"every cosmetic",
	"a mastery tier 1",
	"a mastery tier 4",
	"Coins for the 9 storyboard abilities",
}

-- `lune run tools/EconomySim presets`: the same players under alternative Config values, one line each, so options can
-- be compared before Daniel picks (none is applied to Config). Each preset sets a few values for its run, then puts
-- them back.
type Preset = { name: string, set: { { group: { [string]: any }, key: string, value: any } } }
local C = Config.Progress.Coins
local PRESETS: { Preset } = {
	{
		name = "old rule (3 in 30 min, then 25%, every repeat; forfeits paid from 60 s)",
		set = {
			{ group = C, key = "RepeatQuality", value = false },
			{ group = C, key = "ForfeitMinSeconds", value = 0 },
		},
	},
	{
		name = "friendlier count (6 in 30 min, then 50%)",
		set = {
			{ group = C, key = "RepeatQuality", value = false },
			{ group = C, key = "ForfeitMinSeconds", value = 0 },
			{ group = C, key = "RepeatLimit", value = 6 },
			{ group = C, key = "RepeatShare", value = 0.5 },
		},
	},
	{
		name = "quality rule, real repeats 75%",
		set = { { group = C, key = "RepeatQualityShare", value = 0.75 } },
	},
	{ name = "today: real repeats in full, abandoned games half (3 a day), XP by length", set = {} },
	{
		name = "quality rule + PersistRepeats (cross-server)",
		set = { { group = C, key = "PersistRepeats", value = true } },
	},
	{
		name = "PersistForfeits (the forfeit count alone, cross-server)",
		set = { { group = C, key = "PersistForfeits", value = true } },
	},
	{
		name = "XP: per game, no length scaling",
		set = { { group = Config.Progress.Xp, key = "FullSeconds", value = 0 } },
	},
	{
		name = "XP: the whole game by length (ScaleAll)",
		set = { { group = Config.Progress.Xp, key = "ScaleAll", value = true } },
	},
	{
		name = "XP: per game, hard cap 1,500 a day",
		set = {
			{ group = Config.Progress.Xp, key = "FullSeconds", value = 0 },
			{ group = Config.Progress.Xp, key = "DailyCap", value = 1500 },
		},
	},
	{
		name = "XP: per game, half past 1,000 a day",
		set = {
			{ group = Config.Progress.Xp, key = "FullSeconds", value = 0 },
			{ group = Config.Progress.Xp, key = "SoftCap", value = 1000 },
		},
	},
	{
		name = "early forfeits pay nobody (AbandonShare 0)",
		set = { { group = C, key = "AbandonShare", value = 0 } },
	},
	{
		name = "slower levels (each level +50 XP, not +25)",
		set = { { group = Config.Progress.Xp, key = "LevelStep", value = 50 } },
	},
	{
		name = "a free box every 8 paid games, not 5",
		set = { { group = Config.Progress.Boxes, key = "GamesPerBox", value = 8 } },
	},
	-- The P15 proposals (docs/PROGRESSION.md "Balance proposals, P15"), each off in Config
	{ name = "P15 FewShotsPay (a run-out loser is paid)", set = { { group = C, key = "FewShotsPay", value = true } } },
	{ name = "P15 TeamPots (2v2 counts the side's pots)", set = { { group = C, key = "TeamPots", value = true } } },
	{ name = "P15 LossBonus 5", set = { { group = C, key = "LossBonus", value = 5 } } },
	{
		name = "P15 NewPlayer +10 Coins for the first 10 paid games",
		set = { { group = C, key = "NewPlayerGames", value = 10 }, { group = C, key = "NewPlayerBonus", value = 10 } },
	},
	{
		name = "P15 FirstBoxAt 2 (an early first box)",
		set = { { group = Config.Progress.Boxes, key = "FirstBoxAt", value = 2 } },
	},
	{
		name = "P15 all five together",
		set = {
			{ group = C, key = "FewShotsPay", value = true },
			{ group = C, key = "TeamPots", value = true },
			{ group = C, key = "LossBonus", value = 5 },
			{ group = C, key = "NewPlayerGames", value = 10 },
			{ group = C, key = "NewPlayerBonus", value = 10 },
			{ group = Config.Progress.Boxes, key = "FirstBoxAt", value = 2 },
		},
	},
}

-- `lune run tools/EconomySim personas [preset word] [runs]` (P15): the brief's nine kinds of player at 30 min, 1, 5, 10
-- and 50 h played, today's Config or one preset (matched by a word of its name). Play is ASSUMED, not measured: game
-- length, win rate, pots, minutes a day and the run-out share below are guesses to replace with playtest numbers.
local PERSONAS: { Profile } = {
	{
		name = "new player",
		minutesPerDay = 30,
		gameMinutes = 5.5,
		betweenMinutes = 1.5,
		winRate = 0.35,
		potsWon = 6,
		potsLost = 2,
		opponents = 1000,
		usesPerGame = 1,
		leaveShare = 0.05,
		runOverShare = 0.2,
	},
	{
		name = "casual",
		minutesPerDay = 30,
		gameMinutes = 5,
		betweenMinutes = 1.5,
		winRate = 0.4,
		potsWon = 6.5,
		potsLost = 2.5,
		opponents = 1000,
		usesPerGame = 1.5,
		leaveShare = 0.1,
		runOverShare = 0.1,
	},
	{
		name = "skilled",
		minutesPerDay = 90,
		gameMinutes = 4,
		betweenMinutes = 1,
		winRate = 0.65,
		potsWon = 7,
		potsLost = 4.5,
		opponents = 1000,
		usesPerGame = 2.5,
		leaveShare = 0.03,
	},
	{
		name = "frequent loser",
		minutesPerDay = 60,
		gameMinutes = 5,
		betweenMinutes = 1,
		winRate = 0.2,
		potsWon = 6,
		potsLost = 2,
		opponents = 1000,
		usesPerGame = 1.5,
		leaveShare = 0.05,
		runOverShare = 0.25,
	},
	{
		name = "two friends 1v1",
		minutesPerDay = 60,
		gameMinutes = 4.5,
		betweenMinutes = 1,
		winRate = 0.5,
		potsWon = 6.8,
		potsLost = 3.5,
		opponents = 1,
		usesPerGame = 2,
		leaveShare = 0,
		runOverShare = 0.1,
	},
	{
		name = "four friends 2v2",
		minutesPerDay = 60,
		gameMinutes = 5.5,
		betweenMinutes = 1,
		winRate = 0.5,
		potsWon = 3.5,
		potsLost = 1.8,
		opponents = 3,
		usesPerGame = 1.5,
		leaveShare = 0,
		shotsMine = 7,
		shotsTheirs = 14,
		team = true,
		teamSunk = 3.5,
		runOverShare = 0.15,
	},
	{
		name = "cosmetic collector",
		minutesPerDay = 90,
		gameMinutes = 4.5,
		betweenMinutes = 1,
		winRate = 0.5,
		potsWon = 6.8,
		potsLost = 3.5,
		opponents = 1000,
		usesPerGame = 2,
		leaveShare = 0.05,
		cosmeticsFirst = true,
	},
	{
		name = "long-term dedicated",
		minutesPerDay = 180,
		gameMinutes = 4.5,
		betweenMinutes = 1,
		winRate = 0.55,
		potsWon = 6.9,
		potsLost = 3.8,
		opponents = 1000,
		usesPerGame = 2,
		leaveShare = 0.03,
	},
	{
		name = "farmer: alt account, hopping",
		minutesPerDay = 120,
		gameMinutes = 2.55,
		betweenMinutes = 0.5,
		winRate = 1,
		potsWon = 7,
		potsLost = 0,
		opponents = 1,
		usesPerGame = 0,
		leaveShare = 0,
		shotsMine = 8,
		shotsTheirs = 6,
		hopEvery = 3,
	},
	{
		-- FewShotsPay's worst case: the alt takes 1 shot and sits out 1.6-minute games (past QualitySeconds)
		name = "farmer: alt sits out short games",
		minutesPerDay = 120,
		gameMinutes = 1.6,
		betweenMinutes = 0.5,
		winRate = 1,
		potsWon = 7,
		potsLost = 0,
		opponents = 1,
		usesPerGame = 0,
		leaveShare = 0,
		shotsMine = 8,
		shotsTheirs = 1,
		hopEvery = 3,
	},
	{
		name = "farmer: quick forfeits, hopping",
		minutesPerDay = 60,
		gameMinutes = 1.02,
		betweenMinutes = 0.5,
		winRate = 1,
		potsWon = 1,
		potsLost = 0,
		opponents = 1,
		usesPerGame = 0,
		leaveShare = 0,
		shotsMine = 3,
		shotsTheirs = 3,
		opponentLeaves = 1,
		hopEvery = 3,
	},
}
-- The profiles the presets compare
local COMPARED = {
	casual = true,
	["one friend"] = true,
	["four friends 2v2"] = true,
	["rotating strangers, hopping servers"] = true,
	["quick forfeits by a friend"] = true,
	["quick forfeits, hopping servers"] = true,
	["alt account, real-length games, hopping"] = true,
	regular = true,
	["regular, opponents leave early 1 in 4"] = true,
	["skilled, quick legal wins"] = true,
}
local process = require("@lune/process")
if process.args[1] == "presets" then
	local runs = 60
	print(
		"preset | profile | Coins/h at 10 h | Coins held at 50 h | level at 10 h | level at 50 h | every cosmetic | mastery tier 4 | repeat-rate games by 50 h"
	)
	for _, preset in PRESETS do
		-- `presets <word>`: only the presets whose name holds it
		if process.args[2] and not string.find(preset.name, process.args[2], 1, true) then
			continue
		end
		local saved = {}
		for i, change in preset.set do
			saved[i] = change.group[change.key]
			change.group[change.key] = change.value
		end
		for _, profile in PROFILES do
			if not COMPARED[profile.name] then
				continue
			end
			-- `presets <word> <word>`: only the profiles whose name holds the second
			if process.args[3] and not string.find(profile.name, process.args[3], 1, true) then
				continue
			end
			local coins10, held50, level10, level50, repeats = 0, 0, 0, 0, 0
			local cosmetic, master = {}, {}
			for run = 1, runs do
				local snapshots, milestones = play(profile, newRandom(run))
				coins10 += snapshots[6].earned / 10
				held50 += snapshots[8].held
				level10 += snapshots[6].level
				level50 += snapshots[8].level
				repeats += snapshots[8].repeatGames / snapshots[8].games
				table.insert(cosmetic, milestones["every cosmetic"] or math.huge)
				table.insert(master, milestones["a mastery tier 4"] or math.huge)
			end
			table.sort(cosmetic)
			table.sort(master)
			local function median(list: { number }): string
				local value = list[math.ceil(#list / 2)]
				return if value == math.huge then "> 50 h" else string.format("%.1f h", value)
			end
			print(
				string.format(
					"%s | %s | %.0f | %.0f | %.1f | %.1f | %s | %s | %.0f%%",
					preset.name,
					profile.name,
					coins10 / runs,
					held50 / runs,
					level10 / runs,
					level50 / runs,
					median(cosmetic),
					median(master),
					repeats / runs * 100
				)
			)
		end
		for i, change in preset.set do
			change.group[change.key] = saved[i]
		end
	end
	return
end

if process.args[1] == "personas" then
	local runs = tonumber(process.args[3]) or 40
	local points = { 0.5, 1, 5, 10, 50 }
	local chosen: Preset? = nil
	if process.args[2] and process.args[2] ~= "today" then
		for _, preset in PRESETS do
			if string.find(preset.name, process.args[2], 1, true) then
				chosen = preset
				break
			end
		end
		assert(chosen, `no preset matches {process.args[2]}`)
	end
	local saved = {}
	if chosen then
		for i, change in chosen.set do
			saved[i] = change.group[change.key]
			change.group[change.key] = change.value
		end
	end
	print(`Config: {if chosen then chosen.name else "today"}; mean of {runs} players each; greedy spending`)
	print(
		"persona | hours | games | Coins earned | Coins held | XP | level | abilities owned | cosmetics owned | boxes earned"
	)
	for _, persona in PERSONAS do
		local sums: { [number]: { [string]: number } } = {}
		for run = 1, runs do
			local snapshots = play(persona, newRandom(run), points)
			for i, snap in snapshots do
				local sum = sums[i] or {}
				for _, key in { "games", "earned", "held", "xp", "level", "abilities", "cosmetics", "boxesEarned" } do
					sum[key] = (sum[key] or 0) + (snap :: any)[key]
				end
				sums[i] = sum
			end
		end
		for i, hours in points do
			local s = sums[i]
			print(
				string.format(
					"%s | %g | %.0f | %.0f | %.0f | %.0f | %.1f | %.1f/%d | %.1f/%d | %.1f",
					persona.name,
					hours,
					s.games / runs,
					s.earned / runs,
					s.held / runs,
					s.xp / runs,
					s.level / runs,
					s.abilities / runs,
					3 + #shopAbilities,
					s.cosmetics / runs,
					cosmeticsTotal,
					s.boxesEarned / runs
				)
			)
		end
	end
	if chosen then
		for i, change in chosen.set do
			change.group[change.key] = saved[i]
		end
	end
	return
end

local c = Config.Progress.Coins
say(
	`Rules: Coins {c.Complete} + {c.PerPot}/pot (cap {c.PotCap}) + {c.Win} win, daily cap {c.DailyCap}, repeat {c.RepeatLimit} in {c.RepeatWindowSeconds // 60} min then {c.RepeatShare * 100}% (real games {c.RepeatQualityShare * 100}%), forfeits under {c.ForfeitMinSeconds} s unpaid; XP {Config.Progress.Xp.Complete} + {Config.Progress.Xp.PerPot}/pot + {Config.Progress.Xp.Win} win`
)
say(
	`Catalog: {#shopAbilities} live abilities to unlock, 9 storyboard abilities ({storyboardCost} Coins at today's direct prices), {cosmeticsTotal} cosmetics ({defaults} owned from the start, {#shopCosmetics} in the shop, the rest from boxes), a free box every {Config.Progress.Boxes.GamesPerBox} paid games`
)
say(`Greedy spending (fastest possible collection), mean of {RUNS} players per profile`)
for _, profile in PROFILES do
	local sums: { Snapshot } = {}
	local reached: { [string]: { number } } = {}
	for run = 1, RUNS do
		local snapshots, milestones = play(profile, newRandom(run))
		for i, snap in snapshots do
			local sum = sums[i]
				or {
					earned = 0,
					held = 0,
					level = 0,
					achievements = 0,
					abilities = 0,
					cosmetics = 0,
					boxes = 0,
					masteryTop = 0,
					capped = 0,
					repeatGames = 0,
					games = 0,
				}
			for key, value in snap :: any do
				(sum :: any)[key] += value
			end
			sums[i] = sum
		end
		for name, at in milestones do
			reached[name] = reached[name] or {}
			table.insert(reached[name], at :: number)
		end
	end
	say("")
	say(
		`== {profile.name}: {profile.minutesPerDay} min a day, {profile.gameMinutes + profile.betweenMinutes} min a game, {math.floor(
			profile.winRate * 100
		)}% wins, {profile.opponents} opponent(s) in turn`
	)
	say(
		"hours | games | Coins earned | Coins/h | held | level | achievements | abilities | cosmetics | mastery tier | capped | repeat"
	)
	for i, hours in CHECKPOINTS do
		local s = sums[i]
		local function m(key: string): number
			return (s :: any)[key] / RUNS
		end
		say(
			string.format(
				"%5.2f | %5.0f | %6.0f | %4.0f | %5.0f | %5.1f | %4.1f/%d | %3.1f/%d | %4.1f/%d | %3.1f | %4.0f | %4.0f",
				hours,
				m("games"),
				m("earned"),
				m("earned") / hours,
				m("held"),
				m("level"),
				m("achievements"),
				#Achievements.LIST,
				m("abilities"),
				3 + #shopAbilities,
				m("cosmetics"),
				cosmeticsTotal,
				m("masteryTop"),
				m("capped"),
				m("repeatGames")
			)
		)
	end
	say("milestone | median hours played (players who reached it within 50 h)")
	for _, name in MILESTONES do
		local times = reached[name]
		if times then
			table.sort(times)
			say(
				string.format(
					"  %s | %.1f h (%d%%)",
					name,
					times[math.ceil(#times / 2)],
					math.floor(#times / RUNS * 100)
				)
			)
		else
			say(`  {name} | not within 50 h`)
		end
	end
end

print(table.concat(out, "\n"))
