--!strict
-- The lodge's table layout: names, modes, spacing, the join prompts' and banners' reach, and the spawn area.
local Config = require("../src/Shared/Config")
local TableLayout = require("../src/Shared/TableLayout")

return function(test, check)
	local slots = TableLayout.slots()
	local halfX, halfZ = TableLayout.reach()
	local room = TableLayout.room()

	test("every spot has a unique name, 12 built: 8 × 1v1 and 4 × 2v2", function()
		check.equal(#slots, Config.Lodge.Capacity)
		local names, built, oneVOne = {}, 0, 0
		for _, slot in slots do
			check.truthy(not names[slot.name], "unique name " .. slot.name)
			names[slot.name] = true
			if slot.built then
				built += 1
				if slot.mode == "1v1" then
					oneVOne += 1
				end
			end
		end
		check.equal(built, 12)
		check.equal(oneVOne, 8)
		check.equal(slots[1].name, "Table1")
		check.equal(slots[1].mode, "1v1", "the physics test mode's table")
		check.equal(slots[2].mode, "2v2")
	end)

	test("the built tables stand in four rows of three, 30 × 26 apart, two on each side of the aisle", function()
		local xs, zs = {}, {}
		for _, slot in slots do
			if slot.built then
				xs[slot.x] = true
				zs[slot.z] = true
			end
		end
		check.truthy(xs[-30] and xs[0] and xs[30], "columns at -30, 0, 30")
		check.truthy(zs[-13] and zs[13] and zs[-39] and zs[39], "rows at ±13 and ±39")
		local count = 0
		for _ in zs do
			count += 1
		end
		check.equal(count, 4, "no other rows")
	end)

	test("no two spots' tables, seats and shooters overlap, every spot included", function()
		for i = 1, #slots do
			for j = i + 1, #slots do
				local a, b = slots[i], slots[j]
				local apart = math.abs(a.x - b.x) >= 2 * halfX or math.abs(a.z - b.z) >= 2 * halfZ
				check.truthy(apart, `{a.name} and {b.name} overlap`)
			end
		end
	end)

	test("two join prompts are never in range at the same spot", function()
		local reach = Config.Join.PromptDistance
		for i = 1, #slots do
			for j = i + 1, #slots do
				local a, b = slots[i], slots[j]
				check.truthy(math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) > 2 * reach, `{a.name}/{b.name}`)
			end
		end
	end)

	test("a table's banners reach its seats and rails but no other table's seats", function()
		local banner = Config.Join.BannerDistance
		local seatZ = Config.Table.Width / 2 + Config.Stance.TableEdge + Config.Stance.Clear
		local railEndX = Config.Table.Length / 2 + Config.Stance.TableEdge + Config.Stance.Clear
		check.truthy(seatZ < banner, "own seats")
		check.truthy(railEndX < banner, "own end rails")
		for _, a in slots do
			for _, b in slots do
				if a ~= b then
					for _, seat in { { 0, seatZ }, { 0, -seatZ }, { 3, seatZ }, { -3, -seatZ } } do
						local d = math.sqrt((a.x + seat[1] - b.x) ^ 2 + (a.z + seat[2] - b.z) ^ 2)
						check.truthy(d > banner, `{a.name}'s seat sees {b.name}'s banners`)
					end
				end
			end
		end
	end)

	test("the spawn is out of every table's prompt and banner range, reserved spots included", function()
		local clear = math.max(Config.Join.PromptDistance, Config.Join.BannerDistance)
		for _, slot in slots do
			local d = math.sqrt((slot.x - room.spawnX) ^ 2 + (slot.z - room.spawnZ) ^ 2)
			check.truthy(d > clear + 10, `{slot.name} is {d} studs from the spawn`)
			check.truthy(slot.x - halfX > room.dividerX, `{slot.name} reaches into the spawn area`)
		end
	end)

	test(
		"the room holds every built table's reach with the walkway, and is about 122 × 107 (two more rows than the 122 × 56 of 6 tables)",
		function()
			for _, slot in slots do
				if slot.built then
					check.truthy(slot.x - halfX >= room.dividerX + Config.Lodge.Walkway - 1e-9, slot.name .. " west")
					check.truthy(slot.x + halfX <= room.maxX - Config.Lodge.Walkway + 1e-9, slot.name .. " east")
					check.truthy(
						math.abs(slot.z) + halfZ <= room.maxZ - Config.Lodge.Walkway + 1e-9,
						slot.name .. " sides"
					)
				end
			end
			check.near(room.maxX - room.minX, 122, 1)
			check.near(room.maxZ - room.minZ, 107.2, 1)
			check.equal(room.spawnZ, 0, "the spawn faces the central aisle")
		end
	)
end
