--!nocheck
-- Crate correctness (P27) on the real server modules (tests/serverharness):
-- - for every box and every rarity tier it can give, the item the client is told to reveal is exactly the item the
--   server granted and saved: the same id, a new one, of that tier;
-- - a box drained through the real handler never gives a duplicate while unowned items remain.
-- Already proven elsewhere, not repeated here (docs/ABILITY_ACCEPTANCE.md "Crates"):
-- - a repeated request id opens once: boxedge "a double open…", cosmetics "a repeated open request…";
-- - a disconnect right after the open keeps the item: boxedge "leaving right after the open is decided…", "the result
--   is told before the state that follows it…" and "a shutdown mid-opening…";
-- - the ledger names the told item for each tier: boxedge "every rarity through the acceptance fixture…".
local Boxes = require("../src/Shared/Progress/Boxes")
local Config = require("../src/Shared/Config")
local Cosmetics = require("../src/Shared/Progress/Cosmetics")
local SaveData = require("../src/Shared/SaveData")

local loaded, Harness = pcall(function()
	return require("./serverharness")
end)

return function(test, check)
	if not loaded then
		return
	end
	local COOLDOWN = Config.Progress.RequestCooldown

	local function joined(h)
		local player = h.join(1)
		h.advance(1)
		return player, h.PlayerData.get(player)
	end
	local function noErrors(h)
		check.equal(#h.errors, 0, "server errors: " .. table.concat(h.errors, "; "))
	end
	-- The open results `player` was told since message number `from`
	local function opened(h, player, from)
		local out = {}
		for i = from + 1, #h.sent do
			local message = h.sent[i]
			if message.player == player and message.remote == "CosmeticResult" and message.args[1].kind == "open" then
				table.insert(out, message.args[1])
			end
		end
		return out
	end
	local function has(list, id)
		return table.find(list, id) ~= nil
	end

	test("every box and tier: the reveal is the item granted and saved, new and of that tier", function()
		local h = Harness.new({ studio = true })
		local player, record = joined(h)
		local bind = h.ServerStorage:FindFirstChild("AcceptanceFixture")
		check.truthy(bind ~= nil, "the fixture is there in Studio with the test store")
		local cases = 0
		for _, boxId in Boxes.ORDER do
			local tiers = {}
			for _, chance in Boxes.odds(boxId, SaveData.owned(record.cosmetics)) do
				tiers[Cosmetics.get(chance.id).rarity] = true
			end
			for _, rarity in { "Common", "Uncommon", "Rare", "Epic" } do
				if not tiers[rarity] then
					continue
				end
				bind:Invoke("grantBox", player.UserId, boxId)
				bind:Invoke("nextBoxRarity", player.UserId, rarity)
				h.advance(COOLDOWN + 0.01)
				local ownedBefore = table.clone(record.cosmetics)
				local held = record.boxes[boxId] or 0
				local from = #h.sent
				h.fire("OpenBox", player, boxId, `crate-{boxId}-{rarity}`)
				h.advance(COOLDOWN + 0.01)
				local label = `{boxId} {rarity}`
				local told = opened(h, player, from)
				check.equal(#told, 1, `{label}: told once`)
				local reveal = told[1]
				check.equal(reveal.box, boxId, label)
				check.equal(reveal.duplicate, false, `{label}: not a duplicate`)
				check.equal(reveal.refund, 0, label)
				local item = Cosmetics.get(reveal.id)
				check.truthy(item ~= nil, `{label}: a real item`)
				check.equal(item.rarity, rarity, `{label}: the tier asked for`)
				check.truthy(
					Boxes.get(boxId) and table.find(Boxes.get(boxId).kinds, item.kind) ~= nil,
					`{label}: a kind this box holds`
				)
				check.equal(has(ownedBefore, reveal.id), false, `{label}: not owned before`)
				check.equal(#record.cosmetics, #ownedBefore + 1, `{label}: exactly one item granted`)
				check.truthy(has(record.cosmetics, reveal.id), `{label}: the granted item is the revealed one`)
				check.equal(record.boxes[boxId] or 0, held - 1, `{label}: one box spent`)
				local saved = (h.PlayerData.testStore() or h.store).data.player_1
				check.truthy(has(saved.cosmetics, reveal.id), `{label}: saved`)
				check.equal(saved.boxes[boxId] or 0, held - 1, `{label}: the spent box saved`)
				cases += 1
			end
		end
		check.truthy(cases >= #Boxes.ORDER, "every box gave at least one tier")
		noErrors(h)
	end)

	test("draining each box through the server: no duplicate while anything is left, then a refund", function()
		local h = Harness.new({ studio = true })
		local player, record = joined(h)
		local bind = h.ServerStorage:FindFirstChild("AcceptanceFixture")
		for _, boxId in Boxes.ORDER do
			local left = #Boxes.odds(boxId, SaveData.owned(record.cosmetics))
			check.truthy(left > 0, `{boxId} has something to give`)
			local got = {}
			for i = 1, left + 1 do
				bind:Invoke("grantBox", player.UserId, boxId)
				h.advance(COOLDOWN + 0.01)
				local from = #h.sent
				local coins = record.coins
				h.fire("OpenBox", player, boxId, `drain-{boxId}-{i}-xxxx`)
				h.advance(COOLDOWN + 0.01)
				local reveal = opened(h, player, from)[1]
				check.truthy(reveal ~= nil, `{boxId} open {i}: told`)
				if i <= left then
					check.equal(reveal.duplicate, false, `{boxId} open {i}: something new while {left - i + 1} remain`)
					check.equal(got[reveal.id], nil, `{boxId} open {i}: {reveal.id} given twice`)
					got[reveal.id] = true
					check.truthy(has(record.cosmetics, reveal.id))
				else
					-- Nothing left: used up for its refund, and no item
					check.equal(reveal.duplicate, true, `{boxId}: empty box refunded`)
					check.equal(record.coins, coins + Boxes.refund(boxId))
				end
			end
			check.equal(#Boxes.odds(boxId, SaveData.owned(record.cosmetics)), 0, `{boxId} fully drained`)
		end
		noErrors(h)
	end)
end
