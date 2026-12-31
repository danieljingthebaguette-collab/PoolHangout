--!strict
local Config = require("../src/Shared/Config")
local SaveData = require("../src/Shared/SaveData")
local Abilities = require("../src/Shared/Progress/Abilities")
local Ledger = require("../src/Shared/Progress/Ledger")
local Loadout = require("../src/Shared/Progress/Loadout")
local Rewards = require("../src/Shared/Progress/Rewards")
local Unlock = require("../src/Shared/Progress/Unlock")
local Holds = require("../src/Shared/Progress/Holds")

local NOW = 1_800_000_000

return function(test, check)
	test("the catalog: the storyboard's 9 and today's 5, unique ids, every field filled", function()
		local seen = {}
		local storyboard = 0
		for _, ability in Abilities.LIST do
			check.truthy(not seen[ability.id], "repeated id " .. ability.id)
			seen[ability.id] = true
			check.truthy(table.find(Abilities.RARITIES, ability.rarity), ability.id .. " rarity")
			check.truthy(table.find(Abilities.CATEGORIES, ability.category), ability.id .. " category")
			check.truthy(
				#ability.name > 0 and #ability.line > 0 and #ability.icon > 0 and #ability.spec > 0,
				ability.id
			)
			if not ability.live then
				storyboard += 1
			end
		end
		check.equal(storyboard, 9)
		for _, item in Config.Items.List do
			check.truthy(Abilities.isLive(item), item .. " is a live ability")
		end
		check.equal(Abilities.get("infiniteSpin").rarity, "Epic")
		check.equal(Abilities.isLive("springPad"), false, "storyboard abilities wait on their specs")
	end)

	test("a new player owns the starters, equipped, and no Coins", function()
		local record = SaveData.new()
		check.equal(record.coins, 0)
		check.equal(record.version, SaveData.VERSION)
		for _, ability in Abilities.LIST do
			local owned = table.find(record.abilities, ability.id) ~= nil
			check.equal(owned, ability.unlock == "starter", ability.id)
		end
		check.truthy(
			#record.loadout >= Config.Progress.Loadout.Min and #record.loadout <= Config.Progress.Loadout.Slots
		)
		for _, id in record.loadout do
			check.truthy(table.find(record.abilities, id), "equipped " .. id .. " is owned")
		end
	end)

	test("a version 1 record keeps its settings and gains progression", function()
		local record = SaveData.migrate({ version = 1, settings = { music = 0.3 } })
		check.equal(record.version, SaveData.VERSION)
		check.equal(record.settings.music, 0.3)
		check.equal(record.coins, 0)
		check.truthy(#record.loadout > 0, "starters equipped")
	end)

	test("a damaged record can't hold bad Coins, lose a starter or equip what it doesn't own", function()
		local record = SaveData.migrate({
			coins = -50,
			abilities = { "blastBall", 7, "blastBall", "fromTheFuture" },
			loadout = { "pocketBlock", "blastBall", "blastBall", "springPad" },
			ledger = { { id = "x", kind = "roll", coins = "a" }, "junk" },
			daily = { day = "today", coins = 0 / 0 },
		})
		check.equal(record.coins, 0, "no negative Coins")
		check.truthy(table.find(record.abilities, "fromTheFuture"), "a newer server's ability is kept")
		check.equal(#record.abilities, 3 + 2, "2 kept, 3 starters added, the number and repeat dropped")
		check.equal(record.loadout[1], "blastBall", "only owned, live, distinct abilities stay equipped")
		check.equal(#record.loadout, 1)
		check.equal(#record.ledger, 1)
		check.equal(record.ledger[1].coins, 0)
		check.equal(record.daily.day, 0)
		check.equal(SaveData.migrate({ coins = 12.7 }).coins, 12, "whole Coins only")
	end)

	test("loadouts: only owned live abilities, no repeats, within the slots", function()
		local owned = { powerShot = true, freeze = true, oilSlick = true, blastBall = true, springPad = true }
		check.truthy(Loadout.check({ "powerShot", "freeze" }, owned))
		local slots = Config.Progress.Loadout.Slots
		local tooMany = {}
		for _, ability in Abilities.LIST do
			if ability.live and #tooMany <= slots then
				table.insert(tooMany, ability.id)
				owned[ability.id] = true
			end
		end
		check.equal(select(2, Loadout.check(tooMany, owned)), `Up to {slots} abilities`)
		owned.pocketBlock = nil
		local list, why = Loadout.check({ "powerShot", "pocketBlock" }, owned)
		check.equal(list, nil)
		check.equal(why, "You don't own Pocket Block")
		check.equal(select(2, Loadout.check({ "freeze", "freeze" }, owned)), "Freeze is already equipped")
		check.equal(select(2, Loadout.check({ "springPad" }, owned)), "Spring Pad isn't playable yet")
		check.equal(select(2, Loadout.check({}, owned)), "Equip at least one ability")
		check.equal(select(2, Loadout.check({ powerShot = 1 }, owned)), "Not a loadout")
		check.equal(select(2, Loadout.check("powerShot", owned)), "Not a loadout")
		check.equal(select(2, Loadout.check({ "nope" }, owned)), "Unknown ability")
	end)

	test("roll odds: only what can be given, adding to 100%, rarer is less likely", function()
		local odds = Unlock.odds(SaveData.owned(SaveData.new().abilities))
		local total = 0
		for _, entry in odds do
			total += entry.chance
			check.truthy((Abilities.get(entry.id) :: any).live, "only live abilities")
			check.equal(Abilities.get(entry.id).unlock, "shop")
		end
		check.near(total, 1, 1e-9, "odds add up to 100%")
		check.equal(#odds, 2, "Blast Ball and Pocket Block today")
		local all = SaveData.owned({ "blastBall", "pocketBlock" })
		check.equal(#Unlock.odds(all), 0, "nothing left to roll")
		check.equal(Unlock.roll(all, 0.5), nil)
	end)

	test("a roll is decided by the server's number, every result reachable, never an owned one", function()
		local owned = SaveData.owned(SaveData.new().abilities)
		local got = {}
		for i = 0, 99 do
			local id = Unlock.roll(owned, i / 100)
			check.truthy(id and not owned[id :: string], "never a duplicate")
			got[id :: string] = true
		end
		check.truthy(got.blastBall and got.pocketBlock)
		check.truthy(Unlock.roll(owned, 0.9999999999999999))
	end)

	test("buying an ability: needs the Coins, once, and keeps it for good", function()
		local record = SaveData.new()
		local price = Unlock.price("blastBall") :: number
		check.equal(Unlock.price("springPad"), nil, "not live yet")
		check.equal(Unlock.price("powerShot"), nil, "starters aren't sold")
		check.equal(select(2, Ledger.buyAbility(record, "blastBall", "t1", NOW)), "Not enough Coins")
		check.equal(record.coins, 0)
		record.coins = price + 10
		check.truthy(Ledger.buyAbility(record, "blastBall", "t2", NOW))
		check.equal(record.coins, 10)
		check.truthy(table.find(record.abilities, "blastBall"))
		check.equal(select(2, Ledger.buyAbility(record, "blastBall", "t2", NOW)), "Already done", "a repeated request")
		record.coins = price
		check.equal(select(2, Ledger.buyAbility(record, "blastBall", "t3", NOW)), "Already owned")
		check.equal(record.coins, price, "nothing charged on a refusal")
		-- Saved and loaded, it's still owned
		check.truthy(table.find(SaveData.migrate(record).abilities, "blastBall"))
	end)

	test("rolling: charges once, gives an unowned ability, refuses when broke or done", function()
		local record = SaveData.new()
		local cost = Config.Progress.Unlock.RollCost
		check.equal(select(2, Ledger.rollAbility(record, 0.1, "r1", NOW)), "Not enough Coins")
		record.coins = cost * 3
		local first = Ledger.rollAbility(record, 0.1, "r2", NOW) :: Ledger.Rolled
		check.truthy(first and not first.duplicate)
		check.equal(record.coins, cost * 2)
		check.equal(select(2, Ledger.rollAbility(record, 0.1, "r2", NOW)), "Already done")
		check.equal(record.coins, cost * 2, "a repeated roll isn't charged")
		local second = Ledger.rollAbility(record, 0.1, "r3", NOW) :: Ledger.Rolled
		check.truthy(second.id ~= first.id, "duplicate protection")
		check.equal(select(2, Ledger.rollAbility(record, 0.1, "r4", NOW)), "You own every ability")
		check.equal(record.coins, cost, "nothing charged when there's nothing to give")
	end)

	test("equipping goes through the loadout check", function()
		local record = SaveData.new()
		check.equal(select(2, Ledger.equip(record, { "blastBall" })), "You don't own Blast Ball")
		check.truthy(Ledger.equip(record, { "oilSlick" }))
		check.equal(#record.loadout, 1)
	end)

	local function seat(id: number, side: Rewards.Side, shots: number, sunk: number, present: boolean?): Rewards.Seat
		return { id = id, side = side, shots = shots, sunk = sunk, present = present ~= false }
	end
	local c = Config.Progress.Coins

	test("rewards: both sides earn for finishing, the winner more, nobody for a bot game or a quick one", function()
		local game: Rewards.Game =
			{ seconds = 300, winner = "A", bot = false, seats = { seat(1, "A", 12, 7), seat(2, "B", 10, 3) } }
		local paid = Rewards.forGame(game, {})
		check.equal(paid[1].coins, c.Complete + math.min(7, c.PotCap) * c.PerPot + c.Win)
		check.equal(paid[2].coins, c.Complete + 3 * c.PerPot, "the loser's time counts too")
		check.truthy(paid[2].coins > 0)
		game.bot = true
		check.equal(Rewards.forGame(game, {})[1].coins, 0, "Coach games pay nothing")
		game.bot = false
		game.seconds = c.MinGameSeconds - 1
		check.equal(Rewards.forGame(game, {})[1].coins, 0, "a quick forfeit pays nothing")
	end)

	test("rewards: leavers and idlers earn nothing; a thrown game pays no win bonus", function()
		local paid = Rewards.forGame({
			seconds = 300,
			winner = "A",
			bot = false,
			seats = { seat(1, "A", 12, 2), seat(2, "B", 10, 0, false), seat(3, "A", 1, 0), seat(4, "B", 0, 0) },
		}, {})
		check.equal(paid[2].coins, 0, "left")
		check.equal(paid[3].coins, 0, "idle")
		check.equal(paid[1].coins, c.Complete + 2 * c.PerPot + c.Win, "side B took enough shots between them")
		local thrown = Rewards.forGame(
			{ seconds = 300, winner = "A", bot = false, seats = { seat(1, "A", 12, 7), seat(2, "B", 1, 0) } },
			{}
		)
		check.equal(thrown[1].coins, c.Complete + c.PotCap * c.PerPot, "no win bonus when the loser didn't play")
		check.truthy(table.find(thrown[1].why, "noWinBonus") ~= nil, "the end screen can say why")
		check.equal(table.find(paid[1].why, "noWinBonus"), nil, "a real win gets its bonus, no note")
		check.equal(table.find(thrown[2].why, "noWinBonus"), nil, "only the winners get the note")
	end)

	test("rewards: repeat opponents pay less, and match Coins stop at the daily cap", function()
		local game: Rewards.Game =
			{ seconds = 300, winner = "B", bot = false, seats = { seat(1, "A", 10, 0), seat(2, "B", 10, 0) } }
		-- Under QualitySeconds: not a real game for the repeat rule, so the low share
		game.seconds = c.QualitySeconds - 10
		local farmed = Rewards.forGame(game, { [1] = { earnedToday = 0, repeats = c.RepeatLimit } })
		check.equal(farmed[1].coins, math.floor(c.Complete * c.RepeatShare))
		local capped = Rewards.forGame(game, { [2] = { earnedToday = c.DailyCap - 5, repeats = 0 } })
		check.equal(capped[2].coins, 5)
		check.equal(Rewards.forGame(game, { [2] = { earnedToday = c.DailyCap, repeats = 0 } })[2].coins, 0)
	end)

	test("a game's reward is paid once, and today's total resets each UTC day", function()
		local record = SaveData.new()
		check.truthy(Ledger.pay(record, "game:7", 30, "match", NOW))
		check.equal(Ledger.pay(record, "game:7", 30, "match", NOW), false, "asked for twice")
		check.equal(record.coins, 30)
		check.equal(Ledger.earnedToday(record, NOW), 30)
		check.equal(Ledger.earnedToday(record, NOW + 86400), 0)
		check.truthy(Ledger.pay(record, "game:8", 10, "match", NOW + 86400))
		check.equal(record.daily.coins, 10)
		check.equal(Ledger.pay(record, "neg", -5, "match", NOW), false)
		for i = 1, Config.Progress.Ledger + 5 do
			Ledger.pay(record, "g" .. i, 0, "match", NOW)
		end
		check.equal(#record.ledger, Config.Progress.Ledger, "the ledger keeps the last ones")
	end)

	test("session lock: free, ours, or a dead server's can be taken; a live one's can't", function()
		check.truthy(SaveData.canClaim(nil, "me", NOW))
		check.truthy(SaveData.canClaim({ coins = 1 }, "me", NOW))
		check.truthy(SaveData.canClaim({ lock = { job = "me", at = NOW } }, "me", NOW))
		check.equal(SaveData.canClaim({ lock = { job = "other", at = NOW - 10 } }, "me", NOW), false)
		check.truthy(SaveData.canClaim({ lock = { job = "other", at = NOW - Config.Data.LockSeconds } }, "me", NOW))
		check.equal(SaveData.migrate({ lock = { job = "j", at = 5 } }).lock.job, "j")
		check.equal(SaveData.migrate({ lock = "junk" }).lock, nil)
	end)

	test("the repeat rule: any opponent in common counts, so rotating a 2v2 group doesn't reset it", function()
		local list = {}
		check.equal(Rewards.repeats(list, { 2, 3 }, 0, 1800), 0, "first game")
		check.equal(Rewards.repeats(list, { 2, 3 }, 60, 1800), 1, "the same pair")
		check.equal(Rewards.repeats(list, { 3, 4 }, 120, 1800), 2, "one swapped in: both earlier games share player 3")
		check.equal(Rewards.repeats(list, { 9 }, 180, 1800), 0, "a new opponent")
		check.equal(Rewards.repeats(list, { 2 }, 5000, 1800), 0, "games past the window drop out")
		check.equal(#list, 1, "only this game is left in the window")
	end)
	test(
		"repeats: a real game against the same people pays RepeatQualityShare, a quick or one-sided one RepeatShare",
		function()
			local history = {
				[1] = { earnedToday = 0, repeats = c.RepeatLimit },
				[2] = { earnedToday = 0, repeats = c.RepeatLimit },
			}
			local real: Rewards.Game = {
				seconds = c.QualitySeconds,
				winner = "A",
				bot = false,
				seats = { seat(1, "A", c.QualityShots, 0), seat(2, "B", c.QualityShots, 0) },
			}
			check.truthy(Rewards.quality(real))
			local paid = Rewards.forGame(real, history)
			check.equal(paid[2].coins, math.floor(c.Complete * c.RepeatQualityShare))
			check.truthy(table.find(paid[2].why, "repeatReal") ~= nil)
			check.equal(table.find(paid[2].why, "repeat"), nil)
			-- Too short, too few shots on one side, or someone left: the low share
			local short = table.clone(real)
			short.seconds = c.QualitySeconds - 1
			check.equal(Rewards.forGame(short, history)[2].coins, math.floor(c.Complete * c.RepeatShare))
			local oneSided = table.clone(real)
			oneSided.seats = { seat(1, "A", c.QualityShots, 0), seat(2, "B", c.QualityShots - 1, 0) }
			-- A quick legal win on the 8 with everyone there is real however few shots the loser took...
			check.truthy(Rewards.quality(oneSided))
			-- ...but without a decided winner the shots on each side are what count
			oneSided.winner = nil
			check.equal(Rewards.quality(oneSided), false)
			local forfeit = table.clone(real)
			forfeit.allPresent = false
			check.equal(Rewards.quality(forfeit), false)
			-- XP follows the same share
			local Levels = require("../src/Shared/Progress/Levels")
			local x = Config.Progress.Xp
			check.equal(
				Levels.forGame({ "complete", "repeatReal" }, 0, false),
				math.floor(x.Complete * c.RepeatQualityShare)
			)
			check.equal(Levels.forGame({ "complete", "repeat" }, 0, false), math.floor(x.Complete * c.RepeatShare))
		end
	)

	test(
		"the recent list: bounded to `keep`, optional in the record, and carried cleaned across servers when saved",
		function()
			local list = {}
			for i = 1, 40 do
				Rewards.repeats(list, { 2 }, i * 61, 1800, c.RecentKept)
			end
			check.equal(#list, c.RecentKept)
			check.equal(list[#list].at, 40 * 61, "the newest kept")
			-- A record without `recent` loads without one (nothing is added until it's saved) and keeps everything else
			local old = { version = 4, coins = 120, xp = 50, achievements = { "firstWin" } }
			local record = SaveData.migrate(old)
			check.equal(record.version, SaveData.VERSION)
			check.equal(record.recent, nil)
			check.equal(record.coins, 120)
			check.equal(record.xp, 50)
			-- A damaged list only forgets: junk entries dropped, at most 3 opponents, cut to RecentKept
			local damaged = {
				recent = {
					"x",
					{ at = "soon" },
					{ at = 5, opponents = { 1, 2, 3, 4, "y" } },
					{ at = 6, opponents = {} },
				},
			}
			local cleaned = SaveData.migrate(damaged)
			check.equal(#cleaned.recent, 1)
			check.equal(#cleaned.recent[1].opponents, 3)
			local long = { recent = {} }
			for i = 1, 50 do
				table.insert(long.recent, { at = i, opponents = { 7 } })
			end
			check.equal(#SaveData.migrate(long).recent, c.RecentKept)
			-- The list goes with the record: a second server (a new migrate of the saved copy) still sees the games
			local first = SaveData.new()
			check.equal(first.recent, nil, "a new record has no list")
			first.recent = {}
			Rewards.repeats(first.recent, { 2 }, NOW, 1800, c.RecentKept)
			Rewards.repeats(first.recent, { 2 }, NOW + 300, 1800, c.RecentKept)
			local hopped = SaveData.migrate(first)
			check.equal(Rewards.repeats(hopped.recent :: any, { 2 }, NOW + 600, 1800, c.RecentKept), 2)
			-- A newer field is kept by an older server's migrate (rollback): unknown fields survive
			check.equal(SaveData.migrate({ future = { 1 } }).future[1], 1)
		end
	)
	test(
		"an early forfeit: the leaver gets nothing, the player who stayed a capped share, the win bonus never",
		function()
			local game: Rewards.Game = {
				seconds = c.ForfeitMinSeconds - 1,
				winner = "A",
				bot = false,
				allPresent = false,
				seats = { seat(1, "A", 4, 1), seat(2, "B", 3, 0, false) },
			}
			local early = Rewards.forGame(game, {})
			check.equal(early[1].coins, math.floor((c.Complete + c.PerPot) * c.AbandonShare))
			check.truthy(table.find(early[1].why, "abandoned") ~= nil)
			check.equal(table.find(early[1].why, "win"), nil, "no win bonus")
			check.equal(early[2].coins, 0, "the leaver")
			-- After AbandonDaily payouts today, nothing; against the same leaver again and again, the repeat share
			check.equal(
				Rewards.forGame(game, { [1] = { earnedToday = 0, repeats = 0, abandonedToday = c.AbandonDaily } })[1].coins,
				0
			)
			check.equal(
				Rewards.forGame(game, { [1] = { earnedToday = 0, repeats = c.RepeatLimit } })[1].coins,
				math.floor(math.floor((c.Complete + c.PerPot) * c.AbandonShare) * c.RepeatShare)
			)
			-- A stayer who barely played (under MinShots) gets nothing, and so does anyone under MinGameSeconds
			game.seats = { seat(1, "A", c.MinShots - 1, 0), seat(2, "B", 3, 0, false) }
			check.equal(Rewards.forGame(game, {})[1].coins, 0)
			game.seats = { seat(1, "A", 4, 1), seat(2, "B", 3, 0, false) }
			game.seconds = c.MinGameSeconds - 1
			check.equal(Rewards.forGame(game, {})[1].coins, 0)
			-- From ForfeitMinSeconds on, the winner is paid in full as before
			game.seconds = c.ForfeitMinSeconds
			check.equal(Rewards.forGame(game, {})[1].coins, c.Complete + c.PerPot + c.Win)
			-- A game everyone finished isn't a forfeit, however short past MinGameSeconds
			game.seconds, game.allPresent = c.MinGameSeconds, true
			check.truthy(Rewards.forGame(game, {})[1].coins > 0)
		end
	)

	test("XP: scaled by the game's length, the abandoned share, and the daily alternatives when turned on", function()
		local Levels = require("../src/Shared/Progress/Levels")
		local x = Config.Progress.Xp
		local scaleAll = x.ScaleAll
		x.ScaleAll = false
		check.equal(Levels.forGame({ "complete" }, 0, false, x.FullSeconds), x.Complete)
		check.equal(Levels.forGame({ "complete" }, 0, false, x.FullSeconds * 10), x.Complete, "never more than full")
		check.equal(Levels.forGame({ "complete" }, 0, false, x.FullSeconds / 4), math.floor(x.Complete * x.FullFloor))
		check.equal(
			Levels.forGame({ "complete" }, 2, false, x.FullSeconds * 0.75),
			math.floor(x.Complete * 0.75) + 2 * x.PerPot
		)
		check.equal(Levels.forGame({ "abandoned" }, 0, false, x.FullSeconds), math.floor(x.Complete * c.AbandonShare))
		local old = { x.DailyCap, x.SoftCap }
		x.DailyCap = 100
		check.equal(Levels.forGame({ "complete" }, 0, false, x.FullSeconds, 90), 10)
		check.equal(Levels.forGame({ "complete" }, 0, false, x.FullSeconds, 200), 0)
		x.DailyCap, x.SoftCap = 0, 100
		check.equal(
			Levels.forGame({ "complete" }, 0, false, x.FullSeconds, 80),
			20 + math.floor((x.Complete - 20) * x.SoftShare)
		)
		check.equal(Levels.forGame({ "complete" }, 0, false, x.FullSeconds, 300), math.floor(x.Complete * x.SoftShare))
		x.DailyCap, x.SoftCap = old[1], old[2]
		-- ScaleAll: pots and the win bonus scale with the length too
		x.ScaleAll = true
		check.equal(
			Levels.forGame({ "complete", "win" }, 4, true, x.FullSeconds * 0.75),
			math.floor((x.Complete + 4 * x.PerPot + x.Win) * 0.75)
		)
		x.ScaleAll = scaleAll
	end)

	test("daily counters: XP and early-forfeit payouts count toward today and start fresh tomorrow", function()
		local Ledger = require("../src/Shared/Progress/Ledger")
		local record = SaveData.new()
		Ledger.noteGame(record, 55, true, NOW)
		Ledger.noteGame(record, 40, false, NOW + 60)
		check.equal(Ledger.xpToday(record, NOW + 60), 95)
		check.equal(Ledger.abandonedToday(record, NOW + 60), 1)
		check.equal(Ledger.xpToday(record, NOW + 86400), 0)
		Ledger.pay(record, "game:x", 10, "match", NOW + 120)
		check.equal(Ledger.xpToday(record, NOW + 120), 95, "a payment the same day keeps the XP")
		-- A record without the counters keeps none (nothing added until saved); one with them keeps them, cleaned
		local old = SaveData.migrate({ version = 4, daily = { day = 5, coins = 30 } })
		check.equal(old.daily.coins, 30)
		check.equal(old.daily.xp, nil)
		check.equal(old.daily.abandoned, nil)
		local kept = SaveData.migrate({ daily = { day = 5, coins = 30, xp = 12.7, abandoned = "x" } })
		check.equal(kept.daily.xp, 12)
		check.equal(kept.daily.abandoned, 0)
		check.equal(SaveData.new().daily.xp, nil, "a new record writes no counters")
	end)

	-- P18 (review of U17/U18): a box opening and an ability reveal each hold the screens behind them; ending one
	-- must not end the other, or the shop, collection and goals show the other's result before its card
	test("reveal holds: each ends only its own, and the state waits for the last", function()
		local holds = Holds.new()
		check.equal(Holds.held(holds), false, "nothing held at first")
		check.equal(Holds.release(holds, nil), true, "releasing nothing leaves nothing held")
		local ability = Holds.hold(holds)
		local box = Holds.hold(holds)
		check.truthy(ability ~= box, "each hold has its own token")
		check.equal(Holds.release(holds, box), false, "the box's release leaves the ability's hold on")
		check.equal(Holds.release(holds, box), false, "a second release of the same hold changes nothing")
		check.equal(Holds.release(holds, nil), false, "a release with no token ends no hold")
		check.equal(Holds.held(holds), true)
		check.equal(Holds.release(holds, ability), true, "the last hold off: the held state can show")
		check.equal(Holds.held(holds), false)
		check.equal(Holds.release(holds, ability), true, "releasing an ended hold again is harmless")
	end)
end
