--!strict
-- Cosmetics as small 3D models for ViewportFrames: the inventory's preview and the box opening's reward use the same
-- ones. A cue is the game's cue template (or its plain cylinder) painted like Client/CosmeticLooks paints it in play; a
-- ball set three balls with its edges; a shot effect a ball with its streak; a victory a gold star with its burst; an
-- emote a little figure in its pose. Placeholders for the art pass (docs/VISUAL_HANDOFF.md). ViewportFrames don't
-- draw particles, trails, beams or lights, so streaks, sparks and glows here are plain parts.
--
-- The animated cosmetics (Theme.CosmeticMotion) move in `view`, as in play: a cue's colors flow, glow or glint along
-- its shaft, a trail's colors run and its sparks drift back, a ball set's glow breathes, a victory's burst plays. With
-- the Reduced motion camera they hold still at their first frame. `model` alone is the still first frame. The cue's
-- colors along its shaft come from `cueColor`, which CosmeticLooks shares, so the preview matches the game.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Theme = require(ReplicatedStorage.Shared.Theme)
local CosmeticMotion = require(ReplicatedStorage.Shared.CosmeticMotion)
local Cosmetics = require(ReplicatedStorage.Shared.Progress.Cosmetics)
local Settings = require(script.Parent.Settings)

local CosmeticPreview = {}

local looks = Theme.Cosmetics
local motion = Theme.CosmeticMotion
local colors = Theme.Kit.Colors

-- The cue template's shaft pieces, by name (Client/Cue); "Cue" is its plain cylinder
local SHAFT = { WoodColour = true, Cue = true }

local function part(model: Model, shape: Enum.PartType, size: Vector3, color: Color3, at: CFrame): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = at
	p.Parent = model
	return p
end

-- A cue's animated colour at `u` along its shaft (0 to 1), time `t`, with no pulse faster than `flashRate` a second
function CosmeticPreview.cueColor(look: { [string]: any }, t: number, u: number, flashRate: number): Color3
	local period = CosmeticMotion.safePeriod(look.Period or 1, flashRate)
	local color: Color3
	if look.Style == "flow" then
		local list = look.Colors :: { Color3 }
		local i, j, mix = CosmeticMotion.flow(#list, look.Bands or 1, period, t, u)
		color = list[i]:Lerp(list[j], mix)
		-- A band: the look only from From along the shaft (0 the tip, 1 the butt) to the butt, fading in over Soft
		local band = look.Band
		if band then
			local share = math.clamp((u - (band.From - band.Soft)) / math.max(band.Soft, 1e-6), 0, 1)
			color = (band.Base :: Color3):Lerp(color, share * share * (3 - 2 * share))
		end
		local glint = look.Glint
		if glint then
			local heat = CosmeticMotion.heat({
				style = "glint",
				period = CosmeticMotion.safePeriod(glint.Period, flashRate),
				width = glint.Width,
				sweep = glint.Sweep,
			}, t, u)
			color = color:Lerp(glint.Color, heat)
		end
	else
		local heat = CosmeticMotion.heat({
			style = look.Style,
			period = period,
			width = look.Width or 0.1,
			spots = look.Spots,
			sweep = look.Sweep,
			low = look.Low,
		}, t, u)
		color = (look.Base :: Color3):Lerp(look.Hot, heat)
	end
	return color
end

-- A piece's long axis in its own space, its half length and its thickness
function CosmeticPreview.longAxis(item: BasePart): (Vector3, number, number)
	local size = item.Size
	if size.X >= size.Y and size.X >= size.Z then
		return Vector3.xAxis, size.X / 2, math.min(size.Y, size.Z)
	elseif size.Y >= size.Z then
		return Vector3.yAxis, size.Y / 2, math.min(size.X, size.Z)
	end
	return Vector3.zAxis, size.Z / 2, math.min(size.X, size.Y)
end

export type Span = { part: BasePart, from: Vector3, to: Vector3, u0: number, u1: number, thickness: number }

-- Where each of a cue's shaft pieces runs along the whole shaft: its two ends (in its own space) and their shares of
-- the shaft's length, so a look flows across every piece as one
-- With `butt` (a grip piece), u runs from 0 at the tip to 1 at the butt whichever way the cue's parts lie
function CosmeticPreview.spans(pieces: { BasePart }, butt: BasePart?): { Span }
	local longest: BasePart? = nil
	for _, item in pieces do
		if not longest or item.Size.Magnitude > longest.Size.Magnitude then
			longest = item
		end
	end
	if not longest then
		return {}
	end
	local axisLocal = CosmeticPreview.longAxis(longest)
	local axis = longest.CFrame:VectorToWorldSpace(axisLocal)
	local list: { Span } = {}
	local low, high = math.huge, -math.huge
	for _, item in pieces do
		local along, half, thickness = CosmeticPreview.longAxis(item)
		local from, to = -along * half, along * half
		local a = item.CFrame:PointToWorldSpace(from):Dot(axis)
		local b = item.CFrame:PointToWorldSpace(to):Dot(axis)
		low, high = math.min(low, a, b), math.max(high, a, b)
		table.insert(list, { part = item, from = from, to = to, u0 = a, u1 = b, thickness = thickness })
	end
	local length = math.max(high - low, 1e-6)
	local flip = butt ~= nil and (butt.Position:Dot(axis) - low) / length < 0.5
	for _, span in list do
		span.u0, span.u1 = (span.u0 - low) / length, (span.u1 - low) / length
		if flip then
			span.u0, span.u1 = 1 - span.u0, 1 - span.u1
		end
	end
	return list
end

-- What a preview does each frame, given the time
type Step = (t: number) -> ()

local function cue(model: Model, look: { [string]: any }, moving: { [string]: any }?): Step?
	local template = ReplicatedStorage:FindFirstChild("CueTemplate")
	local shaft: { BasePart } = {}
	local grip: BasePart? = nil
	if template and template:IsA("Model") then
		local copy = template:Clone()
		local _, size = copy:GetBoundingBox()
		copy:ScaleTo(6 / math.max(size.X, size.Y, size.Z))
		copy:PivotTo(CFrame.Angles(0, 0, math.rad(-looks.Preview.CueTilt)) * CFrame.Angles(0, math.pi / 2, 0))
		for _, item in copy:GetDescendants() do
			if item:IsA("BasePart") then
				item.Anchored = true
				item.Transparency = 0
				item.Material = Enum.Material.SmoothPlastic
				local role = ({
					WoodColour = "Shaft",
					GripColour = "Grip",
					GripEndColour = "Grip",
					EndColour = "End",
				} :: { [string]: string })[item.Name]
				if role and look[role] then
					item.Color = look[role]
				end
				if role == "Grip" then
					grip = item
				end
				if SHAFT[item.Name] then
					table.insert(shaft, item)
				end
			end
		end
		for _, child in copy:GetChildren() do
			child.Parent = model
		end
	else
		local tilt = CFrame.Angles(0, 0, math.rad(-looks.Preview.CueTilt))
		local color: Color3 = look.Shaft or Theme.Colors.Cue
		local wood =
			part(model, Enum.PartType.Cylinder, Vector3.new(4, 0.22, 0.22), color, tilt * CFrame.new(-0.8, 0, 0))
		wood.Name = "WoodColour"
		table.insert(shaft, wood)
		grip = part(
			model,
			Enum.PartType.Cylinder,
			Vector3.new(1.8, 0.28, 0.28),
			look.Grip or color,
			tilt * CFrame.new(2, 0, 0)
		)
		part(model, Enum.PartType.Cylinder, Vector3.new(0.12, 0.2, 0.2), colors.Ink, tilt * CFrame.new(-2.86, 0, 0))
	end
	if not moving then
		return nil
	end
	-- The shaft in short pieces over the real one, each coloured for its place along it
	local pieces: { { part: Part, u: number } } = {}
	for _, span in CosmeticPreview.spans(shaft, if moving.Band then grip else nil) do
		local count = math.max(1, math.round(motion.PreviewSegments * math.abs(span.u1 - span.u0)))
		for k = 1, count do
			local s0, s1 = (k - 1) / count, k / count
			local from = span.from:Lerp(span.to, s0)
			local to = span.from:Lerp(span.to, s1)
			local middle = span.part.CFrame:PointToWorldSpace((from + to) / 2)
			local direction = span.part.CFrame:VectorToWorldSpace(to - from)
			local piece = part(
				model,
				Enum.PartType.Cylinder,
				Vector3.new(direction.Magnitude * 1.01, span.thickness * 1.06, span.thickness * 1.06),
				span.part.Color,
				CFrame.lookAt(middle, middle + direction) * CFrame.Angles(0, math.pi / 2, 0)
			)
			piece.Name = "Skin"
			table.insert(pieces, { part = piece, u = span.u0 + (span.u1 - span.u0) * (s0 + s1) / 2 })
		end
		span.part.Transparency = 1
	end
	return function(t: number)
		for _, piece in pieces do
			piece.part.Color = CosmeticPreview.cueColor(moving, t, piece.u, 3)
		end
	end
end

local function ball(model: Model, id: number, edge: Color3, scale: number, at: Vector3, ring: Color3?)
	-- The edge: a slightly bigger dark shell behind the ball, so it reads like the ink edge in play. It sits far enough
	-- back that its front stays 0.2 behind the ball's: at 0.08 back it poked out in front and the balls read as black
	-- (2026-12-27)
	local shell = 1.12 + 0.05 * scale
	part(
		model,
		Enum.PartType.Ball,
		Vector3.one * shell,
		edge,
		CFrame.new(at + Vector3.new(0, 0, 0.5 - shell / 2 - 0.2))
	)
	-- The set's ring: a shell between the ball and its ink edge, in front of the ink (U37)
	if ring then
		local size = 1 + (shell - 1) * 0.5
		part(
			model,
			Enum.PartType.Ball,
			Vector3.one * size,
			ring,
			CFrame.new(at + Vector3.new(0, 0, 0.5 - size / 2 - 0.1))
		)
	end
	part(model, Enum.PartType.Ball, Vector3.one, Theme.BallColors[id], CFrame.new(at))
	part(model, Enum.PartType.Ball, Vector3.one * 0.42, colors.Cream, CFrame.new(at + Vector3.new(0, 0, 0.36)))
end

local function balls(model: Model, look: { [string]: any }): Step?
	local edge: Color3 = Theme.Colors.BallInk
	local scale = look.EdgeScale or 1
	-- Three balls of different colours (U36: the 1 and the 9 are both yellow, so they read as one ball twice)
	ball(model, 1, edge, scale, Vector3.new(-1.2, 0, 0), look.Ring)
	ball(model, 8, edge, scale, Vector3.new(0, 0.2, 0), look.Ring)
	ball(model, 3, edge, scale, Vector3.new(1.2, 0, 0), look.Ring)
	if not look.CueGlow then
		return nil
	end
	local glow = part(model, Enum.PartType.Ball, Vector3.one * 1.25, look.CueGlow, CFrame.new(0, -1.3, -0.1))
	glow.Transparency = 0.5
	part(model, Enum.PartType.Ball, Vector3.one, colors.Cream, CFrame.new(0, -1.3, 0))
	local pulse = motion.BallGlowPulse
	return function(t: number)
		-- Brighter is less see-through: the glow breathes between its low and high
		local strength = CosmeticMotion.pulse(t, pulse.Period, pulse.Low, pulse.High)
		glow.Transparency = math.clamp(1 - 0.5 * strength, 0.2, 0.9)
	end
end

local function effect(model: Model, look: { [string]: any }, extra: { [string]: any }?): Step?
	part(model, Enum.PartType.Ball, Vector3.one, colors.Cream, CFrame.new(1.6, 0, 0))
	local list: { Color3 } = look.Colors or {}
	local streak: { Part } = {}
	for i, color in list do
		local width = 0.6 * (1 - (i - 1) / math.max(#list, 1) * 0.5)
		local piece = part(
			model,
			Enum.PartType.Block,
			Vector3.new(3.2 / #list, width, 0.1),
			color,
			CFrame.new(1.6 - 0.5 - (i - 0.5) * 3.2 / #list, 0, 0)
		)
		piece.Transparency = (i - 1) / math.max(#list, 1) * 0.6
		table.insert(streak, piece)
	end
	if not extra or #list == 0 then
		return nil
	end
	local sparks: { { part: Part, offset: number, lane: number } } = {}
	local particles = extra.Particles
	if particles then
		-- A streak is a thin dash along its flight, a speck a small round dot (Theme: Particles.Shape)
		local shape = particles.Shape
		for k = 1, motion.PreviewSparks do
			local spark = part(
				model,
				if shape == "speck" then Enum.PartType.Ball else Enum.PartType.Block,
				if shape == "streak"
					then Vector3.new(0.42, 0.07, 0.05)
					elseif shape == "speck" then Vector3.new(0.14, 0.14, 0.14)
					else Vector3.new(0.16, 0.16, 0.05),
				particles.Colors[(k - 1) % #particles.Colors + 1],
				CFrame.new(1.1, 0, 0.1)
			)
			table.insert(
				sparks,
				{ part = spark, offset = k / motion.PreviewSparks, lane = CosmeticMotion.jitter(k, 1, 3) }
			)
		end
	end
	local base: { CFrame } = {}
	for i, piece in streak do
		base[i] = piece.CFrame
	end
	return function(t: number)
		if extra.Flow then
			for i, piece in streak do
				local a, b, mix = CosmeticMotion.flow(#list, extra.Flow.Bands, extra.Flow.Period, t, (i - 0.5) / #list)
				piece.Color = list[a]:Lerp(list[b], mix)
			end
		end
		if extra.Jitter then
			for i, piece in streak do
				local wobble = CosmeticMotion.jitter(t, extra.JitterRate, i) * extra.Jitter * 0.5
				piece.CFrame = base[i] + Vector3.new(0, wobble, 0)
			end
		end
		-- Sparks drift back from the ball and fade, one after another: streaks fly fast and straight, tilted along
		-- their flight; specks drift slowly, bobbing, and never spin
		for _, spark in sparks do
			local shape = particles.Shape
			local speed = if shape == "streak" then 2.5 elseif shape == "speck" then 0.5 else 1
			local age = (t * speed / (particles.Lifetime * 4) + spark.offset) % 1
			if shape == "streak" then
				local rise = spark.lane * 0.5 * age
				spark.part.CFrame = CFrame.new(1.1 - age * 3.2, rise, 0.1) * CFrame.Angles(0, 0, -spark.lane * 0.35)
			elseif shape == "speck" then
				local bob = math.sin((t + spark.offset * 3) * 2) * 0.12
				spark.part.CFrame = CFrame.new(1.1 - age * 2.6, spark.lane * 0.3 * age + bob, 0.1)
			else
				spark.part.CFrame = CFrame.new(1.1 - age * 3, spark.lane * 0.35 * age, 0.1)
					* CFrame.Angles(0, 0, age * 6)
			end
			spark.part.Transparency = age
		end
	end
end

local function star(model: Model, look: { [string]: any }, extra: { [string]: any }?): Step?
	for i = 0, 4 do
		local angle = i * math.pi * 2 / 5
		part(
			model,
			Enum.PartType.Block,
			Vector3.new(0.5, 1.6, 0.3),
			colors.Gold,
			CFrame.Angles(0, 0, angle) * CFrame.new(0, 0.7, 0)
		)
	end
	local bits: { Part } = {}
	for i, color in (look.Burst or {}) :: { Color3 } do
		local angle = i * 2.1
		local bit = part(
			model,
			Enum.PartType.Block,
			Vector3.new(0.3, 0.3, 0.05),
			color,
			CFrame.new(math.cos(angle) * 2, math.sin(angle) * 2, 0)
		)
		table.insert(bits, bit)
	end
	local burst = look.Burst :: { Color3 }?
	if not extra or not burst or #burst == 0 then
		return nil
	end
	-- More pieces for the preview's burst, in the victory's colors
	for k = 1, 9 do
		table.insert(
			bits,
			part(model, Enum.PartType.Block, Vector3.new(0.22, 0.22, 0.05), burst[(k - 1) % #burst + 1], CFrame.new())
		)
	end
	local halo: { Part } = {}
	if extra.Halo then
		for _ = 1, extra.HaloPieces do
			table.insert(halo, part(model, Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), extra.Halo, CFrame.new()))
		end
	end
	local pattern = extra.Pattern
	return function(t: number)
		local n = #bits
		for k, bit in bits do
			local seed = k / n
			local x, y, fade
			if pattern == "fall" then
				local age = (t / 2.5 + seed) % 1
				x = (seed * 2 - 1) * 2.2 + math.sin(t * 2 + k) * 0.2
				y = 2.4 - age * 4.8
				fade = age
			elseif pattern == "fireworks" then
				local age = (t / 1.6 + math.floor(seed * 3) / 3) % 1
				local angle = seed * math.pi * 2 * 3
				local radius = 0.4 + age * 2
				x, y = math.cos(angle) * radius, 0.8 + math.sin(angle) * radius
				fade = age
			else
				local age = (t / 1.8 + seed) % 1
				local angle = seed * math.pi * 2
				x = math.cos(angle) * (0.6 + age * 1.8)
				y = math.sin(angle) * (0.6 + age * 1.8) + age * 0.6
				fade = age
			end
			bit.CFrame = CFrame.new(x, y, 0.2) * CFrame.Angles(0, 0, t * 2 + k)
			bit.Transparency = fade * 0.9
		end
		for k, piece in halo do
			local angle = t * motion.HaloSpin + k / #halo * math.pi * 2
			piece.CFrame = CFrame.new(math.cos(angle) * 1.8, 2.1 + math.sin(angle) * 0.35, math.sin(angle) * 0.6)
		end
	end
end

local function figure(model: Model, look: { [string]: any })
	local pose = look.Pose or "wave"
	part(model, Enum.PartType.Block, Vector3.new(1.2, 1.2, 1.2), colors.Cream, CFrame.new(0, 1.9, 0))
	part(model, Enum.PartType.Block, Vector3.new(1.6, 1.8, 0.8), Theme.Kit.Colors.Mint, CFrame.new(0, 0.4, 0))
	local right = if pose == "clap" or pose == "think" then 120 elseif pose == "spin" then 90 else 160
	local left = if pose == "clap" then -120 elseif pose == "spin" then -90 else -10
	part(
		model,
		Enum.PartType.Block,
		Vector3.new(0.5, 1.6, 0.5),
		colors.Cream,
		CFrame.new(1.1, 1.1, 0) * CFrame.Angles(0, 0, math.rad(right)) * CFrame.new(0, -0.7, 0)
	)
	part(
		model,
		Enum.PartType.Block,
		Vector3.new(0.5, 1.6, 0.5),
		colors.Cream,
		CFrame.new(-1.1, 1.1, 0) * CFrame.Angles(0, 0, math.rad(left)) * CFrame.new(0, -0.7, 0)
	)
	part(model, Enum.PartType.Block, Vector3.new(0.6, 1.4, 0.6), colors.Ink, CFrame.new(0.4, -1.2, 0))
	part(model, Enum.PartType.Block, Vector3.new(0.6, 1.4, 0.6), colors.Ink, CFrame.new(-0.4, -1.2, 0))
end

-- Cosmetic `id` as a model centred on the origin, about 4 studs across, and what animates it each frame (nil for a
-- still one). `animated` false builds only the still look.
local function build(id: string, animated: boolean): (Model, Step?)
	local model = Instance.new("Model")
	model.Name = "Preview"
	local cosmetic = Cosmetics.get(id)
	local step: Step? = nil
	if cosmetic then
		local kind = cosmetic.kind
		if kind == "cue" then
			local moving = if animated then (motion.Cues :: any)[cosmetic.look] else nil
			step = cue(model, (looks.Cues :: any)[cosmetic.look] or {}, moving)
		elseif kind == "balls" then
			step = balls(model, (looks.Balls :: any)[cosmetic.look] or {})
		elseif kind == "effect" then
			local extra = if animated then (motion.Trails :: any)[cosmetic.look] else nil
			step = effect(model, (looks.Effects :: any)[cosmetic.look] or {}, extra)
		elseif kind == "victory" then
			local extra = if animated then (motion.Victories :: any)[cosmetic.look] or {} else nil
			step = star(model, (looks.Victory :: any)[cosmetic.look] or {}, extra)
		else
			figure(model, (looks.Emotes :: any)[cosmetic.look] or {})
		end
	end
	if step then
		step(0)
	end
	return model, if animated then step else nil
end

-- Cosmetic `id` as a model centred on the origin, about 4 studs across: its still first frame
function CosmeticPreview.model(id: string): Model
	return (build(id, false))
end

-- A ViewportFrame showing cosmetic `id`, turning slowly and playing its animation; dragging across it turns it by
-- hand. Returns the frame and a function that stops it.
function CosmeticPreview.view(id: string, parent: Instance, size: UDim2): (ViewportFrame, () -> ())
	local view = Instance.new("ViewportFrame")
	view.Name = "PreviewView"
	view.Size = size
	view.BackgroundColor3 = colors.Dark
	view.BorderSizePixel = 0
	view.Ambient = looks.Opening.Ambient
	view.LightColor = looks.Opening.Light
	view.LightDirection = looks.Opening.LightDirection
	view.Parent = parent
	local camera = Instance.new("Camera")
	camera.FieldOfView = looks.Preview.FieldOfView
	camera.Parent = view
	view.CurrentCamera = camera
	local model, animate = build(id, true)
	model.Parent = view
	-- A ball set faces the camera and never turns: each ball's ink edge is a shell behind it, as the edge always faces
	-- the camera in play, so turning round would show the shells from the side
	local cosmetic = Cosmetics.get(id)
	local turns = not (cosmetic and cosmetic.kind == "balls")
	-- A shot effect sways instead of going round: its streak is a flat strip, which vanished edge-on (2026-12-27). So
	-- does a cue (U29): turning round, its diagonal turned edge-on and read as an upright stick
	local sways = cosmetic ~= nil and (cosmetic.kind == "effect" or cosmetic.kind == "cue")
	-- A cue centred on its own bounds, so a template whose pivot sits at one end still fills the middle of the square.
	-- Only a cue: its animation only recolours, while other kinds' steps move pieces to places set at build
	if cosmetic and cosmetic.kind == "cue" then
		local middle = model:GetBoundingBox()
		model:PivotTo(model:GetPivot() - middle.Position)
	end
	-- Framed for its kind, so a thin cue or a small streak fills the square (U27)
	local distance: number = if cosmetic
		then (looks.Preview.Distance :: any)[cosmetic.kind] or looks.Preview.DefaultDistance
		else looks.Preview.DefaultDistance
	local clock = 0
	local played = 0
	local angle = 0
	local dragging: Vector2? = nil
	-- The finger turning it, if it's a finger: any other is ignored
	local finger: InputObject? = nil
	local function place()
		camera.CFrame = CFrame.Angles(0, angle, 0)
			* CFrame.new(0, 0.6 * distance / 9, distance)
			* CFrame.Angles(math.rad(-4), 0, 0)
	end
	place()
	local connections = {
		RunService.RenderStepped:Connect(function(dt: number)
			-- The look's own animation, still with the Reduced motion camera
			if animate and Settings.get().shotCamera ~= "reduced" then
				played += dt
				animate(played)
			end
			if not turns then
				return
			end
			if sways then
				clock += dt
				angle = math.sin(clock * 0.8) * looks.Preview.Sway
			elseif not dragging then
				angle += dt * 0.6
			end
			place()
		end),
		view.InputBegan:Connect(function(input: InputObject)
			local touch = input.UserInputType == Enum.UserInputType.Touch
			if input.UserInputType == Enum.UserInputType.MouseButton1 or (touch and not dragging) then
				finger = if touch then input else nil
				dragging = Vector2.new(input.Position.X, input.Position.Y)
			end
		end),
		view.InputChanged:Connect(function(input: InputObject)
			local moves = if finger then input == finger else input.UserInputType == Enum.UserInputType.MouseMovement
			if turns and not sways and dragging and moves then
				local at = Vector2.new(input.Position.X, input.Position.Y)
				angle -= (at.X - dragging.X) * 0.01
				dragging = at
			end
		end),
		view.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input == finger then
				dragging, finger = nil, nil
			end
		end),
	}
	local function stop()
		for _, connection in connections do
			connection:Disconnect()
		end
	end
	view.Destroying:Connect(stop)
	return view, stop
end

return CosmeticPreview
