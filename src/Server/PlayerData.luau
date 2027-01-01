--!strict
-- Each player's saved record (SaveData): loaded when they join and sent to their screen, changed by their settings page
-- and by Server/Progression, and saved when it changed, every few minutes, right after a purchase, when they leave
-- and when the server shuts down. Every DataStore call in the game is here, wrapped in pcall, tried a few times, and
-- never holding up play.
--
-- Session lock (docs/PROGRESSION.md): loading claims the record for this server, every save renews the claim, and
-- leaving lets it go, so two servers can never both change one player's Coins. A record another live server holds is
-- waited for a little (the player just switched servers); if it's still held, or can't be loaded at all, the player
-- plays on a fresh record, their screen is told saving is off, and nothing is saved for them that session, so a
-- hiccup can't wipe or duplicate their real record. A lock that hasn't been renewed for Config.Data.LockSeconds
-- belongs to a server that died, and is taken over.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SaveData = require(ReplicatedStorage.Shared.SaveData)
local TestStore = require(script.Parent.TestStore)

local PlayerData = {}

-- `released`: the player left (or the server is closing) and the release save has started, so no other save may run
-- after it and lock the record again; `saving`: this entry's saves under way, which the release waits for
type Entry = {
	record: SaveData.Record,
	canSave: boolean,
	dirty: boolean,
	lastTake: number,
	-- Settings that came inside SaveCooldown, already cleaned: taken once the cooldown ends, so the last change a
	-- player made is never the one dropped (P23)
	lateSettings: SaveData.Settings?,
	released: boolean,
	saving: number,
	-- An immediate save was asked for while one was under way: written once that one finishes (P16)
	again: boolean,
}

local entries: { [Player]: Entry } = {}
local loadedListeners: { (Player, SaveData.Record, boolean) -> () } = {}
-- The DataStore, or Studio's in-memory TestStore (Config.Debug.TestStore); nil when neither is there
local store: any = nil
-- Loads and saves under way, which shutting down waits for
local inFlight = 0
-- The server is shutting down: a record still loading is let go rather than kept
local closing = false
-- Leaving saves under way, by user id: a player back on this server at once waits for theirs, or they'd load the copy
-- from before it (security pass 2026-12-30: that lost everything since the last save)
local releasing: { [number]: number } = {}
-- This server's name in the lock. Studio playtests all share one, so a playtest stopped without saving doesn't lock
-- the tester out of their own record.
local job = if RunService:IsStudio()
	then "studio"
	else (if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false))

local function key(player: Player): string
	return Config.Data.KeyPrefix .. player.UserId
end

-- Runs `call` up to Config.Data.Tries times, Config.Data.RetrySeconds apart, until it works. Returns whether it did,
-- and its result.
local function try(call: () -> any): (boolean, any)
	local ok, result = false, nil
	for attempt = 1, Config.Data.Tries do
		ok, result = pcall(call)
		if ok then
			break
		elseif attempt < Config.Data.Tries then
			task.wait(Config.Data.RetrySeconds)
		end
	end
	return ok, result
end

-- Claims the stored record for this server. Returns whether the DataStore answered, and the record if this server
-- now holds it (nil when another live server does).
local function claim(player: Player, dataStore: any): (boolean, SaveData.Record?)
	local claimed: SaveData.Record? = nil
	local ok, problem = try(function()
		claimed = nil
		return dataStore:UpdateAsync(key(player), function(old: unknown)
			local record = SaveData.claim(old, job, os.time())
			claimed = record
			return record, if record then { player.UserId } else nil
		end)
	end)
	if not ok then
		warn(`[PlayerData] couldn't load {player.Name}'s record: {problem}`)
	end
	return ok, claimed
end

local function load(player: Player)
	local record: SaveData.Record? = nil
	while releasing[player.UserId] do
		task.wait()
	end
	if store and player.Parent and not closing then
		local dataStore = store
		inFlight += 1
		for attempt = 1, Config.Data.LockWaits do
			local answered, claimed = claim(player, dataStore)
			if not answered or claimed or not player.Parent or closing then
				record = claimed
				break
			end
			if attempt < Config.Data.LockWaits then
				task.wait(Config.Data.LockWaitSeconds)
			else
				warn(`[PlayerData] {player.Name}'s record is held by another server, so nothing is saved this session`)
			end
		end
		inFlight -= 1
	end
	if not player.Parent or closing then
		-- Gone while loading, or the server is: let the claim go, or their next server couldn't save for them until the
		-- lock ran out
		if record and store then
			local dataStore = store
			inFlight += 1
			task.spawn(function()
				try(function()
					return dataStore:UpdateAsync(key(player), function(old: unknown)
						local unlocked = SaveData.unlock(old, job)
						return unlocked, if unlocked then { player.UserId } else nil
					end)
				end)
				inFlight -= 1
			end)
		end
		return
	end
	local canSave = record ~= nil
	local entry = {
		record = record or SaveData.new(),
		canSave = canSave,
		dirty = false,
		lastTake = -math.huge,
		released = false,
		saving = 0,
		again = false,
	}
	entries[player] = entry
	Remotes.PlayerDataLoaded:FireClient(player, entry.record.settings, entry.canSave)
	for _, listener in loadedListeners do
		task.spawn(listener, player, entry.record, entry.canSave)
	end
end

-- Writes a player's record if it changed (or `force`), renewing the lock, or letting it go when `release`. Never
-- writes over a record another server has taken over. Settings fields a newer server added are kept.
local function save(player: Player, entry: Entry, release: boolean?, force: boolean?)
	local dataStore = store
	if release then
		-- Let go last: no other save starts after this, and any under way finishes first, so none can lock it again.
		-- Counted in flight while it waits, so a closing server waits for it too
		entry.released = true
		inFlight += 1
		while entry.saving > 0 do
			task.wait()
		end
		inFlight -= 1
	elseif entry.released then
		return
	end
	if not (dataStore and entry.canSave and (entry.dirty or force or release)) then
		return
	end
	entry.dirty = false
	inFlight += 1
	entry.saving += 1
	local ok, problem = try(function()
		return dataStore:UpdateAsync(key(player), function(old: unknown): (SaveData.Record?, { number }?)
			if entry.released and not release then
				-- A retry after the player left: the release save writes the record instead
				return nil
			end
			local record, taken = SaveData.write(old, entry.record, job, os.time(), release)
			if taken then
				-- Another server holds it now: this one's copy is stale
				entry.canSave = false
			end
			return record, if record then { player.UserId } else nil
		end)
	end)
	inFlight -= 1
	entry.saving -= 1
	if not ok then
		-- Tried again at the next autosave, or when they leave
		entry.dirty = true
		warn(`[PlayerData] couldn't save {player.Name}'s record: {problem}`)
	elseif not entry.canSave then
		warn(`[PlayerData] {player.Name}'s record was taken over by another server; this one stopped saving it`)
	end
	-- A purchase made while this save was under way: one more write now, with everything since. Not after a failure
	-- (the store is struggling: the next autosave or the release writes it) and never after the release
	if entry.again and entry.saving == 0 and not entry.released then
		entry.again = false
		if ok then
			task.spawn(save, player, entry)
		end
	end
end

-- The player's settings page changed: kept twice a second at most, cleaned of anything out of range. Settings that
-- come sooner replace any still waiting and are taken once the cooldown ends, one timer per player, so a flood costs
-- one cleaning per message and one write per cooldown, and the newest settings always win (P23)
local function takeSettings(player: Player, raw: unknown)
	local entry = entries[player]
	if not entry then
		return
	end
	local now = os.clock()
	local wait = Config.Data.SaveCooldown - (now - entry.lastTake)
	if wait > 0 then
		local scheduled = entry.lateSettings ~= nil
		entry.lateSettings = SaveData.cleanSettings(raw)
		if not scheduled then
			task.delay(wait, function()
				local late = entry.lateSettings
				if late and entries[player] == entry then
					entry.lateSettings = nil
					entry.lastTake = os.clock()
					entry.record.settings = late
					entry.dirty = true
				end
			end)
		end
		return
	end
	entry.lastTake = now
	entry.lateSettings = nil
	entry.record.settings = SaveData.cleanSettings(raw)
	entry.dirty = true
end

-- The player's record once it's loaded (nil before, and after they leave), and whether it's being saved
function PlayerData.get(player: Player): (SaveData.Record?, boolean)
	local entry = entries[player]
	return if entry then entry.record else nil, if entry then entry.canSave else false
end

-- Marks the record changed, so the next autosave writes it; `now` saves it straight away (purchases)
function PlayerData.changed(player: Player, now: boolean?)
	local entry = entries[player]
	if entry then
		entry.dirty = true
		if now then
			-- One immediate save at a time per player (P16): before, each purchase started its own, each retrying
			-- Data.Tries times, so a burst of buys during an outage spent the server's DataStore budget for everyone
			if entry.saving > 0 then
				entry.again = true
			else
				task.spawn(save, player, entry)
			end
		end
	end
end

-- Studio's in-memory store while Config.Debug.TestStore is on, for the test panel's save-failure tools; nil otherwise,
-- so nothing can reach a real DataStore through it
function PlayerData.testStore(): TestStore.Store?
	return if RunService:IsStudio() and Config.Debug.TestStore and store then store :: TestStore.Store else nil
end

-- Calls `listener(player, record, saving)` once each player's record is loaded, including players loaded already
function PlayerData.onLoaded(listener: (Player, SaveData.Record, boolean) -> ())
	table.insert(loadedListeners, listener)
	for player, entry in entries do
		task.spawn(listener, player, entry.record, entry.canSave)
	end
end

function PlayerData.start()
	if RunService:IsStudio() and Config.Debug.TestStore then
		-- Studio tests never read or write real records: everything is kept in memory for this session
		store = TestStore.new()
	else
		local ok, found = pcall(DataStoreService.GetDataStore, DataStoreService, Config.Data.StoreName)
		store = if ok then found else nil
	end
	Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(load, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		local entry = entries[player]
		entries[player] = nil
		if entry then
			local id = player.UserId
			releasing[id] = (releasing[id] or 0) + 1
			save(player, entry, true)
			local left = releasing[id] - 1
			if left > 0 then
				releasing[id] = left
			else
				releasing[id] = nil
			end
		end
	end)
	Remotes.SaveSettings.OnServerEvent:Connect(takeSettings)
	task.spawn(function()
		while true do
			task.wait(Config.Data.AutosaveSeconds)
			-- Every record is written, changed or not, so its lock stays fresh
			for player, entry in entries do
				task.spawn(save, player, entry, false, true)
			end
		end
	end)
	-- Shutting down: save and let go of everyone still here, all at once, and wait for every save under way
	game:BindToClose(function()
		closing = true
		for player, entry in entries do
			entries[player] = nil
			task.spawn(save, player, entry, true)
		end
		task.wait()
		while inFlight > 0 do
			task.wait()
		end
	end)
end

return PlayerData
