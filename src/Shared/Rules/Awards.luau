--!strict
-- The end screen's award ribbons (BUILD_PLAN 6d, STYLE.md "Big moments"): which player earned which award in a
-- finished game, from the server's own stats only, so an award is never shown for something that didn't happen.
-- Pure: no Roblox services, so Lune tests it (tests/awards.spec.luau). The words for each award are Theme's.
--
-- Each award goes to the player with the best number for it, if that number reaches the award's minimum. A tie gives
-- it to everyone tied. An award nobody reaches is left out, so a short game can show none.

export type Row = {
	shots: number,
	kept: number, -- shots that kept the turn or won the game
	sunk: number, -- balls sunk on shots that weren't fouls
	bestRun: number,
	fouls: number,
	nice: number, -- "Nice shot!" pots (TableFlow.niceShot)
}

export type Award = { id: string, row: number }

-- In the order the end screen shows them. `score` is what's compared (higher wins); `qualifies` is the minimum
type Rule = { id: string, score: (Row) -> number, qualifies: (Row) -> boolean }
local RULES: { Rule } = {
	{
		-- the best share of shots that kept the turn, over at least 4 shots
		id = "sharpshooter",
		score = function(r)
			return if r.shots > 0 then r.kept / r.shots else 0
		end,
		qualifies = function(r)
			return r.shots >= 4 and r.kept / r.shots >= 0.6
		end,
	},
	{
		-- the most balls in one turn, at least 3
		id = "onARoll",
		score = function(r)
			return r.bestRun
		end,
		qualifies = function(r)
			return r.bestRun >= 3
		end,
	},
	{
		-- the most balls sunk, at least 3
		id = "topPotter",
		score = function(r)
			return r.sunk
		end,
		qualifies = function(r)
			return r.sunk >= 3
		end,
	},
	{
		-- no fouls over at least 5 shots (everyone who manages it)
		id = "cleanCue",
		score = function(r)
			return if r.fouls == 0 then 1 else 0
		end,
		qualifies = function(r)
			return r.fouls == 0 and r.shots >= 5
		end,
	},
	{
		-- the most "Nice shot!" pots, at least 1
		id = "trickShot",
		score = function(r)
			return r.nice
		end,
		qualifies = function(r)
			return r.nice >= 1
		end,
	},
	{
		-- the most shots taken, at least 8
		id = "workhorse",
		score = function(r)
			return r.shots
		end,
		qualifies = function(r)
			return r.shots >= 8
		end,
	},
}

local Awards = {}

Awards.ids = table.freeze((function()
	local ids = {}
	for _, rule in RULES do
		table.insert(ids, rule.id)
	end
	return ids
end)())

-- Every award earned in this game, in the end screen's order, each naming the row (index into `rows`) that earned it
function Awards.compute(rows: { Row }): { Award }
	local awards: { Award } = {}
	for _, rule in RULES do
		local best = -math.huge
		for _, row in rows do
			if rule.qualifies(row) then
				best = math.max(best, rule.score(row))
			end
		end
		if best == -math.huge then
			continue
		end
		for index, row in rows do
			if rule.qualifies(row) and rule.score(row) == best then
				table.insert(awards, { id = rule.id, row = index })
			end
		end
	end
	return awards
end

return Awards
