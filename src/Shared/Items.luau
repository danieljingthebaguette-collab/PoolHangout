--!strict
-- A game's items as plain tables (ARCHITECTURE.md, Items): each seat's item bar and slots, the points that fill the bar
-- and the items it gives, using them, and the effects they leave on the table until they end. Kept by seat, so a player
-- who takes over a seat gets its items. Match owns the state. Pure Luau, so Lune tests it; it never rolls dice itself:
-- the server passes in `roll`, a random number from 0 up to 1.

local Config = require("./Config")
local EightBall = require("./Rules/EightBall")
local Geometry = require("./Physics/Geometry")
local Placement = require("./Placement")
local Simulate = require("./Physics/Simulate")
local TableFlow = require("./Rules/TableFlow")

local Items = {}

-- An item's name, one of Config.Items.List: "powerShot", "blastBall", "freeze", "oilSlick" or "pocketBlock"
export type Item = string
-- One seat's bar: its points, never past Config.Items.BarPoints, and its slots in order, each an item or false when
-- empty (false rather than nil, so the list survives a remote)
export type Bar = { points: number, slots: { Item | false } }
-- A spot on the felt, in table space
export type Spot = { x: number, y: number }
-- What an item is used on: a ball id for Freeze, a spot for Oil Slick, a pocket id for Pocket Block, nothing for the
-- others
export type Target = number | Spot
-- An effect that lasts until the end of the other side's next turn: the side that used it, and whether that turn has
-- started
export type Lasting = { side: EightBall.Side, started: boolean }
-- A Spring Pad on the table (development): where it sits (Placement.Placed), the hits it has taken, and its lifetime
export type Pad = { side: EightBall.Side, started: boolean, rail: number, from: number, to: number, hits: number }
-- A Barrier on the table (development): its centre line (Placement.barrier), its turn step and the hits it has taken
export type Barrier = {
	side: EightBall.Side,
	started: boolean,
	ax: number,
	ay: number,
	bx: number,
	by: number,
	x: number,
	y: number,
	turn: number,
	hits: number,
}
-- A Vortex or Freeze Space on the table (development): its centre
export type Area = { side: EightBall.Side, started: boolean, x: number, y: number }
-- A storyboard ability that was activated and now waits for its target: whose, and which (Items.activate)
export type Pending = { seat: number, item: Item }
export type State = {
	-- Every seat's bar, in turn order
	bars: { Bar },
	-- What each seat's bar can give: its player's equipped loadout, taken when the game started or they took the seat
	-- (docs/PROGRESSION.md). A seat with none (Coach) draws from every item.
	pools: { [number]: { Item } },
	-- An item was used on this shot
	used: boolean,
	-- The seat whose Power Shot is on, for the rest of its turn
	powerShot: number?,
	-- Blast Ball is on for this shot
	blast: boolean,
	-- The enhancers on this shot (development): the seat whose 200% Shot is on, Bomb Ball and Infinite Spin
	boost: number?,
	bomb: boolean,
	holdSpin: boolean,
	-- Ratio's mark on this shot (development): the marked ball, where the marker was stopped (0 to 1), and the speed-up
	-- it earned (1 off the sweet spot)
	mark: { id: number, ratio: number, boost: number }?,
	-- Parry guards up (development), one per side at most, each until the end of the other side's next turn
	guards: { Lasting },
	-- Frozen balls by id, blocked pockets by id, and oil patches
	frozen: { [number]: Lasting },
	blocked: { [number]: Lasting },
	oil: { { side: EightBall.Side, started: boolean, x: number, y: number } },
	-- What each side froze or blocked, like "ball 3" or "pocket 2", on its turn now and its turn before, since a side
	-- can't pick the same target on two of its turns in a row
	targets: { [EightBall.Side]: { now: { [string]: boolean }, before: { [string]: boolean } } },
	-- Spring Pads on the table, in the order they were placed (development)
	pads: { Pad },
	-- Barriers, Vortices and Freeze Spaces on the table, in the order they were placed (development)
	barriers: { Barrier },
	vortices: { Area },
	spaces: { Area },
	-- The activated storyboard ability waiting for its target, if any
	pending: Pending?,
}
-- A change to a bar, for its "+4" pop: whose, and the points it earned
export type Pop = { seat: number, points: number }

-- What each item is called on screen
Items.NAMES = {
	powerShot = "Power Shot",
	blastBall = "Blast Ball",
	freeze = "Freeze",
	oilSlick = "Oil Slick",
	pocketBlock = "Pocket Block",
	springPad = "Spring Pad",
	barriers = "Barrier",
	vortex = "Vortex",
	freezeSpace = "Freeze Space",
	shot200 = "200% Shot",
	bombBall = "Bomb Ball",
	infiniteSpin = "Infinite Spin",
	parry = "Parry",
	ratio = "Ratio",
} :: { [Item]: string }

-- What each item does, in one short line for players, shown under its slot and under its big name as it's used
Items.LINES = {
	powerShot = "Hit harder: up to 150% power for the rest of your turn",
	blastBall = "The first ball you hit blasts the balls around it away",
	freeze = "Pick a ball: it can't move, and balls bounce off it, until after their next turn",
	oilSlick = "Pick a spot: balls roll farther across the oil",
	pocketBlock = "Pick a pocket: a lid blocks it until after their next turn",
	springPad = "Put a pad on a cushion: balls bounce off it twice as fast, twice",
	barriers = "Put a wall on the table: balls bounce off it, and it breaks after 2 hits",
	vortex = "Put a whirlpool on the table: it bends rolling balls toward its middle",
	freezeSpace = "Put an ice patch on the table: balls don't slow down on it",
	shot200 = "Hit twice as hard: up to 200% power on this shot",
	bombBall = "Your cue ball bursts on its first hit, pushing the balls around it away",
	infiniteSpin = "Your side spin doesn't wear off on this shot",
	parry = "Block the next ability they use on their next turn",
	ratio = "Mark a ball and stop the marker on the line: hit it and it flies off harder",
} :: { [Item]: string }

-- What each item needs picked before it's used: a ball, a spot on the felt, a pocket, or a place on a cushion. The
-- others act at once.
Items.TARGETS = {
	freeze = "ball",
	oilSlick = "spot",
	pocketBlock = "pocket",
	springPad = "cushion",
	barriers = "free",
	vortex = "area",
	freezeSpace = "area",
	ratio = "mark",
} :: { [Item]: string }

-- The Config.Abilities section with each area ability's numbers
local AREAS = { vortex = "Vortex", freezeSpace = "FreezeSpace" } :: { [Item]: string }

-- Why an ability did nothing: the other side's Parry stopped it (development). Both are spent.
Items.PARRIED = "Parried!"

-- Whether `item` is one of the storyboard's abilities in development (Config.Abilities.Dev)
function Items.isDev(item: Item): boolean
	return table.find(Config.Abilities.Dev, item) ~= nil
end

-- Whether `item` uses the storyboard's flow (select, activate with a short paused animation, then pick its target)
-- rather than the legacy one (a key uses it at once, or picks its target first)
function Items.storyboardFlow(item: Item): boolean
	return Items.isDev(item) or Config.Abilities.StoryboardFlowForLegacy
end

-- A game's items for `seatCount` seats, each seat's bar giving only the items in its pool, if it has one
function Items.new(seatCount: number, pools: { [number]: { Item } }?): State
	local bars = {}
	for seat = 1, seatCount do
		local slots: { Item | false } = {}
		for slot = 1, Config.Items.Slots do
			slots[slot] = false
		end
		bars[seat] = { points = 0, slots = slots }
	end
	return {
		bars = bars,
		pools = pools or {},
		used = false,
		powerShot = nil,
		blast = false,
		boost = nil,
		bomb = false,
		holdSpin = false,
		guards = {},
		frozen = {},
		blocked = {},
		oil = {},
		targets = { A = { now = {}, before = {} }, B = { now = {}, before = {} } },
		pads = {},
		barriers = {},
		vortices = {},
		spaces = {},
		pending = nil,
	}
end

local function emptySlot(bar: Bar): number?
	for i, item in bar.slots do
		if not item then
			return i
		end
	end
	return nil
end

-- Puts `item` in a seat's first empty slot. False if both are full.
function Items.give(state: State, seat: number, item: Item): boolean
	local bar = state.bars[seat]
	local slot = emptySlot(bar)
	if slot then
		bar.slots[slot] = item
	end
	return slot ~= nil
end

-- What a seat's bar can give: its pool, or every item when it has none
function Items.pool(state: State, seat: number): { Item }
	local pool = state.pools[seat]
	return if pool and #pool > 0 then pool else Config.Items.List
end

-- A full bar gives a random item from its seat's pool for each BarPoints, each equally likely, into the first empty
-- slot, keeping what's left over. With no empty slot it stays full, and gives its item once a slot frees: call this
-- again then.
function Items.award(state: State, seat: number, roll: () -> number)
	local bar = state.bars[seat]
	local list = Items.pool(state, seat)
	while bar.points >= Config.Items.BarPoints and emptySlot(bar) do
		bar.points -= Config.Items.BarPoints
		Items.give(state, seat, list[math.clamp(math.floor(roll() * #list) + 1, 1, #list)] :: Item)
	end
end

-- Adds points to a seat's bar and gives any items it fills. Points past a full bar are lost while both slots are full.
-- With `hold`, the items wait for the next Items.award. Returns the pop to show, or nil for no points.
-- ponytail: a held bar stops at full, so one turn's sinks hold at most one item; let them stack if
-- SinkItemsWaitForTurnEnd is ever turned on.
function Items.add(state: State, seat: number, points: number, roll: () -> number, hold: boolean?): Pop?
	if points <= 0 then
		return nil
	end
	local bar = state.bars[seat]
	bar.points += points
	if not hold then
		Items.award(state, seat, roll)
	end
	bar.points = math.min(bar.points, Config.Items.BarPoints)
	return { seat = seat, points = points }
end

-- How many balls on a shot earn its shooter OwnBallPoints: each ball of their side's group (as it was before the shot)
-- that dropped, or with no group yet, any ball but the cue ball and the 8. None on the break or a foul.
function Items.scoringPots(
	group: EightBall.Group?,
	isBreak: boolean,
	foul: boolean,
	dropped: { { id: number, pocket: number } }
): number
	if isBreak or foul then
		return 0
	end
	local count = 0
	for _, drop in dropped do
		local ballGroup = EightBall.groupOf(drop.id)
		if ballGroup and (group == nil or ballGroup == group) then
			count += 1
		end
	end
	return count
end

-- A shot from `seat` sank `pots` scoring balls: OwnBallPoints each for the shooter, and OpponentBallPoints each, all
-- of it, to the other side's player who shoots next, which in turn order is always the next seat. Returns the pops.
function Items.afterPots(state: State, seat: number, pots: number, roll: () -> number): { Pop }
	local pops = {}
	local items = Config.Items
	local mine = Items.add(state, seat, pots * items.OwnBallPoints, roll, items.SinkItemsWaitForTurnEnd)
	local theirs = Items.add(state, seat % #state.bars + 1, pots * items.OpponentBallPoints, roll)
	if mine then
		table.insert(pops, mine)
	end
	if theirs then
		table.insert(pops, theirs)
	end
	return pops
end

-- A whole number from `low` to `high`, or nil
local function wholeIn(value: unknown, low: number, high: number): number?
	if type(value) == "number" and value == math.floor(value) and value >= low and value <= high then
		return value
	end
	return nil
end

-- Whether ball `id` is still on the table, and whether it's the last of its group (solids or stripes) left there
local function onTable(balls: { EightBall.Ball }, id: number): (boolean, boolean)
	local group, here, left = EightBall.groupOf(id), false, 0
	for _, ball in balls do
		if not ball.pocket and EightBall.groupOf(ball.id) == group then
			left += 1
			here = here or ball.id == id
		end
	end
	return here, left == 1
end

-- Checks an item's target, from a client so untrusted, with the lock-outs so nobody can be stopped from winning:
-- - a ball on the table that isn't the cue ball, the 8, the last ball left in its group or frozen already
-- - a finite spot on the felt
-- - a pocket that isn't blocked already, and not while the other side is shooting at the 8
-- and for a ball or a pocket, not one this side picked on its turn before. Returns it as checked, or nil and why, in
-- words for the player.
local function checkTarget(
	state: State,
	side: EightBall.Side,
	kind: string,
	target: unknown,
	balls: { EightBall.Ball },
	tableParams: Geometry.TableParams,
	groups: EightBall.Groups
): (Target?, string?)
	local before = state.targets[side].before
	if kind == "ball" then
		local id = wholeIn(target, 0, 15)
		if id == 0 then
			return nil, "Can't freeze the cue ball"
		elseif id == 8 then
			return nil, "Can't freeze the 8"
		elseif not id then
			return nil, "Pick a ball on the table"
		elseif state.frozen[id] then
			return nil, "That ball is frozen already"
		elseif before[`ball {id}`] then
			return nil, "You froze that ball last turn"
		end
		local here, last = onTable(balls, id)
		if not here then
			return nil, "Pick a ball on the table"
		elseif last then
			return nil, `Can't freeze the last {if id < 8 then "solid" else "stripe"}`
		end
		return id, nil
	elseif kind == "spot" then
		if type(target) ~= "table" then
			return nil, "Pick a spot on the felt"
		end
		local x, y = (target :: any).x, (target :: any).y
		if
			type(x) ~= "number"
			or type(y) ~= "number"
			or not (TableFlow.isFinite(x) and TableFlow.isFinite(y))
			or math.abs(x) > tableParams.Length / 2
			or math.abs(y) > tableParams.Width / 2
		then
			return nil, "Pick a spot on the felt"
		end
		return { x = x, y = y }, nil
	end
	local pocket = wholeIn(target, 1, #Geometry.build(tableParams).pockets)
	local other: EightBall.Side = TableFlow.otherSide(side)
	if not pocket then
		return nil, "Pick a pocket"
	elseif state.blocked[pocket] then
		return nil, "That pocket is blocked already"
	elseif before[`pocket {pocket}`] then
		return nil, "You blocked that pocket last turn"
	elseif groups[other] ~= nil and EightBall.groupCleared(groups, other, balls) then
		return nil, "Can't block a pocket while they're on the 8"
	end
	return pocket, nil
end

-- What using `item` (with its checked target) does to the table and the turn
local function apply(state: State, seat: number, item: Item, checked: Target?)
	local side: EightBall.Side = TableFlow.sideOf(seat)
	local lasting: Lasting = { side = side, started = false }
	if item == "powerShot" then
		state.powerShot = seat
	elseif item == "blastBall" then
		state.blast = true
	elseif item == "shot200" then
		state.boost = seat
	elseif item == "bombBall" then
		state.bomb = true
	elseif item == "infiniteSpin" then
		state.holdSpin = true
	elseif item == "parry" then
		table.insert(state.guards, lasting)
	elseif item == "freeze" then
		state.frozen[checked :: number] = lasting
		state.targets[side].now[`ball {checked}`] = true
	elseif item == "pocketBlock" then
		state.blocked[checked :: number] = lasting
		state.targets[side].now[`pocket {checked}`] = true
	elseif item == "oilSlick" then
		local spot = checked :: Spot
		table.insert(state.oil, { side = side, started = false, x = spot.x, y = spot.y })
	end
end

-- Whether `side` has a Parry guard up
local function guardUp(state: State, side: EightBall.Side): boolean
	for _, guard in state.guards do
		if guard.side == side then
			return true
		end
	end
	return false
end

-- Whether the other side's Parry stops `side` using `item` (development, Config.Abilities.Parry): it does, once, if
-- a guard is up against `side` and Blocks covers the item; that guard is then spent
local function parried(state: State, side: EightBall.Side, item: Item): boolean
	if #state.guards == 0 or item == "parry" then
		return false
	end
	local blocks = Config.Abilities.Parry.Blocks
	if blocks == "targeted" and not Items.TARGETS[item] and item ~= "bombBall" and item ~= "blastBall" then
		return false
	end
	for i, guard in state.guards do
		if guard.side ~= side then
			table.remove(state.guards, i)
			return true
		end
	end
	return false
end

-- The seat's shooter uses the item in `slot`, with `target` for the items that need one (Items.TARGETS). From a client,
-- so every argument is checked: one item a shot, a slot holding an item, no second Power Shot while one is on, and an
-- allowed target, the lock-outs included (`groups` are each side's group now). It's spent at once and its slot frees,
-- so a full bar's waiting item arrives. Returns the item and its checked target, or nil when it's refused, with why in
-- words for the player when it's the target.
function Items.use(
	state: State,
	seat: number,
	slot: unknown,
	target: unknown,
	balls: { EightBall.Ball },
	tableParams: Geometry.TableParams,
	roll: () -> number,
	groups: EightBall.Groups?
): (Item?, Target?, string?)
	local index = wholeIn(slot, 1, Config.Items.Slots)
	local bar = state.bars[seat]
	local item = if index and bar and bar.slots[index] then bar.slots[index] :: Item else nil
	if not (index and item) or (item == "powerShot" and state.powerShot) or Items.storyboardFlow(item :: Item) then
		return nil, nil, nil
	elseif state.used then
		-- Normally the screen stops this; it can't know when a shot carries on from a player who left
		return nil, nil, "One ability per shot"
	end
	local side: EightBall.Side = TableFlow.sideOf(seat)
	local kind = Items.TARGETS[item]
	local checked: Target?, why: string? = nil, nil
	if kind then
		checked, why = checkTarget(state, side, kind, target, balls, tableParams, groups or {})
		if not checked then
			return nil, nil, why
		end
	end
	if parried(state, side, item :: Item) then
		bar.slots[index] = false
		state.used = true
		Items.award(state, seat, roll)
		return nil, nil, Items.PARRIED
	end
	apply(state, seat, item, checked)
	bar.slots[index] = false
	state.used = true
	Items.award(state, seat, roll)
	return item, checked, nil
end

-- Empties slot `index` and moves every later slot's ability up one, the storyboard's "the second ability takes your
-- ability 1 slot"
local function compact(bar: Bar, index: number)
	for i = index, #bar.slots - 1 do
		bar.slots[i] = bar.slots[i + 1]
	end
	bar.slots[#bar.slots] = false
end

-- The storyboard's flow, step 1: the seat's shooter activates the ability in `slot` (they selected it with its key,
-- then left-clicked). From a client, so it's checked: a slot holding a storyboard-flow ability, one ability a shot,
-- nothing already waiting, no second Power Shot. It's spent now: its slot empties, the next moves up, and a full
-- bar's waiting ability arrives. An ability with a target (Items.TARGETS) then waits for it (Items.place); the
-- others take effect at once. Returns the ability and whether it now waits for a target, or nil and why.
function Items.activate(
	state: State,
	seat: number,
	slot: unknown,
	roll: () -> number,
	isBreak: boolean?
): (Item?, boolean, string?)
	local index = wholeIn(slot, 1, Config.Items.Slots)
	local bar = state.bars[seat]
	local item = if index and bar and bar.slots[index] then bar.slots[index] :: Item else nil
	if state.pending then
		return nil, false, "Place your last ability first"
	elseif not (index and item and Items.storyboardFlow(item)) then
		return nil, false, nil
	elseif state.used then
		return nil, false, "One ability per shot"
	elseif item == "powerShot" and state.powerShot then
		return nil, false, "Power Shot is on already"
	elseif item == "shot200" and isBreak and not Config.Abilities.DoubleShot.OnBreak then
		return nil, false, "Not on the break"
	elseif item == "parry" and guardUp(state, TableFlow.sideOf(seat)) then
		return nil, false, "Your Parry is up already"
	end
	compact(bar, index)
	state.used = true
	Items.award(state, seat, roll)
	if parried(state, TableFlow.sideOf(seat), item) then
		return nil, false, Items.PARRIED
	end
	if Items.TARGETS[item] then
		state.pending = { seat = seat, item = item :: Item }
		return item, true, nil
	end
	apply(state, seat, item, nil)
	return item, false, nil
end

-- The pads on the table as Placement needs them
local function placed(state: State): { Placement.Placed }
	local list = {}
	for _, pad in state.pads do
		table.insert(list, { rail = pad.rail, from = pad.from, to = pad.to })
	end
	return list
end

-- Where a Spring Pad aimed at (x, y) would go, and whether it may: Placement.cushion, plus the per-side limit. For
-- the preview on screen and the server's check alike.
function Items.padSpot(
	state: State,
	side: EightBall.Side,
	tableParams: Geometry.TableParams,
	x: number,
	y: number
): Placement.CushionSpot?
	local spot = Placement.cushion(tableParams, x, y, placed(state))
	if spot and spot.valid then
		local mine = 0
		for _, pad in state.pads do
			if pad.side == side then
				mine += 1
			end
		end
		if mine >= Config.Abilities.SpringPad.PerSide then
			spot.valid, spot.why = false, "You have a pad on the table already"
		end
	end
	return spot
end

-- How many of `list` belong to `side`
local function countFor(list: { { side: EightBall.Side } }, side: EightBall.Side): number
	local count = 0
	for _, entry in list do
		if entry.side == side then
			count += 1
		end
	end
	return count
end

-- Where a Barrier centred on (x, y) at turn step `turn` would go, and whether it may: Placement.barrier against the
-- balls on the table and the barriers already there, plus the per-side limit. For the preview and the server alike.
function Items.barrierSpot(
	state: State,
	side: EightBall.Side,
	tableParams: Geometry.TableParams,
	x: unknown,
	y: unknown,
	turn: unknown,
	balls: { { x: number, y: number, pocket: number? } }
): Placement.BarrierSpot?
	local spot = Placement.barrier(tableParams, x, y, turn, balls, state.barriers :: any)
	if spot and spot.valid and countFor(state.barriers :: any, side) >= Config.Abilities.Barrier.PerSide then
		spot.valid, spot.why = false, "You have a barrier on the table already"
	end
	return spot
end

-- The list an area ability's placements go in
local function areaList(state: State, item: Item): { Area }
	return if item == "vortex" then state.vortices else state.spaces
end

-- Where a Vortex or Freeze Space centred on (x, y) would go, and whether it may
function Items.areaSpot(
	state: State,
	side: EightBall.Side,
	item: Item,
	tableParams: Geometry.TableParams,
	x: unknown,
	y: unknown
): Placement.AreaSpot?
	local config = (Config.Abilities :: any)[AREAS[item] or ""]
	if not config then
		return nil
	end
	local spot = Placement.area(tableParams, x, y, config.Radius, config.PocketClearance or 0)
	if spot and spot.valid and countFor(areaList(state, item) :: any, side) >= config.PerSide then
		spot.valid, spot.why = false, `You have a {Items.NAMES[item]} on the table already`
	end
	return spot
end

-- Ratio's mark (development, Config.Abilities.Ratio) from a client's click: `target.x, target.y` its point on the
-- table and `target.turn` where it stopped the marker, 0 to 1. The ball nearest the point within PickRadius ball radii,
-- not the cue ball or the 8, gets marked. Returns the mark, or nil and why.
function Items.markSpot(
	balls: { EightBall.Ball },
	tableParams: Geometry.TableParams,
	target: unknown
): ({ id: number, ratio: number, boost: number }?, string?)
	local config = Config.Abilities.Ratio
	local x = if type(target) == "table" then (target :: any).x else nil
	local y = if type(target) == "table" then (target :: any).y else nil
	local ratio = if type(target) == "table" then (target :: any).turn else nil
	-- Checked one by one: a list of them would lose its nils
	local function finite(value: unknown): boolean
		return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
	end
	if not (finite(x) and finite(y) and finite(ratio)) then
		return nil, "Pick a ball"
	end
	if ratio < 0 or ratio > 1 then
		return nil, "Pick a ball"
	end
	local reach = config.PickRadius * tableParams.BallRadius
	local best: EightBall.Ball? = nil
	local bestDistance = reach * reach
	for _, ball in balls do
		if not ball.pocket then
			local d = (ball.x - x) ^ 2 + (ball.y - y) ^ 2
			if d <= bestDistance then
				best, bestDistance = ball, d
			end
		end
	end
	if not best then
		return nil, "Pick a ball"
	elseif best.id == 0 then
		return nil, "Pick a ball other than the cue ball"
	elseif best.id == 8 then
		return nil, "Can't mark the 8"
	end
	local boost = if math.abs(ratio - config.Sweet) <= config.Window then config.Boost else 1
	return { id = best.id, ratio = ratio, boost = boost }, nil
end

-- The storyboard's flow, step 2: the seat's waiting ability gets its target. From a client, so it's checked like a
-- legacy target (checkTarget), and a Spring Pad's mouse point is snapped and checked here (Items.padSpot): the client
-- only says where it pointed. Returns the ability and its checked target, or nil and why in words for the player (who
-- can then pick another place).
function Items.place(
	state: State,
	seat: number,
	target: unknown,
	balls: { EightBall.Ball },
	tableParams: Geometry.TableParams,
	groups: EightBall.Groups?
): (Item?, any, string?)
	local pending = state.pending
	if not pending or pending.seat ~= seat then
		return nil, nil, nil
	end
	local side: EightBall.Side = TableFlow.sideOf(seat)
	local kind = Items.TARGETS[pending.item]
	if kind == "cushion" then
		local x = if type(target) == "table" then (target :: any).x else nil
		local y = if type(target) == "table" then (target :: any).y else nil
		if type(x) ~= "number" or type(y) ~= "number" then
			return nil, nil, "Pick a place on a cushion"
		end
		local spot = Items.padSpot(state, side, tableParams, x, y)
		if not spot then
			return nil, nil, "Pick a place on a cushion"
		elseif not spot.valid then
			return nil, nil, spot.why
		end
		table.insert(state.pads, {
			side = side,
			started = false,
			rail = spot.rail,
			from = spot.from,
			to = spot.to,
			hits = 0,
		})
		state.pending = nil
		return pending.item, spot, nil
	end
	if kind == "mark" then
		local mark, why = Items.markSpot(balls, tableParams, target)
		if not mark then
			return nil, nil, why
		end
		state.mark = mark
		state.pending = nil
		return pending.item, mark, nil
	end
	if kind == "free" or kind == "area" then
		local x = if type(target) == "table" then (target :: any).x else nil
		local y = if type(target) == "table" then (target :: any).y else nil
		if kind == "free" then
			local turn = if type(target) == "table" then (target :: any).turn else nil
			local spot = Items.barrierSpot(state, side, tableParams, x, y, turn, balls :: any)
			if not spot then
				return nil, nil, "Pick a place on the table"
			elseif not spot.valid then
				return nil, nil, spot.why
			end
			table.insert(state.barriers, {
				side = side,
				started = false,
				ax = spot.ax,
				ay = spot.ay,
				bx = spot.bx,
				by = spot.by,
				x = spot.x,
				y = spot.y,
				turn = spot.turn,
				hits = 0,
			})
			state.pending = nil
			return pending.item, spot, nil
		end
		local spot = Items.areaSpot(state, side, pending.item, tableParams, x, y)
		if not spot then
			return nil, nil, "Pick a place on the table"
		elseif not spot.valid then
			return nil, nil, spot.why
		end
		table.insert(areaList(state, pending.item), { side = side, started = false, x = spot.x, y = spot.y })
		state.pending = nil
		return pending.item, spot, nil
	end
	local checked, why = checkTarget(state, side, kind, target, balls, tableParams, groups or {})
	if not checked then
		return nil, nil, why
	end
	apply(state, seat, pending.item, checked)
	state.pending = nil
	return pending.item, checked, nil
end

-- The seat backs out of placing its waiting ability (right-click, Esc, or leaving the view): with PlacementCancel
-- "refund" it goes back into the first slot, and the shot may use an ability again; with "lose" it's spent. Returns
-- the ability and whether it came back.
function Items.cancel(state: State, seat: number): (Item?, boolean)
	local pending = state.pending
	if not pending or pending.seat ~= seat then
		return nil, false
	end
	state.pending = nil
	local bar = state.bars[seat]
	if Config.Abilities.PlacementCancel ~= "refund" or bar.slots[#bar.slots] then
		return pending.item, false
	end
	for i = #bar.slots, 2, -1 do
		bar.slots[i] = bar.slots[i - 1]
	end
	bar.slots[1] = pending.item
	state.used = false
	return pending.item, true
end

-- After a shot: each pad's hits from the simulation (Simulate's padHits, in Items.effects' order), and the ones that
-- broke leave the table
function Items.afterShot(state: State, padHits: { number }, wallHits: { number }?)
	if wallHits then
		for i = #state.barriers, 1, -1 do
			local hits = wallHits[i]
			if hits then
				state.barriers[i].hits = hits
			end
			if state.barriers[i].hits >= Config.Abilities.Barrier.Hits then
				table.remove(state.barriers, i)
			end
		end
	end
	for i = #state.pads, 1, -1 do
		local hits = padHits[i]
		if hits then
			state.pads[i].hits = hits
		end
		if state.pads[i].hits >= Config.Abilities.SpringPad.Hits then
			table.remove(state.pads, i)
		end
	end
end

-- What the items on now change about the next shot, for the simulation on the server and every screen, and to draw
function Items.effects(state: State): Simulate.Effects
	local frozen, blocked, oil = {}, {}, {}
	for id in state.frozen do
		table.insert(frozen, id)
	end
	for index in state.blocked do
		table.insert(blocked, index)
	end
	for _, patch in state.oil do
		table.insert(oil, { x = patch.x, y = patch.y })
	end
	table.sort(frozen)
	table.sort(blocked)
	local pads: { Simulate.Pad } = {}
	for _, pad in state.pads do
		table.insert(pads, { rail = pad.rail, from = pad.from, to = pad.to, hits = pad.hits })
	end
	local barriers: { Simulate.Barrier } = {}
	for _, barrier in state.barriers do
		table.insert(
			barriers,
			{ ax = barrier.ax, ay = barrier.ay, bx = barrier.bx, by = barrier.by, hits = barrier.hits }
		)
	end
	local function centres(list: { Area }): { { x: number, y: number } }
		local out = {}
		for _, area in list do
			table.insert(out, { x = area.x, y = area.y })
		end
		return out
	end
	return {
		blast = state.blast,
		bomb = state.bomb or nil,
		holdSpin = state.holdSpin or nil,
		ratio = if state.mark
			then { id = state.mark.id, boost = state.mark.boost, share = state.mark.ratio }
			else nil,
		frozen = frozen,
		blocked = blocked,
		oil = oil,
		pads = pads,
		barriers = barriers,
		vortices = centres(state.vortices),
		spaces = centres(state.spaces),
	}
end

-- Whether a pocket may be called for the 8: not while it's blocked
function Items.callable(state: State, pocket: number?): boolean
	return pocket == nil or not state.blocked[pocket]
end

-- The most power the seat's shooter may use: past 1 while their Power Shot is on, or their 200% Shot (development;
-- not on the break unless DoubleShot.OnBreak, since a break already leaves at BreakPower times full speed)
function Items.maxPower(state: State, seat: number, isBreak: boolean?): number
	local max = if state.powerShot == seat then Config.Items.PowerShotMax else 1
	if state.boost == seat and (Config.Abilities.DoubleShot.OnBreak or not isBreak) then
		max = math.max(max, Config.Abilities.DoubleShot.Max)
	end
	return max
end

-- Every effect that lasts until the end of the other side's next turn
local function lastings(state: State): { Lasting }
	local all: { Lasting } = {}
	for _, lasting in state.frozen do
		table.insert(all, lasting)
	end
	for _, lasting in state.blocked do
		table.insert(all, lasting)
	end
	for _, patch in state.oil do
		table.insert(all, patch)
	end
	if Config.Abilities.SpringPad.Lifetime == "turn" then
		for _, pad in state.pads do
			table.insert(all, pad)
		end
	end
	for _, list in
		{ state.barriers :: any, state.vortices :: any, state.spaces :: any, state.guards } :: { { Lasting } }
	do
		for _, lasting in list do
			table.insert(all, lasting)
		end
	end
	return all
end

-- A shot is up for `seat`: nothing used on it yet, and the last shot's Blast Ball is spent, even if that shot never
-- went. `fresh` when it starts a new turn: for effects the other side used, this is their next turn.
function Items.newShot(state: State, seat: number, fresh: boolean)
	state.used = false
	-- An ability still waiting for its target when its shot ends (the clock ran out) is spent
	state.pending = nil
	state.blast = false
	state.boost = nil
	state.bomb = false
	state.holdSpin = false
	state.mark = nil
	if fresh then
		local side: EightBall.Side = TableFlow.sideOf(seat)
		-- What this side picked on its last turn is off limits for this one
		local targets = state.targets[side]
		targets.before, targets.now = targets.now, {}
		for _, lasting in lastings(state) do
			if lasting.side ~= side then
				lasting.started = true
			end
		end
	end
end

-- The turn passes from `seat`: its Power Shot ends, and so does every effect the other side used whose next turn this
-- was
function Items.turnEnded(state: State, seat: number)
	state.powerShot = nil
	local side = TableFlow.sideOf(seat)
	local function over(lasting: Lasting): boolean
		return lasting.side ~= side and lasting.started
	end
	for id, lasting in state.frozen do
		if over(lasting) then
			state.frozen[id] = nil
		end
	end
	for id, lasting in state.blocked do
		if over(lasting) then
			state.blocked[id] = nil
		end
	end
	for i = #state.oil, 1, -1 do
		if over(state.oil[i]) then
			table.remove(state.oil, i)
		end
	end
	if Config.Abilities.SpringPad.Lifetime == "turn" then
		for i = #state.pads, 1, -1 do
			if over(state.pads[i]) then
				table.remove(state.pads, i)
			end
		end
	end
	for i = #state.guards, 1, -1 do
		if over(state.guards[i]) then
			table.remove(state.guards, i)
		end
	end
	local abilities = Config.Abilities
	for _, entry in
		{
			{ list = state.barriers :: any, lifetime = abilities.Barrier.Lifetime },
			{ list = state.vortices :: any, lifetime = abilities.Vortex.Lifetime },
			{ list = state.spaces :: any, lifetime = abilities.FreezeSpace.Lifetime },
		}
	do
		if entry.lifetime == "turn" then
			for i = #entry.list, 1, -1 do
				if over(entry.list[i]) then
					table.remove(entry.list, i)
				end
			end
		end
	end
end

return Items
