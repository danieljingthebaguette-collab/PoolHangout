--!strict
-- Quick Play's choice of table (Shared/Rules/QuickPlay.luau).
local QuickPlay = require("../src/Shared/Rules/QuickPlay")

local function info(number: number, mode: string, status: string, joined: number, x: number, z: number): any
	return {
		name = `Table{number}`,
		number = number,
		mode = mode,
		status = status,
		joined = joined,
		seats = if mode == "2v2" then 4 else 2,
		x = x,
		z = z,
	}
end

return function(test, check)
	test("someone waiting beats an empty table, even a nearer one", function()
		local tables = { info(1, "1v1", "open", 0, 0, 0), info(3, "1v1", "open", 1, 60, 0) }
		local picked = QuickPlay.pick(tables, "1v1", 0, 0)
		check.equal(picked and picked.name, "Table3")
	end)

	test("the fullest waiting table wins, then the nearest", function()
		local tables = {
			info(2, "2v2", "open", 1, 0, 0),
			info(4, "2v2", "open", 3, 90, 0),
			info(6, "2v2", "open", 3, 30, 0),
		}
		local picked = QuickPlay.pick(tables, "2v2", 0, 0)
		check.equal(picked and picked.name, "Table6")
	end)

	test("only the mode asked for, and never a table that's starting, full or playing", function()
		local tables = {
			info(1, "1v1", "starting", 2, 0, 0),
			info(3, "1v1", "playing", 2, 0, 0),
			info(5, "1v1", "open", 2, 0, 0), -- full: its countdown is about to start
			info(2, "2v2", "open", 0, 0, 0),
		}
		local picked, why = QuickPlay.pick(tables, "1v1", 0, 0)
		check.equal(picked, nil)
		check.truthy(why and why:find("1v1"), "says which mode is busy")
	end)

	test("a free seat in a game only when no table is open", function()
		local tables = { info(1, "1v1", "seat", 1, 0, 0), info(3, "1v1", "open", 0, 90, 0) }
		check.equal((QuickPlay.pick(tables, "1v1", 0, 0) :: any).name, "Table3")
		tables[2].status = "playing"
		check.equal((QuickPlay.pick(tables, "1v1", 0, 0) :: any).name, "Table1")
	end)

	test("ties go to the nearest, then the lowest number, whatever order the tables come in", function()
		local a, b, c =
			info(7, "1v1", "open", 0, 30, 0), info(3, "1v1", "open", 0, -30, 0), info(9, "1v1", "open", 0, 60, 0)
		check.equal((QuickPlay.pick({ a, b, c }, "1v1", 0, 0) :: any).name, "Table3")
		check.equal((QuickPlay.pick({ c, a, b }, "1v1", 0, 0) :: any).name, "Table3")
		check.equal((QuickPlay.pick({ c, a, b }, "1v1", 25, 0) :: any).name, "Table7")
	end)

	test("each state reads as words for the list", function()
		check.equal(QuickPlay.describe(info(1, "1v1", "open", 0, 0, 0)), "Open")
		check.equal(QuickPlay.describe(info(2, "2v2", "open", 3, 0, 0)), "3/4 waiting")
		check.equal(QuickPlay.describe(info(1, "1v1", "starting", 2, 0, 0)), "Starting")
		check.equal(QuickPlay.describe(info(1, "1v1", "playing", 2, 0, 0)), "Playing")
		check.equal(QuickPlay.describe(info(1, "1v1", "seat", 1, 0, 0)), "A seat is free")
	end)
end
