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
--
-- The Rare and Epic looks animate (Theme.CosmeticMotion, maths in Shared/CosmeticMotion): a cue's colours flow, glow or
-- glint along a ribbon drawn over its shaft, a ball set's cue ball glow breathes, trails get sparks, crackle or running
-- colours, and victories their own celebration. One shared Heartbeat runs them, connected only while one plays, and
-- skips what isn't showing. Each reads EffectLevel.caps() (particles, trail segments, lights, flash rate), and with the
-- Reduced motion camera holds still or only fades. Everything goes with its cue, ball, shot or celebration.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CosmeticMotion = require(ReplicatedStorage.Shared.CosmeticMotion)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Cosmetics = require(ReplicatedStorage.Shared.Progress.Cosmetics)
local CharacterPose = require(script.Parent.CharacterPose)
local CosmeticPreview = require(script.Parent.CosmeticPreview)
local CosmeticStore = require(script.Parent.CosmeticStore)
local Device = require(script.Parent.Device)
local EffectLevel = require(script.Parent.EffectLevel)
local Settings = require(script.Parent.Settings)
local TableView = require(script.Parent.TableView)
local TouchLayout = require(script.Parent.TouchLayout)
local Ui = require(script.Parent.Ui)
local UiScale = require(script.Parent.UiScale)

local CosmeticLooks = {}

local looks = Theme.Cosmetics
local motion = Theme.CosmeticMotion
local ATTRIBUTE = "Cosmetic_"

-- The one Heartbeat every animated cosmetic shares, connected only while one plays. A step that returns false is done.
local steps: { [any]: (now: number) -> boolean } = {}
local beat: RBXScriptConnection? = nil
local function animate(key: any, step: ((now: number) -> boolean)?)
	(steps :: any)[key] = step
	if step and not beat then
		beat = RunService.Heartbeat:Connect(function()
			local now = os.clock()
			for each, run in steps do
				if run(now) == false then
					steps[each] = nil
				end
			end
			if next(steps) == nil and beat then
				beat:Disconnect()
				beat = nil
			end
		end)
	end
end

-- Whether looks hold still: the Reduced motion camera
local function still(): boolean
	return Settings.get().shotCamera == "reduced"
end

-- A ColorSequence from `count` samples along 0 to 1 of `colorAt`, never more than Roblox's 20 points
local function sequence(count: number, colorAt: (u: number) -> Color3): ColorSequence
	local keys = {}
	for _, u in CosmeticMotion.samples(math.clamp(count, 2, 20)) do
		table.insert(keys, ColorSequenceKeypoint.new(u, colorAt(u)))
	end
	return ColorSequence.new(keys)
end

-- How many color points an animated look gets on this screen
local function samples(want: number): number
	return math.clamp(math.min(want, EffectLevel.caps().trailSegments), 2, 20)
end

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
-- Cues whose color cycles (Shift): their colours and their shaft pieces, found once as the cue is painted
local shifting: { [Model]: { colors: { Color3 }, parts: { BasePart } } } = {}
-- Animated cues: the ribbons over their shaft pieces, and what they're made of
type Ribbon = { beam: Beam, part: BasePart, u0: number, u1: number, made: { Instance } }
local skins: { [Model]: { id: string, ribbons: { Ribbon }, look: { [string]: any } } } = {}
-- Trails on cue balls while their shots roll, by table
local trails: { [Model]: { Instance } } = {}

-- Whether this screen's top-down view is open: no emotes then, so one never fights the shot pose
local topDown = false
-- The table this player has a seat in a game at, from TurnStarted (JoinedTable is cleared as a game starts)
local playingAt: Model? = nil
-- Shows or hides the touch Emote button, once it's built
local showEmoteButton: () -> () = function() end

function CosmeticLooks.setTopDown(inView: boolean)
	topDown = inView
	showEmoteButton()
end

-- By touch there's no G: an Emote button left of the View button, at the right edge halfway down (TouchLayout), in the
-- normal view with an emote equipped, and only away from a table: at one it would sit over the felt (M27)
local function buildEmoteButton()
	local ui = Theme.Ui
	local gui = Instance.new("ScreenGui")
	gui.Name = "TouchEmote"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	local made = Ui.kitButton("Emote", nil, gui)
	made.holder.AnchorPoint = Vector2.new(1, 0.5)
	made.holder.Size = UDim2.fromOffset(ui.LockButtonWidth, ui.ButtonHeight)
	made.button.Activated:Connect(function()
		if not topDown then
			CosmeticStore.emote()
		end
	end)
	local function place()
		made.holder.Position = UDim2.new(1, -2 * ui.Padding - ui.LockButtonWidth * UiScale.get(), 0.5, 0)
	end
	place()
	UiScale.onChanged(place)
	UiScale.apply(gui)
	showEmoteButton = function()
		local state = CosmeticStore.get()
		local player = Players.LocalPlayer
		local atTable = playingAt ~= nil
			or player:GetAttribute("JoinedTable") ~= nil
			or player:GetAttribute("InTutorial") == true
		gui.Enabled =
			TouchLayout.emoteShown(Device.isTouch(), state ~= nil and state.equipped.emote ~= nil, atTable, topDown)
	end
	showEmoteButton()
	Device.changed:Connect(showEmoteButton)
	CosmeticStore.onChanged(showEmoteButton)
	Players.LocalPlayer:GetAttributeChangedSignal("JoinedTable"):Connect(showEmoteButton)
	Players.LocalPlayer:GetAttributeChangedSignal("InTutorial"):Connect(showEmoteButton)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- What a player (or Coach) shows in `kind`: their attribute, or the default
function CosmeticLooks.shown(player: Instance?, kind: string): string
	local id = if player and player:IsA("Player") then player:GetAttribute(ATTRIBUTE .. kind) else nil
	return if type(id) == "string" and Cosmetics.get(id) then id else Cosmetics.DEFAULTS[kind]
end

local function clearSkin(cue: Model)
	local skin = skins[cue]
	if skin then
		for _, ribbon in skin.ribbons do
			for _, item in ribbon.made do
				item:Destroy()
			end
		end
	end
	skins[cue] = nil
	animate(cue, nil)
end

-- Draws an animated cue's ribbons: one Beam over each shaft piece, as long as the piece and a little narrower than it,
-- facing the camera and drawn just in front, so the cue's length, tip and aim are exactly as before
local function skinCue(cue: Model, id: string, moving: { [string]: any })
	local pieces: { BasePart } = {}
	local grip: BasePart? = nil
	for _, item in cue:GetDescendants() do
		if item:IsA("BasePart") and CUE_PIECES[item.Name] == "Shaft" then
			table.insert(pieces, item)
		elseif item:IsA("BasePart") and CUE_PIECES[item.Name] == "Grip" then
			grip = item
		end
	end
	-- Never wider than the plain cue, whatever a template piece's box says (U36: the Aurora read as a wide slab)
	local widest = 2 * Config.Table.BallRadius * Config.Aim.CueThickness
	local ribbons: { Ribbon } = {}
	for _, span in CosmeticPreview.spans(pieces, if moving.Band then grip else nil) do
		local a0 = Instance.new("Attachment")
		a0.Name = "CosmeticRibbonA"
		a0.Position = span.from
		local a1 = Instance.new("Attachment")
		a1.Name = "CosmeticRibbonB"
		a1.Position = span.to
		local beam = Instance.new("Beam")
		beam.Name = "CosmeticRibbon"
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Width0 = math.min(span.thickness, widest) * motion.CueRibbonWidth
		beam.Width1 = beam.Width0
		beam.FaceCamera = true
		beam.Segments = 1
		beam.LightInfluence = 0
		beam.LightEmission = moving.Light or 0
		beam.ZOffset = motion.CueRibbonOffset
		a0.Parent, a1.Parent = span.part, span.part
		beam.Parent = span.part
		table.insert(ribbons, { beam = beam, part = span.part, u0 = span.u0, u1 = span.u1, made = { beam, a0, a1 } })
	end
	if #ribbons == 0 then
		return
	end
	skins[cue] = { id = id, ribbons = ribbons, look = moving }
	local glow = cue:FindFirstChild("CosmeticGlow", true)
	local drawnStill = false
	-- Each ribbon's last transparency and whether its colours were drawn once, so a hidden or far cue allocates nothing
	local seen: { [Ribbon]: number } = {}
	local drawnOnce: { [Ribbon]: boolean } = {}
	animate(cue, function(now: number): boolean
		if not cue.Parent or skins[cue] == nil then
			skins[cue] = nil
			return false
		end
		local caps = EffectLevel.caps()
		local holding = still()
		local t = if holding then 0 else now
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else nil
		local drew = false
		for _, ribbon in ribbons do
			-- The ribbon shows only as much as its piece does: the cue hides and fades through its pieces
			local hidden = ribbon.part.Transparency
			local shows = hidden < 0.99 and ribbon.part:IsDescendantOf(workspace)
			ribbon.beam.Enabled = shows
			-- A cue on a table too far to watch keeps its last frame (but is always drawn once)
			local far = eye ~= nil and (ribbon.part.Position - eye).Magnitude > motion.CueAnimateDistance
			if shows and not (holding and drawnStill) and not (far and drawnOnce[ribbon]) then
				ribbon.beam.Color = sequence(samples(motion.CueSamples), function(s: number): Color3
					return CosmeticPreview.cueColor(moving, t, ribbon.u0 + (ribbon.u1 - ribbon.u0) * s, caps.flashRate)
				end)
				drawnOnce[ribbon] = true
				drew = true
			end
			if seen[ribbon] ~= hidden then
				seen[ribbon] = hidden
				ribbon.beam.Transparency = NumberSequence.new(hidden)
			end
		end
		-- Held still, the still frame is drawn once, then left
		drawnStill = holding and (drawnStill or drew)
		if glow and glow:IsA("PointLight") then
			glow.Enabled = caps.lights
			local pulse = moving.LightPulse
			if pulse then
				local period = CosmeticMotion.safePeriod(moving.Period, caps.flashRate)
				glow.Brightness = looks.CueGlowBrightness * CosmeticMotion.pulse(t, period, pulse.Low, pulse.High)
			end
		end
		return true
	end)
end

-- Paints cue model `cue` with cue cosmetic `id`. Colors only: the model's parts keep their size and place.
function CosmeticLooks.paintCue(cue: Model, id: string)
	local look = (looks.Cues :: any)[id] or {}
	local shaftPart: BasePart? = nil
	local shafts: { BasePart } = {}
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
				if role == "Shaft" then
					table.insert(shafts, item)
					if not shaftPart or item.Size.Magnitude > shaftPart.Size.Magnitude then
						shaftPart = item
					end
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
		light.Enabled = EffectLevel.caps().lights
		light.Parent = shaftPart
	elseif glow then
		glow:Destroy()
	end
	-- An animated cue wears its ribbons; the rest keep the plain color cycle, if any
	local moving = (motion.Cues :: any)[id]
	local kept = skins[cue]
	if not (moving and kept and kept.id == id) then
		clearSkin(cue)
		if moving then
			skinCue(cue, id, moving)
		end
	end
	if moving or not look.Shift then
		shifting[cue] = nil
	else
		shifting[cue] = { colors = look.Shift, parts = shafts }
	end
	if shifting[cue] then
		animate("shift", function(now: number): boolean
			local any = false
			for each, shift in shifting do
				if not each.Parent then
					shifting[each] = nil
					continue
				end
				any = true
				local colors = shift.colors
				local t = if still() then 0 else (now / looks.CueShiftSeconds)
				local i, j, mix = CosmeticMotion.cyclic(#colors, t)
				local color = colors[i]:Lerp(colors[j], mix)
				-- The pieces found as it was painted: nothing searched each frame (a rebuilt cue is painted again)
				for _, item in shift.parts do
					item.Color = color
				end
			end
			return any
		end)
	end
end

local function paintTable(tableModel: Model)
	local cue = tableModel:FindFirstChild("Cue")
	if cue and cue:IsA("Model") then
		CosmeticLooks.paintCue(cue, CosmeticLooks.shown(shooters[tableModel], "cue"))
	end
end

-- The cue ball glows paintBalls made, for the breathing step to walk without searching every table each frame
local glowLights: { PointLight } = {}

-- Your ball set's ring colour (Theme.Cosmetics.Balls: Ring), nil for none
local setRing: Color3? = nil

-- A set's thin ring just inside one ball's ink edge (TableView's "Ball<n>Edge" parts in a table's Shadows folder),
-- sized from the ink stroke as TableView thickens it for small balls, so the ink edge always shows outside it (U37)
local function ringEdge(part: Instance)
	if not (part:IsA("BasePart") and string.match(part.Name, "^Ball%d+Edge$")) then
		return
	end
	local gui = part:FindFirstChildWhichIsA("SurfaceGui")
	local holder = gui and gui:FindFirstChildWhichIsA("Frame")
	local ink = holder and holder:FindFirstChildWhichIsA("UIStroke")
	if not (holder and ink) then
		return
	end
	local existing = holder:FindFirstChild("SetRing")
	local color = setRing
	if not color then
		if existing then
			existing:Destroy()
		end
		return
	end
	if existing then
		local stroke = existing:FindFirstChildWhichIsA("UIStroke")
		if stroke then
			stroke.Color = color
		end
		return
	end
	local ring = Instance.new("Frame")
	ring.Name = "SetRing"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	stroke.Parent = ring
	local function fit()
		local thickness = ink.Thickness
		ring.Size = UDim2.new(1, -2 * thickness, 1, -2 * thickness)
		stroke.Thickness = thickness * looks.SetRingShare
	end
	fit()
	local follow = ink:GetPropertyChangedSignal("Thickness"):Connect(fit)
	ring.Destroying:Once(function()
		follow:Disconnect()
	end)
	ring.Parent = holder
end

-- Rings every ball edge in a table's Shadows folder, now and as balls arrive
local watchedShadows: { [Instance]: boolean } = {}
local function watchShadows(folder: Instance)
	for _, child in folder:GetChildren() do
		ringEdge(child)
	end
	if watchedShadows[folder] then
		return
	end
	watchedShadows[folder] = true
	local added = folder.ChildAdded:Connect(ringEdge)
	folder.Destroying:Once(function()
		watchedShadows[folder] = nil
		added:Disconnect()
	end)
end

-- Your ball set, on your screen
local function paintBalls()
	local id = CosmeticLooks.shown(Players.LocalPlayer, "balls")
	local look = (looks.Balls :: any)[id] or {}
	-- Always the palette's ink, only heavier for a set that asks; the set's colour is a ring inside it (U37)
	TableView.setEdgeStyle(nil, look.EdgeScale)
	setRing = look.Ring
	table.clear(glowLights)
	local tables = workspace:FindFirstChild("Tables")
	for _, tableModel in if tables then tables:GetChildren() else {} do
		local shadows = tableModel:FindFirstChild("Shadows")
		if shadows then
			watchShadows(shadows)
		end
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
				light.Enabled = EffectLevel.caps().lights
				light.Parent = cueBall
				table.insert(glowLights, light)
			elseif glow then
				glow:Destroy()
			end
		end
	end
	-- A glowing set's glow breathes, on every table's cue ball
	if look.CueGlow then
		local pulse = motion.BallGlowPulse
		animate("ballGlow", function(now: number): boolean
			local caps = EffectLevel.caps()
			local t = if still() then 0 else now
			local period = CosmeticMotion.safePeriod(pulse.Period, caps.flashRate)
			local brightness = looks.CueBallGlowBrightness * CosmeticMotion.pulse(t, period, pulse.Low, pulse.High)
			-- Walked backwards so a glow gone with its ball (a table rebuilt or a tutorial room removed) drops out
			for i = #glowLights, 1, -1 do
				local light = glowLights[i]
				if light.Parent then
					light.Enabled = caps.lights
					light.Brightness = brightness
				else
					table.remove(glowLights, i)
				end
			end
			return #glowLights > 0
		end)
	else
		animate("ballGlow", nil)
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
	local caps = EffectLevel.caps()
	-- A lower effects level draws a shorter tail
	local full = Config.Effects.Levels.full.TrailSegments
	trail.Lifetime = look.Lifetime * math.clamp(caps.trailSegments / full, 0.5, 1)
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.LightEmission = if caps.lights then look.Light or 0 else 0
	trail.FaceCamera = true
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	a0.Parent = ball
	a1.Parent = ball
	trail.Parent = ball
	local made: { Instance } = { trail, a0, a1 }
	local extra = (motion.Trails :: any)[id]
	if not extra or still() then
		return made -- the plain tail: Reduced motion keeps it, without sparks or movement
	end
	-- Sparks left behind the ball: small, short-lived, drawn under it
	local particles = extra.Particles
	if particles and caps.particles > 0 then
		local at = Instance.new("Attachment")
		at.Name = "CosmeticSparks"
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "CosmeticSparks"
		local list = particles.Colors :: { Color3 }
		emitter.Color = ColorSequence.new(list[1], list[#list])
		emitter.Size = NumberSequence.new(radius * particles.Size, 0)
		emitter.Transparency = NumberSequence.new(0.1, 1)
		emitter.Lifetime = NumberRange.new(particles.Lifetime * 0.6, particles.Lifetime)
		emitter.Rate = math.min(particles.Rate, caps.particles)
		-- A streak (Sparks) flies off fast as a dash along its flight; a speck (Stardust) drifts slowly and slows (U33)
		local speed = particles.Speed or 2
		emitter.Speed = NumberRange.new(speed * 0.3 * radius, speed * radius)
		emitter.SpreadAngle = Vector2.new(180, 180)
		if particles.Shape == "streak" then
			emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
			emitter.Squash = NumberSequence.new(particles.Squash or 1)
		else
			emitter.Rotation = NumberRange.new(0, 360)
			emitter.RotSpeed = NumberRange.new(-90, 90)
		end
		emitter.Drag = particles.Drag or 0
		emitter.LightEmission = if caps.lights then particles.Light else 0
		emitter.ZOffset = motion.ParticleZOffset
		emitter.LockedToPart = false
		emitter.Parent = at
		at.Parent = ball
		table.insert(made, emitter)
		table.insert(made, at)
	end
	-- Colors running down the tail (rainbow, confetti) and the electric crackle: one step while the tail lasts
	local flow = extra.Flow
	if flow or extra.Jitter then
		local top, bottom = a0.Position, a1.Position
		animate(trail, function(now: number): boolean
			if not trail.Parent then
				return false
			end
			if flow then
				trail.Color = sequence(samples(#colors * 3), function(u: number): Color3
					local i, j, mix = CosmeticMotion.flow(#colors, flow.Bands, flow.Period, now, u)
					return colors[i]:Lerp(colors[j], mix)
				end)
			end
			if extra.Jitter then
				local reach = radius * extra.Jitter
				local sideA = CosmeticMotion.jitter(now, extra.JitterRate, 1) * reach
				local sideB = CosmeticMotion.jitter(now, extra.JitterRate, 2) * reach
				a0.Position = top + Vector3.new(sideA, 0, sideB)
				a1.Position = bottom + Vector3.new(-sideB, 0, sideA)
			end
			return true
		end)
	end
	return made
end

-- One piece of a burst: where it starts, how it moves, and when it shows
type Piece = {
	part: BasePart,
	from: Vector3,
	velocity: Vector3,
	spin: number,
	starts: number,
	sway: number,
	fall: boolean,
}

local function piece(folder: Instance, color: Color3, size: number): BasePart
	local made = Instance.new("Part")
	made.Size = Vector3.new(size, size * 0.16, size)
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	made.Material = Enum.Material.SmoothPlastic
	made.Color = color
	made.Transparency = 1
	made.Parent = folder
	return made
end

-- A burst of pieces at `position`, in 3D, on this screen: "fountain" thrown up (the default), "fireworks" rockets that
-- burst into rings, or "fall" drifting down from above (Theme.CosmeticMotion.Victories). As many pieces as this
-- screen's effects level allows; with the Reduced motion camera they appear where they'd go and only fade.
function CosmeticLooks.burst(position: Vector3, colors: { Color3 }, count: number, options: { [string]: any }?)
	local style: { [string]: any } = options or {}
	local pattern = style.Pattern or "fountain"
	local caps = EffectLevel.caps()
	count = CosmeticMotion.share(count, caps.particles, Config.Effects.Levels.full.Particles)
	if count <= 0 or #colors == 0 then
		return
	end
	local ends = motion.BurstSeconds
		+ (if pattern == "fireworks" then (math.max(1, style.Shells or 1) - 1) * style.Gap + style.Climb else 0)
	-- One of the screen's effects at once (EffectLevel.begin): past the cap the pose plays without its burst
	if not EffectLevel.begin(ends) then
		return
	end
	local holding = still()
	local folder = Instance.new("Folder")
	folder.Name = "CosmeticBurst"
	folder.Parent = workspace
	local rng = Random.new()
	local pieces: { Piece } = {}
	local shells = if pattern == "fireworks" then math.max(1, style.Shells or 1) else 1
	local life = motion.BurstSeconds
	local function add(color: Color3, size: number, from: Vector3, velocity: Vector3, starts: number, fall: boolean)
		table.insert(pieces, {
			part = piece(folder, color, size),
			from = from,
			velocity = velocity,
			spin = rng:NextNumber(-8, 8),
			starts = starts,
			sway = rng:NextNumber(0, math.pi * 2),
			fall = fall,
		})
	end
	for shell = 1, shells do
		local starts = if pattern == "fireworks" then (shell - 1) * style.Gap else 0
		local center = position
		if pattern == "fireworks" then
			center = position + Vector3.new(rng:NextNumber(-2, 2), rng:NextNumber(-1, 1), rng:NextNumber(-2, 2))
			if not holding then
				-- The rocket: a bright piece climbing to where the shell bursts
				local rise = (style.Rise or 8)
				add(
					colors[1],
					0.3,
					center - Vector3.new(0, rise * 0.6, 0),
					Vector3.new(0, rise * 0.6 / style.Climb, 0),
					starts,
					false
				)
				pieces[#pieces].spin = 0
			end
			starts += style.Climb
		end
		local share = math.ceil(count / shells)
		for i = 1, share do
			local color = colors[(i - 1) % #colors + 1]
			if pattern == "fireworks" then
				local direction = rng:NextUnitVector()
				local speed = style.Speed * rng:NextNumber(0.85, 1)
				if holding then
					add(color, 0.22, center + direction * speed * 0.4, Vector3.zero, 0, false)
				else
					add(color, 0.22, center, direction * speed, starts, false)
				end
			elseif pattern == "fall" then
				local angle, reach = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber()) * style.Spread
				local from = center
					+ Vector3.new(math.cos(angle) * reach, rng:NextNumber(0, 2.5), math.sin(angle) * reach)
				local velocity = if holding
					then Vector3.zero
					else Vector3.new(0, -style.Fall * rng:NextNumber(0.7, 1), 0)
				add(color, style.Size or 0.25, from, velocity, if holding then 0 else rng:NextNumber(0, 0.6), true)
			else
				local velocity = Vector3.new(rng:NextNumber(-6, 6), rng:NextNumber(8, 16), rng:NextNumber(-6, 6))
				if holding then
					add(color, 0.25, position + velocity.Unit * 2, Vector3.zero, 0, false)
				else
					add(color, 0.25, position, velocity, 0, false)
				end
			end
		end
	end
	local started = os.clock()
	animate(folder, function(now: number): boolean
		local age = now - started
		if age > ends or not folder.Parent then
			folder:Destroy()
			return false
		end
		for _, each in pieces do
			local t = age - each.starts
			if t < 0 then
				continue
			end
			local fade = math.clamp((t - (life - 1)) / 1, 0, 1)
			if holding then
				-- Reduced motion: in place, fading in and out
				each.part.CFrame = CFrame.new(each.from)
				each.part.Transparency = math.max(fade, 1 - math.clamp(t / 0.3, 0, 1))
				continue
			end
			local at = each.from + each.velocity * t
			if each.fall then
				at += Vector3.new(
					math.sin(each.sway + t * 2) * (style.Sway or 0.5),
					0,
					math.cos(each.sway + t * 2) * (style.Sway or 0.5) * 0.5
				)
			else
				at += Vector3.new(0, -0.5 * workspace.Gravity * 0.15 * t * t, 0)
			end
			each.part.CFrame = CFrame.new(at) * CFrame.Angles(each.spin * t, each.spin * t * 0.5, 0)
			each.part.Transparency = fade
		end
		return true
	end)
end

-- The Trophy's golden halo turning over the winner's head for `seconds`; still with Reduced motion
local function halo(head: BasePart, style: { [string]: any }, seconds: number)
	if not EffectLevel.begin(seconds) then
		return
	end
	local lit = EffectLevel.caps().lights
	local folder = Instance.new("Folder")
	folder.Name = "CosmeticHalo"
	folder.Parent = workspace
	local pieces = {}
	for _ = 1, style.HaloPieces do
		local made = piece(folder, style.Halo, 0.28)
		made.Size = Vector3.new(0.28, 0.28, 0.28)
		-- Glowing only with light accents on (phones and low graphics levels get plain gold)
		made.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		table.insert(pieces, made)
	end
	local started = os.clock()
	animate(folder, function(now: number): boolean
		local age = now - started
		if age > seconds or not head.Parent or not folder.Parent then
			folder:Destroy()
			return false
		end
		local turn = if still() then 0 else age * motion.HaloSpin
		local fade = math.max(1 - math.clamp(age / 0.4, 0, 1), math.clamp((age - (seconds - 0.6)) / 0.6, 0, 1))
		for k, made in pieces do
			local angle = turn + k / #pieces * math.pi * 2
			local offset = Vector3.new(math.cos(angle) * style.HaloRadius, 1.6, math.sin(angle) * style.HaloRadius)
			made.CFrame = CFrame.new(head.Position + offset)
			made.Transparency = fade
		end
		return true
	end)
end

-- The Spotlight's warm light easing on over the winner and off again, if this screen has light accents
local function spotlight(head: BasePart, style: { [string]: any }, seconds: number)
	if not EffectLevel.caps().lights then
		return
	end
	local holder = Instance.new("Part")
	holder.Name = "CosmeticSpotlight"
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.CFrame = CFrame.lookAt(head.Position + Vector3.new(0, 10, 0), head.Position)
	local light = Instance.new("SpotLight")
	light.Color = style.Light
	light.Angle = style.Angle
	light.Range = 16
	light.Face = Enum.NormalId.Front
	light.Shadows = false
	light.Brightness = 0
	light.Parent = holder
	holder.Parent = workspace
	local started = os.clock()
	animate(holder, function(now: number): boolean
		local age = now - started
		if age > seconds or not holder.Parent then
			holder:Destroy()
			return false
		end
		-- Eased on over half a second, off over the last: one slow swell, never a flash
		local level = math.min(math.clamp(age / 0.5, 0, 1), math.clamp((seconds - age) / 0.8, 0, 1))
		light.Brightness = style.Brightness * level
		return true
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
	if not (head and head:IsA("BasePart")) then
		return
	end
	local style = (motion.Victories :: any)[id] or {}
	if look.Burst then
		local options = table.clone(style)
		-- Falling pieces start well above the head, so they come down past it
		local rise = look.Rise or (if style.Pattern == "fall" then 6 else 1.5)
		options.Rise = rise
		CosmeticLooks.burst(head.Position + Vector3.new(0, rise, 0), look.Burst, look.BurstCount, options)
	end
	if style.Halo then
		halo(head, style, look.Seconds)
	end
	if style.Light then
		spotlight(head, style, look.Seconds)
	end
end

-- Plays emote `id` on `character`
function CosmeticLooks.emote(character: Model, id: string)
	local look = (looks.Emotes :: any)[id]
	if look then
		CharacterPose.play(character, look.Pose, look.Seconds)
	end
end

-- A table destroyed (a tutorial or Training room going, a rebuild): its shooter and trail are forgotten, so neither
-- the Model nor a player who has left stays referenced, and a trail's wait loop ends
local forgetting: { [Model]: boolean } = {}
local function forgetOnDestroy(tableModel: Model)
	if forgetting[tableModel] then
		return
	end
	forgetting[tableModel] = true
	tableModel.Destroying:Connect(function()
		forgetting[tableModel] = nil
		shooters[tableModel] = nil
		clearTrail(tableModel)
		-- A tutorial room's table goes when the room does
		if playingAt == tableModel then
			playingAt = nil
			showEmoteButton()
		end
	end)
end

local function watchTable(tableModel: Model)
	forgetOnDestroy(tableModel)
	tableModel.ChildAdded:Connect(function(child: Instance)
		-- The shot controls build a cue per table when they start
		if child.Name == "Cue" and child:IsA("Model") then
			task.defer(paintTable, tableModel)
		elseif child.Name == "Balls" then
			task.defer(paintBalls)
		elseif child.Name == "Shadows" and child:IsA("Folder") then
			-- TableView's ball edges: the set's rings go inside them
			watchShadows(child)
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
	Remotes.TurnStarted.OnClientEvent:Connect(
		function(tableModel: Model?, shooter: Instance?, _: unknown, seats: { Instance }?)
			if tableModel then
				-- In a game here, or not any more, as Client/ActiveTable reads it
				local seated = seats ~= nil and table.find(seats, Players.LocalPlayer) ~= nil
				if seated or tableModel == playingAt then
					playingAt = if seated then tableModel else nil
					showEmoteButton()
				end
				forgetOnDestroy(tableModel)
				if shooter then
					shooters[tableModel] = shooter
				else
					shooters[tableModel] = nil
				end
				paintTable(tableModel)
			end
		end
	)
	-- A shot starting: the shooter's trail on the cue ball until the balls stop
	Remotes.ShotStarted.OnClientEvent:Connect(function(tableModel: Model?)
		if not tableModel then
			return
		end
		forgetOnDestroy(tableModel)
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
	-- Lights come and go with the effects level
	EffectLevel.changed:Connect(function()
		for _, tableModel in tables:GetChildren() do
			if tableModel:IsA("Model") then
				paintTable(tableModel)
			end
		end
		paintBalls()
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
