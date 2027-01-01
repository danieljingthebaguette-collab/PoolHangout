--!strict
-- Big moments (step 4b), the parts with no Roblox services in them, so Lune tests them (tests/moments.spec.luau): which
-- of the server's banner messages are one, with its title and reason, and what its card shows at each instant.
-- BigMoment draws it.

local Moments = {}

export type Kind = "foul" | "result" | "callout"
export type Moment = { kind: Kind, title: string, reason: string, tag: string? }

-- "wrong ball first" → "Wrong ball first"
local function sentence(text: string): string
	return string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
end

-- A server message as a big moment, or nil for one that stays a plain banner ("Starting in 3", "Player2 left. ..."):
--   "Foul: wrong ball first. Player2 has ball in hand."  → FOUL! over "Wrong ball first · Player2 has ball in hand"
--   "Time's up. Player2 has ball in hand."               → TIME'S UP! over who's next
--   "Player1 wins: 8 in the called pocket"               → PLAYER1 WINS! over why
function Moments.parse(message: string): Moment?
	local why, after = string.match(message, "^Foul: (.-)%. (.+)$")
	if why and after then
		local rest = string.gsub(after, "%.$", "")
		return { kind = "foul", title = "FOUL!", reason = `{sentence(why)} · {rest}` }
	end
	local late = string.match(message, "^Time's up(.*)$")
	if late then
		-- ". Player2 has ball in hand." or " 2 times in a row: Player2 is out of the game. ..."
		local rest = string.gsub(string.gsub(late, "^[%.%s]+", ""), "%.$", "")
		return { kind = "foul", title = "TIME'S UP!", reason = sentence(rest) }
	end
	for _, verb in { "wins", "win", "loses" } do
		-- The last one in the message, so a player's own name can't pass for the verb
		local who, reason = string.match(message, `^(.+) {verb}: (.+)$`)
		if who and reason then
			return {
				kind = "result",
				title = string.upper(`{who} {verb}!`),
				reason = sentence(reason),
				tag = "GAME OVER",
			}
		end
	end
	return nil
end

export type Times = { BigLine: number, BigFlash: number, BigSettle: number, BigLetter: number }
export type Look = {
	line: number, -- the line wiping out from the middle, 0 to 1 of the card's width
	card: boolean, -- whether the card shows yet
	flash: number, -- how solid the flash over it is, 1 fading to 0
	settle: number, -- the brackets and the reason coming in, 0 to 1
	letters: number, -- how much of the title has typed on
	out: number, -- fading out at the end, 0 to 1
	done: boolean,
}

-- What the card shows `at` seconds in: the line, the flash, the settling, then the title typing on, and a fade over the
-- last `fade` seconds of `seconds`. With `reduced` motion everything is there at once.
-- `quick` (a callout, U30): the card and all its words at full contrast from the first frame, with only the line
-- wiping out, so a callout reads at once and never draws as a pale plate with faint words
function Moments.look(
	at: number,
	seconds: number,
	letters: number,
	times: Times,
	fade: number,
	reduced: boolean,
	quick: boolean?
): Look
	local out = math.clamp((at - (seconds - fade)) / fade, 0, 1)
	if reduced or quick then
		local line = if reduced then 1 else math.clamp(at / times.BigLine, 0, 1)
		return { line = line, card = true, flash = 0, settle = 1, letters = letters, out = out, done = at >= seconds }
	end
	local flashed = at - times.BigLine
	local settled = flashed - times.BigFlash
	local typed = math.floor((settled - times.BigSettle) / times.BigLetter + 1e-6)
	return {
		line = math.clamp(at / times.BigLine, 0, 1),
		card = flashed >= 0,
		flash = if flashed < 0 then 0 else 1 - math.clamp(flashed / times.BigFlash, 0, 1),
		settle = math.clamp(settled / times.BigSettle, 0, 1),
		letters = math.clamp(typed, 0, letters),
		out = out,
		done = at >= seconds,
	}
end

return Moments
