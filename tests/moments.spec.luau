--!strict
-- Big moments (Client/Moments): which server messages become one, and the card's timing. The messages are the ones
-- src/Server/Match.luau sends.
local Config = require("../src/Shared/Config")
local Moments = require("../src/Client/Moments")

local TIMES = { BigLine = 0.1, BigFlash = 0.15, BigSettle = 0.1, BigLetter = 0.03 }

return function(test, check)
	local function parsed(message: string, kind: string, title: string, reason: string)
		local moment = Moments.parse(message)
		check.truthy(moment, message)
		check.equal((moment :: any).kind, kind, message)
		check.equal((moment :: any).title, title)
		check.equal((moment :: any).reason, reason)
	end

	test("moments: a foul says FOUL! over what it was and who has ball in hand", function()
		parsed(
			"Foul: wrong ball first. Player2 has ball in hand.",
			"foul",
			"FOUL!",
			"Wrong ball first · Player2 has ball in hand"
		)
		parsed(Config.Tutorial.CoachFoulText, "foul", "FOUL!", "Coach scratched on purpose · You have ball in hand")
	end)

	test("moments: a timeout says TIME'S UP!, removal included", function()
		parsed("Time's up. Player2 has ball in hand.", "foul", "TIME'S UP!", "Player2 has ball in hand")
		parsed("Time's up. Player2 breaks.", "foul", "TIME'S UP!", "Player2 breaks")
		parsed(
			"Time's up 2 times in a row: Player2 is out of the game. Player1 has ball in hand.",
			"foul",
			"TIME'S UP!",
			"2 times in a row: Player2 is out of the game. Player1 has ball in hand"
		)
	end)

	test("moments: a result names who won over why, for one, two or a solo loss", function()
		parsed("Player1 wins: 8 in the wrong pocket", "result", "PLAYER1 WINS!", "8 in the wrong pocket")
		parsed("Ann and Bo win: Cy left", "result", "ANN AND BO WIN!", "Cy left")
		parsed("Player1 loses: 8 in too early", "result", "PLAYER1 LOSES!", "8 in too early")
		parsed("Max wins: no wins: 8 in on a foul", "result", "MAX WINS: NO WINS!", "8 in on a foul")
	end)

	test("moments: everything else stays a plain banner", function()
		for _, message in
			{
				"Starting in 3",
				"Start called off: Player1 left.",
				"Player2 left. Anyone can take their seat at the table.",
				"Player1 plays on alone.",
				"Player3 took Player2's seat.",
				"Parried! Player1's ability was blocked.",
				Config.Tutorial.CoachPassText,
			}
		do
			check.equal(Moments.parse(message), nil, message)
		end
	end)

	test("moments: line, flash, settle, letters, then the fade, in that order", function()
		local function at(t: number)
			return Moments.look(t, 3, 5, TIMES, 0.3, false)
		end
		check.equal(at(0).card, false)
		check.near(at(0.05).line, 0.5, 1e-6)
		check.equal(at(0.05).card, false)
		check.near(at(0.1).flash, 1, 1e-6)
		check.equal(at(0.24).settle, 0)
		check.equal(at(0.34).letters, 0)
		check.equal(at(0.38).letters, 1)
		check.equal(at(0.5).letters, 5)
		check.equal(at(2.69).out, 0)
		check.near(at(2.85).out, 0.5, 1e-6)
		check.equal(at(2.9).done, false)
		check.equal(at(3).done, true)
	end)

	test("moments: a callout reads at full contrast from its first frame; only its line wipes out", function()
		local first = Moments.look(0, 3, 16, TIMES, 0.3, false, true)
		check.truthy(first.card and first.letters == 16 and first.settle == 1 and first.flash == 0)
		check.equal(first.line, 0)
		check.near(Moments.look(0.1, 3, 16, TIMES, 0.3, false, true).line, 1, 1e-6)
		check.equal(Moments.look(3, 3, 16, TIMES, 0.3, false, true).done, true)
	end)

	test("moments: reduced motion shows it all at once and still ends", function()
		local first = Moments.look(0, 3, 5, TIMES, 0.3, true)
		check.truthy(first.card and first.letters == 5 and first.settle == 1 and first.flash == 0)
		check.equal(Moments.look(3, 3, 5, TIMES, 0.3, true).done, true)
	end)
end
