--!strict
-- The first-join tutorial (GAME_SPEC "First join: the tutorial", docs/TUTORIAL.md). After the opening's Play, a
-- player whose record says they haven't finished or skipped it gets a private room far off over the city: a floor,
-- unseen walls and a copy of a built 1v1 table, nobody else's. They press E at the table, Coach takes the other seat,
-- and they break (no coin flip). The steps come from the pure machine (Rules/Tutorial): Match reports each human shot
-- (hooks.event), the client reports F and spin (display progress only), and Coach never shoots: it passes, or on the
-- ball-in-hand step fouls on purpose (hooks.coachPlan), so it can't win. The 8's step sets the table up
-- (Tutorial.eightTable) and an 8 that would lose is put back for another try. Finishing or Skip marks it done and
-- pays its Coins once (Progression.tutorialDone), and they go to the rooftop's spawn; the room goes with everything
-- kept for it. Leaving the server mid-tutorial marks nothing. Development: testers only while
-- Config.Tutorial.TestersOnly.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AbilityTutorial = require(ReplicatedStorage.Shared.Rules.AbilityTutorial)
local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Config = require(ReplicatedStorage.Shared.Config)
local EightBall = require(ReplicatedStorage.Shared.Rules.EightBall)
local Geometry = require(ReplicatedStorage.Shared.Physics.Geometry)
local PhysicsTestAccess = require(ReplicatedStorage.Shared.PhysicsTestAccess)
local Placement = require(ReplicatedStorage.Shared.Placement)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Simulate = require(ReplicatedStorage.Shared.Physics.Simulate)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Tutorial = require(ReplicatedStorage.Shared.Rules.Tutorial)
local Balls = require(script.Parent.Balls)
local Match = require(script.Parent.Match)
local Analytics = require(script.Parent.Analytics)
local Progression = require(script.Parent.Progression)
local TableService = require(script.Parent.TableService)

local TutorialService = {}

type Room = {
	player: Player,
	slot: number,
	folder: Model,
	tableModel: Model,
	state: Tutorial.State,
	match: Match.Match?,
	coach: Model?,
	snapshot: { Simulate.Ball }?,
	ending: boolean,
	connections: { RBXScriptConnection },
	-- Which course runs: the pool course, then the ability course (Rules/AbilityTutorial) in the same room
	course: "pool" | "abilities",
	ability: AbilityTutorial.State,
	-- Which version of the ability course this room runs: a first join's (Config.Tutorial.FirstAbilityCourse), or
	-- Training's "Abilities" (basic) or "Advanced abilities" (full)
	abilityCourse: AbilityTutorial.Course,
	-- A shot enhancer (200% Shot, say) was activated and its shot hasn't gone yet
	armed: boolean,
	-- Opened again from the Play panel's Training after the course was done: it records and pays nothing, and the pool
	-- course doesn't go on to the ability course
	replay: boolean,
}

local rooms: { [Player]: Room } = {}
local slotsTaken: { [number]: boolean } = {}
local lastEvent: { [Player]: number } = {}
local lastReplay: { [Player]: number } = {}
local random = Random.new()
local roomsFolder: Folder? = nil

local function pick(n: number): number
	return random:NextInteger(1, n)
end

-- Who gets the tutorial: a loaded record that hasn't done it, and while it's in development, testers only
local function wants(player: Player): boolean
	if Config.Tutorial.TestersOnly and not PhysicsTestAccess.canTest(player) then
		return false
	end
	return Progression.needsTutorial(player) and not TableService.busy(player)
end

-- Tells the player's screen the step they're on (or that it's over, with nil)
local function sendStep(room: Room, note: string?)
	if room.course == "abilities" then
		-- Not at the table yet (a returning player starting here, or a replay): press E to start
		if not room.match then
			Remotes.Tutorial:FireClient(room.player, 1, #room.ability.steps, AbilityTutorial.JOIN_TIP, note, false, AbilityTutorial.JOIN_TOUCH_TIP)
			return
		end
		local step = AbilityTutorial.current(room.ability)
		if step and not room.ability.finished and not room.ability.skipped then
			Remotes.Tutorial:FireClient(
				room.player,
				room.ability.index,
				#room.ability.steps,
				step.tip,
				note,
				step.ack == true,
				step.touchTip
			)
		end
		return
	end
	local step = Tutorial.current(room.state)
	if step and not room.state.finished and not room.state.skipped then
		Remotes.Tutorial:FireClient(room.player, room.state.index, #room.state.steps, step.tip, note, nil, step.touchTip)
	end
end

local function spawnFrame(): CFrame
	local pad = workspace:FindFirstChildOfClass("SpawnLocation")
	if pad then
		return pad.CFrame + Vector3.new(0, pad.Size.Y / 2 + 3, 0)
	end
	return CFrame.new(0, Config.Lodge.FloorTop + 3, 0)
end

-- Where a room's floor stands, by its slot
local function roomCentre(slot: number): Vector3
	local deck = CityLayout.deck()
	local cfg = Config.Tutorial
	return Vector3.new(
		(deck.minX + deck.maxX) / 2 + cfg.RoomOffset + (slot - 1) * cfg.RoomSpacing,
		Config.Lodge.FloorTop + cfg.RoomHeight,
		(deck.minZ + deck.maxZ) / 2
	)
end

local function part(parent: Instance, name: string, cframe: CFrame, size: Vector3): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Anchored = true
	made.CFrame = cframe
	made.Size = size
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Parent = parent
	return made
end

-- A plain part in the room's matte look, for the dressing
local function piece(parent: Instance, name: string, cframe: CFrame, size: Vector3, color: Color3): Part
	local made = part(parent, name, cframe, size)
	made.Color = color
	made.Material = Enum.Material.SmoothPlastic
	return made
end

-- Dresses a room's floor as a corner of the rooftop's deck: plank strips in its three browns over a bed in its seam
-- colour (the walking height is the room's centre), the glass railing with its brass handrail round the edge, and two
-- cream planters in the far corners, away from the player's side of the table
local function dress(room: Model, centre: Vector3, size: { X: number, Z: number, Wall: number })
	local look, deck, roof = Theme.TutorialRoom, Theme.Rooftop, Config.Rooftop
	local plankH = look.PlankHeight
	piece(
		room,
		"Floor",
		CFrame.new(centre - Vector3.new(0, 0.5 + plankH, 0)),
		Vector3.new(size.X, 1, size.Z),
		deck.DeckSeam
	)
	local rows = math.max(math.floor(size.Z / deck.PlankWidth), 1)
	local rowW = size.Z / rows
	for row = 0, rows - 1 do
		local z = centre.Z - size.Z / 2 + (row + 0.5) * rowW
		piece(
			room,
			"Plank",
			CFrame.new(centre.X, centre.Y - plankH / 2, z),
			Vector3.new(size.X - look.PlankSeam, plankH, rowW - look.PlankSeam),
			deck.DeckPlanks[1 + row % #deck.DeckPlanks]
		)
	end

	-- The railing: posts at most RailSegment apart, one glass pane and one handrail per side
	local halfX, halfZ = size.X / 2 - look.RailInset, size.Z / 2 - look.RailInset
	local corners = {
		centre + Vector3.new(-halfX, 0, -halfZ),
		centre + Vector3.new(halfX, 0, -halfZ),
		centre + Vector3.new(halfX, 0, halfZ),
		centre + Vector3.new(-halfX, 0, halfZ),
	}
	local railH = roof.RailHeight
	for i, from in corners do
		local to = corners[i % #corners + 1]
		local length = (to - from).Magnitude
		local along = (to - from).Unit
		local posts = math.max(1, math.ceil(length / look.RailSegment))
		for k = 0, posts - 1 do
			local at = from + along * (k * length / posts)
			local post = piece(
				room,
				"Post",
				CFrame.new(at + Vector3.new(0, railH / 2, 0)),
				Vector3.new(look.PostSize, railH, look.PostSize),
				deck.Metal
			)
			post.CastShadow = false
		end
		local mid = (from + to) / 2
		local pane = piece(
			room,
			"Glass",
			CFrame.lookAt(mid + Vector3.new(0, railH / 2, 0), mid + Vector3.new(0, railH / 2, 0) + along),
			Vector3.new(look.PaneThickness, railH - 0.6, length - look.PostSize),
			deck.Glass
		)
		pane.Material = Enum.Material.Glass
		pane.Transparency = deck.GlassTransparency
		pane.Reflectance = 0
		pane.CanQuery = false
		pane.CastShadow = false
		local railTop = mid + Vector3.new(0, railH + deck.HandrailSize.Y / 2, 0)
		local rail = piece(
			room,
			"Handrail",
			CFrame.lookAt(railTop, railTop + along),
			Vector3.new(deck.HandrailSize.X, deck.HandrailSize.Y, length + deck.HandrailSize.X),
			deck.Handrail
		)
		rail.CastShadow = false
	end

	-- Two cream planters in the far (north) corners, each with two bushes, a lighter top on each
	local box = look.Planter.Size
	for _, sideX in { -1, 1 } do
		local at = centre
			+ Vector3.new(
				sideX * (size.X / 2 - look.Planter.Inset - box.X / 2),
				box.Y / 2,
				-(size.Z / 2 - look.Planter.Inset - box.Z / 2)
			)
		piece(room, "Planter", CFrame.new(at), box, deck.Stone)
		piece(
			room,
			"Soil",
			CFrame.new(at + Vector3.new(0, box.Y / 2 + 0.05, 0)),
			Vector3.new(box.X - 0.6, 0.1, box.Z - 0.6),
			deck.Soil
		)
		for n, offset in { -1, 1 } do
			local bush = look.Bush
			local base = at + Vector3.new(offset * box.X / 4, box.Y / 2 + bush.Y / 2, 0)
			local turn = CFrame.Angles(0, math.rad(25 * n * sideX), 0)
			piece(room, "Bush", CFrame.new(base) * turn, bush, deck.Leaf[1])
			piece(
				room,
				"BushTop",
				CFrame.new(base + Vector3.new(0, bush.Y / 2 + bush.Y * look.BushTop / 2 - 0.2, 0)) * turn:Inverse(),
				bush * look.BushTop,
				deck.Leaf[2]
			)
		end
	end
end

-- Puts the player's character in the room, a few studs from the table's long side
local function bringIn(room: Room)
	local character = room.player.Character
	local felt = room.tableModel:FindFirstChild("Felt") :: BasePart
	if character then
		local floor = roomCentre(room.slot)
		local spot = Vector3.new(felt.Position.X, floor.Y + 3, felt.Position.Z + Config.Table.Width / 2 + 5)
		character:PivotTo(CFrame.lookAt(spot, Vector3.new(felt.Position.X, spot.Y, felt.Position.Z)))
	end
end

-- Ends the room. `finished` true or false marks the tutorial done (finished or skipped) and pays; nil marks nothing,
-- so it comes back next time: they left the server, or the game ended some other way (timed out twice). A finished
-- one waits Config.Tutorial.EndSeconds so the end can be read; then the player, if still here, goes to the spawn.
local function close(room: Room, finished: boolean?)
	if room.ending then
		return
	end
	room.ending = true
	local player = room.player
	local function tidy()
		if room.match then
			Match.destroy(room.match)
			room.match = nil
		end
		for _, connection in room.connections do
			connection:Disconnect()
		end
		table.clear(room.connections)
		if room.coach then
			room.coach:Destroy()
		end
		Balls.remove(room.tableModel)
		room.folder:Destroy()
		slotsTaken[room.slot] = nil
		rooms[player] = nil
	end
	-- The game stops now, so a last shot can't open an end screen (Match's shoot sees it ended) and Coach can't move
	if room.match then
		Match.destroy(room.match)
		room.match = nil
	end
	if finished ~= nil and not room.replay then
		Analytics.tutorialEnded(player, room.course, finished)
		if room.course == "pool" then
			Progression.tutorialDone(player, finished)
		end
		-- Finishing the ability course, or skipping either (Skip leaves all the training), marks the ability course
		-- done too, so a returning player isn't sent back through it
		if room.course == "abilities" or not finished then
			Progression.abilityTutorialDone(player)
		end
	end
	task.delay(if finished then Config.Tutorial.EndSeconds else 0, function()
		tidy()
		if player.Parent then
			Remotes.Tutorial:FireClient(player, nil)
			player:SetAttribute("InTutorial", nil)
			player:SetAttribute("TutorialCourse", nil)
			player:SetAttribute("JoinedTable", nil)
			local character = player.Character
			if character then
				character:PivotTo(spawnFrame())
			end
		end
	end)
end

-- The 8's step: the table set up with the player's group down, the 8 and the cue ball lined up on a corner pocket,
-- once no shot is rolling, kept as the snapshot an illegal 8 goes back to
local function setUpEight(room: Room)
	task.spawn(function()
		while room.match and not room.ending and Balls.isRolling(room.tableModel) do
			task.wait(0.1)
		end
		local match = room.match
		if not match or room.ending then
			return
		end
		local side: EightBall.Side = "A"
		local group = match.groups[side]
		if not group then
			return
		end
		local params = PhysicsTestAccess.params()
		local layout = Geometry.build(params.Table)
		local balls = Tutorial.eightTable(
			Balls.get(room.tableModel) :: any,
			group,
			layout.pockets,
			params.Table.Length,
			params.Table.Width,
			params.Table.BallRadius,
			Config.Tutorial.EightFromPocket,
			Config.Tutorial.CueBehindEight
		)
		room.snapshot = balls :: any
		Balls.place(room.tableModel, table.clone(balls) :: any)
		-- The shooter is on the 8 now: their screen needs to know, to call a pocket
		Match.refreshTurn(match)
	end)
end

-- A beginner who keeps missing on a step that needs a pot (Tutorial.coachTurn): one of their balls lined up straight
-- on a corner pocket, the cue ball behind it, while Coach has the turn. Returns whether it was set up.
local function setUpEasy(room: Room): boolean
	local match = room.match
	if not match or room.ending then
		return false
	end
	local function lineUp(): { Simulate.Ball }?
		local params = PhysicsTestAccess.params()
		local layout = Geometry.build(params.Table)
		local balls = Tutorial.easyPot(
			Balls.get(room.tableModel) :: any,
			match.groups["A" :: EightBall.Side],
			layout.pockets,
			params.Table.Length,
			params.Table.Width,
			params.Table.BallRadius,
			Config.Tutorial.EasyFromPocket,
			Config.Tutorial.EasyCueBehind
		)
		return balls :: any
	end
	if not lineUp() then
		return false
	end
	-- Coach's turn can start the moment the balls settle: placed once nothing is rolling, before Coach hands over
	task.spawn(function()
		while room.match == match and not room.ending and Balls.isRolling(room.tableModel) do
			task.wait(0.05)
		end
		local balls = room.match == match and not room.ending and lineUp()
		if balls then
			Balls.place(room.tableModel, balls :: any)
			print(`[{room.tableModel.Name}] easy pot lined up for {room.player.Name}`)
		end
	end)
	return true
end

-- An event for the step machine, from Match or the player's screen. Returns balls to put back for an illegal 8.
-- Defined with the ability course, below
local startAbilities: (room: Room) -> ()

local function feed(room: Room, event: string): { Simulate.Ball }?
	if room.ending then
		return nil
	end
	local _, result = Tutorial.advance(room.state, event)
	if not room.replay then
		Analytics.tutorialStep(room.player, "pool", room.state.index - 1)
	end
	local restore: { Simulate.Ball }? = nil
	for _, action in result.actions do
		if action == "snapshot" then
			setUpEight(room)
		elseif action == "restore" and room.snapshot then
			restore = table.clone(room.snapshot :: { Simulate.Ball })
			for i, ball in restore :: { Simulate.Ball } do
				(restore :: { Simulate.Ball })[i] = table.clone(ball)
			end
		elseif action == "finish" then
			if room.state.finished and Config.Tutorial.AbilityCourse and not room.replay then
				-- The pool course is done and paid; the ability course follows in the same room
				Progression.tutorialDone(room.player, true)
				Analytics.tutorialEnded(room.player, "pool", true)
				-- The pool game ends here, so the 8 opens no end screen (whose buttons would close the room) before
				-- the ability course takes the table (code review 2026-12-30)
				if room.match then
					Match.destroy(room.match)
					room.match = nil
				end
				task.delay(Config.Tutorial.EndSeconds, function()
					if not room.ending then
						startAbilities(room)
					end
				end)
				return restore
			end
			close(room, room.state.finished)
		end
	end
	if not room.ending then
		sendStep(room, result.message)
	end
	return restore
end

-- The ability course (Rules/AbilityTutorial) ---------------------------------------------------------------------

-- Lends the player each of `items` they don't already hold (Match.lend: this game only, nothing owned)
local function lendAll(room: Room, items: { string })
	local match = room.match
	if not match then
		return
	end
	local held = Match.holding(match, 1)
	for _, item in items do
		local at = table.find(held, item)
		if at then
			table.remove(held, at)
		else
			Match.lend(match, 1, item)
		end
	end
end

-- Sets the table up for a lesson once no shot is rolling: the cue ball straight out from the player's pad, or one of
-- their balls lined up on a corner pocket. The shooter's screen hears the turn again with the new table.
local function setUpLesson(room: Room, setup: AbilityTutorial.Setup)
	local match = room.match
	task.spawn(function()
		while room.match == match and not room.ending and Balls.isRolling(room.tableModel) do
			task.wait(0.1)
		end
		if not match or room.match ~= match or room.ending then
			return
		end
		local params = PhysicsTestAccess.params()
		local t = params.Table
		local balls: { Simulate.Ball }? = nil
		if setup == "padShot" then
			local pad = Match.pads(match, "A")[1]
			local frame = pad and Placement.frame(t, pad)
			if frame then
				local distance = math.max(
					Config.Tutorial.PadShotNearest,
					Config.Tutorial.PadShotDistance - room.ability.misses * Config.Tutorial.PadShotCloser
				)
				balls = AbilityTutorial.padShot(
					Balls.get(room.tableModel) :: any,
					frame,
					distance,
					t.BallRadius,
					t.Length,
					t.Width
				) :: any
			end
		else
			local layout = Geometry.build(t)
			balls = Tutorial.easyPot(
				Balls.get(room.tableModel) :: any,
				(match.groups :: any).A,
				layout.pockets,
				t.Length,
				t.Width,
				t.BallRadius,
				Config.Tutorial.EasyFromPocket,
				Config.Tutorial.EasyCueBehind
			) :: any
		end
		if balls then
			Balls.place(room.tableModel, balls)
			Match.refreshTurn(match)
			print(`[{room.tableModel.Name}] {setup} set up for {room.player.Name}`)
		end
	end)
end

local function apply(room: Room, result: AbilityTutorial.Result)
	for _, action in result.actions do
		if action.kind == "lend" then
			lendAll(room, (action :: any).items)
		elseif action.kind == "setup" then
			setUpLesson(room, (action :: any).setup)
		elseif action.kind == "clearPads" and room.match then
			Match.clearPads(room.match, "A")
		elseif action.kind == "finish" then
			close(room, room.ability.finished)
		end
	end
end

local function feedAbility(room: Room, event: string, note: string?)
	if room.ending or room.course ~= "abilities" or (not room.match and event ~= "skip") then
		return
	end
	local before = room.ability.index
	local _, result = AbilityTutorial.advance(room.ability, event)
	if not room.replay then
		Analytics.tutorialStep(room.player, "abilities", room.ability.index - 1)
	end
	apply(room, result)
	if not room.ending and (room.ability.index ~= before or note) then
		sendStep(room, note)
	end
end

-- Starts the ability course on the room's table: the old game goes, the table is the course's spread (no break), and
-- a new game with Coach starts with the player to shoot, no bar points, and the course's first lesson
startAbilities = function(room: Room)
	if room.ending then
		return
	end
	if room.match then
		Match.destroy(room.match)
		room.match = nil
	end
	room.course = "abilities"
	room.ability = AbilityTutorial.new(room.abilityCourse)
	room.armed = false
	room.player:SetAttribute("TutorialCourse", "abilities")
	local tableModel = room.tableModel
	local t = PhysicsTestAccess.params().Table
	Balls.place(
		tableModel,
		AbilityTutorial.layout(
			Balls.get(tableModel) :: any,
			t.Length,
			t.Width,
			t.BallRadius,
			Geometry.build(t).headLineX
		) :: any
	)
	local coach = room.coach
	if not coach then
		local spawned = TableService.spawnCoach(tableModel, 2, 1)
		-- Spawning can yield: a room closed meanwhile keeps no Coach and starts no game
		if room.ending then
			spawned:Destroy()
			return
		end
		coach = spawned
		room.coach = spawned
	end
	local hooks: Match.Hooks = {
		changed = function() end,
		offTable = function() end,
		reset = function()
			close(room, nil)
		end,
		event = function(_player, name: string, before: { Simulate.Ball }): { Simulate.Ball }?
			if name == "padHit" then
				feedAbility(room, "padHit")
				if room.armed then
					feedAbility(room, "comboShot")
				end
			elseif name == "shotTaken" then
				if room.armed then
					feedAbility(room, "enhancedShot")
				end
				room.armed = false
				feedAbility(room, "shotTaken")
			elseif name == "keptTurn" then
				feedAbility(room, "keptTurn")
			elseif name == "eightIllegal" or name == "eightLegal" then
				-- The 8 isn't this course's lesson: it goes back, and the same player shoots again
				local copy: { Simulate.Ball } = {}
				for i, ball in before do
					copy[i] = table.clone(ball)
				end
				return copy
			end
			return nil
		end,
		abilityEvent = function(_player, name: string, _item: string?, waits: boolean?)
			if name == "abilityActivated" and not waits then
				room.armed = true
			end
			feedAbility(room, name)
		end,
		coachPlan = function(): (string?, string?)
			-- Coach's turn: the player's ended without the lesson, so it may go back to its checkpoint
			apply(room, AbilityTutorial.turnLost(room.ability))
			local banner: string? = nil
			if AbilityTutorial.coachParries(room.ability) and room.match and Match.botParry(room.match) then
				banner = Config.Tutorial.ParryText
				feedAbility(room, "parryUp")
			end
			sendStep(room, nil)
			return "pass", banner
		end,
		breakSide = "A" :: EightBall.Side,
		clockSeconds = Config.Tutorial.ShotSeconds,
		noBar = true,
		noBreak = true,
	}
	room.match = Match.new(tableModel, { room.player, coach :: Model }, pick, function(_rematch: boolean)
		if not room.ending then
			close(room, nil)
		end
	end, hooks)
	apply(room, AbilityTutorial.start(room.ability))
	sendStep(room, nil)
end

-- The player pressed E at the room's table: Coach takes the other seat and the game starts, the player breaking
local function begin(room: Room)
	if room.match or room.ending then
		return
	end
	local marker = TableService.seatMarker(room.tableModel, 1)
	-- A returning player who finished the pool course starts on the ability course
	if room.course == "abilities" then
		if marker then
			TableService.moveToSeat(room.player, marker, room.tableModel:FindFirstChild("Felt") :: BasePart)
		end
		startAbilities(room)
		return
	end
	local tableModel = room.tableModel
	local felt = tableModel:FindFirstChild("Felt") :: BasePart
	local coach = TableService.spawnCoach(tableModel, 2, 1)
	if room.ending then
		coach:Destroy()
		return
	end
	room.coach = coach
	if marker then
		TableService.moveToSeat(room.player, marker, felt)
	end
	local hooks: Match.Hooks = {
		changed = function() end,
		offTable = function() end,
		-- Nobody left playing (they timed out twice): it ends with nothing marked, so it comes back next time
		reset = function()
			close(room, nil)
		end,
		event = function(_player, name: string, before: { Simulate.Ball }): { Simulate.Ball }?
			local restore = feed(room, name)
			-- An 8 sunk before its step would lose the game: the table goes back to before that shot instead
			if name == "eightIllegal" and not restore and not room.ending then
				local copy: { Simulate.Ball } = {}
				for i, ball in before do
					copy[i] = table.clone(ball)
				end
				restore = copy
				Remotes.Tutorial:FireClient(
					room.player,
					room.state.index,
					#room.state.steps,
					(Tutorial.current(room.state) :: Tutorial.Step).tip,
					Tutorial.EIGHT_RETRY,
					nil,
					(Tutorial.current(room.state) :: Tutorial.Step).touchTip
				)
			end
			return restore
		end,
		coachPlan = function(): (string?, string?)
			local plan, easy = Tutorial.coachTurn(room.state, Config.Tutorial.EasyAfterMisses)
			-- A beginner who keeps missing gets a straight, short pot set up for their next turn (they still sink it)
			local step = Tutorial.current(room.state)
			if easy and step and step.id == "eight" then
				setUpEight(room)
				return plan, Config.Tutorial.EasyText
			end
			if easy and setUpEasy(room) then
				return plan, Config.Tutorial.EasyText
			end
			return plan, nil
		end,
		breakSide = "A" :: EightBall.Side,
		clockSeconds = Config.Tutorial.ShotSeconds,
		-- Pool training: no charges arrive (abilities are the next course)
		noBar = true,
	}
	room.match = Match.new(tableModel, { room.player, coach }, pick, function(_rematch: boolean)
		-- The end screen closed without the tutorial ending it (a loss it couldn't put back): nothing is marked
		if not room.ending then
			close(room, nil)
		end
	end, hooks)
	feed(room, "joined")
end

-- Makes the player's room and puts them in it
-- Opens a room for `player`: on the course their record still needs, or on `replayCourse` as a replay (Training)
local function open(player: Player, replayCourse: ("pool" | "abilities" | "advanced")?)
	local template = workspace:WaitForChild("Tables"):FindFirstChild(Config.Tutorial.Template)
	local character = player.Character
	if not (template and template:IsA("Model") and character) then
		return
	end
	local slot = 1
	while slotsTaken[slot] do
		slot += 1
	end
	slotsTaken[slot] = true
	local folder = roomsFolder
	if not folder then
		local made = Instance.new("Folder")
		made.Name = "TutorialRooms"
		made.Parent = workspace
		roomsFolder = made
		folder = made
	end

	local centre = roomCentre(slot)
	local room = Instance.new("Model")
	room.Name = `TutorialRoom{slot}`
	local size = Config.Tutorial.RoomSize
	dress(room, centre, size)
	-- Unseen walls, so nobody walks off the floor: east, west, south, north
	local walls: { { at: Vector3, size: Vector3 } } = {
		{ at = Vector3.new(size.X / 2 + 0.5, size.Wall / 2, 0), size = Vector3.new(1, size.Wall, size.Z) },
		{ at = Vector3.new(-size.X / 2 - 0.5, size.Wall / 2, 0), size = Vector3.new(1, size.Wall, size.Z) },
		{ at = Vector3.new(0, size.Wall / 2, size.Z / 2 + 0.5), size = Vector3.new(size.X, size.Wall, 1) },
		{ at = Vector3.new(0, size.Wall / 2, -size.Z / 2 - 0.5), size = Vector3.new(size.X, size.Wall, 1) },
	}
	for _, wall in walls do
		local made = part(room, "Wall", CFrame.new(centre + wall.at), wall.size)
		made.Transparency = 1
	end

	-- The table: a copy of a built 1v1 table, without what the lodge's copy carries at run time
	local copy = template:Clone()
	copy.Name = `TutorialTable{slot}`
	for _, name in { "Status", "Joined", "Seats", "PlayerIds", "BreakNext" } do
		copy:SetAttribute(name, nil)
	end
	local felt = copy:FindFirstChild("Felt") :: BasePart
	for _, child in copy:GetChildren() do
		if child.Name == "Balls" then
			child:Destroy()
		end
	end
	local prompt = felt:FindFirstChild("JoinPrompt")
	if prompt then
		prompt:Destroy()
	end
	local tableTop = (template:FindFirstChild("Felt") :: BasePart).Position.Y - Config.Lodge.FloorTop
	copy:PivotTo(copy:GetPivot() + (Vector3.new(centre.X, centre.Y + tableTop, centre.Z) - felt.Position))
	copy.Parent = room
	-- The deck's one warm light over each table, the same, so this table reads as it does on the rooftop
	local light = Instance.new("PointLight")
	light.Color = Theme.Rooftop.TableLight
	light.Brightness = Config.Rooftop.TableLightBrightness
	light.Range = Config.Rooftop.TableLightRange
	light.Shadows = false
	local lamp = Instance.new("Attachment")
	lamp.Name = "Lamp"
	lamp.Position = Vector3.new(0, felt.Size.Y / 2 + Config.Rooftop.TableLightHeight, 0)
	lamp.Parent = felt
	light.Parent = lamp
	room.Parent = folder

	local abilityCourse: AbilityTutorial.Course = if replayCourse == "advanced"
		then "full"
		elseif replayCourse == "abilities" then "basic"
		else Config.Tutorial.FirstAbilityCourse :: AbilityTutorial.Course
	local made: Room = {
		player = player,
		slot = slot,
		folder = room,
		tableModel = copy,
		-- A replay of the pool course is the full one, spin included
		state = Tutorial.new(if replayCourse then "full" else Config.Tutorial.FirstPoolCourse :: Tutorial.Course),
		match = nil,
		coach = nil,
		snapshot = nil,
		ending = false,
		connections = {},
		course = (if replayCourse == "advanced" then "abilities" else replayCourse) or (if RunService:IsStudio()
				and Config.Debug.TutorialCourse == "abilities"
			then "abilities"
			else nil) or Progression.tutorialCourse(player) or "pool",
		replay = replayCourse ~= nil,
		abilityCourse = abilityCourse,
		ability = AbilityTutorial.new(abilityCourse),
		armed = false,
	}
	rooms[player] = made
	player:SetAttribute("InTutorial", true)
	-- Display only: the pool course hides the ability squares
	player:SetAttribute("TutorialCourse", made.course)
	-- Display only: their screen follows this table (Client/ActiveTable), as it does a lodge table they joined
	player:SetAttribute("JoinedTable", copy.Name)
	Balls.create(copy)
	Balls.rack(copy, EightBall.rack(Geometry.build(PhysicsTestAccess.params().Table), pick))

	-- E at the table starts it, for this player only
	local attachment = Instance.new("Attachment")
	attachment.Name = "JoinPrompt"
	attachment.Position = Vector3.new(0, felt.Size.Y / 2 + Config.Join.PromptHeight, 0)
	attachment.Parent = felt
	local join = Instance.new("ProximityPrompt")
	join.KeyboardKeyCode = Enum.KeyCode.E
	join.HoldDuration = 0
	join.MaxActivationDistance = Config.Join.PromptDistance
	join.RequiresLineOfSight = false
	join.ActionText = "Join table"
	join.ObjectText = "Coach's table"
	join.Parent = attachment
	table.insert(
		made.connections,
		join.Triggered:Connect(function(who: Player)
			if who == player then
				join.Enabled = false
				begin(made)
			end
		end)
	)
	-- A respawn comes back to the room
	table.insert(
		made.connections,
		player.CharacterAdded:Connect(function(newCharacter: Model)
			newCharacter:WaitForChild("HumanoidRootPart")
			if not made.ending then
				bringIn(made)
			end
		end)
	)
	bringIn(made)
	sendStep(made, nil)
end

function TutorialService.start()
	Remotes.Tutorial.OnServerEvent:Connect(function(player: Player, event: unknown)
		local now = os.clock()
		if typeof(event) ~= "string" or now - (lastEvent[player] or -math.huge) < Config.Tutorial.EventCooldown then
			return
		end
		lastEvent[player] = now
		local room = rooms[player]
		if event == "ready" then
			if not room and wants(player) then
				open(player)
			end
		elseif event == "replayPool" or event == "replayAbilities" or event == "replayAdvanced" then
			-- Training: a course again, once the first-join tutorial is done, not while at a table, at most once per
			-- ReplayCooldown (each opens a room)
			local course: "pool" | "abilities" | "advanced" = if event == "replayPool"
				then "pool"
				elseif event == "replayAdvanced" then "advanced"
				else "abilities"
			if
				not room
				and not TableService.busy(player)
				and Progression.tutorialCourse(player) == nil
				and Progression.hasRecord(player)
				and not (Config.Tutorial.TestersOnly and not PhysicsTestAccess.canTest(player))
				and now - (lastReplay[player] or -math.huge) >= Config.Tutorial.ReplayCooldown
			then
				lastReplay[player] = now
				open(player, course)
			end
		elseif room and room.course == "abilities" then
			-- Only the reading, the screen's own select states and Skip come from a client; the server reports the rest
			if AbilityTutorial.CLIENT_EVENTS[event] then
				feedAbility(room, event)
			end
		elseif room and (event == "spinSet" or event == "viewToggled" or event == "skip") then
			feed(room, event)
		elseif event == "economySeen" then
			Progression.economySeen(player)
		end
	end)
	-- Leave in the tutorial ("Leave and lose this game?", Yes) is Skip
	Remotes.LeaveTable.OnServerEvent:Connect(function(player: Player)
		local room = rooms[player]
		if room then
			if room.course == "abilities" then
				feedAbility(room, "skip")
			else
				feed(room, "skip")
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastEvent[player] = nil
		lastReplay[player] = nil
		local room = rooms[player]
		if room then
			close(room, nil)
		end
	end)
end

return TutorialService
