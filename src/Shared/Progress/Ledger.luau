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

return Ledger
