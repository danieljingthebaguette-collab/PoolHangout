--!strict
-- The "Next up" goals in words (Client/NextUp, the end screen), with no Roblox services, so Lune tests it
-- (tests/goaltext.spec.luau): which goals show, the plain line each reads, and how full its bar is. Encouraging and
-- exact: counts the record really keeps, never a timer, a streak or anything running out.

local GoalText = {}

-- Shared/Progress/Goals' Goal, the fields read here
export type Goal = {
	kind: string,
	current: number,
	target: number,
	label: string,
	text: string?,
	id: string?,
	affordable: boolean?,
}

-- A collection goal's words, by cosmetic kind (its id): always a plural of things, so "Victory poses · 1/7" never
-- reads as one win out of seven (Cosmetics.KIND_NAMES says "Victories", fine for a tab, but "Victories 1/7" would
-- count wins, not poses)
GoalText.COLLECTIONS = {
	cue = "Cues",
	balls = "Ball sets",
	effect = "Shot effects",
	victory = "Victory poses",
	emote = "Emotes",
} :: { [string]: string }

local function plural(n: number, one: string, many: string): string
	return `{n} {if n == 1 then one else many}`
end

-- 1240 → "1,240"
local function grouped(n: number): string
	local text = tostring(math.floor(n))
	local out = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

-- The goals to show: the `top` ones (Goals.top's nearest), then the "afford" goal from `all` when the Coins already
-- cover it and it isn't one of them. At most `most`.
function GoalText.pick(top: { Goal }, all: { Goal }, most: number): { Goal }
	local out: { Goal } = {}
	for _, goal in top do
		if #out < most then
			table.insert(out, goal)
		end
	end
	for _, goal in all do
		if goal.kind == "afford" and goal.affordable and not table.find(out, goal) and #out < most + 1 then
			table.insert(out, goal)
		end
	end
	return out
end

-- The line a goal reads
function GoalText.line(goal: Goal): string
	local left = math.max(0, math.floor(goal.target - goal.current))
	local kind = goal.kind
	if kind == "level" then
		return `{grouped(left)} XP to {goal.label}`
	elseif kind == "box" then
		return `{plural(left, "game", "games")} to your next free box`
	elseif kind == "afford" then
		if goal.affordable then
			return `You can get {goal.label}`
		end
		return `{grouped(left)} Coins to {goal.label}`
	end
	-- achievement, mastery, collection: what it is, then how far: "Reach level 5 · 1/5", "Cues · 4/9". An achievement
	-- reads its own line (its name alone, like "Level 5", says nothing about what to do)
	local name = if kind == "achievement" and goal.text and goal.text ~= "" then goal.text else goal.label
	if kind == "collection" and goal.id and GoalText.COLLECTIONS[goal.id] then
		name = GoalText.COLLECTIONS[goal.id]
	end
	return `{name} · {math.floor(goal.current)}/{math.floor(goal.target)}`
end

-- How full its bar is, 0 to 1
function GoalText.share(goal: Goal): number
	if goal.target <= 0 or goal.current ~= goal.current then
		return 0
	end
	return math.clamp(goal.current / goal.target, 0, 1)
end

-- Whether the goal is ready now (an affordable buy): its bar and line show it in the done colour
function GoalText.ready(goal: Goal): boolean
	return goal.kind == "afford" and goal.affordable == true
end

return GoalText
