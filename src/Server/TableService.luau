--!strict
-- Finds the tables, makes and racks their balls, and starts and ends their games. Players join a table with the
-- "Join table" prompt over its centre: the first takes side A, the next side B. The prompt only joins; the HUD's
-- Leave button leaves, calls off a start, or leaves a game (see Match.leave). Once every seat is taken, everyone at the
-- table sees "Starting...", and after the countdown each player is moved once to their seat's spot, facing the table,
-- and the game starts. Players walk freely the whole time. When a game is decided its end screen shows, then the same
-- players play again if they all pressed Rematch, or the table re-racks and opens. A player who leaves the server
-- mid-game frees their seat: the prompt reads "Take seat", and the first player free to join who presses it takes over
-- that seat (Match.takeSeat), moved to its spot; once nobody's left the table resets. Roblox's own name tags are off for
-- everyone joined to or playing at a table, and for Coach, since they'd float over the felt; the Turn card names the
-- shooter instead.
-- Testing alone (Config.Debug): with Coach on, Coach, the bot, takes every other seat of a table a tester joins while
-- alone in the server (in 2v2, a teammate and both opponents); otherwise, in Studio with SoloTables, one player is
-- enough and takes every turn.
-- Quick Play and the Play panel (Remotes.PlayRequest) join a player the same way the prompt does, then walk them to
-- their seat. Each table shows its state as display-only attributes (Status, Joined, Seats, PlayerIds) for the panel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local EightBall = require(ReplicatedStorage.Shared.Rules.EightBall)
local Geometry = require(ReplicatedStorage.Shared.Physics.Geometry)
local PhysicsTestAccess = require(ReplicatedStorage.Shared.PhysicsTestAccess)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Seat = require(ReplicatedStorage.Shared.Seat)
local TableFlow = require(ReplicatedStorage.Shared.Rules.TableFlow)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Balls = require(script.Parent.Balls)
local QuickPlay = require(ReplicatedStorage.Shared.Rules.QuickPlay)
local Analytics = require(script.Parent.Analytics)
local Match = require(script.Parent.Match)

local TableService = {}

local matches: { [Model]: Match.Match } = {}
-- The players who have joined each table and are waiting for its game, and its countdown, when nobody can join
local lobbies: { [Model]: TableFlow.Lobby<Seat.Seat> } = {}
local prompts: { [Model]: ProximityPrompt } = {}
local random = Random.new()
-- Joins a player to a table (defined below, used by its prompt and by Quick Play)
local tryJoin: (tableModel: Model, player: Player, walkUp: boolean?) -> boolean

function TableService.hasGame(tableModel: Model): boolean
	return matches[tableModel] ~= nil
end

local function inGame(player: Player): boolean
	for _, match in matches do
		if Match.isPlaying(match, player) then
			return true
		end
	end
	return false
end

local function isWaiting(player: Player): boolean
	for _, lobby in lobbies do
		if table.find(lobby.joined, player) then
			return true
		end
	end
	return false
end

-- Joined to a table, playing at one or in the tutorial: the loadout is locked until they're off it, and they can't join
-- another (Server/Progression, Quick Play)
function TableService.busy(player: Player): boolean
	return inGame(player) or isWaiting(player) or player:GetAttribute("InTutorial") == true
end

-- How many seats the table has, from its Mode, not from its seat markers, so a table still opens with one missing
local function seatCount(tableModel: Model): number
	return TableFlow.seatCount(tableModel:GetAttribute("Mode"))
end

-- The table's seat marker for a seat in turn order, if the builder has made it
local function seatMarker(tableModel: Model, seat: number): BasePart?
	local folder = tableModel:FindFirstChild("Seats")
	local marker = folder and folder:FindFirstChild(TableFlow.SEAT_NAMES[seat])
	return if marker and marker:IsA("BasePart") then marker else nil
end

-- Whether Coach fills the other seats here, for a tester alone in the server, while Config.Debug.Coach is on
local function coachTable(): boolean
	return Config.Debug.Coach and #Players:GetPlayers() == 1
end

-- How many players a game on this table needs: one per seat, or one in Studio solo where Coach doesn't play
local function needed(tableModel: Model): number
	local solo = RunService:IsStudio() and Config.Debug.SoloTables and #Players:GetPlayers() == 1 and not coachTable()
	return TableFlow.needed(seatCount(tableModel), solo)
end

-- Shows or hides the Roblox name tag over a seat's character. Set here, it reaches every screen.
local function showNameTag(seat: Seat.Seat, shown: boolean)
	local character = Seat.character(seat)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		-- Viewer is Roblox's own setting for players, which the place keeps
		humanoid.DisplayDistanceType = if shown
			then Enum.HumanoidDisplayDistanceType.Viewer
			else Enum.HumanoidDisplayDistanceType.None
	end
end

local function pick(n: number): number
	return random:NextInteger(1, n)
end

local function rack(tableModel: Model)
	Balls.rack(tableModel, EightBall.rack(Geometry.build(PhysicsTestAccess.params().Table), pick))
end

-- The prompt's words: how many have joined. It hides while nobody can join, during the countdown and the game, except
-- while a game has a free seat, when it reads "Take seat". The client shows "Waiting for players" instead to a player
-- who has joined.
local function updatePrompt(tableModel: Model)
	local prompt = prompts[tableModel]
	local lobby = lobbies[tableModel]
	local match = matches[tableModel]
	local count = `{if match then #match.seats else #lobby.joined}/{seatCount(tableModel)}`
	local freeSeat = match ~= nil and Match.hasFreeSeat(match)
	prompt.Enabled = freeSeat or not (match or lobby.countdown)
	if freeSeat then
		prompt.ActionText, prompt.ObjectText = "Take seat", "A player left"
	elseif match then
		prompt.ActionText, prompt.ObjectText = `{count} joined`, ""
	elseif lobby.countdown then
		prompt.ActionText, prompt.ObjectText = "Starting…", `{count} joined`
	else
		prompt.ActionText, prompt.ObjectText = "Join table", `{count} joined`
	end
	-- Display only, for the Play panel's list of tables (Client/PlayPanel): what it's doing and who's there. The server
	-- decides every join from its own state, never from these.
	local status = if freeSeat then "seat" elseif match then "playing" elseif lobby.countdown then "starting" else "open"
	local who: { Seat.Seat } = if match then match.seats else lobby.joined
	local ids: { string } = {}
	for _, seat in who do
		if typeof(seat) == "Instance" and seat:IsA("Player") then
			table.insert(ids, tostring(seat.UserId))
		end
	end
	tableModel:SetAttribute("Status", status)
	tableModel:SetAttribute("Joined", #who)
	tableModel:SetAttribute("Seats", seatCount(tableModel))
	tableModel:SetAttribute("PlayerIds", table.concat(ids, ","))
end

-- Puts a player's character on a seat's spot, facing the table's centre. Only once, as the game starts: they walk
-- freely after.
local function moveToSeat(player: Seat.Seat, marker: BasePart, felt: BasePart)
	local character = Seat.character(player)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (character and humanoid and root and root:IsA("BasePart")) then
		return
	end
	-- An R15 root part floats HipHeight above the floor; an R6 one stands on 2-stud legs
	local legs = if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else humanoid.HipHeight
	local height = marker.Position.Y + marker.Size.Y / 2 + legs + root.Size.Y / 2
	local spot = Vector3.new(marker.Position.X, height, marker.Position.Z)
	character:PivotTo(CFrame.lookAt(spot, Vector3.new(felt.Position.X, height, felt.Position.Z)))
end

-- Coach's figure for a seat: a plain grey R6 character, standing still on that seat's spot. In 2v2 the second and
-- third are "Coach 2" and "Coach 3".
local function spawnCoach(tableModel: Model, seat: number, count: number): Model
	local description = Instance.new("HumanoidDescription")
	for _, bodyPart in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do
		(description :: any)[bodyPart] = Theme.Colors.Coach
	end
	local model = Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R6)
	model.Name = if count == 1 then "Coach" else `Coach {count}`
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayName = model.Name
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root.Anchored = true
	model.Parent = workspace
	local marker = seatMarker(tableModel, seat)
	if marker then
		moveToSeat(model, marker, tableModel:FindFirstChild("Felt") :: BasePart)
	end
	return model
end

-- Ends the game and opens the table, then re-racks once any shot still rolling has stopped, so its last frame can't
-- land on the new rack. A game started meanwhile has already racked. Coach goes too.
local function endGame(tableModel: Model, match: Match.Match)
	Match.destroy(match)
	for _, seat in match.seats do
		if Seat.isBot(seat) then
			seat:Destroy()
		else
			showNameTag(seat, true)
		end
	end
	matches[tableModel] = nil
	updatePrompt(tableModel)
	task.spawn(function()
		while Balls.isRolling(tableModel) do
			task.wait()
		end
		if not matches[tableModel] then
			rack(tableModel)
		end
	end)
end

-- Starts a game on the table with these players in seat order, moving each to their seat. When it's over and its end
-- screen closes, it's a rematch with the same players, or the game ends and the table opens.
local function startMatch(tableModel: Model, players: { Seat.Seat })
	local felt = tableModel:FindFirstChild("Felt") :: BasePart
	for i, player in players do
		local marker = seatMarker(tableModel, i)
		if marker then
			moveToSeat(player, marker, felt)
		end
	end
	local match: Match.Match
	local hooks: Match.Hooks = {
		changed = function()
			if matches[tableModel] == match then
				updatePrompt(tableModel)
			end
		end,
		-- Pressed Leave, or ran out of time too often: off the table, so their name tag comes back
		offTable = function(player: Player)
			showNameTag(player, true)
		end,
		-- Nobody's left playing: the table resets
		reset = function()
			if matches[tableModel] == match then
				endGame(tableModel, match)
			end
		end,
	}
	match = Match.new(tableModel, players, pick, function(rematch: boolean)
		-- A game ended meanwhile (everyone left) is already over
		if matches[tableModel] ~= match then
			return
		end
		if rematch then
			Match.destroy(match)
			-- The same seats, with whoever took one over in it
			startMatch(tableModel, table.clone(match.seats))
		else
			endGame(tableModel, match)
		end
	end, hooks)
	matches[tableModel] = match
	updatePrompt(tableModel)
	-- The funnel's first and second game (Server/Analytics; does nothing while it's off). Rematches come through here too
	local people: { Player } = {}
	for _, seat in players do
		if seat:IsA("Player") then
			table.insert(people, seat)
		end
	end
	-- Real games only: the owner's games against Coach aren't a new player's funnel
	if #people == #players then
		Analytics.gameStarted(people)
	end
end

-- Every seat is taken: "Starting in 3", "2", "1" for everyone at the table, then the players go to their seats and the game
-- starts. A player who leaves meanwhile calls it off (see unjoin), and the rest stay joined.
local function startGame(tableModel: Model, token: {})
	local lobby = lobbies[tableModel]
	updatePrompt(tableModel)
	-- "Starting in 3", "2", "1", one a second, while the countdown is still on
	for left = Config.Timers.CountdownSeconds, 1, -1 do
		task.delay(Config.Timers.CountdownSeconds - left, function()
			if lobby.countdown == token then
				Remotes.Banner:FireAllClients(tableModel, `Starting in {left}`, 1)
			end
		end)
	end
	task.delay(Config.Timers.CountdownSeconds, function()
		-- A test shot still rolling finishes before the game racks
		while Balls.isRolling(tableModel) and lobby.countdown == token do
			task.wait()
		end
		if lobby.countdown ~= token then
			return
		end
		local players = TableFlow.endCountdown(lobby, token, needed(tableModel))
		if not players then
			updatePrompt(tableModel)
			return
		end
		for _, player in players do
			player:SetAttribute("JoinedTable", nil)
		end
		startMatch(tableModel, players)
	end)
end

-- Until when each player who pressed Leave waits to join again: Config.Join.PlayCooldown, or the longer
-- CalledOffCooldown if their Leave called a table's start off, so E then Leave over and over can't hold a table's
-- start off without end (security pass and code review 2026-12-30)
local lastLeft: { [Player]: number } = {}
local function justLeft(player: Player): boolean
	return os.clock() < (lastLeft[player] or -math.huge)
end

-- Takes a player off the table they joined and are waiting at, if any. During the countdown that calls the start off
-- at once, and the others stay joined, except Coach, who only came to play them.
local function unjoin(player: Player): boolean
	local any = false
	for tableModel, lobby in lobbies do
		local wasJoined, calledOff = TableFlow.unjoin(lobby, player)
		if not wasJoined then
			continue
		end
		player:SetAttribute("JoinedTable", nil)
		showNameTag(player, true)
		if calledOff then
			any = true
			Remotes.Banner:FireAllClients(
				tableModel,
				`Start called off: {player.DisplayName} left.`,
				Config.Timers.NoticeSeconds
			)
		end
		for _, other in table.clone(lobby.joined) do
			if Seat.isBot(other) then
				TableFlow.unjoin(lobby, other)
				other:Destroy()
			end
		end
		updatePrompt(tableModel)
	end
	return any
end

-- The "Join table" prompt over the table's centre. Pressing it joins; pressing it again does nothing.
local function makePrompt(tableModel: Model)
	local felt = tableModel:FindFirstChild("Felt") :: BasePart
	local attachment = Instance.new("Attachment")
	attachment.Name = "JoinPrompt"
	attachment.Position = Vector3.new(0, felt.Size.Y / 2 + Config.Join.PromptHeight, 0)
	attachment.Parent = felt
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Config.Join.PromptDistance
	prompt.RequiresLineOfSight = false -- the table's own rails can hide the spot above its centre
	prompt.Parent = attachment
	prompts[tableModel] = prompt
	local lobby = TableFlow.lobby()
	lobbies[tableModel] = lobby
	updatePrompt(tableModel)

	prompt.Triggered:Connect(function(player: Player)
		if justLeft(player) then
			return
		end
		tryJoin(tableModel, player)
	end)
end

-- Joins `player` to the table, as its prompt does: a free seat in a game on there ("Take seat", moved once to its
-- spot), or a seat in its lobby. With `walkUp` (Quick Play and the Play panel) a player joining the lobby is also
-- moved to their seat's spot, so they wait at the table. Returns whether they got a seat.
function tryJoin(tableModel: Model, player: Player, walkUp: boolean?): boolean
	local lobby = lobbies[tableModel]
	local inUse = matches[tableModel] ~= nil
	-- The tutorial counts too, so a player in their tutorial room can't join a lodge table by its prompt
	local busy = TableService.busy(player)
	local felt = tableModel:FindFirstChild("Felt") :: BasePart
	-- A game on with a free seat: "Take seat" puts this player in it, moved once to its spot
	local match = matches[tableModel]
	if match then
		local seat = if busy then nil else Match.takeSeat(match, player)
		local marker = seat and seatMarker(tableModel, seat)
		if marker then
			moveToSeat(player, marker, felt)
		end
		if seat then
			showNameTag(player, false)
		end
		updatePrompt(tableModel)
		return seat ~= nil
	end
	local joined, token = TableFlow.join(lobby, player, seatCount(tableModel), needed(tableModel), inUse, busy)
	if not joined then
		return false
	end
	if walkUp then
		local marker = seatMarker(tableModel, #lobby.joined)
		if marker then
			moveToSeat(player, marker, felt)
		end
	end
	-- Display only, so this player's prompt reads "Waiting for players" and they see the table's banners
	player:SetAttribute("JoinedTable", tableModel.Name)
	showNameTag(player, false)
	-- Testing alone: Coach takes every other seat, and the last one starts the countdown
	if not token and coachTable() and PhysicsTestAccess.canTest(player) then
		local count = 0
		while not token and #lobby.joined < seatCount(tableModel) do
			count += 1
			local coach = spawnCoach(tableModel, #lobby.joined + 1, count)
			if not table.find(lobby.joined, player) then
				-- They left while Coach was being made
				coach:Destroy()
				break
			end
			local _, coachToken = TableFlow.join(lobby, coach, seatCount(tableModel), needed(tableModel), false, false)
			token = coachToken
		end
	end
	updatePrompt(tableModel)
	if token then
		startGame(tableModel, token)
	end
	return true
end

function TableService.start()
	for _, child in workspace:WaitForChild("Tables"):GetChildren() do
		if child:IsA("Model") then
			child:WaitForChild("Felt")
			Balls.create(child)
			rack(child)
			makePrompt(child)
			for seat = 1, seatCount(child) do
				if not seatMarker(child, seat) then
					warn(
						`[{child.Name}] no seat marker {TableFlow.SEAT_NAMES[seat]}: run tools/BuildTable.luau and save the place`
					)
				end
			end
		end
	end

	-- A character respawned at a table keeps its name tag off. Each player's connection is dropped when they leave:
	-- Roblox only destroys a Player, and what's connected to it, with Workspace.PlayerCharacterDestroyBehavior on.
	local respawns: { [Player]: RBXScriptConnection } = {}
	local function watchCharacter(player: Player)
		if respawns[player] then
			return
		end
		respawns[player] = player.CharacterAdded:Connect(function(character: Model)
			character:WaitForChild("Humanoid")
			if inGame(player) or isWaiting(player) then
				showNameTag(player, false)
			end
		end)
	end
	Players.PlayerAdded:Connect(watchCharacter)
	for _, player in Players:GetPlayers() do
		watchCharacter(player)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		local respawn = respawns[player]
		if respawn then
			respawn:Disconnect()
			respawns[player] = nil
		end
		-- Mid-game their seat opens for someone to take (Match.disconnect), and once nobody's left the table resets
		for _, match in table.clone(matches) do
			Match.disconnect(match, player)
		end
		unjoin(player)
	end)

	-- A player's scripts are running: tell them about every game on, which they joined the server too late to hear.
	-- At most one answer per Config.Join.ReadyCooldown, since each costs a message per table (security audit
	-- 2026-12-25). A request inside the cooldown isn't dropped: one answer goes when it ends, since the client asks
	-- again whenever the table it follows changes.
	local lastReady: { [Player]: number } = {}
	local lateReady: { [Player]: boolean } = {}
	Players.PlayerRemoving:Connect(function(player: Player)
		lastReady[player] = nil
		lateReady[player] = nil
	end)
	local function answerReady(player: Player)
		lastReady[player] = os.clock()
		for _, match in matches do
			Match.showTo(match, player)
		end
	end
	Remotes.ClientReady.OnServerEvent:Connect(function(player: Player)
		local wait = Config.Join.ReadyCooldown - (os.clock() - (lastReady[player] or -math.huge))
		if wait <= 0 then
			answerReady(player)
		elseif not lateReady[player] then
			lateReady[player] = true
			task.delay(wait, function()
				if lateReady[player] and player.Parent then
					lateReady[player] = nil
					answerReady(player)
				end
			end)
		end
	end)

	-- Rematch or Back to lobby on the end screen. Each player answers once per game, so it needs no rate limit.
	Remotes.Rematch.OnServerEvent:Connect(function(player: Player, rematch: unknown)
		for _, match in matches do
			if table.find(match.seats, player) then
				Match.vote(match, player, rematch)
			end
		end
	end)

	-- Quick Play and the Play panel: "1v1" or "2v2" joins the best table of that mode (Rules/QuickPlay), a table's
	-- name joins that one. Every check the prompt makes still applies (tryJoin); a refusal is answered in words.
	local lastPlay: { [Player]: number } = {}
	Players.PlayerRemoving:Connect(function(player: Player)
		lastPlay[player] = nil
		lastLeft[player] = nil
	end)
	Remotes.PlayRequest.OnServerEvent:Connect(function(player: Player, choice: unknown)
		local now = os.clock()
		if
			typeof(choice) ~= "string"
			or #choice > 16
			or now - (lastPlay[player] or -math.huge) < Config.Join.PlayCooldown
		then
			return
		end
		if justLeft(player) then
			lastPlay[player] = now
			Remotes.PlayRequest:FireClient(player, "You just left a table. Try again in a moment.")
			return
		end
		lastPlay[player] = now
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not (root and root:IsA("BasePart")) then
			return
		end
		local function refuse(why: string)
			Remotes.PlayRequest:FireClient(player, why)
		end
		if TableService.busy(player) then
			refuse("You're already at a table. Press Leave first.")
			return
		end
		local tables: { QuickPlay.TableInfo } = {}
		local models: { [string]: Model } = {}
		for tableModel, lobby in lobbies do
			local match = matches[tableModel]
			local felt = tableModel:FindFirstChild("Felt") :: BasePart
			models[tableModel.Name] = tableModel
			table.insert(tables, {
				name = tableModel.Name,
				number = tonumber(tableModel.Name:match("%d+")) or 0,
				mode = tostring(tableModel:GetAttribute("Mode")),
				status = if match and Match.hasFreeSeat(match)
					then "seat"
					elseif match then "playing"
					elseif lobby.countdown then "starting"
					else "open",
				joined = if match then #match.seats else #lobby.joined,
				seats = seatCount(tableModel),
				x = felt.Position.X,
				z = felt.Position.Z,
			})
		end
		local picked: Model?
		if choice == "1v1" or choice == "2v2" then
			local info, why = QuickPlay.pick(tables, choice, root.Position.X, root.Position.Z)
			if not info then
				refuse(why or "No table is free.")
				return
			end
			picked = models[info.name]
		else
			picked = models[choice]
		end
		if not picked then
			return
		end
		if not tryJoin(picked, player, true) then
			refuse(`{picked.Name} is full or playing. Pick another table.`)
		end
	end)

	Remotes.LeaveTable.OnServerEvent:Connect(function(player: Player)
		-- Off the table now, even while a 2v2 teammate plays on (Match brings their name tag back)
		for _, match in table.clone(matches) do
			Match.leave(match, player)
		end
		local calledOff = unjoin(player)
		lastLeft[player] = os.clock()
			+ (if calledOff then Config.Join.CalledOffCooldown else Config.Join.PlayCooldown)
	end)
end

-- For the tutorial rooms (Server/TutorialService): Coach's figure on a seat, a seat's marker, and moving a character
-- to a seat's spot
TableService.spawnCoach = spawnCoach
TableService.seatMarker = seatMarker
TableService.moveToSeat = moveToSeat

return TableService
