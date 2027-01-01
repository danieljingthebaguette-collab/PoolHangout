--!nocheck
-- The production flag set (tools/RCProd.sh: Config.Debug.PhysicsTestLive off) on a published server: a normal player,
-- and even the place's owner, can reach none of the test tools. Run on tests/serverharness with Studio off, so every
-- RunService:IsStudio() gate answers as a live server does. Each test flips PhysicsTestLive here and puts it back.
-- Covers: the test panel and its remotes (PhysicsTestAccess), Give, the development abilities, TestCoins,
-- DevCosmetics, the AcceptanceFixture, the TestStore and Coach outside the tutorial. TestInput and LightClients are
-- client-only Studio gates, checked in tests/testinput.spec and tests/release.spec. Skipped in Studio (no harness).
local Config = require("../src/Shared/Config")

local loaded, Harness = pcall(function()
	return require("./serverharness")
end)

return function(test, check)
	if not loaded then
		return
	end
	-- Runs `body` with PhysicsTestLive off, then puts it back even if a check fails
	local function production(body: () -> ())
		local old = Config.Debug.PhysicsTestLive
		Config.Debug.PhysicsTestLive = false
		local ok, err = pcall(body)
		Config.Debug.PhysicsTestLive = old
		if not ok then
			error(err, 0)
		end
	end
	local function noErrors(h)
		check.equal(#h.errors, 0, "server errors: " .. table.concat(h.errors, "; "))
	end
	local function sentCount(h, name)
		local count = 0
		for _, message in h.sent do
			if message.remote == name then
				count += 1
			end
		end
		return count
	end

	test("nobody is a tester on a live server with PhysicsTestLive off", function()
		production(function()
			local h = Harness.new()
			local player = h.join(1)
			h.advance(1)
			check.equal(h.require("Shared/PhysicsTestAccess").canTest(player), false)
			noErrors(h)
		end)
	end)

	test("TestCoins, DevCosmetics, the AcceptanceFixture and the TestStore are out of reach", function()
		production(function()
			local h = Harness.new()
			local player = h.join(1)
			h.advance(1)
			local record = h.PlayerData.get(player)
			h.fire("TestCoins", player)
			h.advance(1)
			for _, action in { "all", "box", "reset", "day", "failSaves", "storeDown" } do
				h.fire("DevCosmetics", player, action, if action == "box" then "cueBox" else 1)
				h.advance(1)
			end
			check.equal(record.coins, 0, "TestCoins paid")
			check.equal(#record.cosmetics, 0, "DevCosmetics gave cosmetics")
			check.equal(next(record.boxes), nil, "DevCosmetics gave a box")
			check.equal(h.ServerStorage:FindFirstChild("AcceptanceFixture"), nil, "the fixture exists")
			check.equal(h.PlayerData.testStore(), nil, "the test store is reachable")
			noErrors(h)
		end)
	end)

	test("Coach never takes a seat outside the tutorial; in Studio it does (the check would catch it)", function()
		production(function()
			local h = Harness.new({ tables = { "1v1" } })
			local a = h.join(1)
			h.advance(1)
			local t = h.workspace.Tables.Table1
			h.press(a, t)
			h.advance(2)
			check.equal(t:GetAttribute("Status") ~= "starting" and t:GetAttribute("Status") ~= "playing", true)
			check.equal(t:FindFirstChild("Coach", true), nil, "Coach sat down")
			noErrors(h)
		end)
		local studio = Harness.new({ tables = { "1v1" }, studio = true })
		local a = studio.join(1)
		studio.advance(1)
		local t = studio.workspace.Tables.Table1
		studio.press(a, t)
		studio.advance(2)
		check.truthy(
			t:GetAttribute("Status") == "starting" or t:GetAttribute("Status") == "playing",
			"the control failed"
		)
	end)

	test("Give and the development abilities do nothing in a real game", function()
		production(function()
			local h = Harness.new({ tables = { "1v1" } })
			local a, b = h.join(1), h.join(2)
			h.advance(1)
			local t = h.workspace.Tables.Table1
			h.press(a, t)
			h.press(b, t)
			h.advance(Config.Timers.CountdownSeconds + Config.Timers.CoinFlipSeconds + 2)
			local before = sentCount(h, "ItemsChanged")
			for _, player in { a, b } do
				for _, item in Config.Items.List do
					h.fire("GiveItem", player, item)
				end
				for _, item in Config.Abilities.Dev do
					h.fire("GiveItem", player, item)
				end
			end
			check.equal(sentCount(h, "ItemsChanged"), before, "Give changed someone's items")
			for _, player in { a, b } do
				for slot = 1, 2 do
					h.fire("ActivateAbility", player, slot)
					h.advance(Config.Abilities.ActivateCooldown + 0.01)
				end
			end
			check.equal(sentCount(h, "AbilityActivated"), 0, "a development ability activated")
			noErrors(h)
		end)
	end)
end
