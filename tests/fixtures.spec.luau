--!strict
-- Server/Fixtures, the Studio-only acceptance fixtures (docs/PROGRESSION.md "Acceptance fixtures"): nothing runs
-- without both guards (Studio and the in-memory test store), no Remote reaches them, and each action changes a test
-- record through the real Ledger and Progress paths.
local fs = require("@lune/fs")
local Boxes = require("../src/Shared/Progress/Boxes")
local Config = require("../src/Shared/Config")
local Cosmetics = require("../src/Shared/Progress/Cosmetics")
local Levels = require("../src/Shared/Progress/Levels")
local SaveData = require("../src/Shared/SaveData")

local function Harness()
	return require("./serverharness")
end

return function(test, check)
	local function joined(h)
		local player = h.join(1)
		h.advance(1)
		return player, h.PlayerData.get(player)
	end
	local function fixture(h)
		return h.ServerStorage:FindFirstChild("AcceptanceFixture")
	end
	local function clean(h)
		check.equal(#h.errors, 0, "server errors: " .. table.concat(h.errors, "; "))
	end

	test("outside Studio: no BindableFunction, every call refused, the box hook can't be set", function()
		local h = Harness().new()
		local _, record = joined(h)
		check.equal(fixture(h), nil, "nothing in ServerStorage")
		local Fixtures = h.require("Server/Fixtures")
		check.equal(Fixtures.enabled(), false)
		check.equal(Fixtures.start({ refresh = function() end, setStudioPick = h.Cosmetics.setStudioPick }), false)
		local coins = record.coins
		check.truthy(Fixtures.handle("coins", 1, 500):find("off") ~= nil)
		check.equal(record.coins, coins, "nothing changed")
		check.equal(
			h.Cosmetics.setStudioPick(function()
				return 0
			end),
			false,
			"the opening's pick stays the real random number"
		)
		clean(h)
	end)

	test("in Studio without the test store: still off", function()
		local old = Config.Debug.TestStore
		Config.Debug.TestStore = false
		local ok, err = pcall(function()
			local h = Harness().new({ studio = true })
			check.equal(fixture(h), nil)
			check.equal(h.require("Server/Fixtures").enabled(), false)
		end)
		Config.Debug.TestStore = old
		if not ok then
			error(err, 0)
		end
	end)

	test("in Studio with the test store: each action, through the ledger", function()
		local h = Harness().new({ studio = true })
		local player, record = joined(h)
		local bind = fixture(h)
		check.truthy(bind ~= nil, "ServerStorage.AcceptanceFixture")
		local function call(action, value)
			return bind:Invoke(action, player.UserId, value)
		end

		local coins = record.coins
		check.truthy(call("coins", 500):find("now") ~= nil)
		check.equal(record.coins, coins + 500)
		check.equal(record.ledger[#record.ledger].kind, "fixture", "paid through the ledger")
		check.truthy(call("coins", -5):find("give a number") ~= nil, "a negative amount is refused")

		call("xpToNextLevel", 3)
		local level, into, need = Levels.of(record.xp)
		check.equal(need - into, 3, "3 XP short of the next level")
		check.equal(level, 1)

		call("achievementNear", "regular")
		check.equal(record.stats.realGames, 9, "one game short of Regular's 10")
		check.truthy(call("achievementNear", "nope"):find("unknown") ~= nil)
		call("achievementNear", "level5")
		local nearLevel, nearInto, nearNeed = Levels.of(record.xp)
		check.equal(nearLevel, 4)
		check.equal(nearNeed - nearInto, 1, "one XP short of level 5")

		check.truthy(call("grantBox", "cueBox"):find("now 1") ~= nil)
		check.equal(record.boxes.cueBox, 1)
		check.truthy(call("grantBox", "nope"):find("unknown") ~= nil)

		local cue: string? = nil
		for _, cosmetic in Cosmetics.ofKind("cue") do
			if cosmetic.live and cosmetic.source ~= "default" then
				cue = cosmetic.id
				break
			end
		end
		local coinsBefore = record.coins
		check.truthy(call("grantCosmetic", cue):find("owned") ~= nil)
		check.truthy(table.find(record.cosmetics, cue) ~= nil)
		check.truthy(table.find(record.fresh, cue) ~= nil, "marked new like any item got")
		check.equal(record.coins, coinsBefore, "free")
		check.truthy(call("grantCosmetic", cue):find("Already owned") ~= nil)

		local ability: string? = nil
		local Unlock = require("../src/Shared/Progress/Unlock")
		local Abilities = require("../src/Shared/Progress/Abilities")
		for _, entry in Abilities.LIST do
			if Unlock.price(entry.id) and not table.find(record.abilities, entry.id) then
				ability = entry.id
				break
			end
		end
		if ability then
			coinsBefore = record.coins
			check.truthy(call("grantAbility", ability):find("owned") ~= nil)
			check.truthy(table.find(record.abilities, ability) ~= nil)
			check.equal(record.coins, coinsBefore, "the fixture pays its own price")
		end
		check.truthy(call("grantAbility", "nope"):find("not a live") ~= nil)

		record.tutorial.done, record.tutorial.abilities = true, true
		call("resetTutorial")
		check.equal(record.tutorial.done, false)
		check.equal(record.tutorial.abilities, false)

		check.truthy(call("dance"):find("unknown action") ~= nil)
		check.truthy(bind:Invoke("coins", 999, 10):find("no loaded player") ~= nil)
		clean(h)
	end)

	test("nextBoxRarity: the next opening lands on that tier once, then the real odds again", function()
		local h = Harness().new({ studio = true })
		local player, record = joined(h)
		local bind = fixture(h)
		for _, box in Boxes.LIST do
			local present: { [string]: boolean } = {}
			for _, entry in Boxes.odds(box.id, SaveData.owned(record.cosmetics)) do
				present[(Cosmetics.get(entry.id) :: any).rarity] = true
			end
			for rarity in present do
				bind:Invoke("grantBox", player.UserId, box.id)
				check.truthy(bind:Invoke("nextBoxRarity", player.UserId, rarity):find(rarity) ~= nil)
				local before = #record.cosmetics
				h.fire("OpenBox", player, box.id, `fixture-open-{box.id}-{rarity}`)
				h.advance(1)
				check.equal(#record.cosmetics, before + 1, `{box.id} {rarity}: opened`)
				local got = Cosmetics.get(record.cosmetics[#record.cosmetics]) :: any
				check.equal(got.rarity, rarity, `{box.id}: forced to {rarity}`)
			end
		end
		-- Used once: the armed tier is gone, so pickFor's r is what the real odds give. The pick it would force
		-- lands on that tier by Boxes.pick's own rule
		local owned = SaveData.owned(record.cosmetics)
		for _, box in Boxes.LIST do
			local Fixtures = h.require("Server/Fixtures")
			for _, rarity in { "Common", "Uncommon", "Rare", "Epic" } do
				local r = Fixtures.pickFor(box.id, owned, rarity)
				if r then
					local id = Boxes.pick(box.id, owned, r) :: string
					check.equal((Cosmetics.get(id) :: any).rarity, rarity)
				end
			end
		end
		check.truthy(bind:Invoke("nextBoxRarity", player.UserId, "Mythic"):find("one of") ~= nil)
		clean(h)
	end)

	test("source check: both guards before anything acts, no Remote, one caller", function()
		local source = fs.readFile("src/Server/Fixtures.luau")
		check.equal(source:find("Remotes", 1, true), nil, "Fixtures uses no Remote")
		check.truthy(
			source:find("return RunService:IsStudio() and PlayerData.testStore() ~= nil", 1, true) ~= nil,
			"enabled() is both guards"
		)
		-- Every entry point starts with the guard: handle, start and the box pick
		for _, header in
			{
				"function Fixtures.handle(action: unknown, userId: unknown, value: unknown): string\n\tif not Fixtures.enabled() then",
				"function Fixtures.start(given: Hooks): boolean\n\tif not Fixtures.enabled() then",
				"local function studioPick(player: Player, boxId: string, record: SaveData.Record): number?\n\tif not Fixtures.enabled() then",
			}
		do
			check.truthy(source:gsub("\r\n", "\n"):find(header, 1, true) ~= nil, header:match("^[^\n]+"))
		end
		-- The actions table is only ever read inside handle
		local reads = 0
		for _ in source:gmatch("actions%[") do
			reads += 1
		end
		check.equal(reads, 1, "actions looked up in one place (handle)")
		-- PlayerData.testStore is itself Studio-only
		local data = fs.readFile("src/Server/PlayerData.luau")
		check.truthy(
			data:find("RunService:IsStudio() and Config.Debug.TestStore and store", 1, true) ~= nil,
			"testStore() needs Studio and Config.Debug.TestStore"
		)
		-- Only Server/Cosmetics starts it, and the box hook is set only through the guarded setter
		for _, path in { "src/Server", "src/Shared", "src/Client" } do
			for _, name in fs.readDir(path) do
				-- BuildInfo is the build's script manifest (tools/Stamp.sh): it lists every script's name, it calls none
				if name:sub(-5) == ".luau" and name ~= "Fixtures.luau" and name ~= "BuildInfo.luau" then
					local text = fs.readFile(path .. "/" .. name)
					if text:find("Fixtures", 1, true) then
						check.equal(path .. "/" .. name, "src/Server/Cosmetics.luau", "the only module naming Fixtures")
					end
				end
			end
		end
		local cosmetics = fs.readFile("src/Server/Cosmetics.luau"):gsub("\r\n", "\n")
		local sets = 0
		for _ in cosmetics:gmatch("studioPick = ") do
			sets += 1
		end
		check.equal(sets, 1, "studioPick assigned once, in setStudioPick")
		check.truthy(
			cosmetics:find(
				"function CosmeticService.setStudioPick(pick: (Player, string, SaveData.Record) -> number?): boolean\n\tif not (RunService:IsStudio() and PlayerData.testStore()) then",
				1,
				true
			) ~= nil,
			"setStudioPick has both guards"
		)
		check.truthy(cosmetics:find("if pick and RunService:IsStudio() then", 1, true) ~= nil, "open checks Studio too")
	end)
end
