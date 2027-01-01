--!strict
-- One game of 8-ball on one table: who's seated, whose turn it is, ball in hand, and the shots they ask for. The
-- server is the referee: a shot only goes once every check in `shoot` passes. Once the 8 decides the game, or a
-- player presses Leave with no teammate left to play on, its players see the end screen, with who won and why and each
-- player's stats, and anyone else near the table sees the result as a banner. When every player still in presses
-- Rematch, or the end screen's time is up, the game tells TableService, which starts the rematch or ends the game.
-- Each turn has a shot clock: running out is a foul. A seat can hold Coach, the bot (Seat.luau), which plays its turns
-- here with ShotPicker's shots, through the same checks as a player's. Each seat's item bar fills as turns start and
-- balls drop (Items.luau), and every screen hears about it through ItemsChanged.
-- Leaving (GAME_SPEC): a player who leaves the server, or runs out of time Config.Shot.TimeoutsToRemove turns in a row,
-- frees their seat for anyone to take; on its turn the game waits OpenSpotWaitSeconds for a taker, then a 2v2
-- teammate plays for it, or in 1v1 the other player wins. Leave is a choice to give up: that seat stays empty. Every
-- way of leaving goes through `vacate` and Shared/Rules/Leaving.luau, which decides who shoots and who wins.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Awards = require(ReplicatedStorage.Shared.Rules.Awards)
local EightBall = require(ReplicatedStorage.Shared.Rules.EightBall)
local Geometry = require(ReplicatedStorage.Shared.Physics.Geometry)
local SaveData = require(ReplicatedStorage.Shared.SaveData)
local Items = require(ReplicatedStorage.Shared.Items)
local Leaving = require(ReplicatedStorage.Shared.Rules.Leaving)
local Placement = require(ReplicatedStorage.Shared.Placement)
local PhysicsTestAccess = require(ReplicatedStorage.Shared.PhysicsTestAccess)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Seat = require(ReplicatedStorage.Shared.Seat)
local ShotPicker = require(ReplicatedStorage.Shared.Rules.ShotPicker)
local ShotStance = require(ReplicatedStorage.Shared.ShotStance)
local Simulate = require(ReplicatedStorage.Shared.Physics.Simulate)
local TableFlow = require(ReplicatedStorage.Shared.Rules.TableFlow)
local TableSpace = require(ReplicatedStorage.Shared.TableSpace)
local Balls = require(script.Parent.Balls)

export type Match = {
	tableModel: Model,
	-- In turn order: A1, B1, then A2 and B2 on a 2v2 table
	seats: { Seat.Seat },
	-- The seat whose turn it is, and who shoots for it: its own player, or their teammate once they've left. Nil while
	-- the game waits for someone to take that seat (`waiting`).
	turnSeat: number,
	shooter: Seat.Seat?,
	-- While the coin flip that picked the breaker still plays: nobody shoots, aims or uses an item, and no clock runs
	-- until the first turn starts once it's over
	intro: boolean,
	-- Each seat's state (Leaving.State): "in", "left" after Leave, "open" while it waits for a taker, "gone" after
	-- that. A player who left keeps their place in `seats` until someone takes it, so the sides stay put.
	states: { [number]: Leaving.State },
	-- Each open seat's wait: a token, so a wait ended by a takeover does nothing when its timer fires, and when it ends
	-- in the server's time
	windows: { [number]: {} },
	closesAt: { [number]: number },
	-- The game is waiting for a taker on this turn, whether the turn, once someone plays it, is a new one (bar points),
	-- and whether it carries on a shot already under way (its item use and Blast Ball stay as they were)
	waiting: boolean,
	pendingFresh: boolean,
	pendingSameShot: boolean,
	-- Each player's shot-clock timeouts in a row, cleared when they shoot
	timeoutsInRow: { [Seat.Seat]: number },
	-- TableService's part: the seats changed (the prompt), a player is off the table (name tag), nobody's left (reset)
	hooks: Hooks,
	-- Whether the shooter may place the cue ball anywhere before their next shot, after a foul
	ballInHand: boolean,
	-- When the turn's shot clock runs out, in the server's time, and a token for it while it runs: a timer that finds
	-- another token, or none because the shot went, does nothing
	clockEndsAt: number,
	clock: {}?,
	isBreak: boolean,
	groups: EightBall.Groups,
	-- When each player last asked for a shot, and last used an item, for the rate limits
	lastRequest: { [Seat.Seat]: number },
	lastUse: { [Seat.Seat]: number },
	-- How many times each player used each ability this game, for mastery (Progress/Mastery)
	used: { [Seat.Seat]: { [string]: number } },
	-- When each player last backed out of placing an ability (CancelAbility), for its own rate limit
	lastCancel: { [Seat.Seat]: number },
	-- No more shots: the game is over, or was ended
	ended: boolean,
	-- The game's RequestShot, AimUpdate, UseItem and GiveItem connections, and when the shooter's last live aim was
	-- passed on
	connection: RBXScriptConnection?,
	aimConnection: RBXScriptConnection?,
	useConnection: RBXScriptConnection?,
	giveConnection: RBXScriptConnection?,
	-- The storyboard abilities' ActivateAbility, PlaceAbility and CancelAbility connections (development)
	abilityConnections: { RBXScriptConnection },
	-- Until when (server time) an activated ability's use animation plays: no shot before it ends
	animationEndsAt: number,
	lastAim: number,
	-- Each player's stats for the end screen
	stats: { [Seat.Seat]: EightBall.Stats },
	-- Each player's "Nice shot!" pots, for the end screen's awards (Rules/Awards)
	nice: { [Seat.Seat]: number },
	-- Each seat's item bar and slots, and the points earned since every screen last heard, for their pops
	items: Items.State,
	pops: { Items.Pop },
	-- Once the game is over, each player's answer on the end screen: true for Rematch, false for Back to lobby. Closed
	-- once the end screen is done with, after which nothing more happens.
	votes: { [Seat.Seat]: boolean },
	closed: boolean,
	-- Called once the end screen closes, for TableService to start the rematch or end the game and re-rack
	onEnd: (rematch: boolean) -> (),
	-- A unique id for this game, so its rewards are paid once (Server/Progression), and when it started (os.clock)
	id: string,
	startedAt: number,
}

export type Hooks = {
	changed: () -> (),
	offTable: (player: Player) -> (),
	reset: () -> (),
	-- The tutorial (Server/TutorialService) only. Each human shot's steps as events (Rules/Tutorial.EVENTS: placedCue,
	-- shotTaken, groupSet, keptTurn, eightLegal, eightIllegal); for eightIllegal it may return balls to put back, and
	-- the same player shoots again instead of the game ending
	event: ((player: Seat.Seat, name: string, before: { Simulate.Ball }) -> { Simulate.Ball }?)?,
	-- What Coach does on its turn instead of a shot: "pass" hands the turn over, "foul" with ball in hand; nil plays.
	-- A second value replaces the banner shown as it hands over
	coachPlan: (() -> (string?, string?))?,
	-- The side that breaks, instead of the coin's 50/50
	breakSide: EightBall.Side?,
	-- Seconds per shot instead of Config.Shot.ClockSeconds (the tutorial gives a beginner longer to read and try)
	clockSeconds: number?,
	-- No bar points this game, so no charges arrive on their own (the tutorial: the pool course has none, the ability
	-- course lends its own with Match.lend)
	noBar: boolean?,
	-- The game starts on the table as it is, with no break (the ability course)
	noBreak: boolean?,
	-- The tutorial hears the storyboard abilities: "abilityActivated" (with whether it waits to be placed),
	-- "abilityPlaced", "abilityCancelled" and "parried"
	abilityEvent: ((player: Seat.Seat, name: string, item: string?, waits: boolean?) -> ())?,
}

-- A decided game, for Server/Progression: each seat's player as it ended, with their side, shots, their own balls
-- sunk (`sunk`: EightBall's Stats.own, what rewards pay for; the end screen's wider count is in its rows), and whether
-- they were still in the game
export type Finished = {
	id: string,
	seconds: number,
	winner: EightBall.Side,
	bot: boolean,
	seats: {
		{
			player: Player,
			side: EightBall.Side,
			shots: number,
			sunk: number,
			present: boolean,
			used: { [string]: number },
		}
	},
}

local finishedListeners: { (Finished) -> () } = {}

local Match = {}

-- Coach's aim error, and the items bars give
local random = Random.new()
local function roll(): number
	return random:NextNumber()
end

-- The banner's words for each foul, and for how a game ended
local FOUL_TEXT: { [EightBall.Foul]: string } = {
	scratch = "cue ball in",
	nothingHit = "no ball hit",
	wrongBall = "wrong ball first",
	noRail = "no rail after contact",
}
-- After "<winner> wins: ", naming who sank it (Fable pass 4b): "Player2 sank the 8 in the wrong pocket"
local REASON_TEXT: { [EightBall.Reason]: string } = {
	eightPotted = "sank the 8 in the called pocket",
	eightEarly = "sank the 8 too early",
	eightWrongPocket = "sank the 8 in the wrong pocket",
	eightOnFoul = "sank the 8 on a foul",
}

local function log(match: Match, message: string)
	if Config.Debug.LogShots and RunService:IsStudio() then
		print(`[{match.tableModel.Name}] {message}`)
	end
end

-- Whether a player holds a seat in this game and is still playing it
local function playing(match: Match, player: Seat.Seat): boolean
	local seat = table.find(match.seats, player)
	return seat ~= nil and match.states[seat] == "in"
end

function Match.isPlaying(match: Match, player: Seat.Seat): boolean
	return playing(match, player)
end

-- A1 and A2 are side A, B1 and B2 side B. In Studio solo you're A.
local function sideOf(match: Match, player: Seat.Seat): EightBall.Side
	return TableFlow.sideOf(table.find(match.seats, player) :: number)
end

-- Who shoots for a seat: its own player, or once they've left, their teammate. Nil while the game waits for a taker.
local function shooterFor(match: Match, seat: number): Seat.Seat?
	local shooting = Leaving.shooterSeat(seat, match.states, #match.seats)
	return if shooting then match.seats[shooting] else nil
end

-- The seats as every screen sees them: a player who left shows as the teammate playing for them, and a seat nobody
-- plays for as false (a player who left the server can't be sent)
local function seatsShown(match: Match): { Seat.Seat | false }
	local shown: { Seat.Seat | false } = {}
	for seat in match.seats do
		local occupant = if match.states[seat] == "in" then match.seats[seat] else nil
		local teammate = if match.states[seat] ~= "open" then shooterFor(match, seat) else nil
		shown[seat] = occupant or teammate or false
	end
	return shown
end

-- The seat the game is waiting on, while it waits: the turn's seat if it's free, or its side's open seat
local function waitingSeat(match: Match): number?
	if not match.waiting then
		return nil
	end
	if match.states[match.turnSeat] == "open" then
		return match.turnSeat
	end
	for seat = 1, #match.seats do
		if seat % 2 == match.turnSeat % 2 and match.states[seat] == "open" then
			return seat
		end
	end
	return nil
end

-- A name for whoever plays a seat now, or its last player while it's free
local function seatName(match: Match, seat: number): string
	return Seat.name(shooterFor(match, seat) or match.seats[seat])
end

-- The ids of the balls down, for every screen's top bar
local function ballsDown(match: Match): { number }
	local down = {}
	for _, ball in Balls.get(match.tableModel) do
		if ball.pocket then
			table.insert(down, ball.id)
		end
	end
	return down
end

-- TurnStarted's values for the game as it stands. Once it's over, nobody shoots while its result shows. While it waits
-- for someone to take a seat there's no shooter either, and the last value says until when it waits.
local function turnMessage(match: Match): ...any
	local shooter = if match.ended then nil else match.shooter
	local callPocket = shooter ~= nil
		and EightBall.groupCleared(match.groups, sideOf(match, shooter), Balls.get(match.tableModel))
	local waitedOn = if match.ended then nil else waitingSeat(match)
	return match.tableModel,
		shooter,
		shooter ~= nil and match.ballInHand,
		seatsShown(match),
		callPocket,
		match.groups,
		ballsDown(match),
		if shooter then match.clockEndsAt else nil,
		if waitedOn then match.closesAt[waitedOn] else nil
end

-- Tells every screen, or one, about each seat's bar and slots, with the pops earned since the last time, and the
-- effects on the table
local function sendItems(match: Match, player: Player?)
	local effects = Items.effects(match.items)
	if player then
		Remotes.ItemsChanged:FireClient(player, match.tableModel, match.items.bars, {}, effects)
		return
	end
	Remotes.ItemsChanged:FireAllClients(match.tableModel, match.items.bars, match.pops, effects)
	match.pops = {}
end

-- The turn passes from `seat`: its Power Shot ends, so do the other side's effects whose next turn this was, and with
-- SinkItemsWaitForTurnEnd on, the items its sinks filled arrive now
local function turnEnds(match: Match, seat: number)
	Items.turnEnded(match.items, seat)
	if Config.Items.SinkItemsWaitForTurnEnd then
		Items.award(match.items, seat, roll)
	end
end

local startTurn: (Match, boolean, boolean?) -> ()
local vacate: (Match, number, Leaving.State, string?) -> ()

-- The shot clock ran out: a foul, so the turn passes with ball in hand, or on the break the next player breaks. The
-- shooter's Config.Shot.TimeoutsToRemove-th timeout in a row removes them from the game, the same as leaving: their
-- seat opens for anyone to take.
local function timeOut(match: Match)
	local shooter = match.shooter
	if match.ended or not shooter then
		return
	end
	log(match, `{shooter.Name} ran out of time`)
	EightBall.countTimeout(match.stats[shooter])
	turnEnds(match, match.turnSeat)
	local wasBreak = match.isBreak
	match.turnSeat, match.ballInHand = TableFlow.afterTimeout(match.turnSeat, #match.seats, match.isBreak)
	local inRow, removed = Leaving.afterTimeout(match.timeoutsInRow[shooter], Config.Shot.TimeoutsToRemove)
	match.timeoutsInRow[shooter] = inRow
	local ownSeat = table.find(match.seats, shooter)
	removed = removed and not Seat.isBot(shooter) and ownSeat ~= nil and match.states[ownSeat :: number] == "in"
	local name = seatName(match, match.turnSeat)
	local next = if wasBreak then `{name} breaks.` else `{name} has ball in hand.`
	local text = if removed
		then `Time's up {inRow} times in a row: {Seat.name(shooter)} is out of the game. {next}`
		else `Time's up. {next}`
	Remotes.Banner:FireAllClients(match.tableModel, text, Config.Timers.FoulBannerSeconds, "timeout")
	if removed then
		log(match, `{shooter.Name} is removed after {inRow} timeouts in a row`)
		-- No banner of its own: this one says it. Their turn is already over, so only the startTurn below runs.
		match.shooter = nil
		vacate(match, ownSeat :: number, "open", nil)
		if match.ended then
			return
		end
	end
	startTurn(match, true)
end

local shoot: (Match, Seat.Seat, ...unknown) -> ()

-- How far `player`'s character is from a table's felt, or infinity with no character
local function distanceTo(player: Player, tableModel: Instance): number
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local felt = tableModel:FindFirstChild("Felt")
	if not (root and root:IsA("BasePart") and felt and felt:IsA("BasePart")) then
		return math.huge
	end
	return (root.Position - felt.Position).Magnitude
end

-- Whether `player`'s screen follows this table, so it can show the live aim (ActiveTable's rule, seen from the
-- server): they play here, they joined here, or no other table is clearly nearer to them
local function follows(match: Match, player: Player): boolean
	if table.find(match.seats, player) then
		return true
	end
	local joined = player:GetAttribute("JoinedTable")
	if joined ~= nil then
		return joined == match.tableModel.Name
	end
	local within = distanceTo(player, match.tableModel) - Config.Join.ActiveTableMargin
	for _, other in (match.tableModel.Parent :: Instance):GetChildren() do
		if other ~= match.tableModel and other:IsA("Model") and distanceTo(player, other) < within then
			return false
		end
	end
	return true
end

-- Sends the shooter's live aim to the screens following this table, but not the shooter's own, for anyone there in
-- the top-down view to draw
function Match.sendAim(match: Match, state: TableFlow.AimState)
	for _, other in Players:GetPlayers() do
		if other ~= match.shooter and follows(match, other) then
			Remotes.AimRelay:FireClient(other, match.tableModel, state)
		end
	end
end

-- Each Coach figure's current glide, so a newer one takes over
local glides: { [Model]: {} } = {}

-- Glides a Coach figure to (toX, toY) in table space, standing on top of the table when that's over it, facing
-- (faceX, faceY), at Config.Stance's speeds. Its figure is anchored, so it glides; every screen poses it once it stands
-- still.
local function glideCoach(match: Match, bot: Model, toX: number, toY: number, faceX: number, faceY: number)
	local token = {}
	glides[bot] = token
	local felt = match.tableModel:FindFirstChild("Felt") :: BasePart
	local seats = match.tableModel:FindFirstChild("Seats")
	local marker = seats and seats:FindFirstChild("A1")
	local root = bot:FindFirstChild("HumanoidRootPart") :: BasePart
	local stance = Config.Stance
	local halfX, halfY = Config.Table.Length / 2 + stance.TableEdge, Config.Table.Width / 2 + stance.TableEdge
	-- Its root's height standing there: on the table, or on the floor where the seat markers lie, on 2-stud R6 legs
	local toHeight = if ShotStance.overTable(toX, toY, halfX, halfY) or not (marker and marker:IsA("BasePart"))
		then felt.Position.Y + felt.Size.Y / 2 + stance.TableStandHeight
		else marker.Position.Y + marker.Size.Y / 2
	toHeight += 2 + root.Size.Y / 2
	local ball = TableSpace.toWorld(felt, faceX, faceY, 0).Position
	task.spawn(function()
		while glides[bot] == token and bot.Parent do
			local dt = task.wait()
			local at = bot:GetPivot().Position
			local x, y = TableSpace.toTable(felt, at)
			local newX, newY, height = ShotStance.step(x, y, at.Y, toX, toY, toHeight, stance.Speed, stance.Climb, dt)
			local spot = TableSpace.toWorld(felt, newX, newY, 0).Position
			local position = Vector3.new(spot.X, height, spot.Z)
			bot:PivotTo(CFrame.lookAt(position, Vector3.new(ball.X, height, ball.Z)))
			if newX == toX and newY == toY and height == toHeight then
				break
			end
		end
		if glides[bot] == token then
			glides[bot] = nil
		end
	end)
end

-- Every Coach that isn't shooting goes back to its seat's spot, facing the table, out of the shooter's way; once the
-- game is over, every Coach does
local function seatCoaches(match: Match)
	local felt = match.tableModel:FindFirstChild("Felt") :: BasePart
	local seats = match.tableModel:FindFirstChild("Seats")
	for seat, occupant in match.seats do
		local marker = seats and seats:FindFirstChild(TableFlow.SEAT_NAMES[seat])
		local shooting = occupant == match.shooter and not match.ended
		if not shooting and occupant:IsA("Model") and marker and marker:IsA("BasePart") then
			local x, y = TableSpace.toTable(felt, marker.Position)
			glideCoach(match, occupant, x, y, 0, 0)
		end
	end
end

-- Coach's turn, slow enough to follow, with its aim showing live: it waits ReadySeconds (with ball in hand, holding the
-- cue ball where it'll go), swings its aim onto its shot over AimSeconds, draws the cue back over PullSeconds, then
-- shoots through the same checks as a player's shot. A turn that's over by then (the game ended) stops it.
local function botTurn(match: Match, clock: {})
	local bot = match.shooter :: Seat.Seat
	-- The tutorial's Coach: a pause, then it hands the turn over (with ball in hand after a foul on purpose)
	local plan: string?, banner: string? = nil, nil
	if match.hooks.coachPlan then
		plan, banner = match.hooks.coachPlan()
	end
	if plan then
		task.delay(Config.Tutorial.CoachSeconds, function()
			if match.ended or match.clock ~= clock then
				return
			end
			match.clock = nil
			turnEnds(match, match.turnSeat)
			match.turnSeat = TableFlow.nextTurn(match.turnSeat, #match.seats, false, false)
			match.ballInHand = plan == "foul"
			match.isBreak = false
			local text = banner
				or if plan == "foul" then Config.Tutorial.CoachFoulText else Config.Tutorial.CoachPassText
			Remotes.Banner:FireAllClients(match.tableModel, text, Config.Timers.FoulBannerSeconds)
			startTurn(match, true)
		end)
		return
	end
	local float = function(): number
		return random:NextNumber()
	end
	local shot = ShotPicker.coach(
		Balls.get(match.tableModel),
		match.groups,
		sideOf(match, bot),
		match.isBreak,
		match.ballInHand,
		Config.Coach,
		PhysicsTestAccess.params(),
		float,
		Items.effects(match.items).blocked
	)
	local coach = Config.Coach
	local aim = math.atan2(shot.dirY, shot.dirX)
	if bot:IsA("Model") then
		-- It goes to stand behind the cue ball, where it'll place it with ball in hand, like a player: a little to the
		-- left of the shot's line, facing along it, and clear of the table's edge when it isn't on top
		local cue = ShotPicker.cueBall(Balls.get(match.tableModel))
		local cueX, cueY = shot.cueX or cue.x, shot.cueY or cue.y
		local stance = Config.Stance
		local spot, face = ShotStance.spot(cueX, cueY, aim, stance.Distance, stance.Side)
		local halfX, halfY = Config.Table.Length / 2 + stance.TableEdge, Config.Table.Width / 2 + stance.TableEdge
		local at = ShotStance.clear(spot.x, spot.y, halfX, halfY, stance.Clear)
		glideCoach(match, bot, at.x, at.y, face.x, face.y)
	end
	local fromAim = aim + math.rad(coach.AimSwing) * (if random:NextNumber() < 0.5 then -1 else 1)
	task.spawn(function()
		local started = os.clock()
		while match.clock == clock do
			local t = os.clock() - started
			local aiming = math.clamp((t - coach.ReadySeconds) / coach.AimSeconds, 0, 1)
			local drawing = math.clamp((t - coach.ReadySeconds - coach.AimSeconds) / coach.PullSeconds, 0, 1)
			-- Easing in, so it settles onto the shot
			local settled = 1 - (1 - aiming) ^ 2
			Match.sendAim(match, {
				aim = (fromAim + (aim - fromAim) * settled) % (2 * math.pi),
				pull = drawing * shot.power,
				held = drawing > 0,
				placing = shot.cueX ~= nil and t < coach.ReadySeconds,
				cueX = shot.cueX,
				cueY = shot.cueY,
				pocket = shot.calledPocket,
			})
			if t >= coach.ReadySeconds + coach.AimSeconds + coach.PullSeconds then
				break
			end
			task.wait(1 / Config.Aim.RelayRate)
		end
		if match.clock == clock then
			shoot(match, bot, shot.dirX, shot.dirY, shot.power, shot.cueX, shot.cueY, shot.calledPocket)
		end
	end)
end

-- Backs the turn's seat out of placing its ability (Items.cancel) and tells every screen
local function dropPending(match: Match)
	local seat = match.items.pending and match.items.pending.seat
	if not seat then
		return
	end
	local item, refunded = Items.cancel(match.items, seat)
	if item then
		log(match, `{Items.NAMES[item]} {if refunded then "put back" else "lost"}`)
		Remotes.AbilityCancelled:FireAllClients(match.tableModel, seat, item, refunded)
		sendItems(match)
	end
end

-- Starts a shot's clock and tells every screen. `fresh` when a new turn starts, a new player's visit to the table,
-- rather than a shot the same player keeps: its seat's bar gets TurnPoints. `sameShot` when the shot under way carries
-- on with someone else (its shooter left): it isn't a new shot, so an item used on it stays used, Blast Ball included.
function startTurn(match: Match, fresh: boolean, sameShot: boolean?)
	match.intro = false
	match.shooter = shooterFor(match, match.turnSeat)
	if not match.shooter then
		-- Nobody may play this seat yet: wait for someone to take it (or its wait to end). Its clock stops, and the turn
		-- starts, with its bar points if it's a new one, once someone plays it.
		match.waiting = true
		-- An ability its shooter was placing goes back (or is lost, per PlacementCancel): nobody is there to place it
		dropPending(match)
		match.pendingFresh = match.pendingFresh or fresh
		match.pendingSameShot = (match.pendingSameShot or sameShot == true) and not match.pendingFresh
		match.clock = nil
		match.tableModel:SetAttribute("BreakNext", match.isBreak)
		log(match, `waiting for someone to take seat {TableFlow.SEAT_NAMES[match.turnSeat]}`)
		Remotes.TurnStarted:FireAllClients(turnMessage(match))
		sendItems(match)
		seatCoaches(match)
		return
	end
	fresh = fresh or (match.waiting and match.pendingFresh)
	sameShot = not fresh and (sameShot == true or (match.waiting and match.pendingSameShot))
	match.waiting, match.pendingFresh, match.pendingSameShot = false, false, false
	local pop = if fresh and not match.hooks.noBar
		then Items.add(match.items, match.turnSeat, Config.Items.TurnPoints, roll)
		else nil
	if pop then
		table.insert(match.pops, pop)
	end
	if not sameShot then
		-- An ability still waiting for its place when its shot's clock ran out is spent (Items.newShot)
		local stale = match.items.pending
		Items.newShot(match.items, match.turnSeat, fresh)
		if stale then
			Remotes.AbilityCancelled:FireAllClients(match.tableModel, stale.seat, stale.item, false)
		end
		match.animationEndsAt = 0
	end
	-- Tells the shooter's screen to start the shot at break power before the server's copy arrives. Display only.
	match.tableModel:SetAttribute("BreakNext", match.isBreak)
	local clock = {}
	match.clock = clock
	local seconds = match.hooks.clockSeconds or Config.Shot.ClockSeconds
	match.clockEndsAt = workspace:GetServerTimeNow() + seconds
	task.delay(seconds, function()
		if match.clock == clock then
			timeOut(match)
		end
	end)
	Remotes.TurnStarted:FireAllClients(turnMessage(match))
	sendItems(match)
	seatCoaches(match)
	if Seat.isBot(match.shooter :: Seat.Seat) then
		botTurn(match, clock)
	end
end

-- The shooter's screen sent where they're aiming. Display only, so a bad or late one is simply dropped.
local function relayAim(match: Match, player: Seat.Seat, ...: unknown)
	local now = os.clock()
	if
		match.ended
		or player ~= match.shooter
		or Balls.isRolling(match.tableModel)
		or now - match.lastAim < Config.Aim.RelayMinGap
	then
		return
	end
	match.lastAim = now
	local tableParams = PhysicsTestAccess.params().Table
	local aim, pull, held, placing, cueX, cueY, pocket = ...
	local state = TableFlow.readAim(
		aim,
		pull,
		held,
		placing,
		cueX,
		cueY,
		pocket,
		match.ballInHand,
		Geometry.build(tableParams),
		tableParams,
		Items.maxPower(match.items, match.turnSeat, match.isBreak)
	)
	if state then
		Match.sendAim(match, state)
	end
end

-- The end screen closes, once: with a rematch, or with the game ending
local function close(match: Match, rematch: boolean)
	if match.closed then
		return
	end
	match.closed = true
	match.onEnd(rematch)
end

-- The game is decided, and nobody's turn is on. Its players see the end screen; anyone else gets a banner.
local function finish(match: Match, winner: EightBall.Side, why: string, reason: string?)
	match.ended = true
	-- The winners still in the game
	local names = {}
	for seat, player in match.seats do
		if TableFlow.sideOf(seat) == winner and match.states[seat] == "in" then
			table.insert(names, Seat.name(player))
		end
	end
	-- In Studio solo the one player is side A, so side B can win with nobody on it
	local text = if #names == 0
		then `{Seat.name(match.seats[1])} loses: {why}`
		else `{table.concat(names, " and ")} {if #names == 1 then "wins" else "win"}: {why}`
	log(match, text)
	Remotes.TurnStarted:FireAllClients(turnMessage(match))
	-- Items and bars are cleared at the end of a game
	Remotes.ItemsChanged:FireAllClients(match.tableModel, nil)
	seatCoaches(match)
	-- A row for each seat's player still in the server (one who left the server can't be sent), so a player who took
	-- a seat over has their own row and the leaver's is dropped
	local rows = {}
	for seat, player in match.seats do
		if player.Parent == nil then
			continue
		end
		local stats = match.stats[player]
		table.insert(rows, {
			player = player,
			side = TableFlow.sideOf(seat),
			shots = stats.shots,
			kept = stats.kept,
			sunk = stats.sunk,
			bestRun = stats.bestRun,
			fouls = stats.fouls,
			nice = match.nice[player] or 0,
			awards = {},
		})
	end
	-- The award ribbons (BUILD_PLAN 6d), from these rows' own numbers: each row lists the award ids it earned
	for _, award in Awards.compute(rows :: any) do
		table.insert(rows[award.row].awards, award.id)
	end
	-- A rematch needs every seat held by its player, so not after someone pressed Leave or a seat stayed empty
	local canRematch = Leaving.allIn(match.states, #match.seats)
	local closesAt = workspace:GetServerTimeNow() + Config.Timers.EndScreenSeconds
	for _, player in Players:GetPlayers() do
		if playing(match, player) then
			-- `reason`: the 8's rule that decided it (EightBall's reason id), nil for a leave or a forfeit
			Remotes.GameOver:FireClient(player, match.tableModel, text, winner, rows, canRematch, closesAt, reason)
		else
			Remotes.Banner:FireClient(player, match.tableModel, text, Config.Timers.ResultSeconds)
		end
	end
	task.delay(Config.Timers.EndScreenSeconds, close, match, false)
	-- Rewards (Server/Progression): every seat as the game ended, bots marked so a game with one pays nobody
	local finished: Finished = {
		id = match.id,
		seconds = os.clock() - match.startedAt,
		winner = winner,
		bot = false,
		seats = {},
	}
	for seat, player in match.seats do
		if Seat.isBot(player) then
			finished.bot = true
		elseif typeof(player) == "Instance" and player:IsA("Player") then
			local stats = match.stats[player]
			table.insert(finished.seats, {
				player = player,
				side = TableFlow.sideOf(seat),
				shots = if stats then stats.shots else 0,
				sunk = if stats then stats.own else 0,
				present = match.states[seat] == "in" and player.Parent ~= nil,
				used = table.clone(match.used[player] or {}),
			})
		end
	end
	for _, listener in finishedListeners do
		task.spawn(listener, finished)
	end
	-- Coach always wants a rematch
	for _, seat in match.seats do
		if Seat.isBot(seat) then
			Match.vote(match, seat, true)
		end
	end
end

function shoot(
	match: Match,
	player: Seat.Seat,
	dirX: unknown,
	dirY: unknown,
	power: unknown,
	cueX: unknown,
	cueY: unknown,
	calledPocket: unknown,
	spinTop: unknown,
	spinSide: unknown
)
	local tableModel = match.tableModel
	local now = os.clock()
	local isShooter = player == match.shooter
	local rolling = Balls.isRolling(tableModel)
	if
		not TableFlow.mayRequest(
			match.ended,
			isShooter,
			rolling,
			match.lastRequest[player],
			now,
			Config.Shot.RequestCooldown
		)
	then
		return
	end
	match.lastRequest[player] = now
	local params = PhysicsTestAccess.params()
	local layout = Geometry.build(params.Table)
	local side: EightBall.Side = sideOf(match, player)
	local onEight = EightBall.groupCleared(match.groups, side, Balls.get(tableModel))
	local maxPower = Items.maxPower(match.items, match.turnSeat, match.isBreak)
	local request = TableFlow.readShot(dirX, dirY, power, calledPocket, onEight, layout, maxPower)
	-- Where the cue strikes the cue ball (GAME_SPEC: Spin): inside Config.Spin.MaxOffset, or the request is dropped
	local top, sideSpin = TableFlow.readSpin(spinTop, spinSide, Config.Spin.MaxOffset)
	-- Not while an ability's use animation plays, or while it waits to be placed. Checked before the cue ball is placed,
	-- so a refused shot never moves it on the server where no screen sees (security audit 2026-12-25)
	if match.items.pending or workspace:GetServerTimeNow() < match.animationEndsAt then
		return
	end
	-- Nobody can call a pocket that's blocked
	if
		not request
		or not top
		or not sideSpin
		or not Items.callable(match.items, request.calledPocket)
		-- Ball in hand can't put the cue ball inside a Barrier (development)
		or (type(cueX) == "number" and type(cueY) == "number" and not Placement.clearOfBarriers(
			params.Table,
			cueX,
			cueY,
			match.items.barriers :: any
		))
		or not Balls.placeCue(tableModel, match.ballInHand, cueX, cueY, params.Table)
	then
		return
	end
	-- The shot goes, so the clock stops, and the shooter's run of timeouts is over
	match.clock = nil
	local hadBallInHand = match.ballInHand
	match.ballInHand = false
	match.timeoutsInRow[player] = nil
	local called = request.calledPocket
	-- No spin stays nil, so a centre hit is exactly the shot it always was
	local shot: Simulate.Shot = {
		dirX = request.dirX,
		dirY = request.dirY,
		power = request.power,
		isBreak = match.isBreak,
		spinTop = if top ~= 0 then top else nil,
		spinSide = if sideSpin ~= 0 then sideSpin else nil,
	}
	match.isBreak = false
	local groupsBefore = table.clone(match.groups)
	local before = Balls.get(tableModel)
	local sim = Balls.shoot(tableModel, shot, params, Items.effects(match.items))
	-- Whether this shot hit a pad, for the tutorial (before afterShot updates their counts and removes broken ones)
	local padHit = false
	for i, pad in match.items.pads do
		padHit = padHit or (sim.padHits[i] or pad.hits) > pad.hits
	end
	-- Spring Pads keep the hits they took, and the broken ones leave (the screens see it in the next ItemsChanged)
	Items.afterShot(match.items, sim.padHits, sim.wallHits)
	local outcome = EightBall.resolveShot(match.groups, side, {
		isBreak = shot.isBreak == true,
		firstHit = sim.firstHit,
		dropped = Simulate.dropped(sim),
		railAfterHit = Simulate.railAfterFirstHit(sim),
		balls = before,
		calledPocket = called,
	})
	if outcome.groups[side] and not match.groups[side] then
		log(match, `{player.Name} ({side}) takes {outcome.groups[side]}`)
	end
	local groupBefore: EightBall.Group? = match.groups[side]
	local pots = Items.scoringPots(groupBefore, shot.isBreak == true, outcome.foul ~= nil, Simulate.dropped(sim))
	if not match.hooks.noBar then
		for _, pop in Items.afterPots(match.items, match.turnSeat, pots, roll) do
			table.insert(match.pops, pop)
		end
	end
	match.groups = outcome.groups
	EightBall.countShot(match.stats[player], side, outcome, Simulate.dropped(sim), pots)
	if outcome.foul then
		log(match, `{player.Name} fouls: {FOUL_TEXT[outcome.foul]}`)
	end
	if outcome.keepsTurn then
		log(match, `{player.Name} keeps the turn`)
	end
	-- The same seat or the next, with ball in hand after a foul: where the cue ball stopped, or back on the head line
	-- if it went in. A shooter who left mid-shot hands it to their teammate, or the game waits for someone to take
	-- their seat (startTurn).
	local balls = sim.balls
	local shotSeat = match.turnSeat
	match.turnSeat, match.ballInHand =
		TableFlow.afterShot(match.turnSeat, #match.seats, outcome, balls, layout, params.Table)
	local fresh = match.turnSeat ~= shotSeat
	if fresh then
		turnEnds(match, shotSeat)
	end
	if not outcome.keepsTurn and not outcome.winner then
		log(match, `turn passes to {seatName(match, match.turnSeat)}`)
	end
	if outcome.respotEight then
		log(match, "the 8 goes back on the foot spot")
	end
	-- Every screen hears the result (ShotResolved) from here
	Balls.place(tableModel, balls)
	-- The tutorial hears what this shot did; an 8 that would lose can be put back for another try
	local event = match.hooks.event
	if event and not Seat.isBot(player) and not match.ended then
		if hadBallInHand and type(cueX) == "number" then
			event(player, "placedCue", before)
		end
		if padHit then
			event(player, "padHit", before)
		end
		event(player, "shotTaken", before)
		if outcome.groups[side] and not groupBefore then
			event(player, "groupSet", before)
		end
		if outcome.keepsTurn and not shot.isBreak then
			event(player, "keptTurn", before)
		end
		local eight = false
		for _, drop in Simulate.dropped(sim) do
			eight = eight or drop.id == 8
		end
		if eight and not shot.isBreak then
			local legal = outcome.winner == side
			local restore = event(player, if legal then "eightLegal" else "eightIllegal", before)
			if restore and not legal then
				Balls.place(tableModel, restore)
				match.groups = groupsBefore
				match.turnSeat, match.ballInHand = shotSeat, false
				startTurn(match, false)
				return
			end
		end
	end
	if match.ended then
		return
	elseif outcome.winner and outcome.reason then
		-- Named by who really took the shot, not whoever holds the seat now (a 2v2 Leave or a taker mid-roll)
		finish(match, outcome.winner, `{Seat.name(player)} {REASON_TEXT[outcome.reason]}`, outcome.reason)
		return
	elseif outcome.foul then
		local text = `Foul: {FOUL_TEXT[outcome.foul]}. {seatName(match, match.turnSeat)} has ball in hand.`
		Remotes.Banner:FireAllClients(tableModel, text, Config.Timers.FoulBannerSeconds, outcome.foul)
	end
	-- A pot of theirs off a rail or across the table: "Nice shot!" over its pocket
	local nice = TableFlow.niceShot(
		groupBefore,
		shot.isBreak == true,
		outcome.foul ~= nil,
		Simulate.dropped(sim),
		sim.events :: any,
		before :: any,
		layout.pockets :: any,
		params.Table.Length,
		Config.Shot.NiceShotLength
	)
	if nice then
		match.nice[player] = (match.nice[player] or 0) + 1
		Remotes.NiceShot:FireAllClients(tableModel, nice.pocket)
	end
	startTurn(match, fresh)
end

-- A Parry (development) stopped this player's ability: everyone at the table hears, the Parry's owner included, who
-- otherwise saw nothing happen (found in the 2-player test, 2026-12-21). The blocked player also gets the refusal badge.
local function announceParry(match: Match, player: Seat.Seat)
	Remotes.Banner:FireAllClients(
		match.tableModel,
		`Parried! {Seat.name(player)}'s ability was blocked.`,
		Config.Timers.NoticeSeconds,
		"parried"
	)
end

-- The shooter uses an item before their shot: while their clock runs, at most one UseItem every
-- Config.Items.UseCooldown, and through every check in Items.use. It's for their turn's seat, which in 2v2 can be a
-- teammate's who left. Everyone hears, for the big name and the effect.
local function useItem(match: Match, player: Seat.Seat, slot: unknown, target: unknown)
	local now = os.clock()
	if
		match.ended
		or not match.clock
		or player ~= match.shooter
		or now - (match.lastUse[player] or -math.huge) < Config.Items.UseCooldown
	then
		return
	end
	match.lastUse[player] = now
	local tableModel = match.tableModel
	local tableParams = PhysicsTestAccess.params().Table
	local item, checked, why =
		Items.use(match.items, match.turnSeat, slot, target, Balls.get(tableModel), tableParams, roll, match.groups)
	if item then
		log(match, `{player.Name} uses {Items.NAMES[item]}`)
		local used = match.used[player] or {}
		used[item] = (used[item] or 0) + 1
		match.used[player] = used
		Remotes.ItemUsed:FireAllClients(tableModel, match.turnSeat, item, checked)
		sendItems(match)
	elseif why and player:IsA("Player") then
		-- Its target wasn't allowed: tell them why, so they can pick another. Or the other side's Parry stopped it
		-- (development): it's spent
		if why == Items.PARRIED then
			log(match, `{player.Name}'s ability was parried`)
			announceParry(match, player)
			sendItems(match)
			if match.hooks.abilityEvent then
				match.hooks.abilityEvent(player, "parried")
			end
		end
		Remotes.ItemRefused:FireClient(player, tableModel, slot, why)
	end
end

-- Whether `player`'s test tools (the Give buttons, the development abilities) work in this game: they're a tester
-- (PhysicsTestAccess), and outside Studio every other seat is Coach, so the owner's tools never reach a game against
-- real players while Config.Debug.PhysicsTestLive is on
local function testing(match: Match, player: Player): boolean
	if not PhysicsTestAccess.canTest(player) then
		return false
	end
	if RunService:IsStudio() then
		return true
	end
	for _, other in match.seats do
		if other ~= player and other:IsA("Player") then
			return false
		end
	end
	return true
end

-- Whether `player` may use storyboard abilities in this game: always while Config.Abilities.DevOnly is off; with it on,
-- testers (`testing`), and anyone in the ability tutorial, whose charges are lent by the lesson (hooks.abilityEvent)
local function devAbilities(match: Match, player: Player): boolean
	return not Config.Abilities.DevOnly or match.hooks.abilityEvent ~= nil or testing(match, player)
end

-- The test panel's buttons (testers only, PhysicsTestAccess): puts an item in the sender's first empty slot
local function give(match: Match, player: Player, item: unknown)
	local seat = table.find(match.seats, player)
	if
		match.ended
		or not seat
		or type(item) ~= "string"
		or not (table.find(Config.Items.List, item) or Items.isDev(item))
		or not testing(match, player)
	then
		return
	end
	if Items.give(match.items, seat, item :: Items.Item) then
		log(match, `{player.Name} gave themself {item}`)
		sendItems(match)
	end
end

-- The shot clock stops for `seconds` (an ability's use animation, which doesn't count against it): it now runs out that
-- much later, with a fresh token, so the old timer does nothing
local function pauseClock(match: Match, seconds: number)
	local clock = {}
	match.clock = clock
	match.clockEndsAt += seconds
	task.delay(math.max(0, match.clockEndsAt - workspace:GetServerTimeNow()), function()
		if match.clock == clock then
			timeOut(match)
		end
	end)
end

-- Whether `player` may act on the storyboard abilities now: the shooter, while their clock runs, inside the rate
-- limit. Storyboard abilities are development only: testers alone, while Config.Abilities.DevOnly is on.
local function mayAct(match: Match, player: Seat.Seat): boolean
	local now = os.clock()
	if
		match.ended
		or not match.clock
		or player ~= match.shooter
		or not player:IsA("Player")
		or not devAbilities(match, player :: Player)
		or Balls.isRolling(match.tableModel)
		or now - (match.lastUse[player] or -math.huge) < Config.Abilities.ActivateCooldown
	then
		return false
	end
	match.lastUse[player] = now
	return true
end

-- The shooter activates the storyboard ability in `slot` (Items.activate): it's spent, the slots move up, its use
-- animation plays on every screen for ActivationSeconds while the clock stops, and then, if it needs a place, it waits
-- for PlaceAbility
local function activateAbility(match: Match, player: Seat.Seat, slot: unknown)
	if not mayAct(match, player) then
		return
	end
	local item, waits, why = Items.activate(match.items, match.turnSeat, slot, roll, match.isBreak)
	if not item then
		if why == Items.PARRIED then
			-- Spent, and stopped by the other side's Parry (development)
			log(match, `{player.Name}'s ability was parried`)
			announceParry(match, player)
			sendItems(match)
			if match.hooks.abilityEvent then
				match.hooks.abilityEvent(player, "parried")
			end
		end
		if why and player:IsA("Player") then
			Remotes.ItemRefused:FireClient(player, match.tableModel, slot, why)
		end
		return
	end
	local seconds = Config.Abilities.ActivationSeconds
	pauseClock(match, seconds)
	match.animationEndsAt = workspace:GetServerTimeNow() + seconds
	log(match, `{player.Name} activates {Items.NAMES[item]}{if waits then ", placing it" else ""}`)
	if match.hooks.abilityEvent then
		match.hooks.abilityEvent(player, "abilityActivated", item, waits)
	end
	Remotes.AbilityActivated:FireAllClients(
		match.tableModel,
		match.turnSeat,
		item,
		waits,
		match.clockEndsAt,
		match.animationEndsAt
	)
	sendItems(match)
end

-- The shooter places their activated ability: the server snaps and checks the point itself (Items.place)
local function placeAbility(match: Match, player: Seat.Seat, target: unknown)
	if not mayAct(match, player) or workspace:GetServerTimeNow() < match.animationEndsAt then
		return
	end
	local item, checked, why = Items.place(
		match.items,
		match.turnSeat,
		target,
		Balls.get(match.tableModel),
		PhysicsTestAccess.params().Table,
		match.groups
	)
	if item then
		log(match, `{player.Name} places {Items.NAMES[item]}`)
		Remotes.AbilityPlaced:FireAllClients(match.tableModel, match.turnSeat, item, checked)
		sendItems(match)
		if match.hooks.abilityEvent then
			match.hooks.abilityEvent(player, "abilityPlaced", item)
		end
	elseif why then
		Remotes.ItemRefused:FireClient(player :: Player, match.tableModel, nil, why)
	end
end

-- The shooter backs out of placing it
local function cancelAbility(match: Match, player: Seat.Seat)
	local now = os.clock()
	if
		match.ended
		or player ~= match.shooter
		or not match.items.pending
		or not player:IsA("Player")
		or not devAbilities(match, player :: Player)
		or now - (match.lastCancel[player] or -math.huge) < Config.Abilities.ActivateCooldown
	then
		return
	end
	match.lastCancel[player] = now
	dropPending(match)
	if match.hooks.abilityEvent then
		match.hooks.abilityEvent(player, "abilityCancelled")
	end
end

-- Racks the table and starts a game. A coin flip picks the side that breaks (Red is side A, Blue side B), shown to
-- everyone at the table first; the first turn starts once it's over. `pick(n)` returns a random whole number from 1
-- to n. `onEnd` is called once a finished game's end screen closes, with whether every player pressed Rematch; it isn't
-- called for Match.destroy. `hooks` tell TableService when the seats change, a player is off the table, or nobody is
-- left (the table resets).
-- Calls `listener` with each game as it's decided (Server/Progression pays rewards from it)
function Match.onFinished(listener: (Finished) -> ())
	table.insert(finishedListeners, listener)
end

-- Each player's equipped loadout, from Server/Progression; nil for a player whose record isn't loaded
local loadoutOf: (Player) -> { string }? = function(_player: Player)
	return nil
end
function Match.setLoadouts(provider: (Player) -> { string }?)
	loadoutOf = provider
end

-- A copy of a seat's player's loadout as it is now, kept for the game (only items the game has), so changing it
-- later can't change this game. Nil for Coach, whose bar draws from every item. A player whose record isn't loaded
-- yet (or whose loadout has nothing this game has) gets a new player's starters, never every item (security audit
-- 2026-12-25: joining before the load finished gave abilities they didn't own).
local function snapshot(player: Seat.Seat): { Items.Item }?
	if Seat.isBot(player) or not (typeof(player) == "Instance" and player:IsA("Player")) then
		return nil
	end
	local function pick(loadout: { string }): { Items.Item }
		local pool = {}
		for _, id in loadout do
			if table.find(Config.Items.List, id) then
				table.insert(pool, id)
			end
		end
		return pool
	end
	local pool = pick(loadoutOf(player) or {})
	if #pool == 0 then
		pool = pick(SaveData.new().loadout)
	end
	return pool
end

function Match.new(
	tableModel: Model,
	seats: { Seat.Seat },
	pick: (number) -> number,
	onEnd: (rematch: boolean) -> (),
	hooks: Hooks
): Match
	local params = PhysicsTestAccess.params()
	-- No break (the ability course): the game starts on the table as it was set
	if not hooks.noBreak then
		Balls.rack(tableModel, EightBall.rack(Geometry.build(params.Table), pick))
	end
	-- The coin: a fair 50/50 on the server, so every screen shows the face it picked
	local winner: EightBall.Side = hooks.breakSide or TableFlow.coinSide(pick(2))
	local breaker = TableFlow.coinBreaker(winner)
	local states: { [number]: Leaving.State } = {}
	-- Each seat's loadout as the game starts: what its bar can give for the whole game
	local pools: { [number]: { Items.Item } } = {}
	for seat, player in seats do
		states[seat] = "in"
		pools[seat] = snapshot(player) or {}
	end
	local match: Match = {
		tableModel = tableModel,
		-- Its own list, so a takeover changes this game's seats and nothing else's
		seats = table.clone(seats),
		turnSeat = breaker,
		-- Nobody shoots until the first turn starts after the coin flip
		shooter = nil,
		intro = true,
		states = states,
		windows = {},
		closesAt = {},
		waiting = false,
		pendingFresh = false,
		pendingSameShot = false,
		timeoutsInRow = {},
		hooks = hooks,
		-- The break is from the middle of the head line, where the rack put the cue ball
		ballInHand = false,
		clockEndsAt = 0,
		clock = nil,
		isBreak = not hooks.noBreak,
		groups = {},
		lastRequest = {},
		lastUse = {},
		used = {},
		lastCancel = {},
		ended = false,
		connection = nil,
		aimConnection = nil,
		abilityConnections = {},
		animationEndsAt = 0,
		lastAim = -math.huge,
		stats = {},
		nice = {},
		items = Items.new(#seats, pools),
		pops = {},
		votes = {},
		closed = false,
		onEnd = onEnd,
		id = HttpService:GenerateGUID(false),
		startedAt = os.clock(),
	}
	for _, player in seats do
		match.stats[player] = EightBall.newStats()
	end
	match.connection = Remotes.RequestShot.OnServerEvent:Connect(function(player: Player, ...: unknown)
		shoot(match, player, ...)
	end)
	match.aimConnection = Remotes.AimUpdate.OnServerEvent:Connect(function(player: Player, ...: unknown)
		relayAim(match, player, ...)
	end)
	match.useConnection = Remotes.UseItem.OnServerEvent:Connect(function(player: Player, slot: unknown, target: unknown)
		useItem(match, player, slot, target)
	end)
	table.insert(
		match.abilityConnections,
		Remotes.ActivateAbility.OnServerEvent:Connect(function(player: Player, slot: unknown)
			activateAbility(match, player, slot)
		end)
	)
	table.insert(
		match.abilityConnections,
		Remotes.PlaceAbility.OnServerEvent:Connect(function(player: Player, target: unknown)
			placeAbility(match, player, target)
		end)
	)
	table.insert(
		match.abilityConnections,
		Remotes.CancelAbility.OnServerEvent:Connect(function(player: Player)
			cancelAbility(match, player)
		end)
	)
	match.giveConnection = Remotes.GiveItem.OnServerEvent:Connect(function(player: Player, item: unknown)
		give(match, player, item)
	end)
	local names = {}
	for seat, player in seats do
		local pool = pools[seat]
		table.insert(names, `{player.Name} [{if #pool > 0 then table.concat(pool, " ") else "every item"}]`)
	end
	log(match, `game started: {table.concat(names, ", ")}. Coin: {winner}, {seats[breaker].Name} breaks.`)
	-- The coin flip plays on every screen at the table; the break, the breaker's first turn, starts once it's over. A
	-- game that ended meanwhile (everyone left) never starts a turn, and nothing else can start this one.
	-- A set break side (the tutorial) has no coin to flip: the break starts at once
	if hooks.breakSide then
		task.defer(function()
			if match.intro and not match.ended then
				startTurn(match, true)
			end
		end)
		return match
	end
	local seconds = Config.Timers.CoinFlipSeconds
	Remotes.CoinFlip:FireAllClients(tableModel, winner, table.clone(seats), workspace:GetServerTimeNow(), seconds)
	task.delay(seconds, function()
		if match.intro and not match.ended then
			startTurn(match, true)
		end
	end)
	return match
end

-- Whether the seats decide the game now (Leaving.verdict): a side's win, or nobody left, which resets the table.
-- Returns true once the game is over.
local function decide(match: Match, why: string): boolean
	local human: { [number]: boolean } = {}
	for seat, occupant in match.seats do
		human[seat] = not Seat.isBot(occupant)
	end
	local verdict = Leaving.verdict(match.states, #match.seats, human)
	if verdict == "reset" then
		log(match, "nobody is left, so the table resets")
		match.hooks.reset()
		return true
	elseif verdict then
		finish(match, verdict :: EightBall.Side, why)
		match.hooks.changed()
		return true
	end
	return false
end

-- An open seat's wait ran out with nobody taking it: it's gone. In 1v1 the other player wins; in 2v2 the teammate plays
-- for it (it can still be taken), or with the whole side gone the other side wins.
local function expire(match: Match, seat: number, token: {})
	if match.ended or match.windows[seat] ~= token then
		return
	end
	match.windows[seat], match.closesAt[seat] = nil, nil
	match.states[seat] = "gone"
	local name = Seat.name(match.seats[seat])
	log(match, `nobody took {name}'s seat`)
	if decide(match, `{name} left`) then
		return
	end
	local teammate = shooterFor(match, seat)
	if teammate then
		Remotes.Banner:FireAllClients(
			match.tableModel,
			`{Seat.name(teammate)} plays on alone.`,
			Config.Timers.NoticeSeconds
		)
	end
	if match.waiting then
		startTurn(match, false)
	end
	match.hooks.changed()
end

-- A player stops playing their seat: "left" when they pressed Leave (they give up and the seat stays empty), "open"
-- when they left the server or ran out of time too often (anyone may take it, within OpenSpotWaitSeconds before a
-- 2v2 teammate plays for it). `notice`, if any, goes on the banner. Then the seats may decide the game, and on their
-- turn with the balls still, the turn starts again: the teammate shoots, or the game waits for a taker.
function vacate(match: Match, seat: number, state: Leaving.State, notice: string?)
	local player = match.seats[seat]
	if match.ended or match.states[seat] ~= "in" then
		return
	end
	match.states[seat] = state
	match.timeoutsInRow[player] = nil
	if state == "open" then
		local token = {}
		match.windows[seat] = token
		match.closesAt[seat] = workspace:GetServerTimeNow() + Config.Timers.OpenSpotWaitSeconds
		task.delay(Config.Timers.OpenSpotWaitSeconds, expire, match, seat, token)
	end
	if player:IsA("Player") and player.Parent then
		-- Off the table on their own screen now; everyone else's drops them at the next turn
		Remotes.TurnStarted:FireClient(player, match.tableModel, nil, false)
		match.hooks.offTable(player)
	end
	if notice then
		Remotes.Banner:FireAllClients(match.tableModel, notice, Config.Timers.FoulBannerSeconds)
	end
	if decide(match, `{Seat.name(player)} left`) then
		return
	end
	if match.shooter == player and not Balls.isRolling(match.tableModel) then
		-- Their shot carries on with whoever plays the seat now, or once someone takes it
		startTurn(match, false, true)
	end
	match.hooks.changed()
end

-- A player pressed Leave mid-game: they give up. A teammate still playing carries on alone and takes their turns;
-- with nobody left on their side, the other side wins.
function Match.leave(match: Match, player: Player)
	local seat = table.find(match.seats, player)
	if seat then
		log(match, `{player.Name} pressed Leave`)
		vacate(match, seat, "left", nil)
	end
end

-- A player left the server mid-game: their seat opens for anyone to take. A shot of theirs still rolling counts.
function Match.disconnect(match: Match, player: Player)
	local seat = table.find(match.seats, player)
	if seat and match.states[seat] == "in" then
		log(match, `{player.Name} left the server; seat {TableFlow.SEAT_NAMES[seat]} is open`)
		vacate(match, seat, "open", `{Seat.name(player)} left. Anyone can take their seat at the table.`)
	end
end

-- Whether someone could take a seat in this game now
function Match.hasFreeSeat(match: Match): boolean
	return not match.ended and Leaving.seatToTake(match.states, #match.seats, nil) ~= nil
end

-- A player pressed "Take seat": they get the seat the game waits on, or the first free one, with its team, group,
-- turn, items and bar; their own stats start fresh. Returns the seat, or nil. Who may take one is TableService's
-- check (not in another game or waiting at a table); a player who left this game can't come back to it.
function Match.takeSeat(match: Match, player: Player): number?
	if match.ended or table.find(match.seats, player) then
		return nil
	end
	local seat = Leaving.seatToTake(match.states, #match.seats, waitingSeat(match))
	if not seat then
		return nil
	end
	local before = match.seats[seat]
	match.seats[seat] = player
	match.states[seat] = "in"
	match.windows[seat], match.closesAt[seat] = nil, nil
	match.stats[player] = EightBall.newStats()
	match.nice[player] = nil
	-- The seat's items and bar stay; what it gives from now on is the taker's own loadout
	match.items.pools[seat] = snapshot(player) or {}
	log(match, `{player.Name} takes {before.Name}'s seat {TableFlow.SEAT_NAMES[seat]}`)
	Remotes.Banner:FireAllClients(
		match.tableModel,
		`{Seat.name(player)} took {Seat.name(before)}'s seat.`,
		Config.Timers.NoticeSeconds
	)
	if match.waiting then
		-- The game was waiting: the turn starts now, with a fresh clock
		startTurn(match, false)
	else
		-- Mid-turn: their screen hears the game now, everyone else's with the next turn. A seat a teammate was playing
		-- for this turn stays theirs until it ends.
		Match.showTo(match, player)
	end
	match.hooks.changed()
	return seat
end

-- An answer on the end screen, from a player still in the game: Rematch (true) or Back to lobby (false), once each.
-- Every player still in hears who has answered, and once they've all pressed Rematch, it starts.
function Match.vote(match: Match, player: Seat.Seat, rematch: unknown)
	if
		not match.ended
		or match.closed
		or type(rematch) ~= "boolean"
		or not playing(match, player)
		or match.votes[player] ~= nil
	then
		return
	end
	match.votes[player] = rematch
	log(match, `{Seat.name(player)} {if rematch then "wants a rematch" else "won't rematch"}`)
	local answers = {}
	for who, answer in match.votes do
		table.insert(answers, { player = who, rematch = answer })
	end
	-- Whether every player still in (not Coach) has answered: once they have and anyone said no, there's no rematch
	-- to wait for, so the table lets them go now rather than at the end screen's time
	local answered, refused = true, false
	local everyone = Leaving.allIn(match.states, #match.seats)
	for _, other in match.seats do
		everyone = everyone and match.votes[other] == true
		if playing(match, other) and other:IsA("Player") then
			answered = answered and match.votes[other] ~= nil
			refused = refused or match.votes[other] == false
		end
		if playing(match, other) and other:IsA("Player") then
			Remotes.Rematch:FireClient(other, match.tableModel, answers)
		end
	end
	if everyone then
		close(match, true)
	elseif answered and refused then
		close(match, false)
	end
end

-- The ability tutorial lends `item` to `seat` for this game only: it goes in the first empty slot (false when both
-- are full) and goes with the game, like any charge; nothing is owned or saved. Server code only: no remote reaches
-- it (the test panel's Give is `give`, testers only).
function Match.lend(match: Match, seat: number, item: string): boolean
	if match.ended or not (table.find(Config.Items.List, item) or Items.isDev(item :: Items.Item)) then
		return false
	end
	local lent = Items.give(match.items, seat, item :: Items.Item)
	if lent then
		log(match, `lent {item} to seat {TableFlow.SEAT_NAMES[seat]} (tutorial)`)
		sendItems(match)
	end
	return lent
end

-- The charges in `seat`'s slots now
function Match.holding(match: Match, seat: number): { string }
	local held: { string } = {}
	local bar = match.items.bars[seat]
	if bar then
		for _, item in bar.slots do
			if item then
				table.insert(held, item :: string)
			end
		end
	end
	return held
end

-- The pads `side` put down, as Placement.frame takes them, and taking them away (the ability tutorial starts a pad
-- lesson over from placing, and "one per side" would refuse the new one)
function Match.pads(match: Match, side: EightBall.Side): { { rail: number, from: number, to: number } }
	local list = {}
	for _, pad in match.items.pads do
		if pad.side == side then
			table.insert(list, { rail = pad.rail, from = pad.from, to = pad.to })
		end
	end
	return list
end

function Match.clearPads(match: Match, side: EightBall.Side)
	for i = #match.items.pads, 1, -1 do
		if match.items.pads[i].side == side then
			table.remove(match.items.pads, i)
		end
	end
	sendItems(match)
end

-- Coach raises a Parry on its own turn (the ability tutorial's counterplay lesson), through the same Items.activate
-- a player's goes through, and every screen sees it. Returns whether it's up.
function Match.botParry(match: Match): boolean
	local seat = match.turnSeat
	if match.ended or not Seat.isBot(match.seats[seat]) or not Items.give(match.items, seat, "parry" :: Items.Item) then
		return false
	end
	local held = Match.holding(match, seat)
	local item = Items.activate(match.items, seat, #held, roll, match.isBreak)
	if not item then
		return false
	end
	log(match, "Coach raises a Parry (tutorial)")
	Remotes.AbilityActivated:FireAllClients(match.tableModel, seat, item, false, match.clockEndsAt, 0)
	sendItems(match)
	return true
end

-- Tells every screen the turn again, as it stands now, after something outside a shot changed the table during it:
-- the tutorial setting up the 8's step mid-turn, which puts the shooter on the 8. Without it their screen kept the
-- turn's first message, with no pocket to call, and the server dropped every shot as uncalled until the clock ran
-- out (found in the tutorial walkthrough, 2026-12-25).
function Match.refreshTurn(match: Match)
	if match.intro or match.ended or not match.shooter then
		return
	end
	Remotes.TurnStarted:FireAllClients(turnMessage(match))
end

-- Tells one screen about the game as it stands, for a player who joined the server after it started
function Match.showTo(match: Match, player: Player)
	-- During the coin flip there's no turn to show yet: the first one, a moment away, tells every screen
	if match.intro then
		return
	end
	Remotes.TurnStarted:FireClient(player, turnMessage(match))
	if not match.ended then
		sendItems(match, player)
	end
end

-- Ends the game at once. A shot still rolling finishes and is shown, but no turn follows it.
function Match.destroy(match: Match)
	match.ended = true
	match.closed = true
	-- Stops Coach's aim loop, which runs while match.clock is set
	match.clock = nil
	match.tableModel:SetAttribute("BreakNext", false)
	if match.connection then
		match.connection:Disconnect()
	end
	if match.aimConnection then
		match.aimConnection:Disconnect()
	end
	if match.useConnection then
		match.useConnection:Disconnect()
	end
	if match.giveConnection then
		match.giveConnection:Disconnect()
	end
	for _, connection in match.abilityConnections do
		connection:Disconnect()
	end
	table.clear(match.abilityConnections)
	Remotes.TurnStarted:FireAllClients(match.tableModel, nil, false)
	Remotes.ItemsChanged:FireAllClients(match.tableModel, nil)
end

return Match
