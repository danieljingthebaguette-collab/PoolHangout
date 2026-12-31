--!strict
-- Draws equipped cosmetics in play, on this screen (docs/PROGRESSION.md: Cosmetics). What each player shows comes
-- from the server, as attributes on their Player ("Cosmetic_cue", ...); the looks are Theme.Cosmetics. Display only:
-- nothing here touches a shot, the physics or the stats.
--
-- - Cue: each table's cue on this screen (Client/Cue's model) wears the current shooter's cue colors. Only colors
--   change, never the cue's shape, length or tip, so its alignment and strike point are exactly the same.
-- - Ball set: your own, on your own screen, on every table: the balls' ink edges (TableView.setEdgeStyle) and an
--   optional cue ball glow. Numbers, stripes and the balls' colors never change.
-- - Shot effect: a trail behind the shooter's cue ball while their shot rolls, on every screen at the table.
-- - Victory: a pose and a burst on each winner when a game is won, on every screen that sees the game.
-- - Emotes: a pose on the player who asked (G), on every screen, from PlayEmote.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Cosmetics = require(ReplicatedStorage.Shared.Progress.Cosmetics)
local CharacterPose = require(script.Parent.CharacterPose)
local CosmeticStore = require(script.Parent.CosmeticStore)
local Device = require(script.Parent.Device)
local TableView = require(script.Parent.TableView)
local Ui = require(script.Parent.Ui)
local UiScale = require(script.Parent.UiScale)

local CosmeticLooks = {}

local looks = Theme.Cosmetics
local ATTRIBUTE = "Cosmetic_"

-- The cue template's pieces (Client/Cue) by what they are; the tip ("ChalkColour") always keeps its own color
local CUE_PIECES = {
	WoodColour = "Shaft",
	GripColour = "Grip",
	GripEndColour = "Grip",
	EndColour = "End",
	Cue = "Shaft", -- the plain cylinder Cue falls back to
}

-- Each table's shooter, from its turn messages
local shooters: { [Model]: Instance } = {}
-- Each cue part's own color, kept the first time a skin changes it, so the classic cue puts it back exactly
local original: { [BasePart]: Color3 } = {}
-- Cues whose color cycles (Shift), and their skins
local shifting: { [Model]: { Color3 } } = {}
-- Trails on cue balls while their shots roll, by table
local trails: { [Model]: { Instance } } = {}

-- Whether this screen's top-down view is open: no emotes then, so one never fights the shot pose
local topDown = false
-- Shows or hides the touch Emote button, once it's built
local showEmoteButton: () -> () = function() end

function CosmeticLooks.setTopDown(inView: boolean)
	topDown = inView
	showEmoteButton()
end

-- By touch there's no G: an Emote button left of the View button, at the right edge halfway down (TouchLayout), in the
-- normal view with an emote equipped
local function buildEmoteButton()
	local ui = Theme.Ui
	local gui = Instance.new("ScreenGui")
	gui.Name = "TouchEmote"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	local button = Ui.accentButton("Emote", Theme.Colors.Button, gui)
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Size = UDim2.fromOffset(ui.LockButtonWidth, ui.ButtonHeight)
	button.Activated:Connect(function()
		if not topDown then
			CosmeticStore.emote()
		end
	end)
	local function place()
		button.Position = UDim2.new(1, -2 * ui.Padding - ui.LockButtonWidth * UiScale.get(), 0.5, 0)
	end
	place()
	UiScale.onChanged(place)
	UiScale.apply(gui)
	showEmoteButton = function()
		local state = CosmeticStore.get()
		gui.Enabled = Device.isTouch() and not topDown and state ~= nil and state.equipped.emote ~= nil
	end
	showEmoteButton()
	Device.changed:Connect(showEmoteButton)
	CosmeticStore.onChanged(showEmoteButton)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- What a player (or Coach) shows in `kind`: their attribute, or the default
function CosmeticLooks.shown(player: Instance?, kind: string): string
	local id = if player and player:IsA("Player") then player:GetAttribute(ATTRIBUTE .. kind) else nil
	return if type(id) == "string" and Cosmetics.get(id) then id else Cosmetics.DEFAULTS[kind]
end

-- Paints cue model `cue` with cue cosmetic `id`. Colors only: the model's parts keep their size and place.
function CosmeticLooks.paintCue(cue: Model, id: string)
	local look = (looks.Cues :: any)[id] or {}
	local shaftPart: BasePart? = nil
	for _, item in cue:GetDescendants() do
		if item:IsA("BasePart") then
			local role = CUE_PIECES[item.Name]
			if role then
				if not original[item] then
					original[item] = item.Color
					item.Destroying:Connect(function()
						original[item] = nil
					end)
				end
				item.Color = look[role] or original[item]
				if role == "Shaft" and (not shaftPart or item.Size.Magnitude > shaftPart.Size.Magnitude) then
					shaftPart = item
				end
			end
		end
	end
	local glow = cue:FindFirstChild("CosmeticGlow", true)
	if look.Glow and shaftPart then
		local light = if glow and glow:IsA("PointLight") then glow else Instance.new("PointLight")
		light.Name = "CosmeticGlow"
		light.Color = look.Glow
		light.Brightness = looks.CueGlowBrightness
		light.Range = looks.CueGlowRange
		light.Shadows = false
		light.Parent = shaftPart
	elseif glow then
		glow:Destroy()
	end
	shifting[cue] = look.Shift
end

local function paintTable(tableModel: Model)
	local cue = tableModel:FindFirstChild("Cue")
	if cue and cue:IsA("Model") then
		CosmeticLooks.paintCue(cue, CosmeticLooks.shown(shooters[tableModel], "cue"))
	end
end

-- Your ball set, on your screen
local function paintBalls()
	local id = CosmeticLooks.shown(Players.LocalPlayer, "balls")
	local look = (looks.Balls :: any)[id] or {}
	TableView.setEdgeStyle(look.Edge, look.EdgeScale)
	local tables = workspace:FindFirstChild("Tables")
	for _, tableModel in if tables then tables:GetChildren() else {} do
		local balls = tableModel:FindFirstChild("Balls")
		local cueBall = balls and balls:FindFirstChild("Ball0")
		if cueBall and cueBall:IsA("BasePart") then
			local glow = cueBall:FindFirstChild("CosmeticGlow")
			if look.CueGlow then
				local light = if glow and glow:IsA("PointLight") then glow else Instance.new("PointLight")
				light.Name = "CosmeticGlow"
				light.Color = look.CueGlow
				light.Brightness = looks.CueBallGlowBrightness
				light.Range = looks.CueBallGlowRange
				light.Shadows = false
				light.Parent = cueBall
			elseif glow then
				glow:Destroy()
			end
		end
	end
end

local function clearTrail(tableModel: Model)
	local list = trails[tableModel]
	if list then
		for _, item in list do
			item:Destroy()
		end
	end
	trails[tableModel] = nil
end

-- A trail behind `ball` in effect `id`'s look, for one shot
function CosmeticLooks.trail(ball: BasePart, id: string): { Instance }
	local look = (looks.Effects :: any)[id]
	if not look or not look.Colors then
		return {}
	end
	local radius = ball.Size.X / 2
	local a0 = Instance.new("Attachment")
	a0.Name = "CosmeticTrailA"
	a0.Position = Vector3.new(0, radius * look.Width, 0)
	local a1 = Instance.new("Attachment")
	a1.Name = "CosmeticTrailB"
	a1.Position = Vector3.new(0, -radius * look.Width, 0)
	local trail = Instance.new("Trail")
	trail.Name = "CosmeticTrail"
	local keys = {}
	local colors = look.Colors :: { Color3 }
	for i, color in colors do
		table.insert(keys, ColorSequenceKeypoint.new(if #colors == 1 then 0 else (i - 1) / (#colors - 1), color))
	end
	if #keys == 1 then
		table.insert(keys, ColorSequenceKeypoint.new(1, colors[1]))
	end
	trail.Color = ColorSequence.new(keys)
	trail.Lifetime = look.Lifetime
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.LightEmission = look.Light or 0
	trail.FaceCamera = true
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	a0.Parent = ball
	a1.Parent = ball
	trail.Parent = ball
	return { trail, a0, a1 }
end

-- A burst of confetti at `position`, in 3D: small parts thrown up that fall and fade, on this screen
function CosmeticLooks.burst(position: Vector3, colors: { Color3 }, count: number)
	local folder = Instance.new("Folder")
	folder.Name = "CosmeticBurst"
	folder.Parent = workspace
	local pieces = {}
	local rng = Random.new()
	for i = 1, count do
		local piece = Instance.new("Part")
		piece.Size = Vector3.new(0.25, 0.04, 0.25)
		piece.Anchored = true
		piece.CanCollide = false
		piece.CanQuery = false
		piece.CanTouch = false
		piece.CastShadow = false
		piece.Material = Enum.Material.SmoothPlastic
		piece.Color = colors[(i - 1) % #colors + 1]
		piece.CFrame = CFrame.new(position)
		piece.Parent = folder
		local velocity = Vector3.new(rng:NextNumber(-6, 6), rng:NextNumber(8, 16), rng:NextNumber(-6, 6))
		table.insert(pieces, { part = piece, velocity = velocity, spin = rng:NextNumber(-8, 8) })
	end
	local started = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function(dt: number)
		local age = os.clock() - started
		if age > 2.5 then
			connection:Disconnect()
			folder:Destroy()
			return
		end
		for _, piece in pieces do
			piece.velocity += Vector3.new(0, -workspace.Gravity * 0.15 * dt, 0)
			piece.part.CFrame = (piece.part.CFrame + piece.velocity * dt) * CFrame.Angles(piece.spin * dt, 0, 0)
			piece.part.Transparency = math.clamp((age - 1.5) / 1, 0, 1)
		end
	end)
end

-- Plays victory `id` on `character`
function CosmeticLooks.victory(character: Model, id: string)
	local look = (looks.Victory :: any)[id]
	if not look then
		return
	end
	CharacterPose.play(character, look.Pose, look.Seconds)
	local head = character:FindFirstChild("Head")
	if look.Burst and head and head:IsA("BasePart") then
		CosmeticLooks.burst(head.Position + Vector3.new(0, look.Rise or 1.5, 0), look.Burst, look.BurstCount)
	end
end

-- Plays emote `id` on `character`
function CosmeticLooks.emote(character: Model, id: string)
	local look = (looks.Emotes :: any)[id]
	if look then
		CharacterPose.play(character, look.Pose, look.Seconds)
	end
end

local function watchTable(tableModel: Model)
	tableModel.ChildAdded:Connect(function(child: Instance)
		-- The shot controls build a cue per table when they start
		if child.Name == "Cue" and child:IsA("Model") then
			task.defer(paintTable, tableModel)
		elseif child.Name == "Balls" then
			task.defer(paintBalls)
		end
	end)
	paintTable(tableModel)
end

function CosmeticLooks.start()
	local tables = workspace:WaitForChild("Tables")
	for _, tableModel in tables:GetChildren() do
		if tableModel:IsA("Model") then
			watchTable(tableModel)
		end
	end
	tables.ChildAdded:Connect(function(child: Instance)
		if child:IsA("Model") then
			watchTable(child)
		end
	end)
	Remotes.TurnStarted.OnClientEvent:Connect(function(tableModel: Model?, shooter: Instance?)
		if tableModel then
			if shooter then
				shooters[tableModel] = shooter
			else
				shooters[tableModel] = nil
			end
			paintTable(tableModel)
		end
	end)
	-- A shot starting: the shooter's trail on the cue ball until the balls stop
	Remotes.ShotStarted.OnClientEvent:Connect(function(tableModel: Model?)
		if not tableModel then
			return
		end
		clearTrail(tableModel)
		local id = CosmeticLooks.shown(shooters[tableModel], "effect")
		local balls = tableModel:FindFirstChild("Balls")
		local cueBall = balls and balls:FindFirstChild("Ball0")
		if cueBall and cueBall:IsA("BasePart") then
			trails[tableModel] = CosmeticLooks.trail(cueBall, id)
			task.spawn(function()
				task.wait(0.2)
				while trails[tableModel] and TableView.isBusy(tableModel) do
					task.wait(0.1)
				end
				clearTrail(tableModel)
			end)
		end
	end)
	-- A game won: each winner's victory, on every screen that got the result
	Remotes.GameOver.OnClientEvent:Connect(function(_: Model?, _headline: string, winner: string, rows: { any }?)
		if not rows then
			return
		end
		for _, row in rows do
			local player = row.player
			if row.side == winner and typeof(player) == "Instance" and player:IsA("Player") and player.Character then
				CosmeticLooks.victory(player.Character, CosmeticLooks.shown(player, "victory"))
			end
		end
	end)
	Remotes.PlayEmote.OnClientEvent:Connect(function(player: Player, id: string)
		local character = player.Character
		if character and Cosmetics.get(id) then
			CosmeticLooks.emote(character, id)
		end
	end)
	-- Your own choices: repaint when the server changes them
	local me = Players.LocalPlayer
	for _, kind in Cosmetics.KINDS do
		me:GetAttributeChangedSignal(ATTRIBUTE .. kind):Connect(function()
			if kind == "balls" then
				paintBalls()
			elseif kind == "cue" then
				for _, tableModel in tables:GetChildren() do
					if tableModel:IsA("Model") then
						paintTable(tableModel)
					end
				end
			end
		end)
	end
	paintBalls()
	-- Shifting cues cycle their colors
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for cue, colors in shifting do
			if not cue.Parent then
				shifting[cue] = nil
				continue
			end
			local t = (now / looks.CueShiftSeconds) % 1 * #colors
			local i = math.floor(t)
			local color = colors[i + 1]:Lerp(colors[(i + 1) % #colors + 1], t - i)
			for _, item in cue:GetDescendants() do
				if item:IsA("BasePart") and CUE_PIECES[item.Name] == "Shaft" then
					item.Color = color
				end
			end
		end
	end)
	-- G plays your emote, any time you're not in the middle of a shot's view
	ContextActionService:BindAction("CosmeticEmote", function(_: string, inputState: Enum.UserInputState)
		if inputState == Enum.UserInputState.Begin and not topDown then
			CosmeticStore.emote()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.G)
	buildEmoteButton()
end

return CosmeticLooks
