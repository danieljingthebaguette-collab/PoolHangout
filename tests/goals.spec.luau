--!strict
-- "Next up" goals (Shared/Progress/Goals, P17): every kind from a record's own counts, a brand-new record, and a record
-- that has everything.
local Abilities = require("../src/Shared/Progress/Abilities")
local Achievements = require("../src/Shared/Progress/Achievements")
local Boxes = require("../src/Shared/Progress/Boxes")
local Config = require("../src/Shared/Config")
local Cosmetics = require("../src/Shared/Progress/Cosmetics")
local DailyShop = require("../src/Shared/Progress/DailyShop")
local Goals = require("../src/Shared/Progress/Goals")
local Levels = require("../src/Shared/Progress/Levels")
local SaveData = require("../src/Shared/SaveData")
local Unlock = require("../src/Shared/Progress/Unlock")

return function(test, check)
	local function byKind(goals: { Goals.Goal }): { [string]: Goals.Goal }
		local out = {}
		for _, goal in goals do
			check.equal(out[goal.kind], nil, "one goal per kind")
			out[goal.kind] = goal
		end
		return out
	end
	local function goalsOf(record: SaveData.Record): { [string]: Goals.Goal }
		return byKind(Goals.compute(Goals.fromRecord(record)))
	end
	-- A record owning every ability and cosmetic, every achievement earned, every mastery at the top, at the top level
	local function everything(): SaveData.Record
		local record = SaveData.new()
		for _, ability in Abilities.LIST do
			if not table.find(record.abilities, ability.id) then
				table.insert(record.abilities, ability.id)
			end
			record.mastery[ability.id] = 10_000
		end
		for _, cosmetic in Cosmetics.LIST do
			if cosmetic.source ~= "default" then
				table.insert(record.cosmetics, cosmetic.id)
			end
		end
		for _, achievement in Achievements.LIST do
			table.insert(record.achievements, achievement.id)
		end
		record.xp = 10_000_000
		record.coins = 999_999
		return record
	end

	test(
		"a brand-new record: level 2, the first box, the nearest achievement, a mastery tier, a collection, a buy",
		function()
			local record = SaveData.new()
			local g = goalsOf(record)
			check.equal(g.level.label, "Level 2")
			check.equal(g.level.current, 0)
			check.equal(g.level.target, Levels.toNext(1))
			check.equal(g.box.current, 0)
			check.equal(g.box.target, Config.Progress.Boxes.GamesPerBox)
			check.equal(g.box.id, Boxes.ORDER[1])
			check.truthy(g.achievement ~= nil and g.achievement.current < g.achievement.target)
			check.equal(g.achievement.id, "level5", "level 1 of 5 is the nearest: the level counter starts at 1")
			check.equal(g.mastery.tier, 1)
			check.equal(g.mastery.current, 0)
			check.equal(g.mastery.target, Config.Progress.Mastery.Tiers[1])
			check.truthy(table.find(record.abilities, g.mastery.id :: string) ~= nil, "only an owned ability")
			check.truthy(g.collection.current < g.collection.target)
			check.equal(g.afford.current, 0)
			check.equal(g.afford.affordable, false)
			for _, goal in Goals.compute(Goals.fromRecord(record)) do
				check.truthy(goal.target > 0 and goal.current >= 0, goal.kind)
				check.truthy(type(goal.label) == "string" and #goal.label > 0, goal.kind)
			end
		end
	)

	test("a record that has everything gets no goals, and no error", function()
		check.equal(#Goals.compute(Goals.fromRecord(everything())), 0)
		check.equal(#Goals.top(Goals.compute(Goals.fromRecord(everything())), 3), 0)
	end)

	test("level: XP into the level, of the XP the next one needs", function()
		local record = SaveData.new()
		record.xp = Levels.toNext(1) + 30
		local g = goalsOf(record)
		check.equal(g.level.label, "Level 3")
		check.equal(g.level.current, 30)
		check.equal(g.level.target, Levels.toNext(2))
	end)

	test("box: paid games since the last box, of the games between boxes; none when its pool is empty", function()
		local every = Config.Progress.Boxes.GamesPerBox
		local record = SaveData.new()
		record.stats.paidGames = every + 2
		local g = goalsOf(record)
		check.equal(g.box.current, 2)
		check.equal(g.box.target, every)
		check.equal(g.box.id, Boxes.ORDER[2])
		check.equal(g.box.label, (Boxes.get(Boxes.ORDER[2]) :: Boxes.Box).name)
		-- Owning everything the next box could give: no box goal
		for _, cosmetic in Cosmetics.LIST do
			if cosmetic.source ~= "default" then
				table.insert(record.cosmetics, cosmetic.id)
			end
		end
		check.equal(goalsOf(record).box, nil)
	end)

	test("achievement: the unearned one closest to done", function()
		local record = SaveData.new()
		record.stats.realGames = 9 -- Regular: 9 of 10
		record.stats.pots = 10 -- Potter: 10 of 50
		local g = goalsOf(record).achievement
		check.equal(g.id, "regular")
		check.equal(g.current, 9)
		check.equal(g.target, 10)
		check.equal(g.text, (Achievements.get("regular") :: any).text)
		record.achievements = { "regular" }
		check.truthy(goalsOf(record).achievement.id ~= "regular", "an earned one is skipped")
	end)

	test("mastery: the owned ability closest to its next tier", function()
		local tiers = Config.Progress.Mastery.Tiers
		local record = SaveData.new()
		record.mastery[record.abilities[2]] = tiers[1] + (tiers[2] - tiers[1]) - 1 -- one use from tier 2
		record.mastery.blastBall = 10_000 -- not owned: never a goal
		local g = goalsOf(record).mastery
		check.equal(g.id, record.abilities[2])
		check.equal(g.tier, 2)
		check.equal(g.target - g.current, 1)
		check.truthy(string.find(g.label, Config.Progress.Mastery.TierNames[2], 1, true) ~= nil)
	end)

	test("collection: the kind with the fewest missing", function()
		local record = SaveData.new()
		-- Every emote but one
		local emotes = {}
		for _, cosmetic in Cosmetics.ofKind("emote") do
			if cosmetic.live then
				table.insert(emotes, cosmetic)
			end
		end
		for i = 1, #emotes - 1 do
			if emotes[i].source ~= "default" then
				table.insert(record.cosmetics, emotes[i].id)
			end
		end
		local g = goalsOf(record).collection
		if emotes[#emotes].source ~= "default" then
			check.equal(g.id, "emote")
			check.equal(g.target - g.current, 1)
			check.equal(g.label, Cosmetics.KIND_NAMES.emote)
		end
	end)

	test("afford: the cheapest unowned direct buy, with the Coins held", function()
		local cheapest = math.huge
		for _, ability in Abilities.LIST do
			cheapest = math.min(cheapest, Unlock.price(ability.id) or math.huge)
		end
		for _, cosmetic in Cosmetics.LIST do
			cheapest = math.min(cheapest, DailyShop.price(cosmetic.id) or math.huge)
		end
		local record = SaveData.new()
		record.coins = 50
		local g = goalsOf(record).afford
		check.equal(g.target, cheapest)
		check.equal(g.current, 50)
		check.equal(g.affordable, 50 >= cheapest)
		record.coins = cheapest
		check.equal(goalsOf(record).afford.affordable, true)
		-- Owning it moves on to the next cheapest
		if g.item == "cosmetic" then
			table.insert(record.cosmetics, g.id :: string)
		else
			table.insert(record.abilities, g.id :: string)
		end
		check.truthy(goalsOf(record).afford.id ~= g.id)
	end)

	test("top: nearest first, ties in kind order; damaged counts never error", function()
		local goals: { Goals.Goal } = {
			{ kind = "level", current = 1, target = 10, label = "Level 2" },
			{ kind = "box", current = 4, target = 5, label = "Cue Box" },
			{ kind = "afford", current = 200, target = 120, label = "Walnut", affordable = true },
			{ kind = "collection", current = 1, target = 10, label = "Cues" },
		}
		local top = Goals.top(goals, 3)
		check.equal(#top, 3)
		check.equal(top[1].kind, "afford")
		check.equal(top[2].kind, "box")
		check.equal(top[3].kind, "level", "a tie goes to the earlier kind")
		local broken = Goals.compute({
			coins = 0 / 0,
			xp = math.huge,
			paidGames = -5,
			achievements = {},
			mastery = { freeze = 0 / 0 },
			abilities = {},
			cosmetics = {},
		})
		for _, goal in broken do
			check.truthy(goal.current == goal.current and goal.current >= 0, goal.kind)
		end
	end)

	-- P19: one collection count for the goals, the box opening's card and the Profile: live items only, defaults owned
	test("Cosmetics.collection: live items of the kind, defaults counted as owned, the goal uses it", function()
		for _, kind in Cosmetics.KINDS do
			local live, defaults = 0, 0
			for _, cosmetic in Cosmetics.ofKind(kind) do
				if cosmetic.live then
					live += 1
					if cosmetic.source == "default" then
						defaults += 1
					end
				end
			end
			local have, total = Cosmetics.collection(kind, {})
			check.equal(total, live, kind)
			check.equal(have, defaults, kind .. ": a new player owns only the defaults")
		end
		-- Owning one more of a kind raises only that kind's count
		local kind = Cosmetics.KINDS[1]
		local extra: string? = nil
		for _, cosmetic in Cosmetics.ofKind(kind) do
			if cosmetic.live and cosmetic.source ~= "default" then
				extra = cosmetic.id
				break
			end
		end
		check.truthy(extra ~= nil)
		local before = Cosmetics.collection(kind, {})
		local after = Cosmetics.collection(kind, { [extra :: string] = true })
		check.equal(after, before + 1)
		check.equal((Cosmetics.collection("noSuchKind", {})), 0)
		-- A cosmetic that isn't live counts for neither side of a collection, or the goal could never finish
		local first = Cosmetics.ofKind(kind)[1]
		local was = first.live
		first.live = false
		local _, liveTotal = Cosmetics.collection(kind, {})
		first.live = was
		local _, fullTotal = Cosmetics.collection(kind, {})
		check.equal(liveTotal, fullTotal - (if was then 1 else 0))
		-- The goal's numbers are exactly the shared count's
		local g = goalsOf(SaveData.new()).collection
		local have, total = Cosmetics.collection(g.id :: string, {})
		check.equal(g.current, have)
		check.equal(g.target, total)
	end)

	-- P19 audit: the box goal follows Boxes.earned, the server's own schedule (Server/Cosmetics' onPaid), with the
	-- P15 FirstBoxAt proposal on too
	test("box goal with FirstBoxAt on: the early box first, then the usual schedule, matching Boxes.earned", function()
		local boxes = Config.Progress.Boxes
		local every = boxes.GamesPerBox
		local old = boxes.FirstBoxAt
		boxes.FirstBoxAt = 2
		local ok, err = pcall(function()
			check.truthy(every > 2, "the proposal only applies below GamesPerBox")
			for games = 0, every * 3 do
				local record = SaveData.new()
				record.stats.paidGames = games
				local g = goalsOf(record).box
				check.truthy(g ~= nil, `a box goal at {games}`)
				local goal = g :: Goals.Goal
				-- The next game that earns one, by the server's own rule, and the last one before it
				local nextAt, last = games + 1, 0
				while not Boxes.earned(nextAt) do
					nextAt += 1
				end
				for k = games, 1, -1 do
					if Boxes.earned(k) then
						last = k
						break
					end
				end
				check.equal(goal.current, games - last, `current at {games}`)
				check.equal(goal.target, nextAt - last, `target at {games}`)
				check.equal(goal.id, Boxes.earned(nextAt), `box at {games}`)
				check.truthy(goal.current < goal.target, `not done at {games}`)
			end
			-- The concrete schedule: the early box at 2, then the first regular one at `every`
			local record = SaveData.new()
			check.equal((goalsOf(record).box :: Goals.Goal).target, 2)
			check.equal((goalsOf(record).box :: Goals.Goal).id, Boxes.ORDER[1])
			record.stats.paidGames = 2
			local g = goalsOf(record).box :: Goals.Goal
			check.equal(g.current, 0)
			check.equal(g.target, every - 2)
			check.equal(g.id, Boxes.ORDER[2])
		end)
		boxes.FirstBoxAt = old
		if not ok then
			error(err, 0)
		end
	end)
end
