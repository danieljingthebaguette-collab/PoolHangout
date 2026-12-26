--!strict
-- Each player's saved record, in one DataStore key: what's in it, its defaults, and turning an older or damaged
-- record into today's. Pure, so Lune can test it; Server/PlayerData does the saving.
--
-- Version 1 held the settings page. Version 2 (2026-12-16) adds progression (docs/PROGRESSION.md): Coins, the abilities
-- owned and the loadout, cosmetics owned and equipped, unopened boxes, the tutorial, lifetime stats, the day's match
-- Coins, the last transactions (so a repeated one is caught) and the session lock. Version 3 (2026-12-22) adds XP
-- (Progress/Levels); an older record starts at 0. Version 4 (2026-12-25) adds achievements earned and three
-- counters of real games only (games, wins, own pots; Progress/Achievements), and ability mastery
-- (uses of each ability in real games; Progress/Mastery). Optional, with no version of its own until Daniel approves
-- saving it (docs/PROGRESSION.md "Across servers"): `recent`, the player's last games' opponents and when, and
-- `daily.xp` and `daily.abandoned`, written only while Config.Progress.Coins.PersistRepeats is on (`daily.abandoned`
-- alone with Coins.PersistForfeits; or in Studio's test store), so a record a live server saves today is unchanged.
-- migrate keeps and cleans them when present and never adds them, and an older server keeps them as unknown fields.
-- Each later version bumps VERSION and adds a step in `migrate`, so older records keep working.

local Config = require("./Config")
local Abilities = require("./Progress/Abilities")
local Loadout = require("./Progress/Loadout")

local SaveData = {}

SaveData.VERSION = 4

export type Settings = {
	music: number,
	sound: number,
	cameraGlide: boolean,
	screenShake: boolean,
	controlHints: boolean,
	uiScale: number,
	showStats: boolean,
	-- What the top-down view shows while the balls roll: "cinematic", "classic" or "reduced" (TopDownView)
	shotCamera: string,
	-- Whether the player chose `shotCamera` themselves (the settings page, or a tester's K). Until they do, they get
	-- Config.Settings.ShotCamera, whatever was saved before, so a default can change without overriding a choice.
	shotCameraChosen: boolean,
}

SaveData.SHOT_CAMERA_MODES = { "cinematic", "classic", "reduced" }

-- At most this many settings fields a newer server added, kept by an older one when it saves (keepUnknown)
local MAX_KEPT_FIELDS = 32

-- One transaction: its id (a game's reward, a purchase), what it was, the Coins it moved and the item, and when
export type Entry = { id: string, kind: string, coins: number, item: string?, at: number }
-- The server holding this record: its JobId and when it last renewed the lock (os.time)
export type Lock = { job: string, at: number }
export type Record = {
	version: number,
	settings: Settings,
	coins: number,
	-- Ability ids owned, for good; the loadout is the ones equipped, in slot order
	abilities: { string },
	loadout: { string },
	-- Cosmetic ids owned, the one equipped in each kind ("cue", "ball", ...), and unopened boxes by box id
	cosmetics: { string },
	equipped: { [string]: string },
	boxes: { [string]: number },
	-- Cosmetics got and not yet seen in the inventory, for their "new" marks
	fresh: { string },
	-- economy: the one-time pointer to Coins, the shop and the loadout after the first paid game was seen
	tutorial: { done: boolean, paid: boolean, economy: boolean, abilities: boolean },
	-- realGames, realWins and pots count only games the Coins rules call "complete" (Progress/Achievements)
	stats: {
		games: number,
		wins: number,
		coinsEarned: number,
		paidGames: number,
		realGames: number,
		realWins: number,
		pots: number,
	},
	-- The achievements earned, by id
	achievements: { string },
	-- Uses of each ability in real games, by ability id (Progress/Mastery)
	mastery: { [string]: number },
	-- Total XP earned (Progress/Levels works out the level)
	xp: number,
	-- Recent games' opponents (user ids) and when (os.time), newest last, for the repeat rule across servers
	-- (optional: only while the repeat rule is saved, Server/Progression)
	recent: { { opponents: { number }, at: number } }?,
	-- The UTC day (Rewards.day) and the match Coins earned on it, for the daily cap
	-- (and, optional like `recent`, its XP and early-forfeit payouts, for Xp.DailyCap/SoftCap and Coins.AbandonDaily)
	daily: { day: number, coins: number, xp: number?, abandoned: number? },
	ledger: { Entry },
	lock: Lock?,
}

function SaveData.defaultSettings(): Settings
	local s = Config.Settings
	return {
		music = s.Music,
		sound = s.Sound,
		cameraGlide = s.CameraGlide,
		screenShake = s.ScreenShake,
		controlHints = s.ControlHints,
		uiScale = s.UiScale,
		showStats = s.ShowStats,
		shotCamera = s.ShotCamera,
		shotCameraChosen = false,
	}
end

-- Every starter ability, owned from the first join
local function starters(): { string }
	local list = {}
	for _, ability in Abilities.LIST do
		if ability.unlock == "starter" then
			table.insert(list, ability.id)
		end
	end
	return list
end

-- Ids as a set
function SaveData.owned(list: { string }): { [string]: boolean }
	local set = {}
	for _, id in list do
		set[id] = true
	end
	return set
end

function SaveData.new(): Record
	local abilities = starters()
	return {
		version = SaveData.VERSION,
		settings = SaveData.defaultSettings(),
		coins = 0,
		abilities = abilities,
		loadout = Loadout.starter(SaveData.owned(abilities)),
		cosmetics = {},
		equipped = {},
		boxes = {},
		fresh = {},
		tutorial = { done = false, paid = false, economy = false, abilities = false },
		stats = { games = 0, wins = 0, coinsEarned = 0, paidGames = 0, realGames = 0, realWins = 0, pots = 0 },
		achievements = {},
		mastery = {},
		xp = 0,
		daily = { day = 0, coins = 0 },
		ledger = {},
		lock = nil,
	}
end

local function isNumber(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) ~= math.huge
end

-- A volume from 0 to 1, or the default
local function share(value: unknown, default: number): number
	return if isNumber(value) then math.clamp(value :: number, 0, 1) else default
end

local function flag(value: unknown, default: boolean): boolean
	return if type(value) == "boolean" then value else default
end

-- Settings from anywhere, a client or an old record, made valid: every field the right type and in range, a missing
-- or wrong one back to its default, and the UI scale on one of its steps
function SaveData.cleanSettings(raw: unknown): Settings
	local default = SaveData.defaultSettings()
	if type(raw) ~= "table" then
		return default
	end
	local input = raw :: { [string]: unknown }
	local s = Config.Settings
	local scale = default.uiScale
	if isNumber(input.uiScale) then
		local steps =
			math.round((math.clamp(input.uiScale :: number, s.UiScaleMin, s.UiScaleMax) - s.UiScaleMin) / s.UiScaleStep)
		-- In hundredths, so a step lands exactly on 1 rather than 0.9999…
		scale = math.round((s.UiScaleMin + steps * s.UiScaleStep) * 100) / 100
	end
	-- The shot camera keeps its saved mode only if the player chose it; a mode saved without that (the default of the
	-- time, written along with the other settings) gives way to today's default
	local chosen = flag(input.shotCameraChosen, false)
		and type(input.shotCamera) == "string"
		and table.find(SaveData.SHOT_CAMERA_MODES, input.shotCamera :: string) ~= nil
	return {
		music = share(input.music, default.music),
		sound = share(input.sound, default.sound),
		cameraGlide = flag(input.cameraGlide, default.cameraGlide),
		screenShake = flag(input.screenShake, default.screenShake),
		controlHints = flag(input.controlHints, default.controlHints),
		uiScale = scale,
		showStats = flag(input.showStats, default.showStats),
		shotCamera = if chosen then input.shotCamera :: string else default.shotCamera,
		shotCameraChosen = chosen,
	}
end

-- The settings to save: `settings` (this server's, already clean), plus any fields the stored record has that this
-- version doesn't know, from a newer server, so a player who visits an older server during an update doesn't lose
-- them. Only plain values, and at most MAX_KEPT_FIELDS of them. Never used on what a client sends.
function SaveData.keepUnknown(stored: unknown, settings: Settings): Settings
	if type(stored) ~= "table" then
		return settings
	end
	local known = SaveData.defaultSettings() :: any
	local merged = table.clone(settings) :: any
	local kept = 0
	for field, value in stored :: { [any]: any } do
		local plain = type(value) == "string" or type(value) == "boolean" or isNumber(value)
		if type(field) == "string" and known[field] == nil and plain and kept < MAX_KEPT_FIELDS then
			merged[field] = value
			kept += 1
		end
	end
	return merged
end

-- A whole number of at least 0, or 0
local function count(value: unknown): number
	return if isNumber(value) then math.max(0, math.floor(value :: number)) else 0
end

-- A list of distinct strings, at most `limit` long
local function ids(value: unknown, limit: number): { string }
	local list, seen = {}, {}
	if type(value) == "table" then
		for _, id in value :: { any } do
			if #list >= limit then
				break
			end
			if type(id) == "string" and #id <= 64 and not seen[id] then
				seen[id] = true
				table.insert(list, id)
			end
		end
	end
	return list
end

-- A record as loaded, nothing for a new player, turned into today's version. Fields this version doesn't know are
-- kept, so a newer server's data survives an older one.
function SaveData.migrate(raw: unknown): Record
	if type(raw) ~= "table" then
		return SaveData.new()
	end
	local record = table.clone(raw :: { [string]: any })
	record.settings = SaveData.cleanSettings(record.settings)
	record.version = math.max(if isNumber(record.version) then record.version else 0, SaveData.VERSION)
	record.coins = count(record.coins)
	-- Owned abilities: kept even if this version doesn't know them (a newer server's), plus every starter, so an
	-- ability once owned is never lost
	local abilities = ids(record.abilities, 256)
	local have = SaveData.owned(abilities)
	for _, id in starters() do
		if not have[id] then
			have[id] = true
			table.insert(abilities, id)
		end
	end
	record.abilities = abilities
	record.loadout = Loadout.clean(record.loadout, have)
	record.cosmetics = ids(record.cosmetics, 1024)
	local equipped = {}
	if type(record.equipped) == "table" then
		for kind, id in record.equipped :: { [any]: any } do
			if type(kind) == "string" and type(id) == "string" then
				equipped[kind] = id
			end
		end
	end
	record.equipped = equipped
	local boxes = {}
	if type(record.boxes) == "table" then
		for box, n in record.boxes :: { [any]: any } do
			if type(box) == "string" and count(n) > 0 then
				boxes[box] = count(n)
			end
		end
	end
	record.boxes = boxes
	record.fresh = ids(record.fresh, 256)
	local tutorial = if type(record.tutorial) == "table" then record.tutorial else {}
	record.tutorial = {
		done = flag(tutorial.done, false),
		paid = flag(tutorial.paid, false),
		economy = flag(tutorial.economy, false),
		-- The ability course (Rules/AbilityTutorial), added 2026-12-25: an older record hasn't done it
		abilities = flag(tutorial.abilities, false),
	}
	local stats = if type(record.stats) == "table" then record.stats else {}
	record.stats = {
		games = count(stats.games),
		wins = count(stats.wins),
		coinsEarned = count(stats.coinsEarned),
		paidGames = count(stats.paidGames),
		realGames = count(stats.realGames),
		realWins = count(stats.realWins),
		pots = count(stats.pots),
	}
	record.xp = count(record.xp)
	record.achievements = ids(record.achievements, 64)
	local mastery, kept = {}, 0
	if type(record.mastery) == "table" then
		for id, uses in record.mastery :: { [any]: any } do
			if type(id) == "string" and #id <= 32 and kept < 64 then
				kept += 1
				mastery[id] = count(uses)
			end
		end
	end
	record.mastery = mastery
	-- Recent opponents (optional, kept only when present): a list of { opponents = up to 3 user ids, at = a time }, newest last, cut to
	-- RecentKept; anything malformed is dropped, so a damaged list only forgets, never blocks a load
	if type(record.recent) == "table" then
		local recent = {}
		for _, entry in record.recent :: { any } do
			if type(entry) == "table" and isNumber(entry.at) and type(entry.opponents) == "table" then
				local opponents = {}
				for _, id in entry.opponents :: { any } do
					if isNumber(id) and #opponents < 3 then
						table.insert(opponents, math.floor(id))
					end
				end
				if #opponents > 0 then
					table.insert(recent, { opponents = opponents, at = entry.at })
				end
			end
		end
		while #recent > Config.Progress.Coins.RecentKept do
			table.remove(recent, 1)
		end
		record.recent = recent
	else
		record.recent = nil
	end
	local daily = if type(record.daily) == "table" then record.daily else {}
	record.daily = {
		day = count(daily.day),
		coins = count(daily.coins),
		xp = if daily.xp ~= nil then count(daily.xp) else nil,
		abandoned = if daily.abandoned ~= nil then count(daily.abandoned) else nil,
	}
	local ledger = {}
	if type(record.ledger) == "table" then
		for _, entry in record.ledger :: { any } do
			if type(entry) == "table" and type(entry.id) == "string" and type(entry.kind) == "string" then
				table.insert(ledger, {
					id = entry.id,
					kind = entry.kind,
					coins = if isNumber(entry.coins) then math.floor(entry.coins) else 0,
					item = if type(entry.item) == "string" then entry.item else nil,
					at = count(entry.at),
				})
			end
		end
	end
	while #ledger > Config.Progress.Ledger do
		table.remove(ledger, 1)
	end
	record.ledger = ledger
	local lock = record.lock
	record.lock = if type(lock) == "table"
			and type(lock.job) == "string"
			and isNumber(lock.at)
		then { job = lock.job, at = lock.at }
		else nil
	return record :: any
end

-- Whether server `job` may hold this stored record at `now` (os.time): nobody holds it, this server holds it already,
-- or the server holding it hasn't renewed the lock for Config.Data.LockSeconds, so it died
function SaveData.canClaim(raw: unknown, job: string, now: number): boolean
	if type(raw) ~= "table" then
		return true
	end
	local lock = (raw :: any).lock
	if type(lock) ~= "table" or type(lock.job) ~= "string" or not isNumber(lock.at) then
		return true
	end
	return lock.job == job or now - lock.at >= Config.Data.LockSeconds
end

-- The record a load writes back: the stored one migrated and claimed for `job`, or nil (write nothing) while another
-- live server holds it. Server/PlayerData runs it inside UpdateAsync.
function SaveData.claim(stored: unknown, job: string, now: number): Record?
	if not SaveData.canClaim(stored, job, now) then
		return nil
	end
	local record = SaveData.migrate(stored)
	-- The load writes this back, so settings a newer server added are kept here too, as a save would (keepUnknown);
	-- found 2026-12-26: migrating dropped them before any save could keep them
	local storedSettings = if type(stored) == "table" then (stored :: any).settings else nil
	record.settings = SaveData.keepUnknown(storedSettings, record.settings)
	record.lock = { job = job, at = now }
	return record
end

-- What a save writes over `stored`: this server's copy `current`, with the lock renewed (or gone when `release`), and
-- any settings a newer server added kept. Nil, with `taken` true, when another live server holds the record: this
-- copy is stale and must never be written.
function SaveData.write(
	stored: unknown,
	current: Record,
	job: string,
	now: number,
	release: boolean?
): (Record?, boolean)
	if type(stored) == "table" then
		local lock = (stored :: any).lock
		if type(lock) == "table" and lock.job ~= job and not SaveData.canClaim(stored, job, now) then
			return nil, true
		end
	end
	local record = table.clone(current)
	local storedSettings = if type(stored) == "table" then (stored :: any).settings else nil
	record.settings = SaveData.keepUnknown(storedSettings, current.settings)
	record.lock = if release then nil else { job = job, at = now }
	return record, false
end

-- The stored record with `job`'s lock taken off (a player who left before their load finished), or nil if `job`
-- doesn't hold it
function SaveData.unlock(stored: unknown, job: string): unknown
	if type(stored) == "table" and type((stored :: any).lock) == "table" and (stored :: any).lock.job == job then
		local record = table.clone(stored :: any)
		record.lock = nil
		return record
	end
	return nil
end

return SaveData
