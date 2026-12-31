--!strict
-- ShotStance.inReach: every spot a shooter can step off to, swept round a table, ends within the Join prompt's range
-- (BUILD_PLAN known issue, 2026-12-27: a corner step-off stood about 13.4 studs from a 12-stud prompt).
local Config = require("../src/Shared/Config")
local ShotStance = require("../src/Shared/ShotStance")

local halfX = Config.Table.Length / 2 + Config.Stance.TableEdge
local halfY = Config.Table.Width / 2 + Config.Stance.TableEdge
local clear = Config.Stance.Clear
local reach = math.sqrt(Config.Join.PromptDistance ^ 2 - Config.Join.PromptHeight ^ 2) - Config.Stance.ReachMargin

-- Every spot offTable gives, from a grid over and round the table
local function sweep(each: (ShotStance.Point) -> ())
	for x = -halfX - 3, halfX + 3, 0.25 do
		for y = -halfY - 3, halfY + 3, 0.25 do
			each(ShotStance.offTable(x, y, halfX, halfY, clear))
		end
	end
end

return function(test, check)
	test("today, a corner step-off is out of the prompt's range (the bug)", function()
		local worst = 0
		sweep(function(p)
			worst = math.max(worst, math.sqrt(p.x * p.x + p.y * p.y))
		end)
		check.truthy(worst > reach, `worst {worst}`)
	end)

	test("inReach brings every step-off spot within range and keeps it clear of the table", function()
		sweep(function(p)
			local q = ShotStance.inReach(p.x, p.y, halfX, halfY, clear, reach)
			check.truthy(q.x * q.x + q.y * q.y <= reach * reach + 1e-6, `({q.x}, {q.y}) out of reach`)
			local nearX, nearY = math.clamp(q.x, -halfX, halfX), math.clamp(q.y, -halfY, halfY)
			local gap = math.sqrt((q.x - nearX) ^ 2 + (q.y - nearY) ^ 2)
			check.truthy(gap >= clear - 1e-6, `({q.x}, {q.y}) only {gap} from the table`)
		end)
	end)

	test("the reach clears both rails, so a spot pulled in never comes closer than Clear", function()
		check.truthy(reach >= halfX + clear and reach >= halfY + clear, `reach {reach}`)
	end)

	test("a spot already in reach doesn't move", function()
		local q = ShotStance.inReach(0, halfY + clear, halfX, halfY, clear, reach)
		check.equal(q.x, 0)
		check.equal(q.y, halfY + clear)
	end)

	test("a reach shorter than a rail plus Clear keeps Clear and never throws", function()
		local short = halfY + clear - 0.5
		local q = ShotStance.inReach(0, halfY + 3, halfX, halfY, clear, short)
		check.equal(q.y, halfY + clear)
		local r = ShotStance.inReach(halfX + 3, 0, halfX, halfY, clear, halfX + clear - 0.5)
		check.equal(r.x, halfX + clear)
	end)

	test("the flag is off until Daniel OKs the feel", function()
		check.equal(Config.Stance.StepOffInReach, false)
	end)
end
