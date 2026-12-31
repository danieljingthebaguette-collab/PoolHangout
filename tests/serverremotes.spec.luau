--!nocheck
-- The real server handlers for saving, Coins, abilities and cosmetics (Server/PlayerData, Progression, Cosmetics),
-- run through tests/serverharness: what a client can send, how often, and what's saved. In Studio (tools/StudioTests.sh)
-- there's no harness, so these are skipped there.
local Config = require("../src/Shared/Config")

local loaded, Harness = pcall(function()
	return require("./serverharness")
end)

return function(test, check)
	if not loaded then
		return
	end
	local COOLDOWN = Config.Progress.RequestCooldown

	-- A player in, with their record loaded and `coins`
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

	-- The fixes of the 2026-12-30 security pass, each failing without it

	test("changing the loadout over and over doesn't write to the DataStore each time", function()
		local h = Harness.new()
		local player, record = joined(h)
		local one, two = { record.abilities[1] }, { record.abilities[2] }
		local before = h.store.writes
		for i = 1, 20 do
			h.fire("EquipLoadout", player, if i % 2 == 0 then one else two)
			h.advance(COOLDOWN + 0.01)
		end
		check.equal(record.loadout[1], one[1], "the last one took")
		check.truthy(h.store.writes - before <= 1, `{h.store.writes - before} writes for 20 equips`)
		h.leave(player)
		h.advance(1)
		check.equal(h.store.data.player_1.loadout[1], one[1], "and it's saved when they leave")
		clean(h)
	end)

	test("a returning player whose record can't be loaded isn't sent through the tutorial", function()
		local h = Harness.new()
		h.store.down = true
		local player = h.join(1)
		h.advance(60)
		local record, saving = h.PlayerData.get(player)
		check.truthy(record ~= nil and not saving, "they play without saving")
		check.equal(h.Progression.tutorialCourse(player), nil)
		check.equal(h.Progression.needsTutorial(player), false)
		-- A real new player still gets it
		h.store.down = false
		local new = h.join(2)
		h.advance(1)
		check.equal(h.Progression.tutorialCourse(new), "pool")
		clean(h)
	end)

	test("leaving and rejoining the same server at once loads what the last session saved", function()
		local h = Harness.new()
		local player, record = joined(h)
		record.coins = 75
		h.PlayerData.changed(player)
		-- The leaving save fails once, so it's still under way when they come back
		h.store.failNext = 1
		h.leave(player)
		h.advance(0.5)
		local again = h.join(1)
		h.advance(10)
		local now, saving = h.PlayerData.get(again)
		check.equal(now.coins, 75)
		check.truthy(saving, "and it saves")
		check.equal(h.store.data.player_1.lock.job, "job", "the old session's release didn't take the new lock off")
		clean(h)
	end)

	test("a server that closes while a player is loading lets their record go", function()
		local h = Harness.new({ latency = 1 })
		h.join(1)
		h.advance(0.5)
		h.shutDown()
		h.advance(10)
		check.truthy(h.closed, "the server finished closing")
		check.equal(h.store.data.player_1.lock, nil, "a lock left behind costs their next session its saving")
		clean(h)
	end)

	-- What was right already, held in place

	test("nonsense from a client changes nothing and never errors", function()
		local h = Harness.new()
		local player, record = joined(h, 10_000)
		local bad = {
			0 / 0, math.huge, -1, "", "x", string.rep("a", 5000), true, {}, { 1, 2 }, { x = {} }, { [1] = "freeze", a = 1 },
		}
		local remotes = {
			"EquipLoadout", "UnlockAbility", "RollAbility", "EquipCosmetic", "BuyCosmetic", "BuyBox", "OpenBox",
			"SeenCosmetics", "SaveSettings", "PlayEmote", "TestCoins", "DevCosmetics",
		}
		for _, name in remotes do
			if name ~= "RollAbility" then
				h.fire(name, player)
				h.advance(COOLDOWN + 0.01)
				for _, value in bad do
					h.fire(name, player, value, value, value)
					h.advance(COOLDOWN + 0.01)
				end
			end
		end
		check.equal(record.coins, 10_000)
		check.equal(#record.cosmetics, 0)
		check.equal(next(record.boxes), nil)
		check.truthy(#record.loadout > 0)
		clean(h)
	end)

	test("requests closer together than the cooldown are ignored, each player on their own", function()
		local h = Harness.new()
		local player, record = joined(h, 10_000)
		local other, theirs = joined(h, 10_000, 2)
		for i = 1, 10 do
			h.fire("BuyBox", player, "cueBox", `request-{i}-aaaa`)
		end
		h.fire("BuyBox", other, "cueBox", "request-1-aaaa")
		check.equal(record.boxes.cueBox, 1)
		check.equal(theirs.boxes.cueBox, 1, "the same request id from someone else is its own request")
		clean(h)
	end)

	test("a repeated request id buys or opens nothing twice", function()
		local h = Harness.new()
		local player, record = joined(h, 1000)
		for _ = 1, 3 do
			h.fire("BuyBox", player, "cueBox", "same-request")
			h.advance(COOLDOWN + 0.01)
		end
		check.equal(record.boxes.cueBox, 1)
		check.equal(record.coins, 800)
		h.fire("BuyBox", player, "cueBox", "other-request")
		h.advance(COOLDOWN + 0.01)
		for _ = 1, 3 do
			h.fire("OpenBox", player, "cueBox", "same-opening")
			h.advance(COOLDOWN + 0.01)
		end
		check.equal(record.boxes.cueBox, 1, "one opened, one left")
		check.equal(#record.cosmetics, 1)
		check.equal(h.store.data.player_1.boxes.cueBox, 1, "and saved before any opening plays")
		clean(h)
	end)

	test("a loadout can't change during a game, and the game reads a copy", function()
		local h = Harness.new()
		local player, record = joined(h)
		local before = table.concat(record.loadout, " ")
		h.inGame[player] = true
		h.fire("EquipLoadout", player, { record.abilities[1] })
		check.equal(table.concat(record.loadout, " "), before)
		table.clear(h.loadoutOf(player))
		check.equal(table.concat(record.loadout, " "), before)
		clean(h)
	end)

	test("the test requests do nothing in a published server", function()
		local h = Harness.new()
		local player, record = joined(h)
		h.fire("TestCoins", player)
		h.fire("DevCosmetics", player, "all")
		h.fire("DevCosmetics", player, "box", "cueBox")
		check.equal(record.coins, 0)
		check.equal(#record.cosmetics, 0)
		check.equal(next(record.boxes), nil)
		clean(h)
	end)

	test("a player barred from paid random items can't roll", function()
		local h = Harness.new({ policy = { ArePaidRandomItemsRestricted = true } })
		local player, record = joined(h, 1000)
		h.fire("RollAbility", player)
		check.equal(record.coins, 1000)
		clean(h)
	end)
end
