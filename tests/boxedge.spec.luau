--!nocheck
-- Boxes and purchases under failure (P22), on the real server modules and the in-memory TestStore (tests/serverharness):
-- repeated and concurrent requests, closing or leaving mid-reveal, failed saves and autosaves, a shutdown mid-opening,
-- exactly enough Coins twice, the daily shop at midnight, a box with nothing left, and every reveal tier through the
-- acceptance fixture. Each case checks the record, the ledger, the store and what the client was told. Then the
-- odds audit: the chances the Shop lists are the ones the server rolls with, owned items excluded and the rest
-- renormalised exactly.
local Boxes = require("../src/Shared/Progress/Boxes")
local Config = require("../src/Shared/Config")
local Cosmetics = require("../src/Shared/Progress/Cosmetics")
local DailyShop = require("../src/Shared/Progress/DailyShop")
local SaveData = require("../src/Shared/SaveData")

local loaded, Harness = pcall(function()
	return require("./serverharness")
end)

return function(test, check)
	if not loaded then
		return
	end
	local COOLDOWN = Config.Progress.RequestCooldown
	local DAY = 86400

	local function joined(h, coins, id)
		local player = h.join(id or 1)
		h.advance(1)
		local record = h.PlayerData.get(player)
		record.coins = coins or 0
		return player, record
	end
	local function clean(h)
		check.equal(#h.errors, 0, "server errors: " .. table.concat(h.errors, "; "))
	end
	-- What `player` was told since message number `from`: { remote, first argument } in order
	local function told(h, player, from)
		local out = {}
		for i = (from or 0) + 1, #h.sent do
			local message = h.sent[i]
			if message.player == player then
				table.insert(out, { remote = message.remote, value = message.args[1], index = i })
			end
		end
		return out
	end
	local function results(h, player, from)
		local out = {}
		for _, message in told(h, player, from) do
			if message.remote == "CosmeticResult" then
				table.insert(out, message.value)
			end
		end
		return out
	end
	local function count(list, value)
		local n = 0
		for _, item in list do
			if item == value then
				n += 1
			end
		end
		return n
	end
	local function entries(record, kind)
		local out = {}
		for _, entry in record.ledger do
			if entry.kind == kind then
				table.insert(out, entry)
			end
		end
		return out
	end
	-- The box's unowned live items, and the first of them
	local function poolOf(boxId, record)
		local ids = {}
		for _, chance in Boxes.odds(boxId, SaveData.owned(record.cosmetics)) do
			table.insert(ids, chance.id)
		end
		return ids
	end

	test("a double open: the same request id opens once; two ids open two boxes, one each", function()
		local h = Harness.new()
		local player, record = joined(h)
		record.boxes.cueBox = 2
		local from = #h.sent
		h.fire("OpenBox", player, "cueBox", "open-same-1")
		h.advance(COOLDOWN + 0.01)
		h.fire("OpenBox", player, "cueBox", "open-same-1")
		h.advance(COOLDOWN + 0.01)
		check.equal(record.boxes.cueBox, 1, "one opened")
		check.equal(#record.cosmetics, 1)
		check.equal(#entries(record, "open"), 1, "one ledger entry")
		local said = results(h, player, from)
		check.equal(said[1].kind, "open")
		check.equal(said[2].kind, "refused")
		check.equal(said[2].why, "Already done", "the repeat is told why, and plays no reveal")
		h.fire("OpenBox", player, "cueBox", "open-other-2")
		h.advance(COOLDOWN + 0.01)
		check.equal(record.boxes.cueBox, nil, "the second box used up")
		check.equal(#record.cosmetics, 2)
		check.truthy(record.cosmetics[1] ~= record.cosmetics[2], "never the same item twice")
		check.equal(h.store.data.player_1.boxes.cueBox, nil, "saved")
		-- Two different ids in the same moment: the cooldown takes one, the other does nothing and costs nothing
		record.boxes.cueBox = 2
		h.advance(COOLDOWN + 0.01)
		local before = #record.cosmetics
		h.fire("OpenBox", player, "cueBox", "open-burst-3")
		h.fire("OpenBox", player, "cueBox", "open-burst-4")
		h.advance(COOLDOWN + 0.01)
		check.equal(#record.cosmetics, before + 1)
		check.equal(record.boxes.cueBox, 1)
		clean(h)
	end)

	test("the result is told before the state that follows it, so closing mid-reveal keeps the item", function()
		-- The client holds the new state until its reveal shows or closes (Client/CosmeticStore, Shared/Progress/Holds):
		-- that needs the result first. Closing the Shop mid-reveal sends nothing, so the record is already final
		local h = Harness.new()
		local player, record = joined(h)
		record.boxes.styleBox = 1
		local from = #h.sent
		h.fire("OpenBox", player, "styleBox", "open-close-1")
		h.advance(COOLDOWN + 0.01)
		local result, state
		for _, message in told(h, player, from) do
			if message.remote == "CosmeticResult" and not result then
				result = message
			elseif message.remote == "CosmeticState" and not state then
				state = message
			end
		end
		check.truthy(result and state and result.index < state.index, "result, then state")
		check.equal(result.value.kind, "open")
		check.truthy(table.find(state.value.owned, result.value.id) ~= nil, "the state already owns it")
		check.truthy(table.find(h.store.data.player_1.cosmetics, result.value.id) ~= nil, "and it's saved")
		check.truthy(table.find(record.fresh, result.value.id) ~= nil, "marked new for the Inventory")
		clean(h)
	end)

	test("leaving right after the open is decided: the item and the spent box are both saved, once", function()
		local h = Harness.new()
		local player, record = joined(h)
		record.boxes.ballBox = 1
		h.fire("OpenBox", player, "ballBox", "open-leave-1")
		h.leave(player)
		h.advance(5)
		local saved = h.store.data.player_1
		check.equal(saved.boxes.ballBox, nil)
		check.equal(#saved.cosmetics, 1)
		check.equal(saved.lock, nil, "released")
		local again = h.join(1)
		h.advance(1)
		local back = h.PlayerData.get(again)
		check.equal(#back.cosmetics, 1, "kept after rejoining")
		local from = #h.sent
		h.fire("OpenBox", again, "ballBox", "open-leave-1")
		h.advance(COOLDOWN + 0.01)
		check.equal(#back.cosmetics, 1, "the resent request opens nothing")
		local said = results(h, again, from)
		check.equal(said[1].kind, "refused")
		clean(h)
	end)

	test("the save after the decision fails: nothing lost or doubled, the autosave writes it", function()
		local h = Harness.new()
		local player, record = joined(h)
		record.boxes.cueBox = 1
		h.PlayerData.changed(player, true)
		h.advance(1)
		check.equal(h.store.data.player_1.boxes.cueBox, 1, "the box saved first")
		h.store.failNext = Config.Data.Tries
		h.fire("OpenBox", player, "cueBox", "open-fail-1")
		h.advance(10)
		check.equal(h.store.data.player_1.boxes.cueBox, 1, "the store still has the box: nothing half-written")
		check.equal(#h.store.data.player_1.cosmetics, 0)
		check.equal(#record.cosmetics, 1, "the server's record has the item")
		h.advance(Config.Data.AutosaveSeconds + 1)
		local saved = h.store.data.player_1
		check.equal(saved.boxes.cueBox, nil, "the autosave wrote the spent box")
		check.equal(#saved.cosmetics, 1, "and the item, once")
		check.equal(count(saved.cosmetics, saved.cosmetics[1]), 1)
		h.leave(player)
		h.advance(5)
		local again = h.join(1)
		h.advance(1)
		local back = h.PlayerData.get(again)
		check.equal(#back.cosmetics, 1, "on the next load: the item once")
		check.equal(back.boxes.cueBox, nil, "and no box to open again")
		clean(h)
	end)

	test("three failed autosaves lose nothing: the next one writes the latest record", function()
		local h = Harness.new()
		local player, record = joined(h, 400)
		h.fire("BuyBox", player, "cueBox", "buy-auto-1")
		h.advance(COOLDOWN + 0.01)
		check.equal(h.store.data.player_1.boxes.cueBox, 1, "the buy saved at once")
		-- The opening's own save fails, then three autosaves in a row
		h.store.failNext = 4 * Config.Data.Tries
		h.fire("OpenBox", player, "cueBox", "open-auto-1")
		h.advance(5)
		for _ = 1, 3 do
			h.advance(Config.Data.AutosaveSeconds)
		end
		check.equal(h.store.data.player_1.boxes.cueBox, 1, "still the last good save")
		h.advance(Config.Data.AutosaveSeconds + 1)
		local saved = h.store.data.player_1
		check.equal(saved.boxes.cueBox, nil)
		check.equal(#saved.cosmetics, 1)
		check.equal(saved.coins, record.coins, "Coins as the server has them")
		check.equal(#entries(saved, "open"), 1)
		clean(h)
	end)

	test("a shutdown mid-opening: BindToClose writes the opening and releases the record", function()
		local h = Harness.new({ latency = 0.5 })
		local player, record = joined(h)
		h.advance(2)
		record.boxes.styleBox = 1
		h.fire("OpenBox", player, "styleBox", "open-close-down-1")
		h.shutDown()
		h.advance(10)
		check.truthy(h.closed, "every BindToClose handler returned")
		local saved = h.store.data.player_1
		check.equal(saved.boxes.styleBox, nil)
		check.equal(#saved.cosmetics, 1)
		check.equal(#entries(saved, "open"), 1)
		check.equal(saved.lock, nil, "released for the next server")
		clean(h)
	end)

	test("exactly enough Coins twice: one buy goes through, the other is refused and costs nothing", function()
		local h = Harness.new()
		local box = Boxes.get("cueBox")
		local player, record = joined(h, box.price)
		local from = #h.sent
		h.fire("BuyBox", player, "cueBox", "buy-exact-1")
		h.fire("BuyBox", player, "cueBox", "buy-exact-2")
		h.advance(COOLDOWN + 0.01)
		h.fire("BuyBox", player, "cueBox", "buy-exact-3")
		h.advance(COOLDOWN + 0.01)
		check.equal(record.coins, 0)
		check.equal(record.boxes.cueBox, 1, "one box")
		check.equal(#entries(record, "box"), 1)
		local said = results(h, player, from)
		check.equal(said[1].kind, "box")
		check.equal(said[#said].kind, "refused")
		check.equal(said[#said].why, "Not enough Coins")
		check.equal(h.store.data.player_1.coins, 0)
		-- The same with a cosmetic
		local id
		for _, cosmetic in Cosmetics.LIST do
			if DailyShop.price(cosmetic.id) then
				id = cosmetic.id
				break
			end
		end
		record.coins = DailyShop.price(id)
		h.fire("BuyCosmetic", player, id, "direct", "cos-exact-1")
		h.advance(COOLDOWN + 0.01)
		h.fire("BuyCosmetic", player, id, "direct", "cos-exact-2")
		h.advance(COOLDOWN + 0.01)
		check.equal(record.coins, 0)
		check.equal(count(record.cosmetics, id), 1)
		clean(h)
	end)

	test("the daily shop at midnight: yesterday's offer is refused after the rollover and costs nothing", function()
		local midnight = (1_800_000_000 // DAY + 1) * DAY
		local h = Harness.new({ now = midnight - 6 })
		local player, record = joined(h, 10000)
		local today = DailyShop.day(midnight - 5)
		local leaving
		for _, offer in DailyShop.offers(today) do
			if not DailyShop.has(today + 1, offer.id) then
				leaving = offer.id
				break
			end
		end
		check.truthy(leaving ~= nil, "an offer that leaves at midnight")
		-- Just before midnight it sells
		h.fire("BuyCosmetic", player, leaving, "daily", "daily-before-1")
		h.advance(COOLDOWN + 0.01)
		check.truthy(table.find(record.cosmetics, leaving) ~= nil, "bought before midnight")
		-- After midnight, the same kind of request for another of yesterday's offers is refused
		local other
		for _, offer in DailyShop.offers(today) do
			if offer.id ~= leaving and not DailyShop.has(today + 1, offer.id) then
				other = offer.id
				break
			end
		end
		h.advance(10)
		if other then
			local coins = record.coins
			local from = #h.sent
			h.fire("BuyCosmetic", player, other, "daily", "daily-after-1")
			h.advance(COOLDOWN + 0.01)
			check.equal(record.coins, coins, "nothing taken")
			check.equal(table.find(record.cosmetics, other), nil)
			local said = results(h, player, from)
			check.equal(said[1].why, "That offer has ended")
			local refreshed = false
			for _, message in told(h, player, from) do
				refreshed = refreshed or message.remote == "CosmeticState"
			end
			check.truthy(refreshed, "and the screen gets today's offers")
		end
		clean(h)
	end)

	test(
		"a box with only owned items left: it can't be bought, and one held opens for its refund, never a duplicate",
		function()
			local h = Harness.new()
			local player, record = joined(h, 1000)
			record.boxes.cueBox = 1
			for _, id in poolOf("cueBox", record) do
				table.insert(record.cosmetics, id)
			end
			local owned = #record.cosmetics
			local from = #h.sent
			h.fire("BuyBox", player, "cueBox", "buy-full-1")
			h.advance(COOLDOWN + 0.01)
			check.equal(record.coins, 1000, "no Coins taken")
			local said = results(h, player, from)
			check.equal(said[1].kind, "refused")
			check.equal(said[1].why, "You own everything in this box")
			from = #h.sent
			h.fire("OpenBox", player, "cueBox", "open-full-1")
			h.advance(COOLDOWN + 0.01)
			said = results(h, player, from)
			check.equal(said[1].kind, "open")
			check.equal(said[1].id, nil, "no item")
			check.equal(said[1].duplicate, true)
			check.equal(said[1].refund, Boxes.refund("cueBox"))
			check.equal(record.coins, 1000 + Boxes.refund("cueBox"), "the refund, never a charge")
			check.equal(#record.cosmetics, owned, "nothing owned twice")
			local entry = entries(record, "open")[1]
			check.equal(entry.coins, Boxes.refund("cueBox"))
			check.equal(entry.item, "cueBox")
			clean(h)
		end
	)

	test("every rarity through the acceptance fixture: the ledger records the real item", function()
		local h = Harness.new({ studio = true })
		local player, record = joined(h)
		local bind = h.ServerStorage:FindFirstChild("AcceptanceFixture")
		local seen = 0
		for _, box in Boxes.LIST do
			local present = {}
			for _, chance in Boxes.odds(box.id, SaveData.owned(record.cosmetics)) do
				present[Cosmetics.get(chance.id).rarity] = true
			end
			for rarity in present do
				bind:Invoke("grantBox", player.UserId, box.id)
				bind:Invoke("nextBoxRarity", player.UserId, rarity)
				h.advance(COOLDOWN + 0.01)
				local from = #h.sent
				h.fire("OpenBox", player, box.id, `fixture-ledger-{box.id}-{rarity}`)
				h.advance(COOLDOWN + 0.01)
				local said = results(h, player, from)
				local entry = record.ledger[#record.ledger]
				check.equal(entry.kind, "open")
				check.equal(entry.id, `open:{player.UserId}:fixture-ledger-{box.id}-{rarity}`)
				check.equal(entry.item, said[1].id, "the ledger names the item the client was told")
				check.equal(entry.coins, 0)
				check.equal(Cosmetics.get(entry.item).rarity, rarity)
				seen += 1
			end
		end
		check.truthy(seen >= 6, "several tiers across the boxes")
		clean(h)
	end)

	-- The odds audit
	test("the Shop's chances are the server's: owned excluded, the rest renormalised by rarity weight", function()
		local h = Harness.new()
		local _, record = joined(h)
		local weights = Config.Progress.Boxes.Weights
		check.equal(Config.Progress.Boxes.Duplicates, "exclude", "boxes only give items you don't own")
		local function audit(label)
			local owned = SaveData.owned(record.cosmetics)
			local view = h.Cosmetics.view(record)
			for _, shown in view.boxes do
				local used = Boxes.odds(shown.id, owned)
				check.equal(#shown.odds, #used, `{label} {shown.id}: same list`)
				local total, byRarity, present = 0, {}, {}
				for i, chance in shown.odds do
					check.equal(chance.id, used[i].id)
					check.equal(chance.chance, used[i].chance, `{label} {chance.id}: the same chance`)
					check.equal(owned[chance.id], nil, `{label} {chance.id}: never an owned item`)
					local cosmetic = Cosmetics.get(chance.id)
					check.truthy(cosmetic.live and cosmetic.source ~= "default")
					check.truthy(chance.chance >= 0.0005, `{label} {chance.id}: never shown as 0.0%`)
					total += chance.chance
					byRarity[cosmetic.rarity] = (byRarity[cosmetic.rarity] or 0) + 1
					present[cosmetic.rarity] = true
				end
				if #shown.odds > 0 then
					check.truthy(math.abs(total - 1) < 1e-9, `{label} {shown.id}: adds up to 100%`)
					local weightSum = 0
					for rarity in present do
						weightSum += weights[rarity]
					end
					for _, chance in shown.odds do
						local rarity = Cosmetics.get(chance.id).rarity
						local expected = weights[rarity] / weightSum / byRarity[rarity]
						check.truthy(math.abs(chance.chance - expected) < 1e-12, `{label} {chance.id}: renormalised`)
					end
				end
				-- The roll lands only on listed items, each as often as listed
				local hits = {}
				local steps = 20000
				for s = 0, steps - 1 do
					local id = Boxes.pick(shown.id, owned, (s + 0.5) / steps)
					if #shown.odds == 0 then
						check.equal(id, nil)
					else
						check.equal(owned[id], nil, `{label}: rolled an owned item`)
						hits[id] = (hits[id] or 0) + 1
					end
				end
				for _, chance in shown.odds do
					check.truthy(
						math.abs((hits[chance.id] or 0) / steps - chance.chance) < 2 / steps,
						`{label} {chance.id}: rolled as listed`
					)
				end
				-- The top edge of r still gives an item
				if #shown.odds > 0 then
					check.truthy(Boxes.pick(shown.id, owned, 1 - 1e-15) ~= nil)
				end
			end
		end
		audit("nothing owned")
		-- Own one item of each rarity in each box, then most of each box
		for _, box in Boxes.LIST do
			local taken = {}
			for _, chance in Boxes.odds(box.id, SaveData.owned(record.cosmetics)) do
				local rarity = Cosmetics.get(chance.id).rarity
				if not taken[rarity] then
					taken[rarity] = true
					table.insert(record.cosmetics, chance.id)
				end
			end
		end
		audit("one of each rarity owned")
		for _, box in Boxes.LIST do
			local left = poolOf(box.id, record)
			for i = 1, #left - 1 do
				table.insert(record.cosmetics, left[i])
			end
		end
		audit("one left in each box")
		for _, box in Boxes.LIST do
			for _, id in poolOf(box.id, record) do
				table.insert(record.cosmetics, id)
			end
		end
		audit("everything owned")
		clean(h)
	end)
end
