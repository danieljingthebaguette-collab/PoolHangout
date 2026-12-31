--!strict
-- GameEvents events: one stream of what just happened, for effects, sounds, animation and UI to listen to
-- (docs/GAME_EVENTS.md has every event and its payload). Display only: nothing here decides or changes the game,
-- and every event comes after the fact, from the shot's replay on this screen or a message the server already sent.
-- Listeners must never yield; an error in one is caught, reported once, and never stops the others.
--
--   local GameEvents = require(Client.GameEvents)
--   local stop = GameEvents.on("pocket", function(event) ... end)   -- stop() disconnects
--
-- Repetitive events (ball and cushion hits) are already cut to the loudest Config.Sounds.MaxPerFrame a frame by the
-- replay, and each kind is further spaced by Theme.GameEvents.MinGap (seconds, per table), so a break can't flood.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Levels = require(Shared.Progress.Levels)
local Remotes = require(Shared.Remotes)
local Theme = require(Shared.Theme)

local GameEvents = {}

export type Event = { [string]: any }
type Listener = (Event) -> ()

local listeners: { [string]: { Listener } } = {}
local lastAt: { [Model]: { [string]: number } } = {}
local warned: { [Listener]: boolean } = {}
local order = 0

-- Calls `listener` with each event of this kind, in the order they happened. Returns a function that stops it.
function GameEvents.on(kind: string, listener: Listener): () -> ()
	local list = listeners[kind] or {}
	listeners[kind] = list
	table.insert(list, listener)
	return function()
		local at = table.find(list, listener)
		if at then
			table.remove(list, at)
		end
	end
end

-- Sends an event to everyone listening for its kind, unless one of the same kind on the same table came less than
-- MinGap ago. Every event gets `kind`, `at` (os.clock()) and `order`, a number that only goes up, so listeners that
-- queue events can keep them in order. Returns whether it was sent.
function GameEvents.emit(kind: string, event: Event): boolean
	local now = os.clock()
	local model = event.table
	local gap = (Theme.GameEvents.MinGap :: { [string]: number })[kind]
	if gap and typeof(model) == "Instance" then
		local times = lastAt[model :: Model] or {}
		lastAt[model :: Model] = times
		if times[kind] and now - times[kind] < gap then
			return false
		end
		times[kind] = now
	end
	order += 1
	event.kind, event.at, event.order = kind, now, order
	local list = listeners[kind]
	if not list then
		return true
	end
	for _, listener in table.clone(list) do
		local ok: boolean, problem: any = pcall(listener :: any, event)
		if not ok and not warned[listener] then
			warned[listener] = true
			warn(`GameEvents listener for {kind} failed: {problem}`)
		end
	end
	return true
end

-- Relays the server's messages as presentation events. Physics events (cueStrike, ballHit, cushion, pocket,
-- abilityImpact, abilityDestroyed, shotSettled) come from Client/TableView's replay instead.
function GameEvents.start()
	Remotes.TurnStarted.OnClientEvent:Connect(function(model: Model?, shooter: Instance?, ...)
		if model then
			GameEvents.emit("turnChange", { table = model, shooter = shooter, ballInHand = select(1, ...) == true })
		end
	end)
	Remotes.Banner.OnClientEvent:Connect(function(model: Model?, text: string, _seconds: number, foul: string?)
		if not model or type(foul) ~= "string" then
			return
		elseif foul == "parried" then
			GameEvents.emit("parry", { table = model, text = text })
		else
			local kind = if foul == "scratch" then "scratch" else "foul"
			GameEvents.emit(kind, { table = model, foul = foul, text = text })
		end
	end)
	Remotes.GameOver.OnClientEvent:Connect(
		function(model: Model?, headline: string, winner: string?, rows: any, _: any, _: any, reason: string?)
			-- `won` for this player: true or false when they were in the game (their row's side), nil for anyone else
			local won: boolean? = nil
			for _, row in (if type(rows) == "table" then rows else {}) do
				if type(row) == "table" and row.player == Players.LocalPlayer then
					won = row.side == winner
				end
			end
			GameEvents.emit(
				"matchResult",
				{
					table = model,
					headline = headline,
					winner = winner,
					won = won,
					reason = if type(reason) == "string" then reason else nil,
				}
			)
		end
	)
	-- The server's answers to this player's shop and collection requests: it already decided and saved each one
	local function relayResult(result: any)
		if type(result) ~= "table" then
			return
		end
		local kind = result.kind
		if kind == "buy" or kind == "box" or kind == "unlock" then
			GameEvents.emit("purchase", { what = kind, id = result.id or result.box })
		elseif kind == "equip" then
			GameEvents.emit("equip", { id = result.id })
		elseif kind == "open" or kind == "roll" then
			GameEvents.emit("reveal", { what = kind, id = result.id, duplicate = result.duplicate == true })
		elseif kind == "refused" then
			GameEvents.emit("refused", { why = result.why })
		end
	end
	Remotes.CosmeticResult.OnClientEvent:Connect(relayResult)
	Remotes.ProgressResult.OnClientEvent:Connect(relayResult)
	Remotes.ItemUsed.OnClientEvent:Connect(function(model: Model?, seat: number, item: string, target: any)
		if model then
			GameEvents.emit("abilityActivated", { table = model, seat = seat, item = item, target = target })
		end
	end)
	Remotes.AbilityActivated.OnClientEvent:Connect(function(model: Model?, seat: number, item: string, waits: boolean?)
		if model then
			GameEvents.emit("abilityActivated", { table = model, seat = seat, item = item, waits = waits == true })
		end
	end)
	Remotes.CoinsEarned.OnClientEvent:Connect(function(coins: number, why: { string }?, xp: number?, summary: any)
		GameEvents.emit("rewards", { coins = coins, why = why or {}, xp = xp or 0 })
		if type(summary) ~= "table" then
			return
		end
		if type(summary.levelFrom) == "number" and type(summary.xpTotal) == "number" then
			local level = Levels.of(summary.xpTotal)
			if level > summary.levelFrom then
				GameEvents.emit("levelUp", { from = summary.levelFrom, to = level })
			end
		end
		for _, achievement in (if type(summary.achievements) == "table" then summary.achievements else {}) do
			GameEvents.emit("achievement", { name = achievement.name, coins = achievement.coins })
		end
		for _, tier in (if type(summary.mastery) == "table" then summary.mastery else {}) do
			GameEvents.emit("mastery", { id = tier.id, tier = tier.tier })
		end
	end)
	Remotes.TurnStarted.OnClientEvent:Connect(function(model: Model?)
		-- A table's spacing resets with each turn, so the first hit of a shot is never swallowed
		if model then
			lastAt[model] = nil
		end
	end)
end

return GameEvents
