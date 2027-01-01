--!strict
-- The normal pool tutorial's steps, as a pure state machine (development: nothing runs it yet; the tutorial room and
-- its server glue come next, see docs/TUTORIAL.md). The order follows the storyboard's page 2, with GAME_SPEC's
-- ball-in-hand step added; abilities are the storyboard's separate second tutorial, not a step here.
--
-- The game sends events (Tutorial.EVENTS) as they happen; `advance` returns the new state and what the server should
-- do. A step's action done early (pressing F before the F step, say) counts when that step comes, so it's skipped.
-- On the 8: entering the step asks the server to snapshot the table, and a lost 8 asks it to put that snapshot back
-- and explain, as the storyboard says, instead of ending the game. Skip works from any step.

local Tutorial = {}

export type StepId = "join" | "breakShot" | "spin" | "groups" | "keepShooting" | "ballInHand" | "view" | "eight"
-- touchTip: the same tip naming the touch controls, for phones (Mobile phase); nil where no control is named
export type Step = { id: StepId, waitsFor: string, tip: string, touchTip: string? }
export type Course = "essential" | "full"
export type State = {
	-- The course's steps: ESSENTIAL_STEPS for a first join (no spin), STEPS (the full course) from Training
	steps: { Step },
	index: number, -- the current step in steps; #steps + 1 once finished
	seen: { [string]: boolean }, -- every event so far
	finished: boolean,
	skipped: boolean,
	eightTries: number,
	-- The player's turns that ended without finishing this step, on a step that needs a pot (Tutorial.coachTurn)
	misses: number,
}
-- What the server does after an event: "snapshot" keeps the table as it is now, "restore" puts the snapshot back,
-- "finish" ends the tutorial (the player goes to the rooftop and the reward is decided by `reward`)
export type Action = "snapshot" | "restore" | "finish"
export type Result = { actions: { Action }, message: string? }

Tutorial.STEPS = {
	{
		id = "join",
		waitsFor = "joined",
		tip = "Walk to Coach's table and press E.",
		touchTip = "Walk to Coach's table and tap Join table.",
	},
	{
		id = "breakShot",
		waitsFor = "shotTaken",
		tip = "Aim with the mouse. Hold, drag back for power, let go.",
		touchTip = "Drag to aim. Drag back from the cue ball for power, let go.",
	},
	{
		id = "spin",
		waitsFor = "spinSet",
		tip = "Click the white ball over the power. Drag the dot: high rolls on, low pulls back.",
		touchTip = "Tap the white ball over the power. Drag the dot: high rolls on, low pulls back.",
	},
	{
		id = "groups",
		waitsFor = "groupSet",
		tip = "Your first pot makes you Solids or Stripes. Then sink only yours.",
	},
	{
		id = "keepShooting",
		waitsFor = "keptTurn",
		tip = "Sink one of yours to shoot again. Miss, and Coach shoots.",
	},
	{
		id = "ballInHand",
		waitsFor = "placedCue",
		tip = "End your turn. Coach fouls: move the cue ball, click to place it, shoot.",
		touchTip = "End your turn. Coach fouls: drag the cue ball, tap to place it, shoot.",
	},
	{
		id = "view",
		waitsFor = "viewToggled",
		tip = "Press F to switch views.",
		touchTip = "Tap View to switch views.",
	},
	{
		id = "eight",
		waitsFor = "eightLegal",
		tip = "Click a pocket to call it, then sink the 8 there to win.",
		touchTip = "Tap a pocket to call it, then sink the 8 there to win.",
	},
} :: { Step }

-- The first-join course (Config.Tutorial.FirstPoolCourse "essential"): the full course without spin, which Training's
-- "Pool and spin" teaches
Tutorial.ESSENTIAL_STEPS = {} :: { Step }
for _, step in Tutorial.STEPS do
	if step.id ~= "spin" then
		table.insert(Tutorial.ESSENTIAL_STEPS, step)
	end
end

-- Every event the game may send. Others are ignored, so a client can't invent progress through an unknown name.
Tutorial.EVENTS = {
	joined = true,
	shotTaken = true,
	spinSet = true,
	groupSet = true,
	keptTurn = true,
	placedCue = true,
	viewToggled = true,
	eightLegal = true,
	eightIllegal = true,
	skip = true,
}

Tutorial.EIGHT_RETRY = "That 8 loses a real game: clear yours first and use the pocket you called. Try again."

function Tutorial.new(course: Course?): State
	return {
		steps = if course == "essential" then Tutorial.ESSENTIAL_STEPS else Tutorial.STEPS,
		index = 1,
		seen = {},
		finished = false,
		skipped = false,
		eightTries = 0,
		misses = 0,
	}
end

function Tutorial.current(state: State): Step?
	return state.steps[state.index]
end

-- Moves past every step whose action has already happened, and asks for a snapshot when the 8's step starts.
-- The 8's step is never skipped this way: winning it needs the shot on that step.
local function settle(state: State, actions: { Action })
	while true do
		local step = state.steps[state.index]
		if not step then
			state.finished = true
			table.insert(actions, "finish")
			return
		end
		if step.id ~= "eight" and state.seen[step.waitsFor] then
			state.index += 1
			if state.steps[state.index] and state.steps[state.index].id == "eight" then
				table.insert(actions, "snapshot")
			end
		else
			return
		end
	end
end

-- The game reports `event`; returns the new state (changed in place) and what to do. Events after the end change
-- nothing.
function Tutorial.advance(state: State, event: string): (State, Result)
	local actions: { Action } = {}
	if state.finished or state.skipped or not Tutorial.EVENTS[event] then
		return state, { actions = actions }
	end
	if event == "skip" then
		state.skipped = true
		table.insert(actions, "finish")
		return state, { actions = actions }
	end
	local step = state.steps[state.index] :: Step
	if step.id == "eight" then
		if event == "eightIllegal" then
			state.eightTries += 1
			table.insert(actions, "restore")
			return state, { actions = actions, message = Tutorial.EIGHT_RETRY }
		elseif event == "eightLegal" then
			state.index += 1
			settle(state, actions)
			return state, { actions = actions }
		end
		return state, { actions = actions }
	end
	local before = state.index
	-- Only the 8's own step counts an 8: one sunk earlier is the game's ordinary result, not this step
	if event ~= "eightLegal" and event ~= "eightIllegal" then
		state.seen[event] = true
	end
	settle(state, actions)
	if state.index ~= before then
		state.misses = 0
	end
	return state, { actions = actions }
end

-- The 8's step sets the table up (GAME_SPEC: "with only their last ball and the 8 left"): every ball of `group` down,
-- the 8 `fromPocket` studs out from a foot corner pocket along the diagonal towards the middle, and the cue ball
-- `behind` studs further back on that line, so the pot is straight and short. Any other ball in the way (within two
-- radii of the 8, the cue ball or the line between them and the pocket) moves to the first clear spot on a grid over
-- the head half. Returns a new list; `balls` isn't changed.
type Ball = { id: number, x: number, y: number, vx: number, vy: number, pocket: number? }
type Pockets = { { x: number, y: number, radius: number } }

local function mine(group: string, id: number): boolean
	return if group == "solids" then id >= 1 and id <= 7 else id >= 9 and id <= 15
end

-- Ball `id` `fromPocket` studs out from the foot corner pocket along the diagonal, the cue ball `behind` studs further
-- back, every ball of `sinkGroup` (if given) down, and anything in the way moved to the head half
local function lineUp(
	balls: { Ball },
	id: number,
	sinkGroup: string?,
	pockets: Pockets,
	length: number,
	width: number,
	radius: number,
	fromPocket: number,
	behind: number
): ({ Ball }, number)
	local target = 3 -- the foot corner pocket at (+length/2, first y)
	local pocket = pockets[target]
	local d = math.sqrt(pocket.x * pocket.x + pocket.y * pocket.y)
	local ux, uy = -pocket.x / d, -pocket.y / d
	local eightX, eightY = pocket.x + ux * fromPocket, pocket.y + uy * fromPocket
	local cueX, cueY = pocket.x + ux * (fromPocket + behind), pocket.y + uy * (fromPocket + behind)
	-- Distance from (x, y) to the segment from the pocket to the cue ball
	local function offLine(x: number, y: number): number
		local lx, ly = cueX - pocket.x, cueY - pocket.y
		local t = math.clamp(((x - pocket.x) * lx + (y - pocket.y) * ly) / (lx * lx + ly * ly), 0, 1)
		local px, py = pocket.x + lx * t, pocket.y + ly * t
		return math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
	end
	local out: { Ball } = {}
	local placed: { Ball } = {}
	local function clear(x: number, y: number): boolean
		if offLine(x, y) < 2 * radius + 0.05 then
			return false
		end
		for _, other in placed do
			if not other.pocket and math.sqrt((other.x - x) ^ 2 + (other.y - y) ^ 2) < 2 * radius + 0.05 then
				return false
			end
		end
		return true
	end
	-- The cue ball and the 8 first, then every other ball still up where it is if that's clear
	local later: { Ball } = {}
	for _, ball in balls do
		local copy = table.clone(ball)
		copy.vx, copy.vy = 0, 0
		if copy.id == 0 then
			copy.x, copy.y, copy.pocket = cueX, cueY, nil
			table.insert(placed, copy)
		elseif copy.id == id then
			copy.x, copy.y, copy.pocket = eightX, eightY, nil
			table.insert(placed, copy)
		elseif sinkGroup and mine(sinkGroup, copy.id) then
			copy.pocket = copy.pocket or target
		end
		table.insert(out, copy)
		if copy.id ~= 0 and copy.id ~= id and not copy.pocket then
			table.insert(later, copy)
		end
	end
	for _, ball in later do
		if not clear(ball.x, ball.y) then
			local step = 3 * radius
			local found = false
			local x = -length / 2 + step
			while x < 0 and not found do
				local y = -width / 2 + step
				while y < width / 2 - step + 1e-9 and not found do
					if clear(x, y) then
						ball.x, ball.y, found = x, y, true
					end
					y += step
				end
				x += step
			end
		end
		table.insert(placed, ball)
	end
	return out, target
end

function Tutorial.eightTable(
	balls: { Ball },
	group: string,
	pockets: Pockets,
	length: number,
	width: number,
	radius: number,
	fromPocket: number,
	behind: number
): ({ Ball }, number)
	return lineUp(balls, 8, group, pockets, length, width, radius, fromPocket, behind)
end

-- The 8 and the cue ball lined up on the foot corner pocket as in eightTable, with no group sunk and nothing else
-- changed. For Studio's acceptance fixture (Server/Fixtures "eightLineUp"), which reaches a real end screen with one
-- real shot.
function Tutorial.eightLineUp(
	balls: { Ball },
	pockets: Pockets,
	length: number,
	width: number,
	radius: number,
	fromPocket: number,
	behind: number
): ({ Ball }, number)
	return lineUp(balls, 8, nil, pockets, length, width, radius, fromPocket, behind)
end

-- Steps a beginner can only pass by sinking a ball (and keeping on with it, or the 8; on the 8's step the easy set-up
-- is the 8's own straight line-up again)
local POT_STEPS: { [StepId]: boolean } = { groups = true, keepShooting = true, eight = true }

-- Coach's turn is starting: what it does ("pass", or "foul" on the ball-in-hand step), and whether to set up an easy
-- pot first. A turn that came to Coach on a step needing a pot is a miss; every `easyAfter` misses in a row on that
-- step, `true` asks for Tutorial.easyPot. It never finishes the step: the player still has to sink it.
function Tutorial.coachTurn(state: State, easyAfter: number): (string, boolean)
	local step = Tutorial.current(state)
	if not step then
		return "pass", false
	end
	if step.id == "ballInHand" then
		return "foul", false
	end
	if POT_STEPS[step.id] then
		state.misses += 1
		if state.misses >= easyAfter then
			state.misses = 0
			return "pass", true
		end
	end
	return "pass", false
end

-- An easy, straight pot for a beginner who keeps missing (Tutorial.coachTurn): one ball the player may sink (their
-- group's, or any but the 8 on an open table) lined up on a foot corner pocket like the 8's step, nothing else sunk.
-- Nil if no such ball is up. Returns a new list and the ball's id.
function Tutorial.easyPot(
	balls: { Ball },
	group: string?,
	pockets: Pockets,
	length: number,
	width: number,
	radius: number,
	fromPocket: number,
	behind: number
): ({ Ball }?, number?)
	local pick: number? = nil
	for _, ball in balls do
		local legal = ball.id ~= 0 and ball.id ~= 8 and (group == nil or mine(group, ball.id))
		if legal and not ball.pocket and (pick == nil or ball.id < pick) then
			pick = ball.id
		end
	end
	if not pick then
		return nil, nil
	end
	local out = lineUp(balls, pick, nil, pockets, length, width, radius, fromPocket, behind)
	return out, pick
end

-- Whether to show the one-time economy pointer: switched on, after at least one paid game, and not seen yet
function Tutorial.economyTip(saved: { economy: boolean }, paidGames: number, enabled: boolean): boolean
	return enabled and paidGames >= 1 and not saved.economy
end

-- The one-off reward from the saved tutorial record ({done, paid}): `amount` Coins the first time it's finished,
-- nothing for skipping or finishing again. Returns the Coins to pay and the record to save.
function Tutorial.reward(
	saved: { done: boolean, paid: boolean },
	finished: boolean,
	amount: number
): (number, { done: boolean, paid: boolean })
	local pay = if finished and not saved.paid then amount else 0
	return pay, { done = true, paid = saved.paid or pay > 0 }
end

return Tutorial
