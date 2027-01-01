--!strict
-- The end screen's ribbons and rematch score (Client/EndLines), against the server's own awards (Rules/Awards).
local fs = require("@lune/fs")
local Awards = require("../src/Shared/Rules/Awards")
local EndLines = require("../src/Client/EndLines")

-- Theme needs Roblox's Color3, so its words are read from the source
local source = string.gsub(fs.readFile("src/Shared/Theme.luau"), "\r\n", "\n")
local from = assert(string.find(source, "\n\tAwards = {\n", 1, true), "Theme.Awards")
local section = string.sub(source, from, (assert(string.find(source, "\n\t},\n", from, true))))
local words: EndLines.Words = {}
for id, title, reason in string.gmatch(section, '(%a+) = { Title = "([^"]+)", Reason = "([^"]+)" }') do
	words[id] = { Title = title, Reason = reason }
end

local function row(shots: number, kept: number, sunk: number, bestRun: number, fouls: number, nice: number): any
	return { shots = shots, kept = kept, sunk = sunk, bestRun = bestRun, fouls = fouls, nice = nice, awards = {} }
end

return function(test, check)
	test("the end card's title says the winner's name once", function()
		check.equal(
			EndLines.headline("Ann wins: Ann sank the 8 in the called pocket"),
			"Ann wins! Sank the 8 in the called pocket"
		)
		check.equal(EndLines.headline("Ann and Bo win: Ann and Bo sank it"), "Ann and Bo win! Sank it")
		-- Another name in the reason, or no name at all, stays as the server said it
		check.equal(
			EndLines.headline("Ann wins: Bo sank the 8 in the wrong pocket"),
			"Ann wins: Bo sank the 8 in the wrong pocket"
		)
		check.equal(EndLines.headline("Bo wins: Ann left"), "Bo wins: Ann left")
		check.equal(EndLines.headline("Ann loses: sank the 8 too early"), "Ann loses: sank the 8 too early")
	end)

	test("no WORKHORSE ribbon: a count of shots is not an award", function()
		check.equal(words.workhorse, nil)
	end)

	test("ribbons: every award the server can give has words in Theme but workhorse, and nothing else does", function()
		for _, id in Awards.ids do
			check.truthy(id == "workhorse" or words[id], `no words for {id}`)
		end
		for id in words do
			check.truthy(table.find(Awards.ids, id), `{id} isn't an award`)
		end
	end)

	test("ribbons: only what the rows carry, in the awards' order, with their own numbers filled in", function()
		local rows = { row(8, 6, 7, 4, 0, 0), row(6, 1, 1, 1, 2, 1) }
		local names = { "Ann", "Bo" }
		check.equal(#EndLines.ribbons(rows, names, Awards.ids, words), 0)
		local expected = 0
		for _, award in Awards.compute(rows) do
			table.insert(rows[award.row].awards, award.id)
			-- workhorse is still given by the server, but shows no ribbon
			expected += if award.id == "workhorse" then 0 else 1
		end
		check.truthy(expected > 0)
		local ribbons = EndLines.ribbons(rows, names, Awards.ids, words)
		check.equal(#ribbons, expected)
		for _, ribbon in ribbons do
			check.equal(string.find(ribbon.reason, "[{}]"), nil)
		end
		check.equal(ribbons[1].id, "sharpshooter")
		check.truthy(string.find(ribbons[1].reason, "Ann: 75%", 1, true), ribbons[1].reason)
	end)

	test("ribbons: tied players share one, and an unknown or missing award shows nothing", function()
		local rows = { row(5, 1, 1, 1, 0, 0), row(6, 1, 1, 1, 0, 0) }
		rows[1].awards, rows[2].awards = { "cleanCue", "someday" }, { "cleanCue" }
		local ribbons = EndLines.ribbons(rows, { "Ann", "Bo" }, Awards.ids, words)
		check.equal(#ribbons, 1)
		check.truthy(string.find(ribbons[1].reason, "Ann, Bo: ", 1, true), ribbons[1].reason)
		rows[1].awards = nil
		check.equal(#EndLines.ribbons({ rows[1] }, { "Ann" }, Awards.ids, words), 0)
	end)

	test(
		"score: counts through rematches, and starts again for new players or a game nobody asked again for",
		function()
			local score = EndLines.score(nil, false, "x", "A")
			check.equal(score.games, 1)
			score = EndLines.score(score, true, "x", "B")
			score = EndLines.score(score, true, "x", "A")
			check.equal(score.games, 3)
			check.equal(score.A, 2)
			check.equal(score.B, 1)
			check.equal(EndLines.score(score, true, "y", "A").games, 1)
			local again = EndLines.score(score, false, "x", "B")
			check.equal(again.games, 1)
			check.equal(again.A, 0)
			check.equal(again.B, 1)
		end
	)

	test("a kept payment is only for its own table, and only while fresh", function()
		check.truthy(EndLines.paidFor("Table3", 100, "Table3", 102, 5))
		check.equal(EndLines.paidFor("Table3", 100, "Table4", 102, 5), false)
		check.equal(EndLines.paidFor(nil, 100, "Table3", 102, 5), false)
		check.equal(EndLines.paidFor("Table3", 100, "Table3", 105, 5), false)
		check.equal(EndLines.paidFor("Table3", 100, "Table3", 99, 5), false)
	end)
end
