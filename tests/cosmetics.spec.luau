--!strict
local Config = require("../src/Shared/Config")
local SaveData = require("../src/Shared/SaveData")
local Cosmetics = require("../src/Shared/Progress/Cosmetics")
local Boxes = require("../src/Shared/Progress/Boxes")
local DailyShop = require("../src/Shared/Progress/DailyShop")
local Ledger = require("../src/Shared/Progress/Ledger")

local NOW = 1_800_000_000

local function sum(odds: { { chance: number } }): number
	local total = 0
	for _, entry in odds do
		total += entry.chance
	end
	return total
end

return function(test, check)
	test("the catalog: unique ids, one default per kind, every field filled", function()
		local seen = {}
		for _, cosmetic in Cosmetics.LIST do
			check.truthy(not seen[cosmetic.id], "repeated id " .. cosmetic.id)
			seen[cosmetic.id] = true
			check.truthy(table.find(Cosmetics.KINDS, cosmetic.kind), cosmetic.id .. " kind")
			check.truthy(
				#cosmetic.name > 0 and #cosmetic.line > 0 and #cosmetic.look > 0 and #cosmetic.icon > 0,
				cosmetic.id
			)
		end
		for _, kind in Cosmetics.KINDS do
			local default = Cosmetics.get(Cosmetics.DEFAULTS[kind])
			check.truthy(default and default.kind == kind and default.source == "default", kind .. "'s default")
			check.truthy(Cosmetics.KIND_NAMES[kind] ~= nil, kind .. " has a tab name")
		end
	end)

	test("everyone owns the defaults, and a new record shows them", function()
		local record = SaveData.new()
		local shown = Cosmetics.equipped(SaveData.owned(record.cosmetics), record.equipped)
		for _, kind in Cosmetics.KINDS do
			check.equal(shown[kind], Cosmetics.DEFAULTS[kind])
		end
		check.equal(#record.fresh, 0)
	end)

	test("an equipped item that's no longer owned or known falls back to the default", function()
		local shown = Cosmetics.equipped({}, { cue = "cueMint", balls = "someFutureSet", emote = "cueMaple" })
		check.equal(shown.cue, "cueClassic", "not owned")
		check.equal(shown.balls, "ballsClassic", "unknown")
		check.equal(shown.emote, "emoteWave", "wrong kind")
	end)

	test("a box's odds add up to 1, hold only its kinds, and leave out what's owned", function()
		for _, box in Boxes.LIST do
			local odds = Boxes.odds(box.id, {})
			check.near(sum(odds), 1, 1e-9, box.id)
			for _, entry in odds do
				local cosmetic = Cosmetics.get(entry.id) :: Cosmetics.Cosmetic
				check.truthy(table.find(box.kinds, cosmetic.kind), entry.id .. " in " .. box.id)
				check.truthy(cosmetic.source ~= "default", "no defaults in boxes")
			end
		end
		local odds = Boxes.odds("cueBox", { cueMaple = true })
		for _, entry in odds do
			check.truthy(entry.id ~= "cueMaple", "owned items left out")
		end
		check.near(sum(odds), 1, 1e-9)
	end)

	test("a box's pick covers every outcome and lands on each in its chance's share", function()
		local odds = Boxes.odds("styleBox", {})
		local hits: { [string]: number } = {}
		local n = 10000
		for i = 0, n - 1 do
			local id = Boxes.pick("styleBox", {}, (i + 0.5) / n) :: string
			hits[id] = (hits[id] or 0) + 1
		end
		for _, entry in odds do
			check.near((hits[entry.id] or 0) / n, entry.chance, 0.002, entry.id)
		end
		check.equal(Boxes.pick("styleBox", {}, 0.9999999), odds[#odds].id, "the last sliver")
	end)

	test("opening a box uses it up and gives the item, decided before it's shown", function()
		local record = SaveData.new()
		check.truthy(Ledger.giveBox(record, "cueBox", "earned:1", NOW))
		local opened = Ledger.openBox(record, "cueBox", 0.1, "open:1", NOW) :: Ledger.Opened
		check.truthy(opened.id ~= nil and not opened.duplicate)
		check.equal(record.boxes.cueBox, nil, "used up")
		check.truthy(table.find(record.cosmetics, opened.id :: string) ~= nil, "owned")
		check.truthy(table.find(record.fresh, opened.id :: string) ~= nil, "marked new")
	end)

	test("a repeated open request opens nothing more, and no box opens without one", function()
		local record = SaveData.new()
		Ledger.giveBox(record, "ballBox", "earned:1", NOW)
		Ledger.giveBox(record, "ballBox", "earned:2", NOW)
		check.truthy(Ledger.openBox(record, "ballBox", 0.5, "open:a", NOW) ~= nil)
		local again, why = Ledger.openBox(record, "ballBox", 0.5, "open:a", NOW)
		check.equal(again, nil)
		check.equal(why, "Already done")
		check.equal(record.boxes.ballBox, 1, "the second box is still there")
		check.equal(Ledger.giveBox(record, "ballBox", "earned:2", NOW), false, "an earned box is given once")
		local none = SaveData.new()
		check.equal(select(2, Ledger.openBox(none, "ballBox", 0.5, "open:b", NOW)), "You don't have this box")
	end)

	test("a box with nothing left to give is used up for a refund", function()
		local record = SaveData.new()
		for _, entry in Boxes.odds("ballBox", {}) do
			table.insert(record.cosmetics, entry.id)
		end
		Ledger.giveBox(record, "ballBox", "earned:1", NOW)
		local opened = Ledger.openBox(record, "ballBox", 0.5, "open:1", NOW) :: Ledger.Opened
		check.equal(opened.id, nil)
		check.truthy(opened.duplicate)
		check.equal(record.coins, Boxes.refund("ballBox"))
		check.equal(select(2, Ledger.buyBox(record, "ballBox", "buy:1", NOW)), "You own everything in this box")
	end)

	test("buying a box and a cosmetic: Coins checked, once per request", function()
		local record = SaveData.new()
		check.equal(select(2, Ledger.buyBox(record, "cueBox", "buy:1", NOW)), "Not enough Coins")
		record.coins = 1000
		check.truthy(Ledger.buyBox(record, "cueBox", "buy:1", NOW))
		check.equal(select(2, Ledger.buyBox(record, "cueBox", "buy:1", NOW)), "Already done")
		check.equal(record.coins, 1000 - (Boxes.get("cueBox") :: Boxes.Box).price :: number)
		local price = DailyShop.price("cueMint") :: number
		local before = record.coins
		check.truthy(Ledger.buyCosmetic(record, "cueMint", price, "buy:2", NOW))
		check.equal(record.coins, before - price)
		check.equal(select(2, Ledger.buyCosmetic(record, "cueMint", price, "buy:3", NOW)), "Already owned")
		check.equal(select(2, Ledger.buyCosmetic(record, "cueClassic", 0, "buy:4", NOW)), "Already owned")
	end)

	test("equipping: only owned, live items of the right kind; nil puts the default back", function()
		local record = SaveData.new()
		check.equal(select(2, Ledger.equipCosmetic(record, "cue", "cueMint")), "You don't own Mint Cue")
		check.equal(select(2, Ledger.equipCosmetic(record, "cue", "ballsInk")), "Unknown item")
		check.equal(select(2, Ledger.equipCosmetic(record, "hat", "cueMint")), "Unknown kind")
		table.insert(record.cosmetics, "cueMint")
		check.truthy(Ledger.equipCosmetic(record, "cue", "cueMint"))
		check.equal(record.equipped.cue, "cueMint")
		check.truthy(Ledger.equipCosmetic(record, "cue", nil))
		check.equal(record.equipped.cue, nil)
		check.truthy(Ledger.equipCosmetic(record, "cue", "cueClassic"), "a default can be chosen")
	end)

	test("seen cosmetics lose their new marks", function()
		local record = SaveData.new()
		record.fresh = { "cueMint", "emoteClap" }
		Ledger.seenCosmetics(record, { "cueMint", 5, "nothing" })
		check.equal(#record.fresh, 1)
		check.equal(record.fresh[1], "emoteClap")
	end)

	test("the daily shop: the same offers all day, a new set the next, only items for sale", function()
		local day = DailyShop.day(NOW)
		local a, b = DailyShop.offers(day), DailyShop.offers(day)
		check.equal(#a, Config.Progress.Cosmetics.DailyCount)
		local ids = {}
		for i, offer in a do
			check.equal(offer.id, b[i].id, "same on every server")
			check.truthy(not ids[offer.id], "no repeats")
			ids[offer.id] = true
			check.equal(offer.price, DailyShop.price(offer.id), "no made-up discounts")
			check.truthy(DailyShop.has(day, offer.id))
		end
		local changed = false
		for d = day + 1, day + 5 do
			for i, offer in DailyShop.offers(d) do
				if offer.id ~= a[i].id then
					changed = true
				end
			end
		end
		check.truthy(changed, "the offers rotate")
		check.equal(DailyShop.endsAt(day) - NOW <= 86400, true)
		check.equal(DailyShop.price("cueAurora"), nil, "box-only items aren't sold")
		check.equal(DailyShop.price("cueClassic"), nil, "defaults aren't sold")
	end)

	test("free boxes come every GamesPerBox games, in turn", function()
		local every = Config.Progress.Boxes.GamesPerBox
		check.equal(Boxes.earned(every - 1), nil)
		check.equal(Boxes.earned(every), Boxes.ORDER[1])
		check.equal(Boxes.earned(every * 2), Boxes.ORDER[2])
		check.equal(Boxes.earned(every * (#Boxes.ORDER + 1)), Boxes.ORDER[1])
	end)

	test("cosmetics survive migration, unknown future ids included", function()
		local record = SaveData.migrate({
			version = 2,
			cosmetics = { "cueMint", "aFutureCue" },
			equipped = { cue = "cueMint" },
			boxes = { cueBox = 2, bad = -1 },
			fresh = { "cueMint" },
		})
		check.truthy(table.find(record.cosmetics, "aFutureCue") ~= nil, "never lost")
		check.equal(record.equipped.cue, "cueMint")
		check.equal(record.boxes.cueBox, 2)
		check.equal(record.boxes.bad, nil)
		check.equal(record.fresh[1], "cueMint")
		check.equal(record.stats.paidGames, 0, "the paid-games count starts at 0")
		check.equal(SaveData.migrate({ stats = { paidGames = 7 } }).stats.paidGames, 7, "and is kept")
	end)
	test("every cosmetic belongs to a known collection, and every collection has items to get", function()
		local known = {}
		for _, name in Cosmetics.COLLECTIONS do
			known[name] = 0
			check.truthy(Cosmetics.COLLECTION_LINES[name] ~= nil, `{name} has a line`)
		end
		for _, cosmetic in Cosmetics.LIST do
			check.truthy(known[cosmetic.collection] ~= nil, `{cosmetic.id}: {cosmetic.collection}`)
			if cosmetic.source ~= "default" then
				known[cosmetic.collection] += 1
			end
		end
		for name, count in known do
			check.truthy(count >= 3, `{name} has {count} items to get`)
		end
		-- Every kind can be bought directly, not only from boxes
		for _, kind in Cosmetics.KINDS do
			local shop = 0
			for _, cosmetic in Cosmetics.ofKind(kind) do
				if cosmetic.source == "shop" then
					shop += 1
				end
			end
			check.truthy(shop >= 3, `{kind}: {shop} in the shop`)
		end
	end)
end
