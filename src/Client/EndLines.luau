--!strict
-- What the end screen's ribbons and rematch score say, with no Roblox services, so Lune tests it
-- (tests/endlines.spec.luau). It only words what the server's end screen message carries (Rules/Awards chose each
-- award), and counts the games these same players have played in a row through Rematch.

local EndLines = {}

export type Row = {
	shots: number,
	kept: number,
	sunk: number,
	bestRun: number,
	fouls: number,
	awards: { string }?,
}
export type Words = { [string]: { Title: string, Reason: string } }
export type Ribbon = { id: string, title: string, reason: string }

-- A ribbon for each award in `rows`, in `order`: its title, then who earned it and why. `names` has each row's player.
-- Players tied for one share its ribbon; an award with no words yet is left out. In a reason, {sunk}, {bestRun},
-- {shots} and {accuracy} are the row's own numbers.
-- The end card's title from the server's result (Match: "Ann wins: Ann sank the 8 in the called pocket"), without
-- saying the name twice: "Ann wins! Sank the 8 in the called pocket". Anything else is kept as it is.
function EndLines.headline(text: string): string
	local who, verb, why = string.match(text, "^(.-) (wins?): (.+)$")
	if not (who and verb and why) or string.sub(why, 1, #who + 1) ~= who .. " " then
		return text
	end
	local rest = string.sub(why, #who + 2)
	return `{who} {verb}! {string.upper(string.sub(rest, 1, 1))}{string.sub(rest, 2)}`
end

function EndLines.ribbons(rows: { Row }, names: { string }, order: { string }, words: Words): { Ribbon }
	local ribbons: { Ribbon } = {}
	for _, id in order do
		local said = words[id]
		local who: { string } = {}
		local first: Row? = nil
		for i, row in rows do
			if row.awards and table.find(row.awards, id) then
				table.insert(who, names[i])
				first = first or row
			end
		end
		if said and first then
			local values: { [string]: string } = {
				sunk = tostring(first.sunk),
				bestRun = tostring(first.bestRun),
				shots = tostring(first.shots),
				accuracy = `{if first.shots > 0 then math.round(first.kept / first.shots * 100) else 0}%`,
			}
			local why = string.gsub(said.Reason, "{(%a+)}", values)
			table.insert(ribbons, { id = id, title = said.Title, reason = `{table.concat(who, ", ")}: {why}` })
		end
	end
	return ribbons
end

-- The score between the same players since they first met at the table, and who they are
export type Score = { players: string, games: number, A: number, B: number }

-- The score after a game `winner` won. It goes on from `before` only if this game was a rematch of that one
-- (`rematch`: everyone pressed it) with the same players on the same sides; otherwise it starts again.
-- Whether a payment kept from before an end screen opened is this game's: it came for the same table (the card showing
-- then, or the table the player was joined to) and within `fresh` seconds. A kept payment is used once (REVIEW-U17-U18 #3)
function EndLines.paidFor(paidTable: string?, paidAt: number, tableName: string, now: number, fresh: number): boolean
	return paidTable ~= nil and paidTable == tableName and now - paidAt >= 0 and now - paidAt < fresh
end

function EndLines.score(before: Score?, rematch: boolean, players: string, winner: string): Score
	local from = if before and rematch and before.players == players then before else nil
	return {
		players = players,
		games = (if from then from.games else 0) + 1,
		A = (if from then from.A else 0) + (if winner == "A" then 1 else 0),
		B = (if from then from.B else 0) + (if winner == "B" then 1 else 0),
	}
end

return EndLines
