--!nocheck
-- Server/Analytics: the funnels' names, that it's off by default, and what a new player's path logs. Skipped in
-- Studio, where there's no harness (tests/serverharness).
local Config = require("../src/Shared/Config")

local loaded, Harness = pcall(function()
	return require("./serverharness")
end)

return function(test, check)
	test("analytics is off until Daniel agrees", function()
		check.equal(Config.Data.Analytics, false)
	end)
	if not loaded then
		return
	end

	local function start(options, on)
		local saved = Config.Data.Analytics
		Config.Data.Analytics = on ~= false
		return Harness.new(options), function()
			Config.Data.Analytics = saved
		end
	end
	-- Runs `fn` with a server that has analytics started and turned on (or not), then turns it back off
	local function with(options, on, fn)
		local h, done = start(options, on)
		local ok, problem = pcall(function()
			local analytics = h.require("Server/Analytics")
			analytics.start()
			fn(h, analytics)
			check.equal(#h.errors, 0, "server errors: " .. table.concat(h.errors, "; "))
		end)
		done()
		if not ok then
			error(problem, 0)
		end
	end
	-- The onboarding steps logged so far, like "1 3 4"
	local function onboarding(h)
		local steps = {}
		for _, event in h.analytics do
			if event.call == "LogOnboardingFunnelStepEvent" then
				table.insert(steps, event.args[1])
			end
		end
		return table.concat(steps, " ")
	end
	local function game(a, b)
		return {
			id = "g" .. math.random(1, 1e9),
			seconds = 300,
			winner = "A",
			bot = false,
			seats = {
				{ player = a, side = "A", shots = 9, sunk = 3, present = true, used = {} },
				{ player = b, side = "B", shots = 9, sunk = 3, present = true, used = {} },
			},
		}
	end

	test("the funnels' steps are the agreed list, within Roblox's limits", function()
		with(nil, true, function(_, analytics)
			check.equal(
				table.concat(analytics.ONBOARDING, ", "),
				"Joined, Tutorial over, First game started, First game finished, Second game started"
			)
			check.equal(
				table.concat(analytics.COURSES.pool.steps, ", "),
				"join, breakShot, groups, keepShooting, ballInHand, view, eight"
			)
			check.equal(table.concat(analytics.COURSES.abilities.steps, ", "), "charges, select, enhancer")
		end)
	end)

	test("off, or in Studio, nothing is ever sent", function()
		for _, case in { { nil, false }, { { studio = true }, true } } do
			with(case[1], case[2], function(h, analytics)
				local a, b = h.join(1), h.join(2)
				h.advance(1)
				analytics.tutorialStep(a, "pool", 2)
				analytics.tutorialEnded(a, "pool", false)
				analytics.gameStarted({ a, b })
				h.finished(game(a, b))
				h.advance(1)
				check.equal(#h.analytics, 0)
			end)
		end
	end)

	test("a new player's path: each step once, in order, and nothing after the second game", function()
		with(nil, true, function(h, analytics)
			local a, b = h.join(1), h.join(2)
			h.advance(1)
			h.PlayerData.get(b).stats.realGames = 12
			analytics.tutorialEnded(a, "pool", true)
			for _ = 1, 3 do
				analytics.gameStarted({ a, b })
				h.finished(game(a, b))
				h.advance(1)
			end
			local mine = {}
			for _, event in h.analytics do
				if event.call == "LogOnboardingFunnelStepEvent" and event.player == a then
					table.insert(mine, `{event.args[1]} {event.args[2]}`)
				end
			end
			check.equal(
				table.concat(mine, ", "),
				"1 Joined, 2 Tutorial over, 3 First game started, 4 First game finished, 5 Second game started"
			)
		end)
	end)

	test("winning the tutorial's game against Coach isn't a first game", function()
		with(nil, true, function(h, analytics)
			local a, b = h.join(1), h.join(2)
			h.advance(1)
			local coached = game(a, b)
			coached.bot = true
			coached.seats[2] = nil
			h.finished(coached)
			h.advance(1)
			analytics.gameStarted({ a })
			check.equal(onboarding(h), "1 1 3", "both joined, then a's first game")
		end)
	end)

	test("skipping the tutorial doesn't count its steps as done", function()
		with(nil, true, function(h, analytics)
			local a = h.join(1)
			h.advance(1)
			analytics.tutorialStep(a, "pool", 1)
			analytics.tutorialStep(a, "pool", 3)
			analytics.tutorialStep(a, "pool", 3)
			analytics.tutorialEnded(a, "pool", false)
			local steps, session, ended = {}, nil, nil
			for _, event in h.analytics do
				if event.call == "LogFunnelStepEvent" then
					check.equal(event.args[1], "Tutorial")
					session = session or event.args[2]
					check.equal(event.args[2], session, "one session")
					table.insert(steps, event.args[3] .. " " .. event.args[4])
				elseif event.call == "LogCustomEvent" then
					ended = event.args
				end
			end
			check.equal(table.concat(steps, ", "), "1 join, 2 breakShot, 3 groups")
			check.equal(ended[1], "TutorialEnded")
			check.equal(ended[2], 3)
			check.equal(ended[3].CustomField01, "pool")
			check.equal(ended[3].CustomField02, "skipped")
			check.equal(onboarding(h), "1 2")
		end)
	end)

	test("a returning player, or one whose record couldn't load, never looks new", function()
		with(nil, true, function(h, analytics)
			h.store.data.player_1 = { version = 4, stats = { games = 5, realGames = 5 } }
			local back = h.join(1)
			h.advance(1)
			h.store.down = true
			local unknown = h.join(2)
			h.advance(60)
			analytics.gameStarted({ back, unknown })
			h.advance(1)
			check.equal(#h.analytics, 0)
		end)
	end)

	test("analytics failing never reaches the game", function()
		with({ analyticsDown = true }, true, function(h, analytics)
			local a, b = h.join(1), h.join(2)
			h.advance(1)
			analytics.tutorialEnded(a, "pool", true)
			analytics.gameStarted({ a, b })
			h.finished(game(a, b))
			h.advance(1)
			check.truthy(h.PlayerData.get(a).coins > 0, "the game still paid")
		end)
	end)
end
