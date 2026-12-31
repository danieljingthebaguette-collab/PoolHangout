--!strict
-- The end screen's award ribbons (Shared/Rules/Awards.luau).
local Awards = require("../src/Shared/Rules/Awards")

local function row(shots: number, kept: number, sunk: number, bestRun: number, fouls: number, nice: number): any
	return { shots = shots, kept = kept, sunk = sunk, bestRun = bestRun, fouls = fouls, nice = nice }
end

local function who(awards: { Awards.Award }, id: string): string
	local rows = {}
	for _, award in awards do
		if award.id == id then
			table.insert(rows, tostring(award.row))
		end
	end
	return table.concat(rows, ",")
end

return function(test, check)
	test("each award goes to the player with the best number", function()
		local awards = Awards.compute({ row(10, 8, 6, 4, 0, 2), row(9, 3, 2, 1, 3, 0) })
		check.equal(who(awards, "sharpshooter"), "1")
		check.equal(who(awards, "onARoll"), "1")
		check.equal(who(awards, "topPotter"), "1")
		check.equal(who(awards, "cleanCue"), "1")
		check.equal(who(awards, "trickShot"), "1")
		check.equal(who(awards, "workhorse"), "1")
	end)

	test("an award nobody reaches is left out, so a short game shows none", function()
		local awards = Awards.compute({ row(2, 1, 1, 1, 1, 0), row(2, 0, 0, 0, 1, 0) })
		check.equal(#awards, 0)
	end)

	test("a tie gives the award to everyone tied", function()
		local awards = Awards.compute({ row(8, 5, 4, 3, 1, 0), row(8, 5, 4, 3, 1, 0) })
		check.equal(who(awards, "onARoll"), "1,2")
		check.equal(who(awards, "topPotter"), "1,2")
		check.equal(who(awards, "workhorse"), "1,2")
	end)

	test("the minimums: 4 shots and 60% for sharpshooter, 5 foul-free shots for a clean cue", function()
		check.equal(who(Awards.compute({ row(3, 3, 0, 0, 0, 0) }), "sharpshooter"), "")
		check.equal(who(Awards.compute({ row(5, 2, 0, 0, 0, 0) }), "sharpshooter"), "")
		check.equal(who(Awards.compute({ row(5, 3, 0, 0, 0, 0) }), "sharpshooter"), "1")
		check.equal(who(Awards.compute({ row(4, 0, 0, 0, 0, 0) }), "cleanCue"), "")
		check.equal(who(Awards.compute({ row(5, 0, 0, 0, 0, 0) }), "cleanCue"), "1")
		check.equal(who(Awards.compute({ row(5, 0, 0, 0, 1, 0) }), "cleanCue"), "")
	end)

	test("awards come out in a fixed order, and every id is listed", function()
		local awards = Awards.compute({ row(10, 8, 6, 4, 0, 2) })
		local order = {}
		for _, award in awards do
			table.insert(order, award.id)
		end
		check.equal(table.concat(order, ","), table.concat(Awards.ids, ","))
		check.equal(#Awards.ids, 6)
	end)

	test("a row with no shots never divides by zero", function()
		local awards = Awards.compute({ row(0, 0, 0, 0, 0, 0) })
		check.equal(#awards, 0)
	end)
end
