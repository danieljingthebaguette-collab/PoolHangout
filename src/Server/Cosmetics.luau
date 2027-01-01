--!strict
-- Cosmetics on the server (docs/PROGRESSION.md: Cosmetics): owning, buying and equipping them, boxes bought, earned
-- and opened, today's daily shop, emotes, and what each player shows to everyone else. Kept apart from abilities
-- (Server/Progression): its own requests and results, on the same saved record through Shared/Progress/Ledger.
--
-- Clients only ask. Every request is rate-limited and checked; the server alone decides prices, the day's offers and
-- what a box gives, and saves the result before the client's opening plays, so closing the game mid-opening never
-- loses the item or gives it twice. Each buy or open carries the client's request id: a repeated message does nothing.
--
-- What a player shows goes on their Player as attributes ("Cosmetic_cue", ...), so every screen draws their cue,
-- trail, victory and emotes from it. Cosmetics never touch a shot: no physics or stats read them.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SaveData = require(ReplicatedStorage.Shared.SaveData)
local Boxes = require(ReplicatedStorage.Shared.Progress.Boxes)
local Cosmetics = require(ReplicatedStorage.Shared.Progress.Cosmetics)
local DailyShop = require(ReplicatedStorage.Shared.Progress.DailyShop)
local Ledger = require(ReplicatedStorage.Shared.Progress.Ledger)
local PlayerData = require(script.Parent.PlayerData)
local Progression = require(script.Parent.Progression)

local CosmeticService = {}

local random = Random.new()
local lastRequest: { [Player]: number } = {}
local lastEmote: { [Player]: number } = {}
-- Studio's test tools can move the daily shop on by whole days; always 0 in a live game
local dayOffset = 0

local ATTRIBUTE = "Cosmetic_"

local function today(): number
	return DailyShop.day(os.time()) + dayOffset
end

-- What the player's screen shows: what they own and show, their boxes and what each can give, and the shop
function CosmeticService.view(record: SaveData.Record): { [string]: any }
	local owned = SaveData.owned(record.cosmetics)
	local boxes = {}
	for _, box in Boxes.LIST do
		table.insert(boxes, {
			id = box.id,
			held = record.boxes[box.id] or 0,
			price = box.price or false,
			odds = Boxes.odds(box.id, owned),
			refund = Boxes.refund(box.id),
		})
	end
	local prices = {}
	for _, cosmetic in Cosmetics.LIST do
		prices[cosmetic.id] = DailyShop.price(cosmetic.id) or false
	end
	local day = today()
	return {
		owned = record.cosmetics,
		equipped = Cosmetics.equipped(owned, record.equipped),
		fresh = record.fresh,
		boxes = boxes,
		prices = prices,
		daily = DailyShop.offers(day),
		dailyEndsAt = DailyShop.endsAt(day) - dayOffset * 86400,
	}
end

-- Puts what the player shows on their Player, for every screen
local function show(player: Player, record: SaveData.Record)
	local shown = Cosmetics.equipped(SaveData.owned(record.cosmetics), record.equipped)
	for _, kind in Cosmetics.KINDS do
		player:SetAttribute(ATTRIBUTE .. kind, shown[kind])
	end
end

local function send(player: Player)
	local record = PlayerData.get(player)
	if record then
		Remotes.CosmeticState:FireClient(player, CosmeticService.view(record))
		show(player, record)
	end
end

-- Studio's acceptance fixtures (Server/Fixtures) can set the next opening's `r` for one player, one use, so every
-- reveal tier can be checked. Only settable in Studio with the in-memory test store; nil in every live server, where
-- `open` always uses the real random number
local studioPick: ((Player, string, SaveData.Record) -> number?)? = nil

function CosmeticService.setStudioPick(pick: (Player, string, SaveData.Record) -> number?): boolean
	if not (RunService:IsStudio() and PlayerData.testStore()) then
		return false
	end
	studioPick = pick
	return true
end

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
	Remotes.CosmeticResult:FireClient(player, { kind = "refused", why = why or "Can't do that now" })
end

-- The transaction id for a request: the client's own request id with the player's, so a repeated message is caught,
-- and nobody's id can collide with anyone else's. Nil for a request id that isn't a short plain string.
local function txId(player: Player, kind: string, requestId: unknown): string?
	if type(requestId) ~= "string" or #requestId < 8 or #requestId > 64 or requestId:find("[^%w%-]") then
		return nil
	end
	return `{kind}:{player.UserId}:{requestId}`
end

-- A change made: saved straight away, and both screens' states sent again (Coins live in Progression's)
local function done(player: Player, result: { [string]: any })
	PlayerData.changed(player, true)
	Remotes.CosmeticResult:FireClient(player, result)
	send(player)
	Progression.refresh(player)
end

local function equip(player: Player, kind: unknown, id: unknown)
	local record = admit(player)
	if not record then
		return
	end
	local ok, why = Ledger.equipCosmetic(record, kind, id)
	if not ok then
		refuse(player, why)
		return
	end
	PlayerData.changed(player)
	Remotes.CosmeticResult:FireClient(player, { kind = "equip", id = id })
	send(player)
end

local function buy(player: Player, id: unknown, where: unknown, requestId: unknown)
	local record = admit(player)
	local tx = txId(player, "cosmetic", requestId)
	if not record or not tx or type(id) ~= "string" or (where ~= "daily" and where ~= "direct") then
		return
	end
	local price = DailyShop.price(id)
	if not price then
		refuse(player, "Can't be bought")
		return
	end
	if where == "daily" and not DailyShop.has(today(), id) then
		refuse(player, "That offer has ended")
		send(player)
		return
	end
	local ok, why = Ledger.buyCosmetic(record, id, price, tx, os.time())
	if not ok then
		refuse(player, why)
		return
	end
	done(player, { kind = "buy", id = id })
end

local function buyBox(player: Player, boxId: unknown, requestId: unknown)
	local record = admit(player)
	local tx = txId(player, "box", requestId)
	if not record or not tx or type(boxId) ~= "string" then
		return
	end
	local ok, why = Ledger.buyBox(record, boxId, tx, os.time())
	if not ok then
		refuse(player, why)
		return
	end
	done(player, { kind = "box", box = boxId })
end

local function open(player: Player, boxId: unknown, requestId: unknown)
	local record = admit(player)
	local tx = txId(player, "open", requestId)
	if not record or not tx or type(boxId) ~= "string" then
		return
	end
	-- Decided and saved here, before the opening plays
	local r = random:NextNumber()
	local pick = studioPick
	if pick and RunService:IsStudio() then
		r = pick(player, boxId, record) or r
	end
	local opened, why = Ledger.openBox(record, boxId, r, tx, os.time())
	if not opened then
		refuse(player, why)
		return
	end
	done(player, {
		kind = "open",
		box = opened.box,
		id = opened.id,
		duplicate = opened.duplicate,
		refund = opened.refund,
	})
end

local function seen(player: Player, ids: unknown)
	-- Only the list's first 64 entries are read: a table with string keys has a length of 0 but could still be huge
	-- (security audit 2026-12-25). No cooldown: the screen clears its marks before sending, so a dropped request
	-- would bring them back next session, and 64 lookups in a short list cost nothing
	local record = PlayerData.get(player)
	if record and type(ids) == "table" then
		local list = {}
		for i = 1, math.min(#(ids :: { any }), 64) do
			table.insert(list, (ids :: { any })[i])
		end
		Ledger.seenCosmetics(record, list)
		PlayerData.changed(player)
	end
end

local function emote(player: Player)
	local now = os.clock()
	if now - (lastEmote[player] or -math.huge) < Config.Progress.EmoteCooldown then
		return
	end
	lastEmote[player] = now
	local id = player:GetAttribute(ATTRIBUTE .. "emote")
	if type(id) == "string" and Cosmetics.get(id) then
		Remotes.PlayEmote:FireAllClients(player, id)
	end
end

-- Studio only: the test panel's tools. They change only the Studio session's in-memory records (Config.Debug.TestStore),
-- so nothing a tester does here reaches a real player's record.
local function dev(player: Player, action: unknown, value: unknown)
	if not RunService:IsStudio() then
		return
	end
	local record, saving = PlayerData.get(player)
	if not record or (saving and not PlayerData.testStore()) then
		return
	end
	local now = os.time()
	local tag = HttpService:GenerateGUID(false)
	if action == "box" and type(value) == "string" and Boxes.get(value) then
		Ledger.giveBox(record, value, "test:" .. tag, now)
	elseif action == "all" then
		for _, cosmetic in Cosmetics.LIST do
			if cosmetic.source ~= "default" and not table.find(record.cosmetics, cosmetic.id) then
				table.insert(record.cosmetics, cosmetic.id)
			end
		end
	elseif action == "reset" then
		record.cosmetics, record.equipped, record.boxes, record.fresh = {}, {}, {}, {}
	elseif action == "day" and type(value) == "number" and value == value and math.abs(value) <= 365 then
		dayOffset += math.floor(value)
	elseif action == "failSaves" and type(value) == "number" and value >= 0 and value <= 10 then
		local store = PlayerData.testStore()
		if store then
			store.failNext = math.floor(value)
		end
	elseif action == "storeDown" and type(value) == "boolean" then
		local store = PlayerData.testStore()
		if store then
			store.down = value
		end
	else
		return
	end
	PlayerData.changed(player)
	send(player)
	Progression.refresh(player)
end

function CosmeticService.start()
	PlayerData.onLoaded(function(player: Player)
		send(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastRequest[player] = nil
		lastEmote[player] = nil
	end)
	-- A free box every GamesPerBox paid games, once per game
	Progression.onPaid(function(player: Player, record: SaveData.Record, gameId: string)
		local boxId = Boxes.earned(record.stats.paidGames)
		if boxId and Ledger.giveBox(record, boxId, "earned:" .. gameId, os.time()) then
			Remotes.CosmeticResult:FireClient(player, { kind = "earned", box = boxId })
			send(player)
		end
	end)
	Remotes.EquipCosmetic.OnServerEvent:Connect(equip)
	Remotes.BuyCosmetic.OnServerEvent:Connect(buy)
	Remotes.BuyBox.OnServerEvent:Connect(buyBox)
	Remotes.OpenBox.OnServerEvent:Connect(open)
	Remotes.SeenCosmetics.OnServerEvent:Connect(seen)
	Remotes.PlayEmote.OnServerEvent:Connect(emote)
	Remotes.DevCosmetics.OnServerEvent:Connect(dev)
	-- Studio's acceptance fixtures: this module has loaded, so Fixtures can require it. Does nothing outside Studio
	-- with the in-memory test store
	require(script.Parent.Fixtures).start({ refresh = send, setStudioPick = CosmeticService.setStudioPick })
	-- The daily shop turns over at midnight UTC: everyone's screen gets the new offers then
	task.spawn(function()
		local day = today()
		while true do
			task.wait(30)
			if today() ~= day then
				day = today()
				for _, player in Players:GetPlayers() do
					send(player)
				end
			end
		end
	end)
end

return CosmeticService
