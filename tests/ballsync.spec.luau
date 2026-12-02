--!strict
-- Which server ball messages a screen applies: the rule that keeps every screen on the server's latest balls.
local BallSync = require("../src/Shared/BallSync")

-- A screen's view of the messages: plays them through BallSync like Client/TableView does and records what it shows
local function screen()
	local applied: { [string]: number } = {}
	local shown: { [string]: string } = {}
	local replaying: { [string]: number? } = {}
	local self = {}
	function self.shotStarted(tableName: string, serial: number)
		if BallSync.newer(applied[tableName], serial) then
			applied[tableName] = serial
			replaying[tableName] = serial
		end
	end
	function self.placed(tableName: string, serial: number, what: string)
		if BallSync.newer(applied[tableName], serial) then
			applied[tableName] = serial
			replaying[tableName] = nil
			shown[tableName] = what
		end
	end
	-- A replay finishing on its own only draws if it's still the latest thing this screen applied
	function self.replayEnds(tableName: string, serial: number, what: string)
		if replaying[tableName] == serial and applied[tableName] == serial then
			shown[tableName] = what
			replaying[tableName] = nil
		end
	end
	self.shown, self.applied, self.replaying = shown, applied, replaying
	return self
end

return function(test, check)
	test("only newer numbers are applied", function()
		check.truthy(BallSync.newer(nil, 1), "the first message")
		check.truthy(BallSync.newer(4, 5), "newer")
		check.truthy(not BallSync.newer(5, 5), "the same message twice")
		check.truthy(not BallSync.newer(6, 5), "an older message")
	end)

	test("a malformed number is never applied", function()
		for _, bad in { 0, -1, 1.5, 0 / 0, math.huge, "7", nil :: any, {} :: any } do
			check.truthy(not BallSync.newer(nil, bad), `{bad}`)
		end
	end)

	test("D1: a player leaving mid-roll leaves the other screen on the fresh rack", function()
		local s = screen()
		s.placed("Table1", 1, "rack A")
		s.shotStarted("Table1", 2) -- the leaver's shot starts rolling
		-- They leave: the server finishes the shot (its result) and re-racks right after
		s.placed("Table1", 3, "shot result")
		s.placed("Table1", 4, "rack B")
		-- This screen's replay of the old shot finishing late must not draw over the rack
		s.replayEnds("Table1", 2, "old shot's last frame")
		check.equal(s.shown.Table1, "rack B")
		-- The shot's result delivered again, late, changes nothing
		s.placed("Table1", 3, "shot result")
		check.equal(s.shown.Table1, "rack B")
		check.equal(s.replaying.Table1, nil, "no replay left running")
	end)

	test("a late ShotStarted for an old shot doesn't restart a replay over a newer rack", function()
		local s = screen()
		s.placed("Table1", 4, "rack")
		s.shotStarted("Table1", 2)
		check.equal(s.replaying.Table1, nil)
		check.equal(s.shown.Table1, "rack")
	end)

	test("a normal shot: the replay draws, then the result", function()
		local s = screen()
		s.placed("Table1", 1, "rack")
		s.shotStarted("Table1", 2)
		s.replayEnds("Table1", 2, "last frame")
		check.equal(s.shown.Table1, "last frame")
		s.placed("Table1", 3, "result")
		check.equal(s.shown.Table1, "result")
	end)

	test("tables keep their own numbers, so one table's messages never block another's", function()
		local s = screen()
		s.placed("Table1", 9, "Table1 rack")
		s.placed("Table3", 1, "Table3 rack")
		s.shotStarted("Table3", 2)
		s.placed("Table3", 3, "Table3 result")
		check.equal(s.shown.Table1, "Table1 rack")
		check.equal(s.shown.Table3, "Table3 result")
	end)

	test("a screen that joins late takes whatever number comes first", function()
		local s = screen()
		s.placed("Table1", 57, "current balls")
		check.equal(s.shown.Table1, "current balls")
	end)

	test("a shot this screen predicted puts the balls back only if nothing newer arrived", function()
		check.truthy(BallSync.mayRestorePrediction(3, 3), "the server never started it and nothing else came")
		check.truthy(not BallSync.mayRestorePrediction(3, 4), "a rack arrived meanwhile: keep the rack")
		check.truthy(BallSync.mayRestorePrediction(nil, nil), "nothing applied yet")
	end)
end
