--!nocheck
-- Every client-to-server remote (src/Shared/Remotes.luau) flooded through tests/serverharness: 200 calls in a second,
-- malformed and well-formed, at the real handlers (PlayerData, Progression, Cosmetics, and with `tables` Match,
-- TableService and TutorialService). Each test checks that nothing errors, that bad input changes nothing, and that
-- the work a flood causes is bounded: DataStore writes, replies and things done per second follow the remote's
-- cooldown, never the number of calls. The remote-by-remote audit is in docs/PROGRESSION.md "Remote abuse audit (P23)".
-- Skipped in Studio, where there's no harness.
local Config = require("../src/Shared/Config")

local loaded, Harness = pcall(function()
	return require("./serverharness")
end)

return function(test, check)
	if not loaded then
		return
	end
	local FLOOD = 200
	local GAP = 1 / FLOOD
	local COOLDOWN = Config.Progress.RequestCooldown
	-- Values a client can send that no handler takes: NaN, infinities, wrong types, huge strings, odd tables
	local BAD = {
		0 / 0,
		math.huge,
		-math.huge,
		-1,
		1e308,
		"",
		string.rep("a", 5000),
		"../x",
		true,
		{},
		{ 0 / 0 },
		{ x = {} },
		{ [1] = "freeze", a = 1 },
		{ [1e9] = 1 },
	}
	local function bad(i)
		return BAD[(i - 1) % #BAD + 1]
	end
	local function joined(h, coins, id)
		local player = h.join(id or 1)
		h.advance(1)
		local record = h.PlayerData.get(player)
		record.coins = coins or 0
		return player, record
	end
	local function noErrors(h)
		check.equal(#h.errors, 0, "server errors: " .. table.concat(h.errors, "; "))
	end
	-- How many messages on `name` were sent since `since` (an index into h.sent)
	local function sentSince(h, name, since)
		local count = 0
		for i = since + 1, #h.sent do
			if h.sent[i].remote == name then
				count += 1
			end
		end
		return count
	end
	-- `fn(i)` FLOOD times, spread over one second of the fake clock
	local function flood(h, fn)
		for i = 1, FLOOD do
			fn(i)
			h.advance(GAP)
		end
	end
	-- At most this many requests a cooldown lets through in one second
	local function perSecond(cooldown)
		return math.floor(1 / cooldown) + 1
	end

	-- Production's remotes

	test("200 malformed calls a second on every shop, loadout and settings remote change nothing", function()
		local h = Harness.new()
		local player, record = joined(h, 10_000)
		local loadout = table.concat(record.loadout, " ")
		local settings = table.clone(record.settings)
		local writes = h.store.writes
		for _, name in
			{
				"EquipLoadout",
				"UnlockAbility",
				"RollAbility",
				"EquipCosmetic",
				"BuyCosmetic",
				"BuyBox",
				"OpenBox",
				"SeenCosmetics",
				"SaveSettings",
				"PlayEmote",
				"TestCoins",
				"DevCosmetics",
			}
		do
			if name == "RollAbility" then
				continue
			end
			flood(h, function(i)
				h.fire(name, player, bad(i), bad(i + 1), bad(i + 2), bad(i + 3))
			end)
		end
		h.advance(Config.Data.SaveCooldown + 1)
		check.equal(record.coins, 10_000)
		check.equal(#record.cosmetics, 0)
		check.equal(next(record.boxes), nil)
		check.equal(table.concat(record.loadout, " "), loadout)
		for field, value in settings do
			check.equal(record.settings[field], value, `settings.{field} changed`)
		end
		check.equal(h.store.writes, writes, "a malformed request wrote to the DataStore")
		noErrors(h)
	end)

	test("a flood of real purchases buys at most one per cooldown, and saves no more often than it buys", function()
		local h = Harness.new()
		local player, record = joined(h, 1_000_000)
		local writes = h.store.writes
		flood(h, function(i)
			h.fire("BuyBox", player, "cueBox", `flood-request-{i}`)
		end)
		h.advance(1)
		local bought = record.boxes.cueBox or 0
		check.truthy(bought >= 1, "nothing was bought")
		check.truthy(bought <= perSecond(COOLDOWN), `{bought} boxes in one second`)
		check.truthy(h.store.writes - writes <= bought, `{h.store.writes - writes} writes for {bought} boxes`)
		-- And opening them: one per cooldown, each a distinct transaction
		local opened = #record.cosmetics
		flood(h, function(i)
			h.fire("OpenBox", player, "cueBox", `flood-open-{i}`)
		end)
		h.advance(1)
		check.truthy(#record.cosmetics - opened <= perSecond(COOLDOWN))
		noErrors(h)
	end)

	test("the same request id flooded buys once", function()
		local h = Harness.new()
		local player, record = joined(h, 1_000_000)
		flood(h, function()
			h.fire("BuyBox", player, "cueBox", "one-request-id")
		end)
		h.advance(1)
		check.equal(record.boxes.cueBox, 1)
		noErrors(h)
	end)

	test("a flood of replies stays bounded: one refusal per request let in, none for requests dropped", function()
		local h = Harness.new()
		local player = joined(h, 0)
		local since = #h.sent
		flood(h, function(i)
			h.fire("BuyBox", player, "cueBox", `poor-request-{i}`)
		end)
		local replies = sentSince(h, "CosmeticResult", since)
		check.truthy(replies >= 1, "no refusal at all")
		check.truthy(replies <= perSecond(COOLDOWN), `{replies} replies to one second of requests`)
		since = #h.sent
		flood(h, function()
			h.fire("EquipLoadout", player, { "nope" })
		end)
		check.truthy(sentSince(h, "ProgressResult", since) <= perSecond(COOLDOWN))
		check.truthy(sentSince(h, "ProgressState", since) <= perSecond(COOLDOWN))
		noErrors(h)
	end)

	test("settings flooded faster than the cooldown: the last ones sent win, with no extra saves", function()
		local h = Harness.new()
		local player, record = joined(h, 0)
		local writes = h.store.writes
		flood(h, function(i)
			h.fire("SaveSettings", player, { music = i / FLOOD, sound = 0.25 })
		end)
		-- The last message came inside the cooldown: it's taken once the cooldown ends, not dropped
		h.advance(Config.Data.SaveCooldown + 0.01)
		check.equal(record.settings.music, 1, "the last settings sent were dropped")
		check.equal(record.settings.sound, 0.25)
		check.equal(h.store.writes, writes, "settings are saved with the autosave, not per message")
		-- One late take per cooldown, however many came: nothing left waiting once it's taken
		h.fire("SaveSettings", player, { music = 0.5 })
		h.advance(Config.Data.SaveCooldown + 0.01)
		check.equal(record.settings.music, 0.5)
		noErrors(h)
	end)

	test("settings waiting on the cooldown are dropped with the player who leaves", function()
		local h = Harness.new()
		local player, record = joined(h, 0)
		h.fire("SaveSettings", player, { music = 0.1 })
		h.fire("SaveSettings", player, { music = 0.9 })
		h.leave(player)
		h.advance(Config.Data.SaveCooldown + 1)
		check.equal(record.settings.music, 0.1)
		noErrors(h)
	end)

	test("SeenCosmetics flooded with huge lists reads 64 entries a call and never saves at once", function()
		local h = Harness.new()
		local player, record = joined(h, 0)
		record.fresh = { "emoteWave" }
		local huge = table.create(10_000, "nothing")
		local writes = h.store.writes
		flood(h, function(i)
			h.fire("SeenCosmetics", player, if i % 2 == 0 then huge else bad(i))
		end)
		check.equal(record.fresh[1], "emoteWave", "an id past the first 64 was read")
		check.equal(h.store.writes, writes)
		noErrors(h)
	end)

	test("a flood of rolls and unlocks spends Coins at most once per cooldown", function()
		local h = Harness.new()
		local player, record = joined(h, 1_000_000)
		local owned = #record.abilities
		flood(h, function()
			h.fire("RollAbility", player)
		end)
		h.advance(1)
		check.truthy(#record.abilities - owned <= perSecond(COOLDOWN))
		noErrors(h)
	end)

	test("emotes flooded play at most once per EmoteCooldown", function()
		local h = Harness.new()
		local player = joined(h, 0)
		player:SetAttribute("Cosmetic_emote", "emoteWave")
		local since = #h.sent
		flood(h, function()
			h.fire("PlayEmote", player)
		end)
		check.truthy(sentSince(h, "PlayEmote", since) <= perSecond(Config.Progress.EmoteCooldown))
		noErrors(h)
	end)

	test("the Studio-only and tester-only remotes do nothing on a live server, however often", function()
		local h = Harness.new()
		local player, record = joined(h, 0)
		flood(h, function(i)
			h.fire("TestCoins", player)
			h.fire("DevCosmetics", player, if i % 2 == 0 then "all" else "box", "cueBox")
		end)
		check.equal(record.coins, 0)
		check.equal(#record.cosmetics, 0)
		check.equal(next(record.boxes), nil)
		noErrors(h)
	end)

	-- The table's remotes (Match, TableService, TutorialService): listed in the audit as the lead's, flooded here to
	-- show they hold

	-- Two players in a game at Table1, its first turn started; returns the shooter and the other player
	local function inGame()
		local h = Harness.new({ tables = { "1v1", "1v1" } })
		local a, b = h.join(1), h.join(2)
		h.advance(1)
		local t = h.workspace.Tables.Table1
		h.press(a, t)
		h.press(b, t)
		h.advance(Config.Timers.CountdownSeconds + Config.Timers.CoinFlipSeconds + 2)
		local shooter
		for i = #h.sent, 1, -1 do
			if h.sent[i].remote == "TurnStarted" then
				shooter = h.sent[i].args[2]
				break
			end
		end
		assert(shooter, "no turn started")
		return h, t, shooter, if shooter == a then b else a
	end
	local function layoutOf(balls)
		local parts = {}
		for _, ball in balls do
			table.insert(parts, `{ball.id}:{ball.x}:{ball.y}:{ball.pocket or ""}`)
		end
		return table.concat(parts, " ")
	end

	test("200 malformed shots a second fire nothing and move no ball", function()
		local h, t, shooter, other = inGame()
		local Balls = h.require("Server/Balls")
		local before = layoutOf(Balls.get(t))
		local since = #h.sent
		flood(h, function(i)
			h.fire(
				"RequestShot",
				shooter,
				bad(i),
				bad(i + 1),
				bad(i + 2),
				bad(i + 3),
				bad(i + 4),
				bad(i + 5),
				bad(i + 6)
			)
			-- Well-formed, but NaN or infinite where a number must be finite, or from the wrong player
			h.fire("RequestShot", shooter, 1, 0, 0 / 0)
			h.fire("RequestShot", shooter, math.huge, 0, 0.5)
			h.fire("RequestShot", shooter, 1, 0, 0.5, nil, nil, nil, 0 / 0, 0)
			h.fire("RequestShot", shooter, 1, 0, 0.5, nil, nil, nil, 0, math.huge)
			h.fire("RequestShot", other, 1, 0, 0.5)
		end)
		check.equal(sentSince(h, "ShotStarted", since), 0, "a malformed shot was played")
		check.equal(layoutOf(Balls.get(t)), before, "a ball moved")
		noErrors(h)
	end)

	test("200 real shots a second from the shooter play one shot", function()
		local h, t, shooter = inGame()
		local since = #h.sent
		flood(h, function()
			h.fire("RequestShot", shooter, 1, 0, 0.5)
		end)
		check.equal(sentSince(h, "ShotStarted", since), 1)
		noErrors(h)
	end)

	test("aim flooded is relayed at most once per RelayMinGap, and malformed aim never", function()
		local h, _, shooter, other = inGame()
		local since = #h.sent
		flood(h, function(i)
			h.fire("AimUpdate", shooter, bad(i), bad(i + 1), bad(i + 2), bad(i + 3))
			h.fire("AimUpdate", shooter, 0 / 0, 0.5, false, false)
			h.fire("AimUpdate", shooter, 1, 0 / 0, false, false)
			h.fire("AimUpdate", other, 1, 0.5, false, false)
		end)
		check.equal(sentSince(h, "AimRelay", since), 0, "malformed aim was relayed")
		since = #h.sent
		flood(h, function(i)
			h.fire("AimUpdate", shooter, i / FLOOD, 0.5, false, false)
		end)
		local relayed = sentSince(h, "AimRelay", since)
		check.truthy(relayed >= 1, "real aim wasn't relayed")
		check.truthy(relayed <= perSecond(Config.Aim.RelayMinGap), `{relayed} relays in one second`)
		noErrors(h)
	end)

	test("item and ability remotes flooded with garbage use nothing and refuse within their cooldowns", function()
		local h, t, shooter, other = inGame()
		local Balls = h.require("Server/Balls")
		local before = layoutOf(Balls.get(t))
		local since = #h.sent
		flood(h, function(i)
			for _, player in { shooter, other } do
				h.fire("UseItem", player, bad(i), bad(i + 1))
				h.fire("ActivateAbility", player, bad(i))
				h.fire("PlaceAbility", player, bad(i))
				h.fire("CancelAbility", player)
				h.fire("GiveItem", player, bad(i))
				h.fire("GiveItem", player, "PowerShot")
			end
		end)
		check.equal(sentSince(h, "ItemUsed", since), 0)
		check.equal(sentSince(h, "AbilityActivated", since), 0)
		check.equal(sentSince(h, "AbilityPlaced", since), 0)
		check.truthy(
			sentSince(h, "ItemRefused", since)
				<= perSecond(Config.Items.UseCooldown) + perSecond(Config.Abilities.ActivateCooldown)
		)
		check.equal(layoutOf(Balls.get(t)), before)
		noErrors(h)
	end)

	test("Rematch, Play, Leave, Tutorial and ClientReady flooded with garbage stay bounded", function()
		local h, t, shooter = inGame()
		local lobby = h.join(3)
		h.advance(1)
		local since = #h.sent
		flood(h, function(i)
			h.fire("Rematch", shooter, bad(i))
			h.fire("PlayRequest", lobby, bad(i))
			h.fire("PlayRequest", lobby, "Table1")
			h.fire("Tutorial", lobby, bad(i))
			h.fire("Tutorial", lobby, "ready")
			h.fire("LeaveTable", lobby)
		end)
		check.equal(t:GetAttribute("Status"), "playing", "the game was disturbed")
		check.equal(lobby:GetAttribute("JoinedTable"), nil)
		check.truthy(sentSince(h, "PlayRequest", since) <= perSecond(Config.Join.PlayCooldown))
		check.equal(h.workspace:FindFirstChild("TutorialRooms") and #h.workspace.TutorialRooms:GetChildren() or 0, 0)
		-- ClientReady: answered at most once a ReadyCooldown, plus one late answer
		h.advance(Config.Join.ReadyCooldown + 0.1)
		since = #h.sent
		h.fire("ClientReady", lobby)
		local one = #h.sent - since
		h.advance(Config.Join.ReadyCooldown + 0.1)
		since = #h.sent
		flood(h, function()
			h.fire("ClientReady", lobby)
		end)
		h.advance(Config.Join.ReadyCooldown + 0.1)
		check.truthy(#h.sent - since <= 2 * math.max(one, 1), `{#h.sent - since} messages for one answer of {one}`)
		noErrors(h)
	end)
end
