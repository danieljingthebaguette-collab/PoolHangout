--!strict
-- Geometry.cached: the aim indicator's layout, made once per set of table numbers (BUILD_PLAN Phase 5 phone pass).
local Config = require("../src/Shared/Config")
local Geometry = require("../src/Shared/Physics/Geometry")

return function(test, check)
	test("the same numbers give the same frozen layout, equal to a fresh build", function()
		local a = Geometry.cached(Config.Table)
		local b = Geometry.cached(table.clone(Config.Table))
		check.truthy(a == b, "reused")
		check.truthy(table.isfrozen(a) and table.isfrozen(a.rails) and table.isfrozen(a.rails[1]), "frozen")
		local fresh = Geometry.build(Config.Table)
		check.equal(#a.rails, #fresh.rails)
		for i, rail in fresh.rails do
			check.equal(a.rails[i].ax, rail.ax)
			check.equal(a.rails[i].by, rail.by)
		end
		for i, pocket in fresh.pockets do
			check.equal(a.pockets[i].radius, pocket.radius)
		end
		check.equal(a.headLineX, fresh.headLineX)
	end)

	test("new numbers (a test slider) build a new layout", function()
		local wider = table.clone(Config.Table)
		wider.CornerPocketMouth += 0.1
		local a, b = Geometry.cached(Config.Table), Geometry.cached(wider)
		check.truthy(a ~= b)
		check.truthy(b.pockets[1].radius > a.pockets[1].radius)
	end)

	test("build still makes a new, changeable layout every call (the physics' own)", function()
		local a, b = Geometry.build(Config.Table), Geometry.build(Config.Table)
		check.truthy(a ~= b and not table.isfrozen(a))
	end)
end
