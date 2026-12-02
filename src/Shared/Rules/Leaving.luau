--!strict
-- Who plays for each seat once players leave, and when that decides the game: GAME_SPEC's "Leaving". Pure Luau, so
-- Lune can test it; Match keeps the players, timers and remotes, and every way of leaving goes through here.
--
-- Each seat is in one of four states:
--   "in"   its player is playing
--   "left" its player pressed Leave: they gave up, and nobody can take the seat
--   "open" its player left the server or was removed after too many timeouts, under OpenSpotWaitSeconds ago: anyone
--          may take the seat, and on its turn the game waits for them
--   "gone" open for longer than that: still free to take, but on its turn a 2v2 teammate plays for it

local EightBall = require("./EightBall")

export type State = "in" | "left" | "open" | "gone"

local Leaving = {}

-- A seat on the same side as this one (seats alternate sides in turn order)
local function sameSide(a: number, b: number): boolean
	return a % 2 == b % 2
end

-- Who shoots for `seat`: the seat itself while its player is in; for a seat whose player left or is gone, a teammate
-- still in. Nil when the game waits: the seat is open (someone may still take it), or nobody on its side is in.
function Leaving.shooterSeat(seat: number, states: { [number]: State }, count: number): number?
	local state = states[seat]
	if state == "in" then
		return seat
	elseif state == "open" then
		return nil
	end
	for other = 1, count do
		if other ~= seat and sameSide(other, seat) and states[other] == "in" then
			return other
		end
	end
	return nil
end

-- A side: "playing" with a player still in, "waiting" while none is but a seat of theirs is open, otherwise "out"
function Leaving.sideStatus(
	states: { [number]: State },
	count: number,
	side: EightBall.Side
): "playing" | "waiting" | "out"
	local waiting = false
	for seat = 1, count do
		if (seat % 2 == 1) == (side == "A") then
			if states[seat] == "in" then
				return "playing"
			end
			waiting = waiting or states[seat] == "open"
		end
	end
	return if waiting then "waiting" else "out"
end

-- What the seats decide: "reset" once no player is left in at all (`human` marks the seats a real player holds, so
-- Coach alone doesn't keep a table going), a side's win once the other side is out, or nil while the game goes on
function Leaving.verdict(
	states: { [number]: State },
	count: number,
	human: { [number]: boolean }
): EightBall.Side | "reset" | nil
	local anyone = false
	for seat = 1, count do
		anyone = anyone or (states[seat] == "in" and human[seat] == true)
	end
	if not anyone then
		return "reset"
	end
	local a, b = Leaving.sideStatus(states, count, "A"), Leaving.sideStatus(states, count, "B")
	if a == "out" and b ~= "out" then
		return "B"
	elseif b == "out" and a ~= "out" then
		return "A"
	elseif a == "out" and b == "out" then
		return "reset"
	end
	return nil
end

-- The seat a player pressing "Take seat" gets: the one the game is waiting on if it's free, else the first open
-- seat, else the first gone one. Nil when none is free.
function Leaving.seatToTake(states: { [number]: State }, count: number, waitingOn: number?): number?
	if waitingOn and (states[waitingOn] == "open" or states[waitingOn] == "gone") then
		return waitingOn
	end
	for _, wanted in { "open", "gone" } do
		for seat = 1, count do
			if states[seat] == wanted then
				return seat
			end
		end
	end
	return nil
end

-- A player's shot clock ran out: their timeouts in a row so far, and whether that removes them
function Leaving.afterTimeout(inRow: number?, limit: number): (number, boolean)
	local count = (inRow or 0) + 1
	return count, count >= limit
end

-- Whether every seat is still held by its own player, which a rematch needs
function Leaving.allIn(states: { [number]: State }, count: number): boolean
	for seat = 1, count do
		if states[seat] ~= "in" then
			return false
		end
	end
	return true
end

return Leaving
