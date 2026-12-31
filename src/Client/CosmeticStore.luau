--!strict
-- This player's cosmetics as the server last sent them (CosmeticState): what they own and show, their boxes and what
-- each can give, and today's shop. The inventory, the shop and the opening read it here and ask the server through
-- it, each buy or open with a fresh request id; nothing here decides anything. Like Client/Progress, a new state that
-- arrives with an opening's result is held until the opening has shown it.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Progress = require(script.Parent.Progress)

local CosmeticStore = {}

export type BoxState = {
	id: string,
	held: number,
	price: number | false,
	odds: { { id: string, chance: number } },
	refund: number,
}
export type State = {
	owned: { string },
	equipped: { [string]: string },
	fresh: { string },
	boxes: { BoxState },
	prices: { [string]: number | false },
	daily: { { id: string, price: number } },
	dailyEndsAt: number,
}
export type Result = {
	kind: string,
	id: string?,
	box: string?,
	duplicate: boolean?,
	refund: number?,
	why: string?,
}

local state: State? = nil
local changedListeners: { (State) -> () } = {}
local resultListeners: { (Result) -> () } = {}
local holding: {}? = nil
local heldState: State? = nil
-- The hold this opening put on Client/Progress (its refund changes the Coins), ended with this opening's and no other
local progressHold: {}? = nil

local function apply(next: State)
	state = next
	for _, listener in changedListeners do
		task.spawn(listener, next)
	end
	-- "Next up" goals count owned cosmetics; applied only once an opening's hold ends, so no goal spoils it
	Progress.noteCosmetics(next.owned)
end

local function requestId(): string
	return HttpService:GenerateGUID(false)
end

-- The opening is done (or skipped, or closed): show the state the server sent meanwhile
function CosmeticStore.release()
	holding = nil
	local next = heldState
	heldState = nil
	if next then
		apply(next)
	end
	-- Only this opening's hold: a second call (the card showing, then closing) must not end an ability reveal's
	local token = progressHold
	progressHold = nil
	if token then
		Progress.release(token)
	end
end

function CosmeticStore.get(): State?
	return state
end

-- Whether the player owns `id`; defaults count, since everyone has them
function CosmeticStore.owns(id: string, isDefault: boolean?): boolean
	return isDefault == true or (state ~= nil and table.find(state.owned, id) ~= nil)
end

function CosmeticStore.isFresh(id: string): boolean
	return state ~= nil and table.find(state.fresh, id) ~= nil
end

function CosmeticStore.box(id: string): BoxState?
	if state then
		for _, box in state.boxes do
			if box.id == id then
				return box
			end
		end
	end
	return nil
end

function CosmeticStore.onChanged(listener: (State) -> ())
	table.insert(changedListeners, listener)
	if state then
		task.spawn(listener, state)
	end
end

function CosmeticStore.onResult(listener: (Result) -> ())
	table.insert(resultListeners, listener)
end

function CosmeticStore.equip(kind: string, id: string?)
	Remotes.EquipCosmetic:FireServer(kind, id)
end

function CosmeticStore.buy(id: string, where: string)
	Remotes.BuyCosmetic:FireServer(id, where, requestId())
end

function CosmeticStore.buyBox(id: string)
	Remotes.BuyBox:FireServer(id, requestId())
end

function CosmeticStore.open(id: string)
	Remotes.OpenBox:FireServer(id, requestId())
end

-- The inventory showed these new items: their marks go here and on the server
function CosmeticStore.seen(ids: { string })
	if #ids == 0 or not state then
		return
	end
	local current = state
	local fresh = {}
	for _, id in current.fresh do
		if not table.find(ids, id) then
			table.insert(fresh, id)
		end
	end
	current.fresh = fresh
	Remotes.SeenCosmetics:FireServer(ids)
	apply(current)
end

function CosmeticStore.emote()
	Remotes.PlayEmote:FireServer()
end

function CosmeticStore.start()
	Remotes.CosmeticState.OnClientEvent:Connect(function(next: State)
		if holding then
			heldState = next
			return
		end
		apply(next)
	end)
	Remotes.CosmeticResult.OnClientEvent:Connect(function(result: Result)
		if result.kind == "open" then
			-- Hold what follows (the item owned, the box gone, any refund) until the opening has shown it
			local token = {}
			holding = token
			local last = progressHold
			progressHold = Progress.hold()
			if last then
				Progress.release(last)
			end
			task.delay(Theme.Menu.RevealHoldSeconds, function()
				if holding == token then
					CosmeticStore.release()
				end
			end)
		end
		for _, listener in resultListeners do
			task.spawn(listener, result)
		end
	end)
end

return CosmeticStore
