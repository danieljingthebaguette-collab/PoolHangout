--!strict
-- The floor arrows' choice of table and their places (Client/OpenTable).
local OpenTable = require("../src/Client/OpenTable")

local function info(number: number, status: string, joined: number, x: number): OpenTable.TableInfo
	return { number = number, status = status, joined = joined, seats = 2, x = x, z = 0 }
end

local function pick(tables: { OpenTable.TableInfo }, current: number?): number?
	local best = OpenTable.nearest(tables, 0, 0, current, 5)
	return if best then best.number else nil
end

local LOOK = { Start = 4, Stop = 9, Gap = 3, Count = 6 }

return function(test, check)
	test("arrows: the nearest table that can be joined, never a full, starting or playing one", function()
		local tables =
			{ info(1, "playing", 2, 10), info(2, "starting", 2, 12), info(3, "open", 1, 30), info(4, "open", 0, 40) }
		check.equal(pick(tables), 3)
		check.equal(pick({ info(1, "open", 2, 10), info(2, "open", 0, 50) }), 2)
	end)

	test("arrows: a free seat in a game only when nothing is open, and nothing when every table is busy", function()
		check.equal(pick({ info(1, "seat", 1, 10), info(2, "open", 0, 50) }), 2)
		check.equal(pick({ info(2, "open", 0, 50), info(1, "seat", 1, 10) }), 2)
		check.equal(pick({ info(1, "seat", 1, 10), info(2, "playing", 2, 5) }), 1)
		check.equal(pick({ info(1, "playing", 2, 10) }), nil)
		check.equal(pick({}), nil)
	end)

	test("arrows: a tie goes to the lower number, and the one shown stays until another is clearly nearer", function()
		check.equal(pick({ info(5, "open", 0, 20), info(2, "open", 0, -20) }), 2)
		check.equal(pick({ info(1, "open", 0, 20), info(2, "open", 0, -17) }, 1), 1)
		check.equal(pick({ info(1, "open", 0, 20), info(2, "open", 0, -14) }, 1), 2)
	end)

	test("arrows: evenly spaced toward the table, clear of the player and of the table, and gone up close", function()
		for march = 0, 0.9, 0.1 do
			local spots = OpenTable.path(0, 0, 100, 0, march, LOOK)
			check.truthy(#spots >= 5 and #spots <= 6, `{#spots} arrows at {march}`)
			for i, spot in spots do
				check.truthy(spot.x >= 4 and spot.x <= 22 and spot.z == 0)
				check.truthy(spot.shown >= 0 and spot.shown <= 1)
				if i > 1 then
					check.near(spot.x - spots[i - 1].x, 3, 1e-9)
				end
			end
			for _, spot in OpenTable.path(0, 0, 20, 0, march, LOOK) do
				check.truthy(spot.x < 11, "clear of the table")
			end
			check.equal(#OpenTable.path(0, 0, 12, 0, march, LOOK), 0)
		end
		check.equal(#OpenTable.path(3, 3, 3, 3, 0, LOOK), 0)
	end)

	test("arrows: the floor is looked for once per square, not every frame", function()
		local looks = 0
		local floors = OpenTable.floors(1, 5, 1.2, function(x: number): number?
			looks += 1
			return if math.floor(x) >= 15 then nil else 2
		end)
		-- 5 seconds of a player standing still, at 60 frames a second: 6 arrows each frame, over 18 studs of floor
		for frame = 0, 299 do
			for _, spot in OpenTable.path(0, 0, 100, 0, frame / 72 % 1, LOOK) do
				check.equal(floors.at(spot.x, spot.z, 5, frame / 60), if math.floor(spot.x) >= 15 then nil else 2)
			end
		end
		-- A place with no floor is remembered too
		check.truthy(looks <= 20, `{looks} looks`)
	end)

	test("arrows: the floor is looked for again after a while, and on another level", function()
		local looks = 0
		local floors = OpenTable.floors(1, 5, 1.2, function(): number?
			looks += 1
			return 0
		end)
		floors.at(0.2, 0.2, 3, 0)
		floors.at(0.8, 0.8, 4, 1)
		check.equal(looks, 1)
		floors.at(0.2, 0.2, 5, 2)
		check.equal(looks, 2)
		floors.at(0.2, 0.2, 5, 7)
		check.equal(looks, 3)
		-- Squares either side of zero are their own
		floors.at(-0.2, 0.2, 5, 7)
		check.equal(looks, 4)
	end)

	test("arrows: the march loops without a jump", function()
		local last = OpenTable.path(0, 0, 100, 0, 0.9999, LOOK)
		local first = OpenTable.path(0, 0, 100, 0, 0, LOOK)
		-- One gap on, each arrow is where the next one starts; the leaving and arriving ones are faded out
		check.near(last[1].x, first[2].x, 0.01)
		check.near(last[1].shown, first[2].shown, 0.01)
		check.near(last[#last].shown, 0, 0.01)
		check.near(first[1].shown, 0, 1e-9)
	end)
end
