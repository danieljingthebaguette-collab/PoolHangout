--!strict
-- Studio-only acceptance fixtures (docs/PROGRESSION.md "Acceptance fixtures"): they put a test record in the state an
-- acceptance step needs (Coins, one game short of a level, an achievement or a box, a set reveal tier, a cosmetic or
-- ability owned, the tutorial again), so each screen can be checked and screenshotted without hours of play. What
-- they set up is fixture-based verification, not proof from real play.
--
-- Two guards, checked when it starts and again on every call: RunService:IsStudio(), and the in-memory TestStore being
-- the store in use (PlayerData.testStore(), itself Studio-only with Config.Debug.TestStore). A live server never makes
-- the BindableFunction, and nothing here is reachable from a client: no Remote leads here, and a BindableFunction in
-- ServerStorage can only be called by server code (the Studio MCP's server execute_luau):
--   game.ServerStorage.AcceptanceFixture:Invoke("coins", userId, 500)
--
-- Actions, each for one player by UserId, through the same Ledger and Progress paths real play uses:
--   coins(n)                  n more Coins, paid through the ledger (kind "fixture")
--   xpToNextLevel(margin)     XP set to `margin` short of the next level (default 1), so the next real game levels up
--   achievementNear(id)       its counter one short of its goal (a level achievement: the XP one short of that level)
--   grantBox(boxId)           one box, given like an earned one
--   nextBoxRarity(rarity)     the player's NEXT box opening lands on an item of `rarity`, once, logged; the odds and
--                             prices are untouched (Server/Cosmetics asks through setStudioPick, which refuses outside
--                             these guards)
--   grantCosmetic(id)         owned and marked new, as a buy at price 0
--   grantAbility(id)          owned, as a direct unlock whose price the fixture pays first
--   resetTutorial()           the first-join tutorial and the ability course as not done (its 50 Coins stay paid once)
--   eightLineUp(tableName)    on that table, with no shot rolling: the 8 and the cue ball lined up on a corner pocket,
--                             every other ball where it is, so one real shot decides the game and opens the real end
--                             screen (Rematch checks). It moves balls only; turns, groups and rules stay the game's own
-- Each returns a short status string.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local SaveData = require(ReplicatedStorage.Shared.SaveData)
local Abilities = require(ReplicatedStorage.Shared.Progress.Abilities)
local Achievements = require(ReplicatedStorage.Shared.Progress.Achievements)
local Boxes = require(ReplicatedStorage.Shared.Progress.Boxes)
local Cosmetics = require(ReplicatedStorage.Shared.Progress.Cosmetics)
local Ledger = require(ReplicatedStorage.Shared.Progress.Ledger)
local Levels = require(ReplicatedStorage.Shared.Progress.Levels)
local Unlock = require(ReplicatedStorage.Shared.Progress.Unlock)
local Geometry = require(ReplicatedStorage.Shared.Physics.Geometry)
local PhysicsTestAccess = require(ReplicatedStorage.Shared.PhysicsTestAccess)
local Tutorial = require(ReplicatedStorage.Shared.Rules.Tutorial)
local PlayerData = require(script.Parent.PlayerData)
local Progression = require(script.Parent.Progression)

local Fixtures = {}

-- What Server/Cosmetics lends it as it starts it (Cosmetics can't be required here: it requires this module)
export type Hooks = {
	refresh: (Player) -> (),
	setStudioPick: ((Player, string, SaveData.Record) -> number?) -> boolean,
}
local hooks: Hooks? = nil
Fixtures.NAME = "AcceptanceFixture"

-- The next opening's rarity, by UserId: one use each
local nextRarity: { [number]: string } = {}

-- Both guards: Studio, and the in-memory test store in use. Nothing in this module acts without them.
function Fixtures.enabled(): boolean
	return RunService:IsStudio() and PlayerData.testStore() ~= nil
end

local function log(text: string)
	print(`[AcceptanceFixture] {text}`)
end

local function playerOf(userId: unknown): Player?
	if type(userId) ~= "number" then
		return nil
	end
	for _, player in Players:GetPlayers() do
		if player.UserId == userId then
			return player
		end
	end
	return nil
end

local function tag(): string
	return "fixture:" .. HttpService:GenerateGUID(false)
end

-- Where `r` must land among Boxes.odds (Boxes.pick's running total) for an item of `rarity`: the middle of the first
-- such item's share; nil when the box has none left of that rarity. Pure, so the spec checks it against Boxes.pick.
function Fixtures.pickFor(boxId: string, owned: { [string]: boolean }, rarity: string): number?
	local at = 0
	for _, entry in Boxes.odds(boxId, owned) do
		local cosmetic = Cosmetics.get(entry.id)
		if cosmetic and cosmetic.rarity == rarity then
			return at + entry.chance / 2
		end
		at += entry.chance
	end
	return nil
end

-- Server/Cosmetics asks this as it opens a box (through setStudioPick): the `r` for an armed rarity, used once
local function studioPick(player: Player, boxId: string, record: SaveData.Record): number?
	if not Fixtures.enabled() then
		return nil
	end
	local rarity = nextRarity[player.UserId]
	-- Kept for the next opening when this one will be refused anyway (no box of this kind held)
	if not rarity or (record.boxes[boxId] or 0) < 1 then
		return nil
	end
	nextRarity[player.UserId] = nil
	local r = Fixtures.pickFor(boxId, SaveData.owned(record.cosmetics), rarity)
	if r then
		log(`{player.UserId}: this {boxId} opening forced to {rarity} (r {r})`)
	else
		log(`{player.UserId}: {boxId} has no {rarity} left; this opening used the real odds`)
	end
	return r
end

local actions: { [string]: (Player, SaveData.Record, any) -> string } = {}

function actions.coins(_player: Player, record: SaveData.Record, n: any): string
	if type(n) ~= "number" or n ~= n or n < 0 or n > 1_000_000 then
		return "coins: give a number from 0 to 1000000"
	end
	Ledger.pay(record, tag(), math.floor(n), "fixture", os.time())
	return `coins: now {record.coins}`
end

function actions.xpToNextLevel(_player: Player, record: SaveData.Record, margin: any): string
	local level, into, need = Levels.of(record.xp)
	if need <= 0 then
		return `xpToNextLevel: already at the top level ({level})`
	end
	local short = math.clamp(if type(margin) == "number" and margin == margin then math.floor(margin) else 1, 1, need)
	record.xp += need - short - into
	return `xpToNextLevel: {short} XP short of level {level + 1} (XP {record.xp})`
end

function actions.achievementNear(_player: Player, record: SaveData.Record, id: any): string
	local achievement = if type(id) == "string" then Achievements.get(id) else nil
	if not achievement then
		return "achievementNear: unknown achievement"
	elseif table.find(record.achievements, achievement.id) then
		return `achievementNear: {achievement.id} is already earned`
	end
	local short = math.max(0, achievement.goal - 1)
	if achievement.stat == "level" then
		-- One level short: the XP at the start of the level below the goal, then one short of the next
		local xp = 0
		for level = 1, math.max(1, short) - 1 do
			xp += Levels.toNext(level)
		end
		record.xp = math.max(0, xp + Levels.toNext(math.max(1, short)) - 1)
	elseif achievement.stat == "realGames" or achievement.stat == "realWins" or achievement.stat == "pots" then
		(record.stats :: any)[achievement.stat] = short
	else
		return `achievementNear: {achievement.id} counts {achievement.stat}, which a fixture can't set`
	end
	return `achievementNear: {achievement.id} at {short} of {achievement.goal} {achievement.stat}`
end

function actions.grantBox(_player: Player, record: SaveData.Record, boxId: any): string
	if not Boxes.get(boxId) then
		return "grantBox: unknown box"
	elseif not Ledger.giveBox(record, boxId, tag(), os.time()) then
		return `grantBox: not given (already holding {Config.Progress.Boxes.MaxHeld})`
	end
	return `grantBox: {boxId} now {record.boxes[boxId] or 0}`
end

function actions.nextBoxRarity(player: Player, _record: SaveData.Record, rarity: any): string
	if type(rarity) ~= "string" or not table.find(Abilities.RARITIES, rarity) then
		return `nextBoxRarity: one of {table.concat(Abilities.RARITIES, ", ")}`
	end
	nextRarity[player.UserId] = rarity
	log(`{player.UserId}: next box opening set to {rarity}`)
	return `nextBoxRarity: the next opening lands on {rarity}, once`
end

function actions.grantCosmetic(_player: Player, record: SaveData.Record, id: any): string
	if type(id) ~= "string" then
		return "grantCosmetic: give a cosmetic id"
	end
	local ok, why = Ledger.buyCosmetic(record, id, 0, tag(), os.time())
	return if ok then `grantCosmetic: {id} owned` else `grantCosmetic: {why}`
end

function actions.grantAbility(_player: Player, record: SaveData.Record, id: any): string
	local price = if type(id) == "string" then Unlock.price(id) else nil
	if not price then
		return "grantAbility: not a live ability the shop unlocks"
	elseif table.find(record.abilities, id) then
		return `grantAbility: {id} already owned`
	end
	local now = os.time()
	Ledger.pay(record, tag(), price, "fixture", now)
	local ok, why = Ledger.buyAbility(record, id, tag(), now)
	return if ok then `grantAbility: {id} owned` else `grantAbility: {why}`
end

function actions.resetTutorial(_player: Player, record: SaveData.Record, _: any): string
	record.tutorial = {
		done = false,
		paid = record.tutorial.paid,
		economy = false,
		abilities = false,
	}
	return "resetTutorial: the tutorial plays again on the next join (no second payment)"
end

function actions.eightLineUp(_player: Player, _record: SaveData.Record, tableName: any): string
	-- Required here: Balls needs services the offline spec harness has no stand-in for
	local Balls = require(script.Parent.Balls) :: any
	local found = if type(tableName) == "string" then workspace:FindFirstChild(tableName, true) else nil
	local tableModel = if found and found:IsA("Model") then found else nil
	if not tableModel or not Balls.get(tableModel) then
		return "eightLineUp: no table by that name with balls"
	elseif Balls.isRolling(tableModel) then
		return "eightLineUp: a shot is rolling; try again when it stops"
	end
	local params = PhysicsTestAccess.params()
	local layout = Geometry.build(params.Table)
	local balls, pocket = Tutorial.eightLineUp(
		Balls.get(tableModel) :: any,
		layout.pockets,
		params.Table.Length,
		params.Table.Width,
		params.Table.BallRadius,
		Config.Tutorial.EightFromPocket,
		Config.Tutorial.CueBehindEight
	)
	Balls.place(tableModel, balls :: any)
	return `eightLineUp: {tableModel.Name}'s 8 lined up on pocket {pocket}`
end

-- Runs one action for the player `userId`, then saves and sends both screens' states like a real change
function Fixtures.handle(action: unknown, userId: unknown, value: unknown): string
	if not Fixtures.enabled() then
		return "fixtures are off: Studio with the in-memory test store only"
	end
	local run = if type(action) == "string" then actions[action] else nil
	if not run then
		local names = {}
		for name in actions do
			table.insert(names, name)
		end
		table.sort(names)
		return `unknown action; one of {table.concat(names, ", ")}`
	end
	local player = playerOf(userId)
	local record = if player then (PlayerData.get(player)) else nil
	if not player or not record then
		return "no loaded player with that UserId in this server"
	end
	local status = run(player, record, value)
	PlayerData.changed(player)
	if hooks then
		hooks.refresh(player)
	end
	Progression.refresh(player)
	log(`{player.UserId}: {status}`)
	return status
end

-- Makes ServerStorage.AcceptanceFixture, only behind both guards. Returns whether it did.
function Fixtures.start(given: Hooks): boolean
	if not Fixtures.enabled() then
		return false
	end
	hooks = given
	local ServerStorage = game:GetService("ServerStorage")
	local old = ServerStorage:FindFirstChild(Fixtures.NAME)
	if old then
		old:Destroy()
	end
	local bindable = Instance.new("BindableFunction")
	bindable.Name = Fixtures.NAME
	bindable.OnInvoke = Fixtures.handle
	bindable.Parent = ServerStorage
	given.setStudioPick(studioPick)
	log("ready: ServerStorage.AcceptanceFixture:Invoke(action, userId, value)")
	return true
end

return Fixtures
