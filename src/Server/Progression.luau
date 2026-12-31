--!strict
-- Coins, the ability collection and loadouts on the server (docs/PROGRESSION.md). Pays each finished game's rewards
-- once, unlocks abilities (direct or random) and equips loadouts, all on the player's record through the pure
-- Shared/Progress/Ledger, then saves it straight away and tells their screen (ProgressState, ProgressResult).
--
-- Clients only ask: every request is rate-limited, every argument checked, and the server alone decides prices,
-- rolls and rewards. The loadout can't change while the player is joined to a table or playing.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local PhysicsTestAccess = require(ReplicatedStorage.Shared.PhysicsTestAccess)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SaveData = require(ReplicatedStorage.Shared.SaveData)
local Abilities = require(ReplicatedStorage.Shared.Progress.Abilities)
local Achievements = require(ReplicatedStorage.Shared.Progress.Achievements)
local Ledger = require(ReplicatedStorage.Shared.Progress.Ledger)
local Mastery = require(ReplicatedStorage.Shared.Progress.Mastery)
local Levels = require(ReplicatedStorage.Shared.Progress.Levels)
local Rewards = require(ReplicatedStorage.Shared.Progress.Rewards)
local Unlock = require(ReplicatedStorage.Shared.Progress.Unlock)
local Match = require(script.Parent.Match)
local PlayerData = require(script.Parent.PlayerData)
local Tutorial = require(ReplicatedStorage.Shared.Rules.Tutorial)
local TableService = require(script.Parent.TableService)

local Progression = {}

local random = Random.new()
local lastRequest: { [Player]: number } = {}
-- Whether random unlocks may be shown to each player. They're bought with Coins earned by playing only, never Robux,
-- so Roblox's paid random item rules don't apply today; checking anyway keeps a later paid path honest.
local rollsAllowed: { [Player]: boolean } = {}
-- Recent games per player (user id): the opponents' ids joined, and when, for Rewards' repeat rule. Kept for this
-- server only, unless PersistRepeats keeps them in each player's record instead (repeatList)
local recent: { [number]: { { opponents: { number }, at: number } } } = {}

-- Today's XP and early-forfeit payouts per player (user id), for this server only while they aren't saved (persist)
local counters: { [number]: { day: number, coins: number, xp: number?, abandoned: number? } } = {}

-- Whether the repeat list and the daily XP and forfeit counters go in each player's saved record (the optional
-- `recent`, `daily.xp` and `daily.abandoned`, SaveData): only with PersistRepeats on, or in Studio with
-- Config.Debug.PersistRepeatsInStudio and the in-memory test store. Off, a record saved today is unchanged, and these
-- live in this server's tables instead
local function persist(): boolean
	return Config.Progress.Coins.PersistRepeats
		or (RunService:IsStudio() and Config.Debug.PersistRepeatsInStudio and Config.Debug.TestStore)
end

local function repeatList(id: number, record: SaveData.Record?): { { opponents: { number }, at: number } }
	if persist() and record then
		local list = record.recent or {}
		record.recent = list
		return list
	end
	local list = recent[id] or {}
	recent[id] = list
	return list
end

-- What Ledger's daily counters read and write: the record itself when they're saved, else a stand-in holding this
-- server's counters, so Ledger's day rollover works the same either way
local function dailyHolder(id: number, record: SaveData.Record): SaveData.Record
	if persist() then
		return record
	end
	local holder = { daily = counters[id] or { day = 0, coins = 0 } }
	return holder :: any
end
local function keepDaily(id: number, holder: SaveData.Record, record: SaveData.Record)
	if holder ~= record then
		counters[id] = holder.daily
	end
end
-- Where today's early-forfeit count is read: the record with Coins.PersistForfeits (or whenever the counters are
-- saved), so it survives a server hop; this server's counters otherwise
local function forfeitHolder(id: number, record: SaveData.Record): SaveData.Record
	return if Config.Progress.Coins.PersistForfeits then record else dailyHolder(id, record)
end
-- Forgets what this server keeps for players who have left, once it can't matter any more: every game is out of the repeat
-- window and the counters are from an earlier day. Until then it stays, so leaving and rejoining resets nothing.
-- Without it both tables grew by one entry for every player the server ever paid (cleanup audit 2026-12-30).
local function forget()
	local now = os.time()
	local here: { [number]: boolean } = {}
	for _, player in Players:GetPlayers() do
		here[player.UserId] = true
	end
	for id, list in recent do
		local newest = list[#list]
		if not here[id] and (not newest or now - newest.at > Config.Progress.Coins.RepeatWindowSeconds) then
			recent[id] = nil
		end
	end
	for id, counter in counters do
		if not here[id] and counter.day ~= Rewards.day(now) then
			counters[id] = nil
		end
	end
end

-- For the tests: how many players this server keeps repeat games or daily counters for, and how many policy answers
function Progression.remembered(): (number, number)
	local ids: { [number]: boolean } = {}
	for id in recent do
		ids[id] = true
	end
	for id in counters do
		ids[id] = true
	end
	local count = 0
	for _ in ids do
		count += 1
	end
	local answers = 0
	for _ in rollsAllowed do
		answers += 1
	end
	return count, answers
end

-- Called for each player a game paid, after the payment (Server/Cosmetics gives free boxes from it)
local paidListeners: { (Player, SaveData.Record, string) -> () } = {}

function Progression.onPaid(listener: (Player, SaveData.Record, string) -> ())
	table.insert(paidListeners, listener)
end

-- What the player's screen shows: their Coins, collection, loadout, the odds and prices, and whether saving is on
local function view(player: Player, record: SaveData.Record, saving: boolean): { [string]: any }
	local owned = SaveData.owned(record.abilities)
	local prices = {}
	for _, ability in Abilities.LIST do
		prices[ability.id] = Unlock.price(ability.id) or false
	end
	return {
		coins = record.coins,
		-- XP and the level it reaches (Progress/Levels), for the level card
		xp = record.xp,
		level = (Levels.of(record.xp)),
		-- Achievements earned and how far along each is (Progress/Achievements)
		achievements = Achievements.progress({
			realGames = record.stats.realGames,
			realWins = record.stats.realWins,
			pots = record.stats.pots,
			level = (Levels.of(record.xp)),
		}, record.achievements),
		-- Uses of each ability in real games, for the mastery tiers (Progress/Mastery)
		mastery = record.mastery,
		-- Lifetime counts the record really keeps, for the Profile (nothing estimated for older records): every game
		-- finished and won, and the real games, wins and own pots the achievements count (Progress/Achievements)
		stats = {
			games = record.stats.games,
			wins = record.stats.wins,
			realGames = record.stats.realGames,
			realWins = record.stats.realWins,
			pots = record.stats.pots,
			-- Real games that paid, for the "Next up" box goal (Progress/Goals)
			paidGames = record.stats.paidGames,
		},
		-- Show the one-time pointer to Coins, the shop and the loadout (docs/TUTORIAL.md "The economy pointer")
		economyTip = Tutorial.economyTip(record.tutorial, record.stats.paidGames, Config.Tutorial.EconomyTip),
		abilities = record.abilities,
		loadout = record.loadout,
		slots = Config.Progress.Loadout.Slots,
		saving = saving,
		odds = Unlock.odds(owned),
		rollCost = Config.Progress.Unlock.RollCost,
		prices = prices,
		rollAllowed = rollsAllowed[player] ~= false,
	}
end

local function send(player: Player)
	local record, saving = PlayerData.get(player)
	if record then
		Remotes.ProgressState:FireClient(player, view(player, record, saving))
	end
end

-- Sends the player's Coins and collection again, after another module changed their record (Server/Cosmetics)
Progression.refresh = send

-- Takes a request if the player's record is loaded and their last request was long enough ago
local function admit(player: Player): SaveData.Record?
	local now = os.clock()
	if now - (lastRequest[player] or -math.huge) < Config.Progress.RequestCooldown then
		return nil
	end
	lastRequest[player] = now
	return (PlayerData.get(player))
end

local function refuse(player: Player, why: string?)
	Remotes.ProgressResult:FireClient(player, { kind = "refused", why = why or "Can't do that now" })
end

local function txId(kind: string): string
	return kind .. ":" .. HttpService:GenerateGUID(false)
end

local function equip(player: Player, raw: unknown)
	local record = admit(player)
	if not record then
		return
	end
	if TableService.busy(player) then
		refuse(player, "Change your loadout after the game")
		return
	end
	local ok, why = Ledger.equip(record, raw)
	if not ok then
		refuse(player, why)
		send(player)
		return
	end
	-- Saved with the next autosave or when they leave, like a cosmetic: a save each time let one player changing their
	-- loadout over and over use up the server's DataStore requests (security pass 2026-12-30)
	PlayerData.changed(player)
	Remotes.ProgressResult:FireClient(player, { kind = "equip" })
	send(player)
end

local function buy(player: Player, id: unknown)
	local record = admit(player)
	if not record or type(id) ~= "string" then
		return
	end
	local ok, why = Ledger.buyAbility(record, id, txId("unlock"), os.time())
	if not ok then
		refuse(player, why)
		return
	end
	PlayerData.changed(player, true)
	Remotes.ProgressResult:FireClient(player, { kind = "unlock", id = id })
	send(player)
end

local function roll(player: Player)
	local record = admit(player)
	if not record then
		return
	end
	if rollsAllowed[player] == false then
		refuse(player, "Random unlocks aren't available for you; unlock abilities directly")
		return
	end
	-- Decided here, before any reveal plays
	local rolled, why = Ledger.rollAbility(record, random:NextNumber(), txId("roll"), os.time())
	if not rolled then
		refuse(player, why)
		return
	end
	PlayerData.changed(player, true)
	Remotes.ProgressResult:FireClient(
		player,
		{ kind = "roll", id = rolled.id, duplicate = rolled.duplicate, refund = rolled.refund }
	)
	send(player)
end

-- Unopened boxes the record holds, of every kind
local function boxCount(record: SaveData.Record): number
	local count = 0
	for _, held in record.boxes do
		count += held
	end
	return count
end

-- Games this server has already settled, by id, oldest first, so one reported twice counts once: the ledger alone
-- stopped a second payment of Coins, but XP, the stats, achievements and mastery were added again (P15, 2026-12-31)
local settled: { [string]: boolean } = {}
local settledOrder: { string } = {}
local SETTLED_KEPT = 200

-- A decided game: pays each player who earned Coins, once per game
local function paid(finished: Match.Finished)
	if settled[finished.id] then
		return
	end
	settled[finished.id] = true
	table.insert(settledOrder, finished.id)
	if #settledOrder > SETTLED_KEPT then
		settled[table.remove(settledOrder, 1) :: string] = nil
	end
	local c = Config.Progress.Coins
	local now = os.time()
	local seats: { Rewards.Seat } = {}
	local history: { [number]: Rewards.History } = {}
	local allPresent = true
	for _, seat in finished.seats do
		local id = seat.player.UserId
		local opponents = {}
		for _, other in finished.seats do
			if other.side ~= seat.side then
				table.insert(opponents, other.player.UserId)
			end
		end
		-- Any opponent in common counts as a repeat, so rotating one player through a 2v2 group doesn't reset it. A game
		-- under MinGameSeconds pays nobody and isn't remembered, so quick games can't push real ones out of the list
		local record = PlayerData.get(seat.player)
		local list = repeatList(id, record)
		local repeats = if finished.seconds >= c.MinGameSeconds
			then Rewards.repeats(list, opponents, now, c.RepeatWindowSeconds, c.RecentKept)
			else 0
		history[id] = {
			earnedToday = if record then Ledger.earnedToday(record, now) else 0,
			repeats = repeats,
			abandonedToday = if record then Ledger.abandonedToday(forfeitHolder(id, record), now) else 0,
			paidGames = if record then record.stats.paidGames else 0,
		}
		table.insert(seats, { id = id, side = seat.side, shots = seat.shots, sunk = seat.sunk, present = seat.present })
		allPresent = allPresent and seat.present
	end
	local rewards = Rewards.forGame({
		seconds = finished.seconds,
		winner = finished.winner,
		bot = finished.bot,
		seats = seats,
		allPresent = allPresent,
	}, history)
	for _, seat in finished.seats do
		local record = PlayerData.get(seat.player)
		local reward = rewards[seat.player.UserId]
		if not (record and reward and seat.present) then
			continue
		end
		-- The ledger refusing this game's Coins means its payment is already in the record (a game settled before,
		-- past the settled-once table): nothing more is given, no stats, XP, achievements or boxes, and the end screen
		-- is told 0 with no rewards, so it never shows what the record didn't get (P19, 2026-12-31)
		local given = 0
		if reward.coins > 0 then
			if not Ledger.pay(record, "game:" .. finished.id, reward.coins, "match", now) then
				Remotes.CoinsEarned:FireClient(seat.player, 0, reward.why, 0)
				continue
			end
			given = reward.coins
		end
		record.stats.games += 1
		if seat.side == finished.winner then
			record.stats.wins += 1
		end
		local levelBefore = (Levels.of(record.xp))
		local boxesBefore = boxCount(record)
		-- Only a real game counts as paid (free boxes, the economy pointer): an early-forfeit share pays its Coins
		-- but doesn't count, since GAME_SPEC gives a box "every few real games" (P15, 2026-12-31)
		if given > 0 and Rewards.real(reward.why) then
			record.stats.paidGames += 1
			for _, listener in paidListeners do
				listener(seat.player, record, finished.id)
			end
		end
		-- XP under the same rules, scaled by how long the game ran (Progress/Levels)
		local xp = Levels.forGame(
			reward.why,
			reward.pots, -- the pots the Coins counted (the player's own; their side's with Coins.TeamPots)
			seat.side == finished.winner,
			finished.seconds,
			Ledger.xpToday(dailyHolder(seat.player.UserId, record), now)
		)
		record.xp += xp
		local holder = dailyHolder(seat.player.UserId, record)
		local forfeit = table.find(reward.why, "abandoned") ~= nil
		Ledger.noteGame(holder, xp, forfeit, now)
		keepDaily(seat.player.UserId, holder, record)
		if forfeit and holder ~= record and Config.Progress.Coins.PersistForfeits then
			Ledger.noteForfeit(record, now)
		end
		-- Achievements: count real games only, then pay any reached, once each
		Achievements.countGame(record, reward.why, seat.sunk, seat.side == finished.winner)
		local raised = Mastery.countGame(record.mastery, reward.why, seat.used)
		local earned = Achievements.award(record, seat.player.UserId, (Levels.of(record.xp)), now)
		PlayerData.changed(seat.player, reward.coins > 0 or xp > 0 or #earned > 0 or #raised > 0)
		-- What the end screen lists, all read back from the record after it changed, so it shows only what was given
		local names = {}
		for _, achievement in earned do
			table.insert(names, { name = achievement.name, coins = achievement.coins })
		end
		local summary = {
			levelFrom = levelBefore,
			xpTotal = record.xp,
			achievements = names,
			mastery = raised,
			boxes = math.max(0, boxCount(record) - boxesBefore),
		}
		Remotes.CoinsEarned:FireClient(seat.player, given, reward.why, xp, summary)
		send(seat.player)
	end
end

-- Whether this player should get the first-join tutorial: their record is loaded and it isn't done (finished or
-- skipped). Without a record (it couldn't load) they go straight to the rooftop.
-- Which course a loaded record still needs: the pool course, then (while Config.Tutorial.AbilityCourse is on) the
-- ability course; nil when it needs neither, or has no record. A record that isn't being saved is a stand-in for one
-- that couldn't load, so it says nothing about whether this player has done the tutorial
function Progression.tutorialCourse(player: Player): ("pool" | "abilities")?
	local record, saving = PlayerData.get(player)
	if not record or not saving then
		return nil
	elseif not record.tutorial.done then
		return "pool"
	elseif Config.Tutorial.AbilityCourse and not record.tutorial.abilities then
		return "abilities"
	end
	return nil
end

-- Whether the player's record is loaded (a replay needs it, to know the tutorial is done)
function Progression.hasRecord(player: Player): boolean
	return PlayerData.get(player) ~= nil
end

function Progression.needsTutorial(player: Player): boolean
	return Progression.tutorialCourse(player) ~= nil
end

-- The tutorial ended: finished (all its steps) or skipped. Marks it done and pays its Coins once, the first time it's
-- finished (Tutorial.reward, and the ledger refuses the same transaction twice), and saves straight away.
function Progression.tutorialDone(player: Player, finished: boolean)
	local record = PlayerData.get(player)
	if not record then
		return
	end
	local pay, saved = Tutorial.reward(record.tutorial, finished, Config.Progress.Coins.Tutorial)
	local credited = pay > 0 and Ledger.pay(record, `tutorial:{player.UserId}`, pay, "tutorial", os.time())
	record.tutorial = {
		done = saved.done,
		paid = record.tutorial.paid or credited == true,
		economy = record.tutorial.economy,
		abilities = record.tutorial.abilities,
	}
	PlayerData.changed(player, true)
	if credited then
		Remotes.CoinsEarned:FireClient(player, pay, { "tutorial" })
	end
	send(player)
end

-- The ability course ended, finished or skipped: it doesn't come back. It pays nothing (its charges were lent, and
-- nothing in it counts for Coins, XP or mastery).
function Progression.abilityTutorialDone(player: Player)
	local record = PlayerData.get(player)
	if not record or record.tutorial.abilities then
		return
	end
	record.tutorial.abilities = true
	PlayerData.changed(player, true)
	send(player)
end

-- The player closed the economy pointer: it never shows again
function Progression.economySeen(player: Player)
	local record = PlayerData.get(player)
	if not record or record.tutorial.economy then
		return
	end
	record.tutorial.economy = true
	PlayerData.changed(player, true)
	send(player)
end

-- Whether Roblox lets this player see paid random items. Ours aren't paid, but a restricted player gets direct
-- unlocks only, so nothing has to change if that ever does.
local function checkPolicy(player: Player)
	local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	if not player.Parent then
		-- They left meanwhile: keeping an answer would hold their Player for good
		return
	end
	if ok and type(info) == "table" and info.ArePaidRandomItemsRestricted == true then
		rollsAllowed[player] = false
	end
	send(player)
end

function Progression.start()
	PlayerData.onLoaded(function(player: Player)
		send(player)
		checkPolicy(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastRequest[player] = nil
		rollsAllowed[player] = nil
		forget()
	end)
	Remotes.EquipLoadout.OnServerEvent:Connect(equip)
	Remotes.UnlockAbility.OnServerEvent:Connect(buy)
	Remotes.RollAbility.OnServerEvent:Connect(function(player: Player)
		roll(player)
	end)
	Match.onFinished(paid)
	-- Each game takes its players' loadouts as it starts
	Match.setLoadouts(function(player: Player): { string }?
		local record = PlayerData.get(player)
		return if record then table.clone(record.loadout) else nil
	end)
	-- Testers only (the physics test mode's owner check): Coins to test unlocks with, logged in the ledger as "test"
	Remotes.TestCoins.OnServerEvent:Connect(function(player: Player)
		-- Only on a record that can't reach real saves: Studio's test store, or a session that isn't saving
		local record = admit(player)
		local _, saving = PlayerData.get(player)
		if record and PhysicsTestAccess.canTest(player) and (not saving or PlayerData.testStore() ~= nil) then
			Ledger.pay(record, txId("test"), Config.Debug.TestCoins, "test", os.time())
			PlayerData.changed(player)
			send(player)
		end
	end)
end

return Progression
