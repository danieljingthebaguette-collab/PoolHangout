--!strict
-- Every change to a player's Coins, abilities and loadout, made on their record (SaveData.Record) as one step each,
-- so nothing is half done (docs/PROGRESSION.md). Pure, so Lune tests it; only the server calls it, and it saves the
-- record afterwards.
--
-- Each payment or purchase has an id, kept in the record's ledger, so the same one can't happen twice: a game's
-- reward is paid once however often it's asked for, and a retried request can't charge twice. Checks come first and
-- the record changes only when every check passes.

local Config = require("../Config")
local SaveData = require("../SaveData")
local Abilities = require("./Abilities")
local Boxes = require("./Boxes")
local Cosmetics = require("./Cosmetics")
local Loadout = require("./Loadout")
local Rewards = require("./Rewards")
local Unlock = require("./Unlock")

local Ledger = {}

export type Rolled = { id: string, duplicate: boolean, refund: number }

function Ledger.seen(record: SaveData.Record, txId: string): boolean
	for _, entry in record.ledger do
		if entry.id == txId then
			return true
		end
	end
	return false
end

local function note(record: SaveData.Record, entry: SaveData.Entry)
	table.insert(record.ledger, entry)
	while #record.ledger > Config.Progress.Ledger do
		table.remove(record.ledger, 1)
	end
end

-- Pays `coins` once for `txId`. Match Coins ("match") also count toward today's cap. Returns whether it paid.
function Ledger.pay(record: SaveData.Record, txId: string, coins: number, kind: string, now: number): boolean
	coins = math.floor(coins)
	if coins < 0 or Ledger.seen(record, txId) then
		return false
	end
	if kind == "match" then
		local today = Rewards.day(now)
		if record.daily.day ~= today then
			record.daily = { day = today, coins = 0 }
		end
		record.daily.coins += coins
	end
	record.coins += coins
	record.stats.coinsEarned += coins
	note(record, { id = txId, kind = kind, coins = coins, at = now })
	return true
end

-- Match Coins already earned today, for Rewards.forGame
function Ledger.earnedToday(record: SaveData.Record, now: number): number
	return if record.daily.day == Rewards.day(now) then record.daily.coins else 0
end

-- Today's daily counters, started fresh on a new UTC day
local function today(record: SaveData.Record, now: number)
	local day = Rewards.day(now)
	if record.daily.day ~= day then
		record.daily = { day = day, coins = 0 }
	end
	return record.daily
end

-- XP from games already earned today, and early-forfeit payouts today (Xp.DailyCap/SoftCap, Coins.AbandonDaily)
function Ledger.xpToday(record: SaveData.Record, now: number): number
	return if record.daily.day == Rewards.day(now) then record.daily.xp or 0 else 0
end
function Ledger.abandonedToday(record: SaveData.Record, now: number): number
	return if record.daily.day == Rewards.day(now) then record.daily.abandoned or 0 else 0
end

-- Counts a game's XP and, when it paid for an early forfeit, that payout, toward today (in the record, so only while
-- Server/Progression saves these counters: Config.Progress.Coins.PersistRepeats or Studio's test store)
function Ledger.noteGame(record: SaveData.Record, xp: number, abandoned: boolean, now: number)
	local daily = today(record, now)
	daily.xp = (daily.xp or 0) + math.max(0, math.floor(xp))
	if abandoned then
		daily.abandoned = (daily.abandoned or 0) + 1
	end
end

-- Counts an early-forfeit payout toward today in the record alone, for Coins.PersistForfeits: the XP count stays on
-- the server while PersistRepeats is off
function Ledger.noteForfeit(record: SaveData.Record, now: number)
	local daily = today(record, now)
	daily.abandoned = (daily.abandoned or 0) + 1
end

local function owns(record: SaveData.Record, id: string): boolean
	return table.find(record.abilities, id) ~= nil
end

-- A direct unlock of ability `id`. Returns whether it happened, or why not.
function Ledger.buyAbility(record: SaveData.Record, id: string, txId: string, now: number): (boolean, string?)
	local ability = Abilities.get(id)
	local price = Unlock.price(id)
	if not ability or not price then
		return false, "Can't be unlocked"
	elseif Ledger.seen(record, txId) then
		return false, "Already done"
	elseif owns(record, id) then
		return false, "Already owned"
	elseif record.coins < price then
		return false, "Not enough Coins"
	end
	record.coins -= price
	table.insert(record.abilities, id)
	note(record, { id = txId, kind = "unlock", coins = -price, item = id, at = now })
	return true, nil
end

-- A random unlock, landing where `r` (0 up to 1) says among Unlock.odds. Returns what it gave, or nil and why not.
function Ledger.rollAbility(record: SaveData.Record, r: number, txId: string, now: number): (Rolled?, string?)
	local cost = Config.Progress.Unlock.RollCost
	if Ledger.seen(record, txId) then
		return nil, "Already done"
	end
	local id = Unlock.roll(SaveData.owned(record.abilities), r)
	if not id then
		return nil, "You own every ability"
	elseif record.coins < cost then
		return nil, "Not enough Coins"
	end
	local duplicate = owns(record, id)
	local refund = if duplicate then Unlock.refund() else 0
	record.coins += refund - cost
	if not duplicate then
		table.insert(record.abilities, id)
	end
	note(record, { id = txId, kind = "roll", coins = refund - cost, item = id, at = now })
	return { id = id, duplicate = duplicate, refund = refund }, nil
end

-- Equips a loadout from a client, after Loadout.check. Returns whether it changed, or why not.
function Ledger.equip(record: SaveData.Record, raw: unknown): (boolean, string?)
	local list, why = Loadout.check(raw, SaveData.owned(record.abilities))
	if not list then
		return false, why
	end
	record.loadout = list
	return true, nil
end

-- Cosmetics: owned for good, kept apart from abilities. A new one is also marked "fresh" until the player has seen it.

export type Opened = { id: string?, duplicate: boolean, refund: number, box: string }

local function ownsCosmetic(record: SaveData.Record, id: string): boolean
	return Cosmetics.owns(SaveData.owned(record.cosmetics), id)
end

local function addCosmetic(record: SaveData.Record, id: string)
	table.insert(record.cosmetics, id)
	if not table.find(record.fresh, id) then
		table.insert(record.fresh, id)
	end
end

-- Buys cosmetic `id` for `price` Coins (DailyShop.price, checked by the caller against what's on sale). Returns
-- whether it happened, or why not.
function Ledger.buyCosmetic(
	record: SaveData.Record,
	id: string,
	price: number,
	txId: string,
	now: number
): (boolean, string?)
	local cosmetic = Cosmetics.get(id)
	if not cosmetic or not cosmetic.live then
		return false, "Can't be bought"
	elseif Ledger.seen(record, txId) then
		return false, "Already done"
	elseif ownsCosmetic(record, id) then
		return false, "Already owned"
	elseif record.coins < price then
		return false, "Not enough Coins"
	end
	record.coins -= price
	addCosmetic(record, id)
	note(record, { id = txId, kind = "cosmetic", coins = -price, item = id, at = now })
	return true, nil
end

-- Buys one box `boxId` with Coins. Returns whether it happened, or why not.
function Ledger.buyBox(record: SaveData.Record, boxId: string, txId: string, now: number): (boolean, string?)
	local box = Boxes.get(boxId)
	if not box or not box.price then
		return false, "Can't be bought"
	elseif Ledger.seen(record, txId) then
		return false, "Already done"
	elseif #Boxes.odds(boxId, SaveData.owned(record.cosmetics)) == 0 then
		return false, "You own everything in this box"
	elseif (record.boxes[boxId] or 0) >= Config.Progress.Boxes.MaxHeld then
		return false, "Open some of these first"
	elseif record.coins < box.price then
		return false, "Not enough Coins"
	end
	record.coins -= box.price
	record.boxes[boxId] = (record.boxes[boxId] or 0) + 1
	note(record, { id = txId, kind = "box", coins = -box.price, item = boxId, at = now })
	return true, nil
end

-- Gives one box `boxId` that was earned, once for `txId`, unless the player already holds MaxHeld of it
function Ledger.giveBox(record: SaveData.Record, boxId: string, txId: string, now: number): boolean
	if not Boxes.get(boxId) or Ledger.seen(record, txId) then
		return false
	elseif (record.boxes[boxId] or 0) >= Config.Progress.Boxes.MaxHeld then
		return false
	end
	record.boxes[boxId] = (record.boxes[boxId] or 0) + 1
	note(record, { id = txId, kind = "boxEarned", coins = 0, item = boxId, at = now })
	return true
end

-- Opens one of the player's box `boxId`: the box is used up and its item owned in the same step, landing where `r`
-- (0 up to 1) says among Boxes.odds, before anything is shown. A box with nothing left to give is used up for a
-- refund. Returns what it gave, or nil and why not.
function Ledger.openBox(
	record: SaveData.Record,
	boxId: string,
	r: number,
	txId: string,
	now: number
): (Opened?, string?)
	if not Boxes.get(boxId) then
		return nil, "Unknown box"
	elseif Ledger.seen(record, txId) then
		return nil, "Already done"
	elseif (record.boxes[boxId] or 0) < 1 then
		return nil, "You don't have this box"
	end
	local id = Boxes.pick(boxId, SaveData.owned(record.cosmetics), r)
	local duplicate = id == nil or ownsCosmetic(record, id :: string)
	local refund = if duplicate then Boxes.refund(boxId) else 0
	record.boxes[boxId] -= 1
	if record.boxes[boxId] <= 0 then
		record.boxes[boxId] = nil
	end
	record.coins += refund
	if id and not duplicate then
		addCosmetic(record, id)
	end
	note(record, { id = txId, kind = "open", coins = refund, item = id or boxId, at = now })
	return { id = id, duplicate = duplicate, refund = refund, box = boxId }, nil
end

-- Equips cosmetic `id` in its kind, or with `id` nil puts kind `kind` back to its default. Returns whether it
-- changed, or why not.
function Ledger.equipCosmetic(record: SaveData.Record, kind: unknown, id: unknown): (boolean, string?)
	if type(kind) ~= "string" or not Cosmetics.DEFAULTS[kind] then
		return false, "Unknown kind"
	end
	if id == nil then
		record.equipped[kind] = nil
		return true, nil
	end
	local cosmetic = Cosmetics.get(id)
	if not cosmetic or cosmetic.kind ~= kind then
		return false, "Unknown item"
	elseif not cosmetic.live then
		return false, `{cosmetic.name} isn't ready yet`
	elseif not ownsCosmetic(record, cosmetic.id) then
		return false, `You don't own {cosmetic.name}`
	end
	if cosmetic.source == "default" then
		record.equipped[kind] = nil
	else
		record.equipped[kind] = cosmetic.id
	end
	return true, nil
end

-- The player has seen these new cosmetics: their "new" marks go
function Ledger.seenCosmetics(record: SaveData.Record, ids: unknown)
	if type(ids) ~= "table" then
		return
	end
	for _, id in ids :: { any } do
		local at = table.find(record.fresh, id)
		if at then
			table.remove(record.fresh, at)
		end
	end
end

return Ledger
