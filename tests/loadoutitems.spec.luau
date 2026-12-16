--!strict
local Config = require("../src/Shared/Config")
local Items = require("../src/Shared/Items")

return function(test, check)
	test("a full bar only gives abilities from its seat's loadout", function()
		local state = Items.new(2, { [1] = { "freeze", "oilSlick" } })
		for i = 0, 9 do
			local bar = state.bars[1]
			bar.slots = { false, false }
			bar.points = Config.Items.BarPoints
			Items.award(state, 1, function()
				return i / 10
			end)
			local got = bar.slots[1]
			check.truthy(got == "freeze" or got == "oilSlick", `roll {i / 10} gave {got}`)
		end
		-- Both loadout entries are reachable, each equally likely
		local low, high = Items.pool(state, 1)[1], Items.pool(state, 1)[2]
		check.equal(low, "freeze")
		check.equal(high, "oilSlick")
	end)

	test("a seat with no loadout (Coach) or an empty one draws from every item", function()
		local state = Items.new(2, { [2] = {} })
		check.equal(#Items.pool(state, 1), #Config.Items.List)
		check.equal(#Items.pool(state, 2), #Config.Items.List)
		check.equal(#Items.pool(Items.new(2), 1), #Config.Items.List, "no pools at all, as before")
	end)

	test("using an ability empties its slot but leaves the loadout as it was", function()
		local pool = { "powerShot" }
		local state = Items.new(2, { [1] = pool })
		Items.give(state, 1, "powerShot")
		state.bars[1].slots[1] = false
		check.equal(#Items.pool(state, 1), 1, "the game's copy of the loadout is untouched")
		check.equal(pool[1], "powerShot")
	end)
end
