--!nocheck
-- Joining, leaving and the tutorial's end, on the real Match, Balls, TableService and TutorialService (serverharness's
-- `tables`). Skipped in Studio, where there's no harness.
local Config = require("../src/Shared/Config")
local Geometry = require("../src/Shared/Physics/Geometry")
local Tutorial = require("../src/Shared/Rules/Tutorial")

local loaded, Harness = pcall(function()
	return require("./serverharness")
end)

return function(test, check)
	if not loaded then
		return
	end

	local function sentTo(h, name, player)
		local list = {}
		for _, message in h.sent do
			if message.remote == name and (message.player == player or not message.player) then
				table.insert(list, message.args)
			end
		end
		return list
	end
	local function noErrors(h)
		check.equal(#h.errors, 0, table.concat(h.errors, "; "))
	end
	-- Two players at a 1v1 table, its countdown on
	local function countdown()
		local h = Harness.new({ tables = { "1v1", "1v1" } })
		local a, b = h.join(1), h.join(2)
		h.advance(1)
		local t = h.workspace.Tables.Table1
		h.press(a, t)
		h.press(b, t)
		h.advance(1)
		check.equal(t:GetAttribute("Status"), "starting")
		return h, a, b, t
	end

	test("a Leave that calls a start off keeps that player off tables for 10 s", function()
		local h, a, b, t = countdown()
		h.fire("LeaveTable", a)
		check.equal(t:GetAttribute("Status"), "open")
		h.advance(9.9)
		h.press(a, t)
		check.equal(a:GetAttribute("JoinedTable"), nil, "back after 9.9 s")
		check.equal(t:GetAttribute("Joined"), 1)
		check.equal(b:GetAttribute("JoinedTable"), "Table1", "the other player stays joined")
		h.advance(0.2)
		h.press(a, t)
		check.equal(a:GetAttribute("JoinedTable"), "Table1", "still kept off after 10.1 s")
		check.equal(t:GetAttribute("Status"), "starting")
		noErrors(h)
	end)

	test("a Leave that calls nothing off waits 1 s", function()
		local h = Harness.new({ tables = { "1v1" } })
		local a = h.join(1)
		h.join(2)
		h.advance(1)
		local t = h.workspace.Tables.Table1
		h.press(a, t)
		check.equal(a:GetAttribute("JoinedTable"), "Table1")
		h.fire("LeaveTable", a)
		h.advance(0.9)
		h.press(a, t)
		check.equal(a:GetAttribute("JoinedTable"), nil, "back after 0.9 s")
		h.advance(0.2)
		h.press(a, t)
		check.equal(a:GetAttribute("JoinedTable"), "Table1", "still kept off after 1.1 s")
		noErrors(h)
	end)

	test("Play just after a Leave gets one refusal, however fast it's pressed, and no seat", function()
		local h, a = countdown()
		h.fire("LeaveTable", a)
		local before = #sentTo(h, "PlayRequest", a)
		h.advance(0.2)
		for _ = 1, 5 do
			h.fire("PlayRequest", a, "1v1")
			h.advance(0.1)
		end
		local answers = sentTo(h, "PlayRequest", a)
		check.equal(#answers - before, 1)
		check.truthy(type(answers[#answers][1]) == "string")
		check.equal(a:GetAttribute("JoinedTable"), nil)
		noErrors(h)
	end)

	-- Plays the first tutorial for real, up to the shot that sinks the 8 on its own step. Each pot is lined up by hand.
	local function toTheEight(options)
		options = options or {}
		options.tables, options.studio = { "1v1" }, true
		local h = Harness.new(options)
		local a = h.join(1)
		h.advance(1)
		h.fire("Tutorial", a, "ready")
		local room = h.workspace.TutorialRooms.TutorialRoom1
		local t = room.TutorialTable1
		local Balls = h.require("Server/Balls")
		h.press(a, t)
		h.advance(1)
		local layout = Geometry.build(Config.Table)
		local function step()
			local list = sentTo(h, "Tutorial", a)
			return Tutorial.ESSENTIAL_STEPS[list[#list][1]].id
		end
		local function turn()
			local list = sentTo(h, "TurnStarted", a)
			return list[#list]
		end
		local function wait()
			for _ = 1, 400 do
				if not Balls.isRolling(t) and turn()[2] == a then
					return
				end
				h.advance(0.1)
			end
			error("the player's turn never came")
		end
		-- Straight at ball `id`, or a soft shot at nothing much
		local function shoot(id, power, place)
			wait()
			h.advance(1)
			local cue, ball
			for _, each in Balls.get(t) do
				cue = if each.id == 0 then each else cue
				ball = if each.id == id then each else ball
			end
			local dx, dy = ball.x - cue.x, ball.y - cue.y
			local pocket, best = nil, math.huge
			for i, each in layout.pockets do
				local far = (each.x - ball.x) ^ 2 + (each.y - ball.y) ^ 2
				if far < best then
					pocket, best = i, far
				end
			end
			h.fire(
				"RequestShot",
				a,
				dx,
				dy,
				power,
				if place then cue.x else nil,
				if place then cue.y else nil,
				if turn()[5] then pocket else nil
			)
		end
		local function pot()
			wait()
			local groups = turn()[6]
			local balls = Tutorial.easyPot(
				Balls.get(t),
				groups.A,
				layout.pockets,
				Config.Table.Length,
				Config.Table.Width,
				Config.Table.BallRadius,
				Config.Tutorial.EasyFromPocket,
				Config.Tutorial.EasyCueBehind
			)
			Balls.place(t, balls)
			local cue, target, best = nil, nil, math.huge
			for _, each in balls do
				cue = if each.id == 0 then each else cue
			end
			for _, each in balls do
				local far = (each.x - cue.x) ^ 2 + (each.y - cue.y) ^ 2
				if each.id ~= 0 and each.id ~= 8 and not each.pocket and far < best then
					target, best = each.id, far
				end
			end
			shoot(target, 0.3)
			h.advance(0.5)
		end
		shoot(1, 1)
		h.advance(0.5)
		h.fire("Tutorial", a, "viewToggled")
		for _ = 1, 12 do
			wait()
			local now = step()
			if now == "eight" then
				break
			elseif now == "ballInHand" then
				if turn()[3] then
					shoot(1, 0, true)
				else
					-- A soft shot that misses everything it should hit, to end the turn
					shoot(8, 0)
				end
				h.advance(0.5)
			else
				pot()
			end
		end
		check.equal(step(), "eight")
		wait()
		h.advance(2)
		return h, a, t, room, function()
			shoot(8, 0.3)
		end
	end

	test("the tutorial's legal 8 opens no end screen and leaves no game running, then the abilities start", function()
		local h, a, _, room, sinkEight = toTheEight()
		check.equal(#sentTo(h, "GameOver", a), 0)
		check.equal(h.listening("RequestShot"), 1)
		sinkEight()
		for _ = 1, 200 do
			if h.PlayerData.get(a).tutorial.done then
				break
			end
			h.advance(0.05)
		end
		check.truthy(h.PlayerData.get(a).tutorial.done, "the 8 didn't finish the pool course")
		check.equal(#sentTo(h, "GameOver", a), 0, "an end screen opened")
		check.equal(h.listening("RequestShot"), 0, "the pool game is still listening for shots")
		h.advance(Config.Tutorial.EndSeconds + 1)
		check.equal(a:GetAttribute("TutorialCourse"), "abilities")
		check.equal(room.Parent, h.workspace.TutorialRooms, "the room is still there")
		check.equal(h.listening("RequestShot"), 1, "the ability course has its game")
		check.equal(#sentTo(h, "GameOver", a), 0)
		noErrors(h)
	end)
end
