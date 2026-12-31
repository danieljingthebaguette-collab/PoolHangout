--!strict
-- This player's progression as the server last sent it (ProgressState): Coins, the abilities they own, their
-- loadout, the unlock odds and prices. The collection, the shop and the reveal read it here and ask the server through
-- it; nothing here decides anything.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Goals = require(ReplicatedStorage.Shared.Progress.Goals)
local Holds = require(ReplicatedStorage.Shared.Progress.Holds)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(ReplicatedStorage.Shared.Theme)

local Progress = {}

export type State = {
	coins: number,
	-- XP, its level, achievements and ability uses (Server/Progression view), and whether to show the economy pointer
	xp: number?,
	level: number?,
	achievements: { { id: string, value: number, goal: number, done: boolean } }?,
	mastery: { [string]: number }?,
	-- Lifetime counts the record keeps (Server/Progression view), for the Profile
	stats: { games: number, wins: number, realGames: number, realWins: number, pots: number, paidGames: number? }?,
	economyTip: boolean?,
	abilities: { string },
	loadout: { string },
	slots: number,
	saving: boolean,
	odds: { { id: string, chance: number } },
	rollCost: number,
	prices: { [string]: number | false },
	rollAllowed: boolean,
}
-- What a finished game gave, for the end screen (Server/Progression): the level before it, the XP total after it,
-- achievements and mastery tiers reached, and boxes earned
export type Summary = {
	levelFrom: number,
	xpTotal: number,
	achievements: { { name: string, coins: number } },
	mastery: { { id: string, tier: number } },
	boxes: number,
}
export type Result = { kind: string, id: string?, duplicate: boolean?, refund: number?, why: string? }

local state: State? = nil
local changedListeners: { (State) -> () } = {}
local resultListeners: { (Result) -> () } = {}
local coinListeners: { (number, { string }, number, Summary?) -> () } = {}

-- While any reveal's hold is on (Shared/Progress/Holds), the state that arrived after its result, shown once every
-- hold is off. `ownHold` is the hold this module puts on for an ability roll or unlock (Client/AbilityReveal ends it
-- with Progress.release()); a box opening puts on its own (Client/CosmeticStore), so ending one never ends the other.
local holds = Holds.new()
local ownHold: Holds.Token? = nil
local heldState: State? = nil

-- "Next up" goals (Shared/Progress/Goals), worked out again whenever this state or the owned cosmetics change
-- (CosmeticStore tells us through Progress.noteCosmetics, since it requires this module)
local cosmeticsOwned: { string }? = nil
local goals: { Goals.Goal } = {}
local goalListeners: { ({ Goals.Goal }) -> () } = {}

local function updateGoals()
	local current = state
	if not current or not cosmeticsOwned then
		return
	end
	goals = Goals.compute({
		coins = current.coins,
		xp = current.xp or 0,
		paidGames = if current.stats then current.stats.paidGames or 0 else 0,
		achievements = current.achievements or {},
		mastery = current.mastery or {},
		abilities = current.abilities,
		cosmetics = cosmeticsOwned,
	})
	for _, listener in goalListeners do
		task.spawn(listener, goals)
	end
end

local function apply(next: State)
	state = next
	for _, listener in changedListeners do
		task.spawn(listener, next)
	end
	updateGoals()
end

-- The player's "Next up" goals (Shared/Progress/Goals: kinds, fields and order), empty until both the progress and
-- the cosmetic state have arrived. Goals.top(Progress.goals(), n) picks the nearest
function Progress.goals(): { Goals.Goal }
	return goals
end

-- Called with the new goals whenever they're worked out again, and at once if there are some already
function Progress.onGoals(listener: ({ Goals.Goal }) -> ())
	table.insert(goalListeners, listener)
	if #goals > 0 then
		task.spawn(listener, goals)
	end
end

-- CosmeticStore's owned list changed (its state arrived): the collection and afford goals depend on it
function Progress.noteCosmetics(owned: { string })
	cosmeticsOwned = owned
	updateGoals()
end

-- A reveal is done (or skipped, or closed): takes its hold off (`token`, or with none this module's own roll or
-- unlock hold), and once no hold is left shows the state the server sent meanwhile. Calling it again does nothing.
function Progress.release(token: Holds.Token?)
	local ending = token
	if ending == nil then
		ending = ownHold
		ownHold = nil
	end
	if not Holds.release(holds, ending) then
		return
	end
	local next = heldState
	heldState = nil
	if next then
		apply(next)
	end
end

-- A reveal is about to play: the server sends its result before the state that follows it, so hold that state until
-- Progress.release(token), never longer than Theme.Menu.RevealHoldSeconds (also used by a box opening, whose refund
-- changes the Coins). Returns the hold's token.
function Progress.hold(): Holds.Token
	local token = Holds.hold(holds)
	task.delay(Theme.Menu.RevealHoldSeconds, function()
		Progress.release(token)
	end)
	return token
end

function Progress.get(): State?
	return state
end

function Progress.owns(id: string): boolean
	return state ~= nil and table.find(state.abilities, id) ~= nil
end

function Progress.equipped(id: string): boolean
	return state ~= nil and table.find(state.loadout, id) ~= nil
end

function Progress.onChanged(listener: (State) -> ())
	table.insert(changedListeners, listener)
	if state then
		task.spawn(listener, state)
	end
end

function Progress.onResult(listener: (Result) -> ())
	table.insert(resultListeners, listener)
end

-- A game paid this player: its Coins, why (Shared/Progress/Rewards' reasons), the XP it gave (0 if none) and, after a
-- game, its Summary
function Progress.onCoins(listener: (number, { string }, number, Summary?) -> ())
	table.insert(coinListeners, listener)
end

function Progress.equip(ids: { string })
	Remotes.EquipLoadout:FireServer(ids)
end

function Progress.unlock(id: string)
	Remotes.UnlockAbility:FireServer(id)
end

function Progress.roll()
	Remotes.RollAbility:FireServer()
end

function Progress.start()
	Remotes.ProgressState.OnClientEvent:Connect(function(next: State)
		if Holds.held(holds) then
			-- A reveal is playing: the shop and collection keep showing the state before it, so they can't give the
			-- result away early
			heldState = next
			return
		end
		apply(next)
	end)
	Remotes.ProgressResult.OnClientEvent:Connect(function(result: Result)
		if result.kind == "roll" or result.kind == "unlock" then
			-- One ability reveal shows at a time (Client/RewardReveal replaces the last), so a new one ends the last's hold
			local last = ownHold
			ownHold = Progress.hold()
			if last then
				Progress.release(last)
			end
		end
		for _, listener in resultListeners do
			task.spawn(listener, result)
		end
	end)
	Remotes.CoinsEarned.OnClientEvent:Connect(function(coins: number, why: { string }, xp: number?, summary: Summary?)
		local given = if type(summary) == "table" then summary else nil
		for _, listener in coinListeners do
			task.spawn(listener, coins, why, if type(xp) == "number" then xp else 0, given)
		end
	end)
end

return Progress
