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
export type Step = { id: StepId, waitsFor: string, tip: string }
export type State = {
	index: number, -- the current step in STEPS; #STEPS + 1 once finished
	seen: { [string]: boolean }, -- every event so far
	finished: boolean,
	skipped: boolean,
	eightTries: number,
}
-- What the server does after an event: "snapshot" keeps the table as it is now, "restore" puts the snapshot back,
-- "finish" ends the tutorial (the player goes to the rooftop and the reward is decided by `reward`)
export type Action = "snapshot" | "restore" | "finish"
export type Result = { actions: { Action }, message: string? }

Tutorial.STEPS = {
	{ id = "join", waitsFor = "joined", tip = "Walk to Coach's table and press E to join." },
	{
		id = "breakShot",
		waitsFor = "shotTaken",
		tip = "You always break first. Hold the mouse, drag back to fill the power on the left, and let go.",
	},
	{
		id = "spin",
		waitsFor = "spinSet",
		tip = "Click the small white ball above the power meter to choose where the cue hits: top rolls on, bottom pulls back.",
	},
	{
		id = "groups",
		waitsFor = "groupSet",
		tip = "The first ball you sink makes you Solids or Stripes. Sink only your own after that.",
	},
	{
		id = "keepShooting",
		waitsFor = "keptTurn",
		tip = "Sink one of yours and you shoot again. Miss, and it's Coach's turn.",
	},
	{
		id = "ballInHand",
		waitsFor = "placedCue",
		tip = "Coach fouled, so you have ball in hand: move the cue ball anywhere and click to put it down.",
	},
	{
		id = "view",
		waitsFor = "viewToggled",
		tip = "Press F to switch between the view from above and your character.",
	},
	{
		id = "eight",
		waitsFor = "eightLegal",
		tip = "All yours are down. Click a pocket to call it, then sink the 8 there to win.",
	},
} :: { Step }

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

Tutorial.EIGHT_RETRY =
	"That 8 would lose a real game: sink all yours first, and only in the pocket you called. The table's back: try again."

function Tutorial.new(): State
	return { index = 1, seen = {}, finished = false, skipped = false, eightTries = 0 }
end

function Tutorial.current(state: State): Step?
	return Tutorial.STEPS[state.index]
end

-- Moves past every step whose action has already happened, and asks for a snapshot when the 8's step starts.
-- The 8's step is never skipped this way: winning it needs the shot on that step.
local function settle(state: State, actions: { Action })
	while true do
		local step = Tutorial.STEPS[state.index]
		if not step then
			state.finished = true
			table.insert(actions, "finish")
			return
		end
		if step.id ~= "eight" and state.seen[step.waitsFor] then
			state.index += 1
			if Tutorial.STEPS[state.index] and Tutorial.STEPS[state.index].id == "eight" then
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
	local step = Tutorial.STEPS[state.index] :: Step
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
	-- Only the 8's own step counts an 8: one sunk earlier is the game's ordinary result, not this step
	if event ~= "eightLegal" and event ~= "eightIllegal" then
		state.seen[event] = true
	end
	settle(state, actions)
	return state, { actions = actions }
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
