--!strict
-- The ability tutorial's steps (docs/TUTORIAL.md "The ability course"), as a pure state machine, after the pool course
-- in the same room with Coach. Lessons A to H: what abilities are (owned, loadout, match charges, bar, 2 slots),
-- selecting and activating, placing (moving, invalid spots, cancelling), the Spring Pad hit, a shot enhancer, Coach's
-- Parry as counterplay, and two abilities in one turn.
--
-- Every charge here is lent for this game only: the server puts it in a slot (Match.lend) and it goes with the game,
-- so nothing is owned and nothing counts for mastery, XP or Coins (Progression only pays finished real games).
--
-- The game sends events (EVENTS); `advance` returns what the server should do: lend charges, set the table up, raise
-- Coach's Parry, or finish. A step that needs something on the table (a pad) or in a slot goes back to its checkpoint
-- when the turn is lost without it (`turnLost`), lending again what that checkpoint needs.

local AbilityTutorial = {}

export type StepId =
	"owned"
	| "charges"
	| "select"
	| "deselect"
	| "activate"
	| "cancel"
	| "place"
	| "padHit"
	| "enhancer"
	| "counterWait"
	| "counter"
	| "afterParry"
	| "comboPad"
	| "comboPot"
	| "comboShot"
export type Setup = "padShot" | "easyPot"
export type Step = {
	id: StepId,
	waitsFor: string,
	tip: string,
	-- The same tip naming the touch controls, for phones; nil where no control is named
	touchTip: string?,
	-- Shows a Next button: the step only needs reading
	ack: boolean?,
	-- Charges lent as the step starts (and again when a lost turn comes back to it)
	lend: { string }?,
	-- How the table is set up once the step starts and the balls stop
	setup: Setup?,
	-- Where a lost turn goes back to
	back: StepId?,
	-- Coach raises a Parry on its next turn
	coachParry: boolean?,
	-- Charges the step needs in a slot: lent again if a lost turn finds them gone
	needs: { string }?,
}
export type Course = "basic" | "full"
export type State = {
	-- The course's steps: BASIC_STEPS for a first join, STEPS (the full course) from Training
	steps: { Step },
	index: number,
	finished: boolean,
	skipped: boolean,
	-- Passed turns on the current step, for an easier set-up
	misses: number,
	-- An ability was picked or used since the last shot (and not put back or cancelled), so a select lesson that
	-- starts now passes at once
	selected: boolean,
}
export type Action =
	{ kind: "lend", items: { string } }
	| { kind: "setup", setup: Setup }
	| { kind: "clearPads" }
	| { kind: "finish" }
export type Result = { actions: { Action }, message: string? }

-- Shown before the player has joined Coach's table (a returning player starting on this course, or a replay)
AbilityTutorial.JOIN_TIP = "Abilities lesson: walk to Coach's table and press E to start."
AbilityTutorial.JOIN_TOUCH_TIP = "Abilities lesson: walk to Coach's table and tap Join table to start."

AbilityTutorial.STEPS = {
	{
		id = "owned",
		waitsFor = "ack",
		ack = true,
		tip = "Abilities you unlock are yours. Up to 3 go in your loadout for games.",
	},
	{
		id = "charges",
		waitsFor = "ack",
		ack = true,
		lend = { "springPad" },
		tip = "Your bar fills as you play and gives a charge. Coach lent you one.",
	},
	{
		id = "select",
		needs = { "springPad" },
		waitsFor = "abilitySelected",
		tip = "Press 1 to pick the Spring Pad. Nothing is used yet.",
		touchTip = "Tap the Spring Pad's square to pick it. Nothing is used yet.",
	},
	{ id = "deselect", waitsFor = "abilityDeselected", needs = { "springPad" }, tip = "Press 1 again to put it back.", touchTip = "Tap its square again to put it back." },
	{
		id = "activate",
		needs = { "springPad" },
		waitsFor = "abilityActivated",
		tip = "Press 1, then click to use it.",
		touchTip = "Tap its square, then tap the table to use it.",
	},
	{
		id = "cancel",
		needs = { "springPad" },
		waitsFor = "abilityCancelled",
		tip = "The pad snaps to a cushion. Red means no. Right-click backs out.",
		touchTip = "The pad snaps to a cushion. Red means no. Tap Cancel to back out.",
	},
	{
		id = "place",
		needs = { "springPad" },
		waitsFor = "abilityPlaced",
		tip = "Press 1, click, then click a cushion where the pad isn't red.",
		touchTip = "Use the pad again, drag to a cushion where it isn't red, let go.",
	},
	{
		id = "padHit",
		waitsFor = "padHit",
		setup = "padShot",
		back = "place",
		tip = "Shoot into the pad: it springs back twice as fast. Fouls are fine here.",
	},
	{
		id = "enhancer",
		waitsFor = "enhancedShot",
		lend = { "shot200" },
		back = "enhancer",
		tip = "Press 1 and click for 200% Shot, then pull past 100%.",
		touchTip = "Tap 200% Shot's square, tap the table, then pull past 100%.",
	},
	{
		id = "counterWait",
		waitsFor = "parryUp",
		coachParry = true,
		tip = "Abilities can be answered. End your turn and watch Coach.",
	},
	{
		id = "counter",
		waitsFor = "parried",
		lend = { "bombBall" },
		back = "counterWait",
		tip = "Coach's Parry stops your next ability. Press 1 and click to try Bomb Ball.",
		touchTip = "Coach's Parry stops your next ability. Tap Bomb Ball's square, then the table.",
	},
	{
		id = "afterParry",
		waitsFor = "shotTaken",
		tip = "Parried: that was this shot's one ability. Shoot anyway.",
	},
	{
		id = "comboPad",
		waitsFor = "abilityPlaced",
		lend = { "springPad", "shot200" },
		back = "comboPad",
		tip = "Now two abilities in one turn. Press 1 and place a Spring Pad.",
		touchTip = "Now two abilities in one turn. Use the Spring Pad and place it.",
	},
	{
		id = "comboPot",
		waitsFor = "keptTurn",
		setup = "easyPot",
		back = "comboPad",
		tip = "Sink the lined-up ball to keep your turn: one ability per shot, two per turn.",
	},
	{
		id = "comboShot",
		waitsFor = "comboShot",
		setup = "padShot",
		back = "comboPad",
		tip = "Press 1 for 200% Shot and drive the cue ball into the pad.",
		touchTip = "Use 200% Shot and drive the cue ball into the pad.",
	},
} :: { Step }

-- The first-join course (Config.Tutorial.FirstAbilityCourse "basic"): what a charge is, selecting, and one shot
-- enhancer, about a minute. The full course above (placing, cancelling, the pad, Parry, two in a turn) is Training's
-- "Advanced abilities".
AbilityTutorial.BASIC_STEPS = {
	{
		id = "charges",
		waitsFor = "ack",
		ack = true,
		lend = { "shot200" },
		tip = "Abilities give charges for one game. Coach lent you a 200% Shot.",
	},
	{
		id = "select",
		needs = { "shot200" },
		waitsFor = "abilitySelected",
		tip = "Press 1 to pick it. Press 1 again to put it back.",
		touchTip = "Tap its square to pick it. Tap it again to put it back.",
	},
	{
		id = "enhancer",
		waitsFor = "enhancedShot",
		needs = { "shot200" },
		back = "enhancer",
		tip = "Click to use it, then pull past 100% and shoot.",
		touchTip = "Tap the table to use it, then pull past 100% and shoot.",
	},
} :: { Step }

-- Every event the game may send; others are ignored, so a client can't invent progress. The client sends only ack,
-- abilitySelected, abilityDeselected and skip (display progress for its own screen's states); the server sends the rest.
AbilityTutorial.EVENTS = {
	ack = true,
	abilitySelected = true,
	abilityDeselected = true,
	abilityActivated = true,
	abilityCancelled = true,
	abilityPlaced = true,
	padHit = true,
	enhancedShot = true,
	parryUp = true,
	parried = true,
	keptTurn = true,
	comboShot = true,
	shotTaken = true,
	skip = true,
}
-- The ones a client may send
AbilityTutorial.CLIENT_EVENTS = { ack = true, abilitySelected = true, abilityDeselected = true, skip = true }

function AbilityTutorial.new(course: Course?): State
	return {
		steps = if course == "basic" then AbilityTutorial.BASIC_STEPS else AbilityTutorial.STEPS,
		index = 1,
		finished = false,
		skipped = false,
		misses = 0,
		selected = false,
	}
end

function AbilityTutorial.current(state: State): Step?
	return state.steps[state.index]
end

local function indexOf(state: State, id: StepId): number
	for index, step in state.steps do
		if step.id == id then
			return index
		end
	end
	error(`no step {id}`)
end

-- What starting the current step asks for
local function enter(state: State, actions: { Action })
	local step = state.steps[state.index]
	if not step then
		state.finished = true
		table.insert(actions, { kind = "finish" })
		return
	end
	if step.lend then
		table.insert(actions, { kind = "lend", items = step.lend })
	end
	if step.setup then
		table.insert(actions, { kind = "setup", setup = step.setup })
	end
	if step.waitsFor == "abilitySelected" and state.selected then
		state.index += 1
		enter(state, actions)
	end
end

-- Where the course starts: the first step's lends and set-up
function AbilityTutorial.start(state: State): Result
	local actions: { Action } = {}
	enter(state, actions)
	return { actions = actions }
end

-- The game reports `event`; returns the new state (changed in place) and what to do. Only the current step's own
-- event moves it on, so actions done out of order (placing during the select step) wait to be done in their turn.
function AbilityTutorial.advance(state: State, event: string): (State, Result)
	local actions: { Action } = {}
	if state.finished or state.skipped or not AbilityTutorial.EVENTS[event] then
		return state, { actions = actions }
	end
	if event == "skip" then
		state.skipped = true
		table.insert(actions, { kind = "finish" })
		return state, { actions = actions }
	end
	-- Used counts as picked: its select lesson passes, as the charge has already gone
	if event == "abilitySelected" or event == "abilityActivated" then
		state.selected = true
	elseif event == "abilityDeselected" or event == "abilityCancelled" or event == "shotTaken" then
		state.selected = false
	end
	local step = state.steps[state.index] :: Step
	if event ~= step.waitsFor then
		return state, { actions = actions }
	end
	state.index += 1
	state.misses = 0
	enter(state, actions)
	return state, { actions = actions }
end

-- The player's turn passed without finishing the step. A step with a checkpoint goes back to it: a pad lasts only to
-- the end of the other side's next turn, so a pad step always starts over from placing (and the server clears any
-- pad still there, or "one per side" would refuse the new one); a Parry lasts only through the player's next turn, so
-- the counter step starts over with Coach raising it. Returns what to do: clear pads, and lend again what the step
-- needs (the server lends only what isn't already in a slot). Misses count up for an easier set-up, and only reset
-- when a step is passed.
function AbilityTutorial.turnLost(state: State): Result
	local actions: { Action } = {}
	local step = state.steps[state.index]
	if not step or state.finished or state.skipped then
		return { actions = actions }
	end
	state.misses += 1
	if step.back then
		state.index = indexOf(state, step.back)
		if step.id == "padHit" or step.id == "comboPot" or step.id == "comboShot" then
			table.insert(actions, { kind = "clearPads" })
		end
	end
	local target = state.steps[state.index]
	local needed = target.lend or target.needs
	if needed then
		table.insert(actions, { kind = "lend", items = needed })
	end
	return { actions = actions }
end

-- Whether Coach raises its Parry on this turn
function AbilityTutorial.coachParries(state: State): boolean
	local step = state.steps[state.index]
	return step ~= nil and step.coachParry == true
end

type Ball = { id: number, x: number, y: number, vx: number, vy: number, pocket: number? }

-- The course's table: no break, the cue ball on the head spot, two solids, two stripes and the 8 spread out on the
-- foot half, everything else down. `headX` is the head spot's x. Returns a new list.
function AbilityTutorial.layout(
	balls: { Ball },
	length: number,
	width: number,
	_radius: number,
	headX: number
): { Ball }
	local spots: { [number]: { x: number, y: number } } = {
		[0] = { x = headX, y = 0 },
		[8] = { x = length * 0.3, y = 0 },
		[1] = { x = length * 0.15, y = -width * 0.25 },
		[2] = { x = length * 0.35, y = width * 0.28 },
		[9] = { x = length * 0.15, y = width * 0.25 },
		[10] = { x = length * 0.38, y = -width * 0.3 },
	}
	local out: { Ball } = {}
	for _, ball in balls do
		local spot = spots[ball.id]
		local copy = table.clone(ball)
		copy.vx, copy.vy = 0, 0
		if spot then
			copy.x, copy.y, copy.pocket = spot.x, spot.y, nil
		else
			copy.pocket = copy.pocket or 1
		end
		table.insert(out, copy)
	end
	return out
end

-- The cue ball `distance` studs straight out from a pad's middle (Placement.frame's x, y and inward normal), so a
-- straight shot hits the pad square. Balls in the way (within two radii of that line) move along the cushion out of
-- it. Returns a new list.
function AbilityTutorial.padShot(
	balls: { Ball },
	pad: { x: number, y: number, nx: number, ny: number },
	distance: number,
	radius: number,
	length: number,
	width: number
): { Ball }
	local cueX = math.clamp(pad.x + pad.nx * distance, -length / 2 + 2 * radius, length / 2 - 2 * radius)
	local cueY = math.clamp(pad.y + pad.ny * distance, -width / 2 + 2 * radius, width / 2 - 2 * radius)
	local out: { Ball } = {}
	for _, ball in balls do
		local copy = table.clone(ball)
		copy.vx, copy.vy = 0, 0
		if copy.id == 0 then
			copy.x, copy.y, copy.pocket = cueX, cueY, nil
		elseif not copy.pocket then
			-- Distance from the ball to the segment from the pad to the cue ball
			local lx, ly = cueX - pad.x, cueY - pad.y
			local t = math.clamp(((copy.x - pad.x) * lx + (copy.y - pad.y) * ly) / (lx * lx + ly * ly), 0, 1)
			local px, py = pad.x + lx * t, pad.y + ly * t
			local off = math.sqrt((copy.x - px) ^ 2 + (copy.y - py) ^ 2)
			if off < 3 * radius then
				-- Along the cushion (perpendicular to the normal), to whichever side is nearer the middle
				local ax, ay = -pad.ny, pad.nx
				local side = if (copy.x * ax + copy.y * ay) > 0 then -1 else 1
				local shift = 6 * radius
				copy.x = math.clamp(px + ax * side * shift, -length / 2 + 2 * radius, length / 2 - 2 * radius)
				copy.y = math.clamp(py + ay * side * shift, -width / 2 + 2 * radius, width / 2 - 2 * radius)
			end
		end
		table.insert(out, copy)
	end
	return out
end

return AbilityTutorial
