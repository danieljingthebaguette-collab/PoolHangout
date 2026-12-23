--!strict
-- Quick Play: which table a player asking for a 1v1 or a 2v2 game goes to. Pure, so Lune can test it; Server/
-- TableService gathers each table's state, asks this, then joins the player there the same way the table's own
-- prompt does, so every check the prompt makes still applies.
--
-- The choice: an open table of that mode where someone is already waiting, the fullest first, so games start sooner;
-- then an empty open table; only if there's neither, a seat a leaver left in a game going on ("Take seat"). Ties go to
-- the nearest table, then the lowest number, so the same state always gives the same answer.

local QuickPlay = {}

export type Status = "open" | "starting" | "playing" | "seat"
export type TableInfo = {
	name: string,
	number: number,
	mode: string, -- "1v1" or "2v2"
	status: Status, -- open: anyone can join; starting: the countdown; playing: a game, no free seat; seat: a free seat
	joined: number,
	seats: number,
	x: number,
	z: number,
}

-- The table for a player standing at (x, z) who wants a `mode` game, or nil and why not, in words for the player
function QuickPlay.pick(tables: { TableInfo }, mode: string, x: number, z: number): (TableInfo?, string?)
	local best: TableInfo? = nil
	local bestKey: { number }? = nil
	for _, info in tables do
		if info.mode ~= mode then
			continue
		end
		local rank: number
		if info.status == "open" and info.joined < info.seats then
			rank = if info.joined > 0 then 1 else 2
		elseif info.status == "seat" then
			rank = 3
		else
			continue
		end
		-- Compared in order: the rank, then fewer seats left to fill, then nearer, then the lower number
		local key = { rank, info.seats - info.joined, math.sqrt((info.x - x) ^ 2 + (info.z - z) ^ 2), info.number }
		local better = bestKey == nil
		if bestKey then
			for i = 1, #key do
				if key[i] ~= bestKey[i] then
					better = key[i] < bestKey[i]
					break
				end
			end
		end
		if better then
			best, bestKey = info, key
		end
	end
	if best then
		return best, nil
	end
	return nil, `Every {mode} table is busy right now. Try the other mode, or watch a game.`
end

-- The words a table shows in the Play panel's list, from its state
function QuickPlay.describe(info: TableInfo): string
	if info.status == "seat" then
		return "A seat is free"
	elseif info.status == "playing" then
		return "Playing"
	elseif info.status == "starting" then
		return "Starting"
	elseif info.joined > 0 then
		return `{info.joined}/{info.seats} waiting`
	end
	return "Open"
end

return QuickPlay
