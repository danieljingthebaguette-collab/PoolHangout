--!strict
-- The rules behind the aim line's wrong-ball warning and the green rings under your balls (EightBall.legalFirstBall,
-- EightBall.isYours), and that the warning agrees with the server's wrong-ball foul in every case
local EightBall = require("../src/Shared/Rules/EightBall")

type Group = EightBall.Group

return function(test, check)
	test("on the break any ball is a legal first ball, and never the cue ball", function()
		for id = 1, 15 do
			check.truthy(EightBall.legalFirstBall(nil, false, true, id), `ball {id} on the break`)
		end
		check.equal(EightBall.legalFirstBall(nil, false, true, 0), false)
	end)

	test("an open table allows any ball but the 8", function()
		for id = 1, 15 do
			check.equal(EightBall.legalFirstBall(nil, false, false, id), id ~= 8, `ball {id}`)
		end
	end)

	test("with a group, only that group's balls are legal first", function()
		for id = 1, 15 do
			check.equal(EightBall.legalFirstBall("solids", false, false, id), id < 8, `solids, ball {id}`)
			check.equal(EightBall.legalFirstBall("stripes", false, false, id), id > 8, `stripes, ball {id}`)
		end
	end)

	test("on the 8, only the 8 is legal first", function()
		for id = 1, 15 do
			check.equal(EightBall.legalFirstBall("solids", true, false, id), id == 8, `ball {id}`)
		end
	end)

	test("yours: the group's balls, then only the 8; nothing on an open table; never the cue ball", function()
		for id = 0, 15 do
			check.equal(EightBall.isYours(nil, false, id), false, `open, ball {id}`)
			check.equal(EightBall.isYours("solids", false, id), id >= 1 and id <= 7, `solids, ball {id}`)
			check.equal(EightBall.isYours("stripes", false, id), id >= 9, `stripes, ball {id}`)
			check.equal(EightBall.isYours("stripes", true, id), id == 8, `on the 8, ball {id}`)
		end
	end)

	test("the warning and the server's wrong-ball foul agree for every first ball", function()
		-- A table with every ball up, and one with the solids all down, so side A (solids) is on the 8
		local full: { EightBall.Ball } = {}
		local solidsDown: { EightBall.Ball } = {}
		for id = 0, 15 do
			table.insert(full, { id = id, x = 0, y = 0, vx = 0, vy = 0 } :: any)
			table.insert(solidsDown, { id = id, x = 0, y = 0, vx = 0, vy = 0, pocket = if id >= 1 and id <= 7 then 1 else nil } :: any)
		end
		local cases: { { groups: EightBall.Groups, balls: { EightBall.Ball }, group: Group?, onEight: boolean } } = {
			{ groups = {}, balls = full, group = nil, onEight = false },
			{ groups = { A = "solids", B = "stripes" }, balls = full, group = "solids", onEight = false },
			{ groups = { A = "solids", B = "stripes" }, balls = solidsDown, group = "solids", onEight = true },
		}
		for n, case in cases do
			for first = 1, 15 do
				local outcome = EightBall.resolveShot(case.groups, "A", {
					isBreak = false,
					firstHit = first,
					dropped = {},
					railAfterHit = true,
					balls = case.balls,
				})
				local warned = not EightBall.legalFirstBall(case.group, case.onEight, false, first)
				check.equal(outcome.foul == "wrongBall", warned, `case {n}, first ball {first}`)
			end
		end
	end)
end
