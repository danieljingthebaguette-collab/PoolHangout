--!nocheck
-- What a finished game pays and what's saved, through the real Server/Progression, Cosmetics and PlayerData
-- (tests/serverharness, on the in-memory test store), plus the box and daily shop rules across every case. Skipped in
-- Studio, where there's no harness.
local Boxes = require("../src/Shared/Progress/Boxes")
local Config = require("../src/Shared/Config")
local Cosmetics = require("../src/Shared/Progress/Cosmetics")
local DailyShop = require("../src/Shared/Progress/DailyShop")
local Ledger = require("../src/Shared/Progress/Ledger")
local SaveData = require("../src/Shared/SaveData")

local loaded, Harness = pcall(function()
	return require("./serverharness")
end)

local c = Config.Progress.Coins
local NOW = 1_800_000_000
local DAY = 86400

-- Runs `fn` with some Config values changed, and always puts them back
local function withConfig(changes, fn)
	local saved = {}
	for i, change in changes do
		saved[i] = change[1][change[2]]
		change[1][change[2]] = change[3]
	end
	local ok, problem = pcall(fn)
	for i, change in changes do
		change[1][change[2]] = saved[i]
	end
	if not ok then
		error(problem, 0)
	end
end

return function(test, check)
	test("a box never gives an owned item, from the first to the last, whatever the roll", function()
		for _, box in Boxes.LIST do
			for _, r in { 0, 0.37, 0.5, 0.93, 1 - 2 ^ -53 } do
				local record = SaveData.new()
				local total = #Boxes.odds(box.id, {})
				for i = 1, total do
					record.boxes[box.id] = 1
					local opened = Ledger.openBox(record, box.id, r, `open:{i}`, NOW)
					check.equal(opened.duplicate, false, `{box.id} item {i} at {r}`)
				end
				check.equal(#record.cosmetics, total)
				local seen = {}
				for _, id in record.cosmetics do
					check.truthy(not seen[id], `{id} given twice`)
					seen[id] = true
				end
				check.equal(record.coins, 0, "no refund while there was something to give")
			end
		end
	end)

	test("the daily shop changes at midnight UTC and at no other second", function()
		local day = DailyShop.day(NOW)
		local midnight = DailyShop.endsAt(day)
		check.equal(midnight % DAY, 0)
		check.equal(DailyShop.day(midnight - 1), day)
		check.equal(DailyShop.day(midnight), day + 1)
		-- Two years of days: a full set of different items for sale each day, the same worked out twice
		for d = day, day + 730 do
			local offers, again, seen = DailyShop.offers(d), DailyShop.offers(d), {}
			check.equal(#offers, Config.Progress.Cosmetics.DailyCount)
			for i, offer in offers do
				check.equal(offer.id, again[i].id)
				check.truthy(not seen[offer.id], `day {d} offers {offer.id} twice`)
				seen[offer.id] = true
				check.equal(Cosmetics.get(offer.id).source, "shop")
			end
		end
	end)

	test("the ledger remembers a payment through as many later ones as it keeps", function()
		local record = SaveData.new()
		Ledger.pay(record, "game:first", 10, "match", NOW)
		for i = 1, Config.Progress.Ledger - 1 do
			Ledger.pay(record, `game:{i}`, 1, "match", NOW)
		end
		check.equal(Ledger.pay(record, "game:first", 10, "match", NOW), false)
		check.equal(record.coins, 10 + Config.Progress.Ledger - 1)
	end)

	if not loaded then
		return
	end

	local games = 0
	-- Players 1 and 2 finish a 1v1: `change` edits the result before it's paid
	local function finish(h, a, b, change)
		games += 1
		local result = {
			id = `g{games}`,
			seconds = 300,
			winner = "A",
			bot = false,
			seats = {
				{ player = a, side = "A", shots = 10, sunk = 7, present = true, used = {} },
				{ player = b, side = "B", shots = 10, sunk = 2, present = true, used = {} },
			},
		}
		if change then
			change(result)
		end
		h.finished(result)
		h.advance(1)
		return result
	end
	local function pair(h)
		local a, b = h.join(1), h.join(2)
		h.advance(1)
		return a, b, (h.PlayerData.get(a)), (h.PlayerData.get(b))
	end
	local function clean(h)
		check.equal(#h.errors, 0, "server errors: " .. table.concat(h.errors, "; "))
	end
	-- What the end screen was last told this player earned
	local function told(h, player)
		for i = #h.sent, 1, -1 do
			if h.sent[i].remote == "CoinsEarned" and h.sent[i].player == player then
				return h.sent[i].args[1]
			end
		end
		return nil
	end

	do
		test("a game pays each side once, saves it, and tells the screen what it paid", function()
			withConfig({ { Config.Progress.Achievements, "Enabled", false } }, function()
				local h = Harness.new()
				local a, b, winner, loser = pair(h)
				local result = finish(h, a, b)
				local won = c.Complete + 7 * c.PerPot + c.Win
				local lost = c.Complete + 2 * c.PerPot
				check.equal(winner.coins, won)
				check.equal(loser.coins, lost)
				check.equal(told(h, a), won)
				check.equal(h.store.data.player_1.coins, won, "saved at once")
				-- The same game reported again pays no more Coins
				h.finished(result)
				h.advance(1)
				check.equal(winner.coins, won)
				check.equal(winner.stats.paidGames, 1)
				clean(h)
			end)
		end)

		test("the same game reported twice counts once: XP, games, achievements and mastery too", function()
			-- P15: the ledger stopped a second payment of Coins, but XP, the stats and mastery were added again
			local h = Harness.new()
			local a, b, winner = pair(h)
			local result = finish(h, a, b, function(r)
				r.seats[1].used = { powerShot = 2 }
			end)
			local xp, games, real, coins = winner.xp, winner.stats.games, winner.stats.realGames, winner.coins
			check.truthy(xp > 0)
			h.finished(result)
			h.advance(1)
			check.equal(winner.xp, xp)
			check.equal(winner.stats.games, games)
			check.equal(winner.stats.realGames, real)
			check.equal(winner.mastery.powerShot, 2)
			check.equal(winner.coins, coins)
			clean(h)
		end)

		test("a game the ledger already paid gives nothing more, and the end screen is told 0", function()
			-- P19: the ledger refusing "game:<id>" (the payment already in the record, past the settled-once table)
			-- used to still send the reward's Coins, and add XP, stats and achievements again
			local h = Harness.new()
			local a, b, winner = pair(h)
			local seeded = "seeded-game"
			check.truthy(Ledger.pay(winner, "game:" .. seeded, 1, "match", os.time()), "the ledger seeded")
			local coins, xp, games, paidGames = winner.coins, winner.xp, winner.stats.games, winner.stats.paidGames
			local sentBefore = #h.sent
			finish(h, a, b, function(r)
				r.id = seeded
			end)
			check.equal(winner.coins, coins, "no second payment")
			check.equal(winner.xp, xp, "no XP")
			check.equal(winner.stats.games, games, "no game counted")
			check.equal(winner.stats.paidGames, paidGames, "no paid game, so no box")
			check.equal(next(winner.boxes), nil)
			local told = nil
			for i = sentBefore + 1, #h.sent do
				local message = h.sent[i]
				if message.remote == "CoinsEarned" and message.player == a then
					told = message.args
				end
			end
			check.truthy(told ~= nil, "the winner is still told")
			check.equal(told[1], 0, "0 Coins")
			check.equal(told[3], 0, "0 XP")
			check.equal(told[4], nil, "no rewards summary")
			-- The loser's own payment is untouched
			check.truthy((h.PlayerData.get(b) :: any).coins > 0)
			clean(h)
		end)

		test("early-forfeit shares don't count toward free boxes: only real games do", function()
			-- P15: GAME_SPEC gives a free box "every few real games"; an arranged quick forfeit (half Coins) counted
			-- as a paid game, so hopping servers earned boxes about five times faster than playing
			withConfig({ { c, "AbandonDaily", 100 } }, function()
				local h = Harness.new()
				local a, b, stayer = pair(h)
				for _ = 1, Config.Progress.Boxes.GamesPerBox do
					finish(h, a, b, function(r)
						r.seconds = c.ForfeitMinSeconds - 30
						r.seats[2].present = false
					end)
				end
				check.truthy(stayer.coins > 0, "each still pays the stayer their share")
				check.equal(stayer.stats.paidGames, 0)
				check.equal(next(stayer.boxes), nil, "no free box")
				clean(h)
			end)
		end)

		test("a payment whose save fails is kept, and the next autosave writes it", function()
			local h = Harness.new()
			local a, b, winner = pair(h)
			h.store.down = true
			finish(h, a, b)
			h.advance(20)
			check.truthy(winner.coins > 0)
			check.equal(h.store.data.player_1.coins, 0, "nothing reached the store")
			h.store.down = false
			h.advance(Config.Data.AutosaveSeconds + 5)
			check.equal(h.store.data.player_1.coins, winner.coins)
			clean(h)
		end)

		test("a second live server never writes over the first, and its player isn't saved", function()
			local h1 = Harness.new({ job = "one" })
			local a = h1.join(1)
			h1.advance(1)
			h1.PlayerData.get(a).coins = 40
			h1.PlayerData.changed(a, true)
			h1.advance(1)
			local h2 = Harness.new({ job = "two", store = h1.store })
			local twin = h2.join(1)
			h2.advance(Config.Data.LockWaits * Config.Data.LockWaitSeconds + 5)
			local record, saving = h2.PlayerData.get(twin)
			check.equal(saving, false)
			record.coins = 9999
			h2.PlayerData.changed(twin, true)
			h2.leave(twin)
			h2.advance(5)
			check.equal(h1.store.data.player_1.coins, 40)
			check.equal(h1.store.data.player_1.lock.job, "one")
			clean(h1)
			clean(h2)
		end)

		test("an early forfeit: the stayer gets the half share 3 times a day, the leaver nothing", function()
			withConfig({ { Config.Progress.Achievements, "Enabled", false } }, function()
				local h = Harness.new()
				local stayer = h.join(1)
				h.advance(1)
				local record = h.PlayerData.get(stayer)
				local share = math.floor((c.Complete + 2 * c.PerPot) * c.AbandonShare)
				for i = 1, c.AbandonDaily + 2 do
					-- A new opponent each time, so only the daily cap is at work
					local leaver = h.join(100 + i)
					h.advance(1)
					finish(h, stayer, leaver, function(result)
						result.seconds = c.ForfeitMinSeconds - 30
						result.seats[1].sunk = 2
						result.seats[2].present = false
					end)
					check.equal(record.coins, share * math.min(i, c.AbandonDaily), `forfeit {i}`)
					check.equal(h.PlayerData.get(leaver).coins, 0, "the leaver")
				end
				-- Off, the count isn't in the record, so nothing new is saved
				check.equal(h.store.data.player_1.daily.abandoned, nil)
				check.equal(h.store.data.player_1.recent, nil)
				-- The next UTC day starts again
				h.advance(DAY)
				local another = h.join(200)
				h.advance(1)
				finish(h, stayer, another, function(result)
					result.seconds = c.ForfeitMinSeconds - 30
					result.seats[1].sunk = 2
					result.seats[2].present = false
				end)
				check.equal(record.coins, share * (c.AbandonDaily + 1))
				clean(h)
			end)
		end)

		test("the forfeit cap resets on a new server with PersistForfeits off, and holds with it on", function()
			for _, on in { false, true } do
				withConfig(
					{ { Config.Progress.Achievements, "Enabled", false }, { c, "PersistForfeits", on } },
					function()
						local first = Harness.new({ job = "one" })
						local player = first.join(1)
						first.advance(1)
						local function forfeit(h, who, i)
							local leaver = h.join(300 + i)
							h.advance(1)
							finish(h, who, leaver, function(result)
								result.seconds = c.ForfeitMinSeconds - 30
								result.seats[2].present = false
							end)
						end
						for i = 1, c.AbandonDaily do
							forfeit(first, player, i)
						end
						first.leave(player)
						first.advance(2)
						local second = Harness.new({ job = "two", store = first.store })
						local again = second.join(1)
						second.advance(1)
						local before = second.PlayerData.get(again).coins
						forfeit(second, again, 50)
						local paid = second.PlayerData.get(again).coins > before
						check.equal(paid, not on, `PersistForfeits {on}`)
						clean(first)
						clean(second)
					end
				)
			end
		end)

		test("the repeat rule: quick games against one opponent drop to RepeatShare, real ones don't", function()
			for _, seconds in { c.QualitySeconds - 10, c.QualitySeconds } do
				withConfig({ { Config.Progress.Achievements, "Enabled", false } }, function()
					local h = Harness.new()
					local a, b, _, loser = pair(h)
					local full = c.Complete + 2 * c.PerPot
					local before = 0
					for i = 1, c.RepeatLimit + 1 do
						before = loser.coins
						finish(h, a, b, function(result)
							result.seconds = seconds
						end)
						if i <= c.RepeatLimit then
							check.equal(loser.coins - before, full, `game {i}`)
						end
					end
					local expected = if seconds >= c.QualitySeconds
						then math.floor(full * c.RepeatQualityShare)
						else math.floor(full * c.RepeatShare)
					check.equal(loser.coins - before, expected, `{seconds} s`)
					clean(h)
				end)
			end
		end)

		test("the daily cap holds in the record across servers", function()
			withConfig({ { Config.Progress.Achievements, "Enabled", false } }, function()
				local h = Harness.new({ job = "one" })
				local a, b, record = pair(h)
				record.daily = { day = NOW // DAY, coins = c.DailyCap - 3 }
				finish(h, a, b)
				check.equal(record.coins, 3)
				h.leave(a)
				h.advance(1)
				local next = Harness.new({ job = "two", store = h.store })
				local a2, b2, again = pair(next)
				finish(next, a2, b2)
				check.equal(again.coins, 3)
				clean(h)
				clean(next)
			end)
		end)

		test("a free box comes with every GamesPerBox-th paid game, and is saved with it", function()
			local h = Harness.new()
			local a, b, record = pair(h)
			record.stats.paidGames = Config.Progress.Boxes.GamesPerBox - 1
			finish(h, a, b)
			check.equal(record.boxes[Boxes.ORDER[1]], 1)
			check.equal(h.store.data.player_1.boxes[Boxes.ORDER[1]], 1)
			clean(h)
		end)

		test("a game with Coach pays nothing", function()
			local h = Harness.new()
			local a, b, record = pair(h)
			finish(h, a, b, function(result)
				result.bot = true
				table.remove(result.seats, 2)
			end)
			check.equal(record.coins, 0)
			check.equal(record.xp, 0)
			check.equal(record.stats.realGames, 0)
			clean(h)
		end)

		test("today's offer is refused once midnight UTC has passed", function()
			local h = Harness.new({ now = (NOW // DAY + 1) * DAY - 60 })
			local player = h.join(1)
			h.advance(1)
			local record = h.PlayerData.get(player)
			record.coins = 100_000
			local today = NOW // DAY
			local ending
			for _, offer in DailyShop.offers(today) do
				if not DailyShop.has(today + 1, offer.id) then
					ending = offer.id
				end
			end
			check.truthy(ending, "this day has an offer the next doesn't")
			h.advance(90)
			h.fire("BuyCosmetic", player, ending, "daily", "late-request")
			check.equal(record.coins, 100_000)
			local count, last = h.got("CosmeticResult")
			check.equal(count, 1)
			check.equal(last[1].why, "That offer has ended")
			clean(h)
		end)
	end
end
