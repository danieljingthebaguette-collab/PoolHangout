--!strict
-- The Red v Blue coin flip before a game's break (GAME_SPEC: Starting a game). The server has already picked the
-- winning side and sends when it started and how long it lasts (Remotes.CoinFlip); this only shows it, landing on
-- that side, and is over by then, when the first turn starts. Side A plays Red and side B Blue.
--
-- One stage over a dim: a 3D coin built from parts in its own ViewportFrame (never the world or the camera), with a
-- dark brass side, an ink ring and a brass ring round each face, a red face and a blue face, each with an 8-ball
-- emblem. Each side's card stands level with it,
-- "RED" or "BLUE" on its header, each player's headshot and name, and a "YOU" tab on this player's. The coin flips end
-- over end and lands on the winner's face with a small bounce; the winner's card glows in its colour, the other's
-- header turns dark; then a result card under the coin reads "RED BREAKS" or "BLUE BREAKS" over "You break!" or
-- "Name breaks". Every frame is worked out from the server's time since it started, so a late message skips ahead and
-- it always ends on time. Reduced motion swaps the flip for a neutral cream coin that the winner's face fades in over.
-- Values in Theme.Coin.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)
local UiScale = require(script.Parent.UiScale)

local CoinFlip = {}

export type Show = {
	-- The side that won the toss and breaks
	winner: string,
	-- Each side's names, A (Red) and B (Blue), in seat order
	red: { string },
	blue: { string },
	-- Each side's UserIds in the same order, 0 for a bot like Coach; missing means no headshots
	redIds: { number }?,
	blueIds: { number }?,
	-- This player's side if they're playing, so it can say "You"
	mine: string?,
	-- Server time it started (workspace:GetServerTimeNow()) and how long it lasts
	startsAt: number,
	seconds: number,
	-- The "Reduced motion" shot camera setting: a calmer reveal with the same result and timing
	reduced: boolean,
}

-- One property of one piece, and its value when fully shown, so a group fades by scaling every piece's transparency
type Fade = { item: Instance, property: string, base: number }

type Row = { frame: Frame, avatar: ImageLabel, name: TextLabel, silhouette: { Frame } }

-- One ring of the winner's glow: its four sides, as see-through as `base` at full strength
type Band = { sides: { Frame }, base: number }

type SideCard = {
	group: { Fade },
	pop: UIScale,
	header: Frame,
	bands: { Band },
	you: TextLabel,
	rows: { Row },
}

-- Each coin part and where it sits on the coin
type CoinParts = { { part: BasePart, offset: CFrame } }

type Parts = {
	screen: ScreenGui,
	stage: Frame,
	scale: UIScale,
	dim: Frame,
	view: ViewportFrame,
	viewPop: UIScale,
	coin: CoinParts,
	-- Reduced motion's neutral coin, under the real one until the winner's face has faded in over it
	neutral: ViewportFrame,
	neutralPop: UIScale,
	neutralCoin: CoinParts,
	sides: { [string]: SideCard },
	result: Frame,
	resultPop: UIScale,
	resultGroup: { Fade },
	resultStrip: Frame,
	resultTitle: TextLabel,
	resultLine: TextLabel,
}

local parts: Parts? = nil
local stepping: RBXScriptConnection? = nil
local playing = false
-- Counts plays, so a headshot that arrives after its flip is over is dropped
local run = 0

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function easeInOutCubic(p: number): number
	return if p < 0.5 then 4 * p * p * p else 1 - (-2 * p + 2) ^ 3 / 2
end

local function easeOutBack(p: number): number
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (p - 1) ^ 3 + c1 * (p - 1) ^ 2
end

-- The coin's size on screen, in design pixels, from the viewport's height and its camera
local function coinPixels(): number
	local look = Theme.Coin
	return look.Diameter * look.ViewHeight / (2 * look.CameraDistance * math.tan(math.rad(look.CameraFov / 2)))
end

local function remember(group: { Fade }, item: Instance, property: string)
	table.insert(group, { item = item, property = property, base = (item :: any)[property] })
end

-- Shows a group at `alpha` (0 hidden, 1 as built)
local function fade(group: { Fade }, alpha: number)
	for _, each in group do
		(each.item :: any)[each.property] = 1 - (1 - each.base) * alpha
	end
end

local function textLabel(parent: Instance, text: string, size: number, color: Color3, font: Font?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = font or Theme.Font
	label.TextSize = size
	label.TextColor3 = color
	label.Text = text
	label.ZIndex = 3
	label.Parent = parent
	return label
end

-- The kit's card from docs/STYLE.md: cream, square corners, thin tan corner brackets and a faint tan dot grid
local function kitCard(parent: Instance, pixels: Vector2, group: { Fade }): Frame
	local kit = Theme.Kit
	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = kit.Colors.Cream
	card.BorderSizePixel = 0
	card.ClipsDescendants = true
	card.ZIndex = 1
	card.Parent = parent
	remember(group, card, "BackgroundTransparency")
	local dots = Instance.new("TextLabel")
	dots.Name = "Dots"
	dots.Size = UDim2.fromScale(1, 1)
	dots.BackgroundTransparency = 1
	dots.Font = Enum.Font.RobotoMono
	dots.TextSize = kit.Dots.Spacing * 2
	dots.TextColor3 = kit.Colors.Tan
	dots.TextTransparency = kit.Dots.Transparency
	dots.TextWrapped = true
	dots.TextXAlignment = Enum.TextXAlignment.Left
	dots.TextYAlignment = Enum.TextYAlignment.Top
	dots.Text = string.rep(". ", math.ceil(pixels.X * pixels.Y / 40))
	dots.ZIndex = 1
	dots.Parent = card
	remember(group, dots, "TextTransparency")
	local b = kit.Bracket
	for _, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		for _, arm in { Vector2.new(b.Arm, b.Line), Vector2.new(b.Line, b.Arm) } do
			local line = Instance.new("Frame")
			line.Name = "Bracket"
			line.AnchorPoint = corner
			line.Position = UDim2.new(corner.X, b.Inset * (1 - 2 * corner.X), corner.Y, b.Inset * (1 - 2 * corner.Y))
			line.Size = UDim2.fromOffset(arm.X, arm.Y)
			line.BackgroundColor3 = kit.Colors.Tan
			line.BorderSizePixel = 0
			line.ZIndex = 2
			line.Parent = card
			remember(group, line, "BackgroundTransparency")
		end
	end
	return card
end

local function sideColor(side: string): Color3
	return if side == "A" then Theme.Kit.Colors.Red else Theme.Kit.Colors.Blue
end

-- One side's card, level with the coin on its side: a header in its colour reading "RED" or "BLUE", a "YOU" tab on
-- this player's, a row per player with their headshot and name, and the glow layers behind it
local function sideCard(stage: Frame, side: string, coinCenter: Vector2): SideCard
	local look = Theme.Coin
	local group: { Fade } = {}
	local color = sideColor(side)
	local holder = Instance.new("Frame")
	holder.Name = if side == "A" then "RedCard" else "BlueCard"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	local offsetX = coinPixels() / 2 + look.CardGap + look.CardWidth / 2
	holder.Position = UDim2.fromOffset(coinCenter.X + (if side == "A" then -offsetX else offsetX), coinCenter.Y)
	holder.Size = UDim2.fromOffset(look.CardWidth, look.CardHeight)
	holder.BackgroundTransparency = 1
	holder.Parent = stage
	local pop = Instance.new("UIScale")
	pop.Parent = holder

	-- The glow: rings of the side colour round the card, each made of four frames (not strokes, so they scale with
	-- the stage like everything else), placed each frame by placeBands
	local bands: { Band } = {}
	for _, each in look.GlowBands do
		local sides: { Frame } = {}
		for _ = 1, 4 do
			local edge = Instance.new("Frame")
			edge.Name = "Glow"
			edge.BackgroundColor3 = color
			edge.BackgroundTransparency = 1
			edge.BorderSizePixel = 0
			edge.ZIndex = 0
			edge.Parent = holder
			table.insert(sides, edge)
		end
		table.insert(bands, { sides = sides, base = each.Transparency })
	end

	local card = kitCard(holder, Vector2.new(look.CardWidth, look.CardHeight), group)

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, look.CardHeader)
	header.BackgroundColor3 = color
	header.BorderSizePixel = 0
	header.ZIndex = 3
	header.Parent = card
	remember(group, header, "BackgroundTransparency")
	local tag = textLabel(header, if side == "A" then "RED" else "BLUE", look.CardTagTextSize, look.HeaderText)
	tag.Position = UDim2.fromOffset(look.CardPadding, 0)
	tag.Size = UDim2.new(1, -2 * look.CardPadding, 1, 0)
	tag.TextXAlignment = Enum.TextXAlignment.Left
	tag.ZIndex = 4
	remember(group, tag, "TextTransparency")

	-- On the holder, not the clipped card, so it can stand half over the card's top edge like a key tab
	local you = textLabel(holder, "YOU", look.YouTextSize, Theme.Kit.Colors.Ink)
	you.AnchorPoint = Vector2.new(1, 0.5)
	you.Position = UDim2.new(1, -look.YouInset, 0, 0)
	you.Size = UDim2.fromOffset(look.YouWidth, look.YouHeight)
	you.BackgroundTransparency = 0
	you.BackgroundColor3 = look.YouColor
	you.BorderSizePixel = 0
	you.ZIndex = 5
	local youEdge = Instance.new("UIStroke")
	youEdge.Color = Theme.Kit.Colors.Ink
	youEdge.Thickness = look.YouBorder
	youEdge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	youEdge.Parent = you
	remember(group, you, "TextTransparency")
	remember(group, you, "BackgroundTransparency")
	remember(group, youEdge, "Transparency")

	local rows: { Row } = {}
	for _ = 1, 2 do
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		frame.ZIndex = 3
		frame.Parent = card
		local avatar = Instance.new("ImageLabel")
		avatar.AnchorPoint = Vector2.new(0, 0.5)
		avatar.Position = UDim2.fromScale(0, 0.5)
		avatar.BackgroundColor3 = look.AvatarTan
		avatar.BorderSizePixel = 0
		avatar.Image = ""
		avatar.ClipsDescendants = true
		avatar.ZIndex = 3
		avatar.Parent = frame
		remember(group, avatar, "BackgroundTransparency")
		remember(group, avatar, "ImageTransparency")
		-- A head and shoulders in ink, for Coach and while a headshot loads; the shoulders run off the bottom
		local head = Instance.new("Frame")
		head.AnchorPoint = Vector2.new(0.5, 0.5)
		head.Position = UDim2.fromScale(0.5, look.SilhouetteHeadY)
		head.Size = UDim2.fromScale(look.SilhouetteHead, look.SilhouetteHead)
		local body = Instance.new("Frame")
		body.AnchorPoint = Vector2.new(0.5, 0)
		body.Position = UDim2.fromScale(0.5, look.SilhouetteBodyTop)
		body.Size = UDim2.fromScale(look.SilhouetteBody, look.SilhouetteBody)
		for _, shape in { head, body } do
			shape.BackgroundColor3 = look.AvatarInk
			shape.BorderSizePixel = 0
			shape.ZIndex = 3
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0.5, 0)
			round.Parent = shape
			shape.Parent = avatar
			remember(group, shape, "BackgroundTransparency")
		end
		local name = textLabel(frame, "", look.NameTextSize, Theme.Kit.Colors.Ink)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextTruncate = Enum.TextTruncate.AtEnd
		remember(group, name, "TextTransparency")
		table.insert(rows, { frame = frame, avatar = avatar, name = name, silhouette = { head, body } })
	end
	return {
		group = group,
		pop = pop,
		header = header,
		bands = bands,
		you = you,
		rows = rows,
	}
end

-- The coin's parts, each a flat cylinder lying along the coin's Z axis, with face A toward +Z: red and blue for the
-- real coin, cream on both for Reduced motion's neutral one
local function buildCoin(view: ViewportFrame, faceA: Color3, faceB: Color3): CoinParts
	local look = Theme.Coin
	local list: CoinParts = {}
	-- A part's cylinder runs along its X axis; this lays it along the coin's Z
	local alongZ = CFrame.Angles(0, math.pi / 2, 0)
	local function disc(name: string, diameter: number, thickness: number, color: Color3, at: Vector3)
		local part = Instance.new("Part")
		part.Name = name
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(thickness, diameter, diameter)
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CastShadow = false
		part.Parent = view
		table.insert(list, { part = part :: BasePart, offset = CFrame.new(at) * alongZ })
	end
	-- The side in dark brass, so a tilted coin reads as metal; each face then has an ink ring at its edge, a brass
	-- ring inside it, and the face
	disc("Side", look.Diameter, look.Thickness, look.Side, Vector3.zero)
	local faces: { { name: string, sign: number, color: Color3 } } = {
		{ name = "A", sign = 1, color = faceA },
		{ name = "B", sign = -1, color = faceB },
	}
	for _, face in faces do
		local name, sign, color = face.name, face.sign, face.color
		local layer = 0
		local function flat(part: string, diameter: number, layerColor: Color3, y: number?)
			local z = look.Thickness / 2 + look.LayerThickness / 2 + layer * look.Layer
			-- Upside down on the blue face, so its 8 stands upright once the coin has turned over
			disc(name .. part, diameter, look.LayerThickness, layerColor, Vector3.new(0, (y or 0) * sign, z * sign))
			layer += 1
		end
		flat("InkRing", look.Diameter, look.Ink)
		flat("BrassRing", look.Diameter - 2 * look.InkRing, look.Rim)
		flat("Face", look.Diameter - 2 * (look.InkRing + look.BrassRing), color)
		flat("Ball", look.BallDiameter, look.Ink)
		flat("Circle", look.CircleDiameter, look.EmblemCream)
		flat("LoopLower", look.LoopLower.Diameter, look.Ink, look.LoopLower.Y)
		layer -= 1
		flat("LoopUpper", look.LoopUpper.Diameter, look.Ink, look.LoopUpper.Y)
		flat("HoleLower", look.LoopLower.Hole, look.EmblemCream, look.LoopLower.Y)
		layer -= 1
		flat("HoleUpper", look.LoopUpper.Hole, look.EmblemCream, look.LoopUpper.Y)
	end
	return list
end

-- Builds it hidden, once
function CoinFlip.build(playerGui: Instance)
	local look = Theme.Coin
	local screen = Instance.new("ScreenGui")
	screen.Name = "CoinFlip"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- Over the HUD, the item name and the test panel; under the Leave question and the end screen, so Leave still works
	screen.DisplayOrder = 3
	screen.Enabled = false

	local dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = look.Dim
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.Parent = screen

	-- The stage holds the coin, the cards and the result, laid out round the coin's resting centre, which is its
	-- anchor: that point sits at CenterY on screen, and the stage scales round it
	local coin = coinPixels()
	local glowSpread = 0
	for _, band in look.GlowBands do
		glowSpread += band.Width * (1 + look.GlowSwell)
	end
	local width = 2 * (coin / 2 + look.CardGap + look.CardWidth + glowSpread)
	local above = math.max(
		look.ViewHeight / 2 + look.CameraLookY * coin / look.Diameter,
		look.CardHeight / 2 + glowSpread + look.YouHeight / 2
	)
	local below = coin / 2 + look.ResultGap + look.ResultHeight
	local center = Vector2.new(width / 2, above)
	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.AnchorPoint = Vector2.new(0.5, above / (above + below))
	stage.Position = UDim2.fromScale(0.5, look.CenterY)
	stage.Size = UDim2.fromOffset(width, above + below)
	stage.BackgroundTransparency = 1
	stage.Parent = screen
	local scale = Instance.new("UIScale")
	scale.Parent = stage

	-- The camera looks CameraLookY studs above the coin's resting centre, so the viewport's centre is that far up
	local pixelsPerStud = coin / look.Diameter
	local function coinView(name: string, z: number): (ViewportFrame, UIScale)
		local view = Instance.new("ViewportFrame")
		view.Name = name
		view.AnchorPoint = Vector2.new(0.5, 0.5)
		view.Position = UDim2.fromOffset(center.X, center.Y - look.CameraLookY * pixelsPerStud)
		view.Size = UDim2.fromOffset(look.ViewWidth, look.ViewHeight)
		view.BackgroundTransparency = 1
		view.Ambient = look.Ambient
		view.LightColor = look.LightColor
		view.LightDirection = look.LightDirection
		view.ZIndex = z
		view.Parent = stage
		local pop = Instance.new("UIScale")
		pop.Parent = view
		local camera = Instance.new("Camera")
		camera.FieldOfView = look.CameraFov
		camera.CFrame =
			CFrame.lookAt(Vector3.new(0, look.CameraLookY, look.CameraDistance), Vector3.new(0, look.CameraLookY, 0))
		camera.Parent = view
		view.CurrentCamera = camera
		return view, pop
	end
	-- The neutral coin sits under the real one, the same size and place, so the real one can fade in over it
	local neutral, neutralPop = coinView("NeutralCoin", 1)
	local view, viewPop = coinView("Coin", 2)

	-- The result card, just under the coin, with its mint tag half over its top edge
	local resultGroup: { Fade } = {}
	local result = Instance.new("Frame")
	result.Name = "Result"
	result.AnchorPoint = Vector2.new(0.5, 0)
	result.Position = UDim2.fromOffset(center.X, center.Y + coin / 2 + look.ResultGap)
	result.Size = UDim2.fromOffset(look.ResultWidth, look.ResultHeight)
	result.BackgroundTransparency = 1
	result.ZIndex = 3
	result.Parent = stage
	local resultPop = Instance.new("UIScale")
	resultPop.Parent = result
	local resultCard = kitCard(result, Vector2.new(look.ResultWidth, look.ResultHeight), resultGroup)
	local strip = Instance.new("Frame")
	strip.Size = UDim2.new(1, 0, 0, look.ResultStrip)
	strip.BorderSizePixel = 0
	strip.ZIndex = 3
	strip.Parent = resultCard
	remember(resultGroup, strip, "BackgroundTransparency")
	local textTop = look.ResultStrip
		+ (look.ResultHeight - look.ResultStrip - look.ResultTextSize - look.ResultLineTextSize) / 2
	local title = textLabel(resultCard, "", look.ResultTextSize, Theme.Kit.Colors.Ink)
	title.Position = UDim2.fromOffset(0, textTop)
	title.Size = UDim2.new(1, 0, 0, look.ResultTextSize)
	remember(resultGroup, title, "TextTransparency")
	local line = textLabel(resultCard, "", look.ResultLineTextSize, Theme.Kit.Colors.Red, Theme.Kit.LineFont)
	line.Size = UDim2.new(1, -2 * look.TagInset, 0, look.ResultLineTextSize)
	line.Position = UDim2.fromOffset(look.TagInset, textTop + look.ResultTextSize)
	line.TextTruncate = Enum.TextTruncate.AtEnd
	remember(resultGroup, line, "TextTransparency")
	local tag = textLabel(result, look.TagText, look.TagTextSize, look.TagTextColor)
	tag.AutomaticSize = Enum.AutomaticSize.X
	tag.AnchorPoint = Vector2.new(0, 0.5)
	tag.Position = UDim2.fromOffset(look.TagInset, 0)
	tag.Size = UDim2.fromOffset(0, look.TagHeight)
	tag.BackgroundTransparency = 0
	tag.BackgroundColor3 = look.TagColor
	tag.BorderSizePixel = 0
	tag.ZIndex = 4
	local tagPad = Instance.new("UIPadding")
	tagPad.PaddingLeft = UDim.new(0, look.TagPadding)
	tagPad.PaddingRight = UDim.new(0, look.TagPadding)
	tagPad.Parent = tag
	local tagEdge = Instance.new("UIStroke")
	tagEdge.Color = look.TagBorder
	tagEdge.Thickness = look.TagBorderThickness
	tagEdge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	tagEdge.Parent = tag
	remember(resultGroup, tag, "TextTransparency")
	remember(resultGroup, tag, "BackgroundTransparency")
	remember(resultGroup, tagEdge, "Transparency")

	local sides = { A = sideCard(stage, "A", center), B = sideCard(stage, "B", center) }
	screen.Parent = playerGui

	-- Sized to the screen's height like the other HUD pieces, never smaller than MinScale, always fitting the screen
	local function fit()
		local size = screen.AbsoluteSize
		if size.Y <= 0 then
			return
		end
		local largest = math.min(size.X * look.FitShare / width, size.Y * look.FitShare / (above + below))
		local wanted = math.max(size.Y / look.DesignHeight, look.MinScale) * UiScale.get()
		scale.Scale = math.min(wanted, largest)
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	UiScale.onChanged(fit)
	fit()

	parts = {
		screen = screen,
		stage = stage,
		scale = scale,
		dim = dim,
		view = view,
		viewPop = viewPop,
		coin = buildCoin(view, Theme.Kit.Colors.Red, Theme.Kit.Colors.Blue),
		neutral = neutral,
		neutralPop = neutralPop,
		neutralCoin = buildCoin(neutral, look.NeutralFace, look.NeutralFace),
		sides = sides,
		result = result,
		resultPop = resultPop,
		resultGroup = resultGroup,
		resultStrip = strip,
		resultTitle = title,
		resultLine = line,
	}
end

-- Places the coin: `angle` is how far it has turned end over end (0 red face toward the camera, pi blue), `height`
-- how far it's risen, `rock` extra lean in degrees
local function placeCoin(coin: CoinParts, angle: number, height: number, rock: number)
	local look = Theme.Coin
	local pose = CFrame.new(0, height, 0)
		* CFrame.Angles(0, math.rad(look.Yaw), 0)
		* CFrame.Angles(angle - math.rad(look.Tilt + rock), 0, 0)
	for _, each in coin do
		each.part.CFrame = pose * each.offset
	end
end

-- Lays out one card's glow rings, each band `widen` times its width, from the card's edge outward
local function placeBands(card: SideCard, widen: number)
	local inside = 0
	for i, band in card.bands do
		local w = Theme.Coin.GlowBands[i].Width * widen
		local o = inside
		local top, bottom, left, right = band.sides[1], band.sides[2], band.sides[3], band.sides[4]
		top.Position = UDim2.fromOffset(-(o + w), -(o + w))
		top.Size = UDim2.new(1, 2 * (o + w), 0, w)
		bottom.Position = UDim2.new(0, -(o + w), 1, o)
		bottom.Size = top.Size
		left.Position = UDim2.fromOffset(-(o + w), -o)
		left.Size = UDim2.new(0, w, 1, 2 * o)
		right.Position = UDim2.new(1, o, 0, -o)
		right.Size = left.Size
		inside += w
	end
end

local function finish()
	playing = false
	if stepping then
		stepping:Disconnect()
		stepping = nil
	end
	if parts then
		parts.screen.Enabled = false
	end
end

-- The winner's glow `t` seconds in: how strongly it shows (0 to 1, then held), and how far its rings are swollen
-- (0 to 1 at its peak, settling back to 0)
local function glowAt(t: number, reduced: boolean): (number, number)
	local look = Theme.Coin
	local strength = clamp01((t - look.GlowStart) / (look.GlowPeak - look.GlowStart))
	if reduced or t < look.GlowStart or t >= look.GlowEnd then
		return strength, 0
	elseif t < look.GlowPeak then
		return strength, strength
	end
	return strength, 1 - (t - look.GlowPeak) / (look.GlowEnd - look.GlowPeak)
end

-- Draws the flip as it is `t` seconds in
local function draw(built: Parts, show: Show, t: number)
	local look = Theme.Coin
	local alpha = math.min(clamp01(t / look.InSeconds), clamp01((show.seconds - t) / look.OutSeconds))
	local popIn = if show.reduced
		then 1
		else look.InScale + (1 - look.InScale) * easeOutBack(clamp01(t / look.InSeconds))
	built.dim.BackgroundTransparency = 1 - (1 - look.DimTransparency) * alpha
	local winner = if show.winner == "B" then "B" else "A"
	local winAngle = if winner == "A" then 0 else math.pi

	-- The coin, fading out a little before everything else so nothing behind it shows through
	local coinAlpha =
		math.min(clamp01(t / look.InSeconds), clamp01((show.seconds - look.CoinOutLead - t) / look.CoinOutSeconds))
	local height, rock, angle = 0, 0, winAngle
	-- Reduced motion: the neutral coin shows until the real one, on the winner's face, has faded in over it. Both are
	-- opaque coins in the same place, so the world never shows through
	local reveal = 1
	if show.reduced then
		reveal = clamp01((t - look.ReducedRevealStart) / look.ReducedRevealSeconds)
		placeCoin(built.neutralCoin, winAngle, 0, 0)
		built.neutral.ImageTransparency = if reveal >= 1 then 1 else 1 - coinAlpha
	else
		local total = look.Turns * 2 * math.pi + winAngle
		local p = clamp01((t - look.FlipStart) / (look.FlipEnd - look.FlipStart))
		angle = winAngle - total * (1 - easeInOutCubic(p))
		height = look.Rise * math.sin(math.pi * p)
		if t > look.FlipEnd and t < look.BounceEnd then
			local q = (t - look.FlipEnd) / (look.BounceEnd - look.FlipEnd)
			height = look.Bounce * math.abs(math.sin(2 * math.pi * q)) * (1 - q) ^ 1.5
			rock = look.Wobble * math.sin(3 * math.pi * q) * (1 - q)
		end
	end
	placeCoin(built.coin, angle, height, rock)
	built.view.ImageTransparency = 1 - coinAlpha * reveal
	built.viewPop.Scale = popIn

	-- The cards: in with the coin; once it lands the winner's glows and the other's header turns dark
	local glow, swell = glowAt(t, show.reduced)
	local settled = clamp01((t - look.GlowStart) / look.LoserSeconds)
	for side, card in built.sides do
		fade(card.group, alpha)
		card.pop.Scale = popIn
		local isWinner = side == winner
		local lost = if isWinner then 0 else settled
		card.header.BackgroundColor3 = sideColor(side):Lerp(look.LoserHeader, lost)
		for _, row in card.rows do
			row.name.TextColor3 = Theme.Kit.Colors.Ink:Lerp(look.LoserName, lost)
		end
		local strength = if isWinner then glow else 0
		placeBands(card, 1 + look.GlowSwell * swell)
		for _, band in card.bands do
			for _, edge in band.sides do
				edge.BackgroundTransparency = 1 - (1 - band.base) * strength * alpha
			end
		end
	end

	-- The result card
	local r = clamp01((t - look.ResultStart) / look.ResultIn)
	fade(built.resultGroup, math.min(r, alpha))
	built.resultPop.Scale = if show.reduced then 1 else 0.85 + 0.15 * easeOutBack(r)
	built.result.Visible = r > 0
end

-- Fills one card's rows with its players' names and headshots
local function fillRows(card: SideCard, names: { string }, ids: { number }?, token: number)
	local look = Theme.Coin
	local two = #names > 1
	local avatarSize = if two then look.AvatarTwo else look.Avatar
	local bodyTop = look.CardHeader
	local bodyHeight = look.CardHeight - look.CardHeader
	local rowHeight = if two then (bodyHeight - look.RowGap) / 2 - look.RowGap / 2 else bodyHeight
	for i, row in card.rows do
		local name = names[i]
		row.frame.Visible = name ~= nil
		if name then
			local top = if two then bodyTop + look.RowGap / 2 + (i - 1) * (rowHeight + look.RowGap) else bodyTop
			row.frame.Position = UDim2.fromOffset(look.CardPadding, top)
			row.frame.Size = UDim2.new(1, -2 * look.CardPadding, 0, rowHeight)
			row.avatar.Size = UDim2.fromOffset(avatarSize, avatarSize)
			row.avatar.Image = ""
			-- The silhouette shows for Coach, and until a player's headshot arrives
			for _, shape in row.silhouette do
				shape.Visible = true
			end
			row.name.Text = name
			row.name.TextSize = if two then look.NameTextSizeTwo else look.NameTextSize
			row.name.Position = UDim2.fromOffset(avatarSize + look.CardPadding, 0)
			row.name.Size = UDim2.new(1, -(avatarSize + look.CardPadding), 1, 0)
			local id = if ids then ids[i] else nil
			if id and id > 0 then
				local avatar, silhouette = row.avatar, row.silhouette
				task.spawn(function()
					local ok, image = pcall(function()
						return Players:GetUserThumbnailAsync(
							id,
							Enum.ThumbnailType.HeadShot,
							Enum.ThumbnailSize.Size100x100
						)
					end)
					if ok and run == token then
						avatar.Image = image
						for _, shape in silhouette do
							shape.Visible = false
						end
					end
				end)
			end
		end
	end
end

-- Plays the flip for `show`, from wherever it is now in its timing (a late message skips ahead)
function CoinFlip.play(show: Show)
	local built = parts
	if not built then
		return
	end
	finish()
	run += 1
	local token = run
	local winner = if show.winner == "B" then "B" else "A"
	built.neutral.Visible = show.reduced
	for side, card in built.sides do
		local names = if side == "A" then show.red else show.blue
		fillRows(card, names, if side == "A" then show.redIds else show.blueIds, token)
		card.you.Visible = show.mine == side
	end
	built.resultTitle.Text = if winner == "A" then "RED BREAKS" else "BLUE BREAKS"
	built.resultStrip.BackgroundColor3 = sideColor(winner)
	built.resultLine.TextColor3 = sideColor(winner)
	local breakers = if winner == "A" then show.red else show.blue
	built.resultLine.Text = if show.mine == winner
		then "You break!"
		elseif breakers[1] then `{breakers[1]} breaks`
		else ""

	local function step()
		local t = workspace:GetServerTimeNow() - show.startsAt
		if t >= show.seconds then
			finish()
			return
		end
		draw(built, show, math.max(t, 0))
	end
	playing = true
	step()
	if playing then
		built.screen.Enabled = true
		stepping = RunService.RenderStepped:Connect(step)
	end
end

-- Ends it at once: the game was called off, or this player left the table
function CoinFlip.stop()
	run += 1
	finish()
end

-- Whether it's showing now
function CoinFlip.isPlaying(): boolean
	return playing
end

return CoinFlip
