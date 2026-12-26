--!strict
-- Saving, the session lock and transactions against Server/TestStore, an in-memory DataStore that several "servers"
-- share: the same SaveData.claim, write and unlock that Server/PlayerData runs inside UpdateAsync, so nothing here
-- touches real records (docs/PROGRESSION.md: Testing saves).
local Config = require("../src/Shared/Config")
local SaveData = require("../src/Shared/SaveData")
local Ledger = require("../src/Shared/Progress/Ledger")
local TestStore = require("../src/Server/TestStore")

local NOW = 1_800_000_000
local KEY = "player_1"

-- What PlayerData's load does on one server: claim the record, or nil while another server holds it
local function load(store: TestStore.Store, job: string, now: number): SaveData.Record?
	local claimed = nil
	store:UpdateAsync(KEY, function(old)
		claimed = SaveData.claim(old, job, now)
		return claimed
	end)
	return claimed
end

-- What PlayerData's save does: false when another server took the record over
local function save(
	store: TestStore.Store,
	job: string,
	record: SaveData.Record,
	now: number,
	release: boolean?
): boolean
	local taken = false
	store:UpdateAsync(KEY, function(old)
		local written, wasTaken = SaveData.write(old, record, job, now, release)
		taken = wasTaken
		return written
	end)
	return not taken
end

return function(test, check)
	test("a new player's record is made, claimed and saved", function()
		local store = TestStore.new()
		local record = load(store, "server-a", NOW) :: SaveData.Record
		check.truthy(record ~= nil, "claimed")
		check.equal(store.data[KEY].lock.job, "server-a")
		check.truthy(#record.loadout > 0, "starters equipped")
		record.coins = 120
		check.truthy(save(store, "server-a", record, NOW + 60))
		check.equal(store.data[KEY].coins, 120)
		check.equal(store.data[KEY].lock.at, NOW + 60, "a save renews the lock")
	end)

	test("a second server waits while the lock is fresh, and takes over an expired one", function()
		local store = TestStore.new()
		load(store, "server-a", NOW)
		check.equal(load(store, "server-b", NOW + 10), nil, "held by a live server")
		check.equal(store.data[KEY].lock.job, "server-a", "the holder's lock is untouched")
		local taken = load(store, "server-b", NOW + Config.Data.LockSeconds)
		check.truthy(taken ~= nil, "a lock not renewed for LockSeconds belongs to a dead server")
		check.equal(store.data[KEY].lock.job, "server-b")
	end)

	test("leaving lets the record go at once", function()
		local store = TestStore.new()
		local record = load(store, "server-a", NOW) :: SaveData.Record
		check.truthy(save(store, "server-a", record, NOW + 5, true))
		check.equal(store.data[KEY].lock, nil)
		check.truthy(load(store, "server-b", NOW + 6) ~= nil, "the next server gets it straight away")
	end)

	test("a server whose record was taken over never writes its stale copy", function()
		local store = TestStore.new()
		local stale = load(store, "server-a", NOW) :: SaveData.Record
		local fresh = load(store, "server-b", NOW + Config.Data.LockSeconds) :: SaveData.Record
		fresh.coins = 300
		check.truthy(save(store, "server-b", fresh, NOW + Config.Data.LockSeconds + 1))
		stale.coins = 9999
		check.equal(save(store, "server-a", stale, NOW + Config.Data.LockSeconds + 2), false, "refused")
		check.equal(store.data[KEY].coins, 300, "the live server's Coins stand")
		check.equal(store.data[KEY].lock.job, "server-b")
	end)

	test("a failed save changes nothing, and the retry writes it", function()
		local store = TestStore.new()
		local record = load(store, "server-a", NOW) :: SaveData.Record
		record.coins = 50
		store.failNext = 1
		local ok = pcall(save, store, "server-a", record, NOW + 1)
		check.equal(ok, false, "the store's error reaches PlayerData's retry")
		check.equal(store.data[KEY].coins, 0, "nothing half-written")
		check.truthy(save(store, "server-a", record, NOW + 2))
		check.equal(store.data[KEY].coins, 50)
	end)

	test("a store that's down: the load fails and nothing is written", function()
		local store = TestStore.new()
		store.data[KEY] = { version = SaveData.VERSION, coins = 77 }
		store.down = true
		local ok = pcall(load, store, "server-a", NOW)
		check.equal(ok, false)
		check.equal(store.data[KEY].coins, 77, "the real record is kept for when the store is back")
		check.equal(store.writes, 0)
	end)

	test("an old version 1 record is migrated on load, its settings kept", function()
		local store = TestStore.new()
		store.data[KEY] = { version = 1, settings = { music = 0.3 } }
		local record = load(store, "server-a", NOW) :: SaveData.Record
		check.equal(record.version, SaveData.VERSION)
		check.equal(record.settings.music, 0.3)
		check.equal(store.data[KEY].version, SaveData.VERSION, "written back migrated")
	end)

	test("a purchase lost to a crash before its save costs nothing and gives nothing", function()
		local store = TestStore.new()
		local record = load(store, "server-a", NOW) :: SaveData.Record
		record.coins = 500
		save(store, "server-a", record, NOW + 1)
		check.truthy(Ledger.buyAbility(record, "blastBall", "tx-buy", NOW + 2))
		-- server-a dies here, before saving; another server takes over once the lock expires
		local after = load(store, "server-b", NOW + 1 + Config.Data.LockSeconds) :: SaveData.Record
		check.equal(after.coins, 500, "Coins as they were")
		check.truthy(not table.find(after.abilities, "blastBall"), "and no ability")
	end)

	test("a game's reward is paid once, even repeated across a save and a reload", function()
		local store = TestStore.new()
		local record = load(store, "server-a", NOW) :: SaveData.Record
		check.truthy(Ledger.pay(record, "game:abc", 35, "match", NOW))
		check.equal(Ledger.pay(record, "game:abc", 35, "match", NOW), false, "repeated on the same server")
		save(store, "server-a", record, NOW + 1, true)
		local again = load(store, "server-b", NOW + 2) :: SaveData.Record
		check.equal(again.coins, 35)
		check.equal(Ledger.pay(again, "game:abc", 35, "match", NOW + 2), false, "repeated after a reload")
		check.equal(again.coins, 35)
	end)

	test(
		"the optional repeat list and daily counters: hop with the record, expire, and survive a server that doesn't write them",
		function()
			local Rewards = require("../src/Shared/Progress/Rewards")
			local c = Config.Progress.Coins
			local store = TestStore.new()
			-- Server A, saving them (PersistRepeats on): two games against player 2 and an early-forfeit payout
			local a = load(store, "server-a", NOW) :: SaveData.Record
			check.equal(a.recent, nil, "a new record has no list until one is saved")
			a.recent = {}
			Rewards.repeats(a.recent, { 2 }, NOW, c.RepeatWindowSeconds, c.RecentKept)
			Rewards.repeats(a.recent, { 2 }, NOW + 300, c.RepeatWindowSeconds, c.RecentKept)
			Ledger.noteGame(a, 40, true, NOW + 300)
			save(store, "server-a", a, NOW + 301, true)
			-- Server B (hopped to): the list and today's count came along
			local b = load(store, "server-b", NOW + 400) :: SaveData.Record
			check.equal(Rewards.repeats(b.recent :: any, { 2 }, NOW + 400, c.RepeatWindowSeconds, c.RecentKept), 2)
			check.equal(Ledger.abandonedToday(b, NOW + 400), 1)
			check.equal(Ledger.xpToday(b, NOW + 400), 40)
			-- A server with the flag off never touches them, so saving there keeps them as they were (a rollback too)
			local before = #(b.recent :: any)
			save(store, "server-b", b, NOW + 401, true)
			local off = load(store, "server-c", NOW + 500) :: SaveData.Record
			Ledger.pay(off, "game:x", 10, "match", NOW + 500)
			save(store, "server-c", off, NOW + 501, true)
			local back = load(store, "server-d", NOW + 600) :: SaveData.Record
			check.equal(#(back.recent :: any), before, "the list survived")
			check.equal(Ledger.abandonedToday(back, NOW + 600), 1, "a payment the same day keeps the count")
			-- Entries past the repeat window drop out the next time the list is used, and the next UTC day starts at 0
			local later = NOW + 600 + c.RepeatWindowSeconds + 1
			check.equal(Rewards.repeats(back.recent :: any, { 2 }, later, c.RepeatWindowSeconds, c.RecentKept), 0)
			check.equal(#(back.recent :: any), 1, "only the new game left")
			check.equal(Ledger.abandonedToday(back, NOW + 86400 * 2), 0)
			-- Never more than RecentKept, however long a player plays
			for i = 1, c.RecentKept * 3 do
				Rewards.repeats(back.recent :: any, { 100 + i }, later + i, c.RepeatWindowSeconds, c.RecentKept)
			end
			check.equal(#(back.recent :: any), c.RecentKept)
		end
	)

	test("a player who leaves mid-load has the claim taken back", function()
		local store = TestStore.new()
		load(store, "server-a", NOW)
		store:UpdateAsync(KEY, function(old)
			return SaveData.unlock(old, "server-a")
		end)
		check.equal(store.data[KEY].lock, nil)
		check.equal(SaveData.unlock(store.data[KEY], "server-b"), nil, "another server's lock is never touched")
	end)

	test("an opened box's item survives a reload, and the same request can't open another", function()
		local store = TestStore.new()
		local record = load(store, "server-a", NOW) :: SaveData.Record
		Ledger.giveBox(record, "cueBox", "earned:g1", NOW)
		local opened = Ledger.openBox(record, "cueBox", 0.3, "open:1:r1", NOW) :: Ledger.Opened
		save(store, "server-a", record, NOW + 1, true)
		local again = load(store, "server-b", NOW + 2) :: SaveData.Record
		check.truthy(table.find(again.cosmetics, opened.id :: string) ~= nil, "kept")
		check.equal(again.boxes.cueBox, nil, "used up")
		check.equal(select(2, Ledger.openBox(again, "cueBox", 0.3, "open:1:r1", NOW + 2)), "Already done")
	end)

	test("values in the store are copies: changing a loaded record doesn't change the store", function()
		local store = TestStore.new()
		local record = load(store, "server-a", NOW) :: SaveData.Record
		record.coins = 1000
		check.equal(store.data[KEY].coins, 0)
	end)
end
