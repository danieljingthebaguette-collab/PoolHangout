--!strict
-- Small builders the HUD and the shot controls share, in the look docs/STYLE.md describes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Card = require(script.Parent.Card)
local Device = require(script.Parent.Device)
local Motion = require(script.Parent.Motion)

local Ui = {}

-- Rounds an item's corners, by Theme's corner size unless given another
function Ui.roundCorners(item: GuiObject, radius: UDim?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or UDim.new(0, Theme.Ui.Corner)
	corner.Parent = item
end

-- See-through text in Theme's font, size and ink
function Ui.label(text: string, parent: Instance): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.FontFace = Theme.Font
	item.TextSize = Theme.TextSize
	item.TextColor3 = Theme.Colors.Text
	item.Text = text
	item.Parent = parent
	return item
end

-- A bright button with ink text
function Ui.accentButton(text: string, color: Color3, parent: Instance): TextButton
	local button = Instance.new("TextButton")
	button.BackgroundColor3 = color
	button.FontFace = Theme.Font
	button.TextSize = Theme.TextSize
	button.TextColor3 = Theme.Colors.Text
	button.Text = text
	button.Parent = parent
	Ui.roundCorners(button)
	return button
end

-- Whether a button lights up now: held, or under the mouse. A finger doesn't hover, and Roblox can leave a tapped
-- button in Hover, which would keep it lit.
function Ui.isLit(button: GuiButton): boolean
	local state = button.GuiState
	return state == Enum.GuiState.Press or (state == Enum.GuiState.Hover and not Device.isTouch())
end

export type KitButton = {
	-- Size and place this; the button fills it, and the hover glow spreads outside it
	holder: Frame,
	button: TextButton,
	-- Shows the press for a moment, for a key that does what a click does
	flash: () -> (),
}

-- A fill's colors shaded toward black, for the pressed state
local function shade(colors: ColorSequence, share: number): ColorSequence
	local points = {}
	for _, point in colors.Keypoints do
		table.insert(points, ColorSequenceKeypoint.new(point.Time, point.Value:Lerp(Color3.new(0, 0, 0), 1 - share)))
	end
	return ColorSequence.new(points)
end

-- A button on the UI kit (docs/STYLE.md: Button): square corners and a cream border. With `pastel`, a second-rank
-- button: that soft top-to-bottom gradient with ink text and the faint dot texture; without, a quiet dark one with
-- cream-white text. Hover fades in a soft cream glow round it; a press darkens its fill and shrinks it a little, and
-- the release springs it back (Theme.Motion; no size change with Reduced motion).
function Ui.kitButton(text: string, pastel: ColorSequence?, parent: Instance): KitButton
	local kit = Theme.Kit
	local states = kit.ButtonStates
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	-- The glow: cream rings round the button, made first so they draw under it, each fainter than the one inside it
	local rings: { Frame } = {}
	local width = kit.HoverGlow / #states.GlowRings
	for i, transparency in states.GlowRings do
		local ring = Instance.new("Frame")
		ring.Name = "Glow"
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.new(1, 2 * width * i, 1, 2 * width * i)
		ring.BackgroundColor3 = kit.Colors.Cream
		ring.BackgroundTransparency = transparency
		ring.BorderSizePixel = 0
		ring.Visible = false
		ring.Parent = holder
		table.insert(rings, ring)
	end
	-- Each ring draws inside the last one too, so a lower ring is drawn first and the inner ones build up
	for i, ring in rings do
		ring.ZIndex = 1 + #rings - i
	end
	local button = Instance.new("TextButton")
	-- Centred in its holder, so the press bounce (Motion.press) shrinks and springs it about its middle; at rest it
	-- fills the holder exactly as before
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(0.5, 0.5)
	button.Size = UDim2.fromScale(1, 1)
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.FontFace = Theme.Font
	button.TextSize = Theme.TextSize
	button.Text = text
	button.ZIndex = #rings + 1
	button.Parent = holder
	local bounce = Instance.new("UIScale")
	bounce.Name = "Press"
	bounce.Parent = button
	local border = Instance.new("UIStroke")
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Color = kit.Colors.Cream
	border.Thickness = kit.Border
	border.Parent = button
	local fill: UIGradient? = nil
	local pressedFill: ColorSequence? = nil
	if pastel then
		button.BackgroundColor3 = Color3.new(1, 1, 1)
		button.TextColor3 = kit.Colors.Ink
		local gradient = Instance.new("UIGradient")
		gradient.Color = pastel
		gradient.Rotation = 90
		gradient.Parent = button
		fill = gradient
		pressedFill = shade(pastel, states.PressShade)
		Card.dots(button, Theme.Colors.KitBracket)
	else
		button.BackgroundColor3 = kit.Colors.Dark
		button.TextColor3 = kit.Colors.CreamWhite
	end

	local flashing = false
	local wasPressed, wasHovered = false, false
	local function show()
		local state = button.GuiState
		local pressed = flashing or state == Enum.GuiState.Press
		local hovered = pressed or Ui.isLit(button)
		-- The glow fades in over Theme.Motion.HoverSeconds and goes at once; the press shrinks the button and the
		-- release springs it back
		if hovered ~= wasHovered then
			wasHovered = hovered
			if hovered then
				Motion.run(holder, Theme.Motion.HoverSeconds, function(t: number)
					for i, ring in rings do
						ring.Visible = true
						ring.BackgroundTransparency = 1 - (1 - states.GlowRings[i]) * t
					end
				end)
			else
				Motion.finish(holder)
				for _, ring in rings do
					ring.Visible = false
				end
			end
		end
		if pressed ~= wasPressed then
			wasPressed = pressed
			Motion.press(bounce, pressed)
		end
		if fill and pastel and pressedFill then
			fill.Color = if pressed then pressedFill else pastel
		else
			local dark = kit.Colors.Dark
			button.BackgroundColor3 = if pressed then dark:Lerp(Color3.new(0, 0, 0), 1 - states.PressShade) else dark
		end
	end
	button:GetPropertyChangedSignal("GuiState"):Connect(show)
	local flashes = 0
	return {
		holder = holder,
		button = button,
		flash = function()
			flashes += 1
			local mine = flashes
			flashing = true
			show()
			task.delay(states.KeyPressSeconds, function()
				if flashes == mine then
					flashing = false
					show()
				end
			end)
		end,
	}
end

-- A kit key tab (docs/STYLE.md: Key tab): a cream-white square with the key in ink, centred half over the top edge
-- of `parent`
function Ui.keyTab(key: string, parent: GuiObject, size: number, textSize: number): TextLabel
	local tab = Ui.label(key, parent)
	tab.AnchorPoint = Vector2.new(0.5, 0.5)
	tab.Position = UDim2.fromScale(0.5, 0)
	tab.Size = UDim2.fromOffset(size, size)
	tab.TextSize = textSize
	tab.BackgroundTransparency = 0
	tab.BackgroundColor3 = Theme.Kit.Colors.CreamWhite
	tab.TextColor3 = Theme.Kit.Colors.Ink
	tab.BorderSizePixel = 0
	tab.ZIndex = 10
	return tab
end

-- A small ball for the tray and the cards, drawn like the table's balls (docs/STYLE.md: Balls): a solid in its color,
-- a stripe cream with a band of its color, and an ink edge. With `numbered`, a cream circle with its number in ink, for
-- icons big enough to read it (the tray's).
function Ui.ballIcon(id: number, numbered: boolean?): Frame
	local icon = Instance.new("Frame")
	icon.Size = UDim2.fromScale(0.8, 1 / 15)
	icon.BorderSizePixel = 0
	Ui.roundCorners(icon, UDim.new(0.5, 0))
	local fit = Instance.new("UIAspectRatioConstraint")
	fit.AspectRatio = 1
	fit.Parent = icon
	local outline = Instance.new("UIStroke")
	outline.Color = Theme.Colors.BallInk
	outline.Thickness = Theme.Ui.BallIconEdge
	outline.Parent = icon
	if id >= 9 then
		icon.BackgroundColor3 = Color3.new(1, 1, 1)
		-- Sharp steps in a gradient draw the band, and the rounded corners clip it to the circle
		local cream, color = Theme.Colors.BallMark, Theme.BallColors[id]
		local from = (1 - Theme.Ui.BallIconBand) / 2
		local band = Instance.new("UIGradient")
		band.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, cream),
			ColorSequenceKeypoint.new(from, cream),
			ColorSequenceKeypoint.new(from + 0.001, color),
			ColorSequenceKeypoint.new(1 - from - 0.001, color),
			ColorSequenceKeypoint.new(1 - from, cream),
			ColorSequenceKeypoint.new(1, cream),
		})
		band.Rotation = 90
		band.Parent = icon
	else
		icon.BackgroundColor3 = Theme.BallColors[id]
	end
	if numbered then
		local circle = Instance.new("Frame")
		circle.Name = "Number"
		circle.AnchorPoint = Vector2.new(0.5, 0.5)
		circle.Position = UDim2.fromScale(0.5, 0.5)
		circle.Size = UDim2.fromScale(Theme.Ui.BallIconNumber, Theme.Ui.BallIconNumber)
		circle.BackgroundColor3 = Theme.Colors.BallMark
		circle.BorderSizePixel = 0
		circle.Parent = icon
		Ui.roundCorners(circle, UDim.new(0.5, 0))
		local ring = Instance.new("UIStroke")
		ring.Color = Theme.Colors.BallInk
		ring.Thickness = Theme.Ui.BallIconNumberRing
		ring.Parent = circle
		local number = Ui.label(tostring(id), circle)
		number.Size = UDim2.fromScale(1, 1)
		number.TextScaled = true
		number.TextColor3 = Theme.Colors.BallInk
	end
	return icon
end

-- An ability bar on the kit (docs/STYLE.md: Ability squares): a dark box `width` by `height` with its segments
-- (Theme.Abilities.BarSegments) `padding` inside it and `gap` apart, each a darker track filling mint. `set` fills it
-- from a player's points; with `shimmer` (full, both slots taken) the full segments scroll the kit's rainbow instead,
-- about once a second: one tween per segment, all in step, stopped when it stops shimmering or the bar goes.
export type AbilityBar = { frame: Frame, set: (points: number, shimmer: boolean) -> () }

function Ui.abilityBar(parent: GuiObject, width: number, height: number, padding: number, gap: number): AbilityBar
	local look = Theme.Abilities
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(width, height)
	box.BackgroundColor3 = Theme.Colors.AbilityBarBox
	box.BorderSizePixel = 0
	box.ZIndex = parent.ZIndex
	box.Parent = parent
	local count = look.BarSegments
	local inner = width - 2 * padding
	local each = (inner - (count - 1) * gap) / count
	-- The rainbow over two of its own periods, so sliding one period along repeats seamlessly
	local rainbow = Theme.Kit.Colors.Rainbow.Keypoints
	local stops = {}
	for period = 0, 1 do
		for k = 1, #rainbow do
			local at = (period + (k - 1) / #rainbow) / 2
			table.insert(stops, ColorSequenceKeypoint.new(at, rainbow[k].Value))
		end
	end
	table.insert(stops, ColorSequenceKeypoint.new(1, rainbow[1].Value))
	local sequence = ColorSequence.new(stops)
	local fills: { Frame } = {}
	local shines: { Frame } = {}
	for k = 1, count do
		local track = Instance.new("Frame")
		track.Position = UDim2.fromOffset(padding + (k - 1) * (each + gap), padding)
		track.Size = UDim2.fromOffset(each, height - 2 * padding)
		track.BackgroundColor3 = Theme.Colors.AbilityBarTrack
		track.BorderSizePixel = 0
		track.ClipsDescendants = true
		track.ZIndex = box.ZIndex
		track.Parent = box
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = Theme.Colors.AbilityFill
		fill.BorderSizePixel = 0
		fill.ZIndex = box.ZIndex
		fill.Parent = track
		-- The rainbow, as wide as two bars, lined up with the whole bar so it runs on across the gaps
		local shine = Instance.new("Frame")
		shine.Position = UDim2.fromOffset(-(k - 1) * (each + gap), 0)
		shine.Size = UDim2.new(0, 2 * inner, 1, 0)
		shine.BackgroundColor3 = Color3.new(1, 1, 1)
		shine.BorderSizePixel = 0
		shine.ZIndex = box.ZIndex
		shine.Visible = false
		shine.Parent = track
		local gradient = Instance.new("UIGradient")
		gradient.Color = sequence
		gradient.Parent = shine
		fills[k], shines[k] = fill, shine
	end
	local tweens: { Tween } = {}
	local function stopShimmer()
		for _, tween in tweens do
			tween:Cancel()
		end
		table.clear(tweens)
		for _, shine in shines do
			shine.Visible = false
		end
	end
	box.Destroying:Connect(stopShimmer)
	local perSegment = Config.Items.BarPoints / count
	-- Points rising fill each segment eased (Theme.Motion.BarFillSeconds), one after the other like one bar; points
	-- falling (an item arrived, a new game) show at once
	local shownPoints = 0
	local function set(points: number, shimmer: boolean)
		local start = shownPoints
		shownPoints = points
		for k, fill in fills do
			local share = math.clamp((points - (k - 1) * perSegment) / perSegment, 0, 1)
			local was = math.clamp((start - (k - 1) * perSegment) / perSegment, 0, 1)
			if points > start and share > was then
				-- This segment's part of the rise starts once the segments before it have filled
				local wait = math.max(0, (k - 1) * perSegment - start) / (points - start)
				local seconds = Theme.Motion.BarFillSeconds
				local part = (math.min(points, k * perSegment) - math.max(start, (k - 1) * perSegment))
					/ (points - start)
				Motion.fill(fill, was, share, seconds * part, seconds * wait)
			else
				Motion.finish(fill)
				fill.Size = UDim2.fromScale(share, 1)
			end
		end
		if shimmer == (#tweens > 0) then
			return
		end
		stopShimmer()
		if not shimmer then
			return
		end
		local info = TweenInfo.new(Theme.Kit.Times.RainbowCycle, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1)
		for k, shine in shines do
			local from = -(k - 1) * (each + gap)
			shine.Position = UDim2.fromOffset(from, 0)
			shine.Visible = true
			local tween = TweenService:Create(shine, info, { Position = UDim2.fromOffset(from - inner, 0) })
			tween:Play()
			table.insert(tweens, tween)
		end
	end
	return { frame = box, set = set }
end

-- A head and shoulders in `color` on `avatar`, for Coach (a bot has no headshot) and while a headshot loads. The
-- shoulders run off the bottom, so `avatar` clips what's inside it. Returns the two shapes, to show and hide.
function Ui.silhouette(avatar: GuiObject, color: Color3, zIndex: number?): { Frame }
	local look = Theme.Coin
	avatar.ClipsDescendants = true
	local head = Instance.new("Frame")
	head.Name = "Head"
	head.AnchorPoint = Vector2.new(0.5, 0.5)
	head.Position = UDim2.fromScale(0.5, look.SilhouetteHeadY)
	head.Size = UDim2.fromScale(look.SilhouetteHead, look.SilhouetteHead)
	local body = Instance.new("Frame")
	body.Name = "Shoulders"
	body.AnchorPoint = Vector2.new(0.5, 0)
	body.Position = UDim2.fromScale(0.5, look.SilhouetteBodyTop)
	body.Size = UDim2.fromScale(look.SilhouetteBody, look.SilhouetteBody)
	for _, shape in { head, body } do
		shape.BackgroundColor3 = color
		shape.BorderSizePixel = 0
		if zIndex then
			shape.ZIndex = zIndex
		end
		Ui.roundCorners(shape, UDim.new(0.5, 0))
		shape.Parent = avatar
	end
	return { head, body }
end

-- What stands in for a headshot on `avatar`: a plain figure for a player whose picture hasn't come, or Coach's own, in
-- a cap with a whistle (a bot never has a picture). `back` is the avatar's own color. `show` picks one, or
-- "none" once there's a picture; `shapes` is every piece, for what fades them.
export type Figure = { shapes: { Frame }, show: (kind: "none" | "player" | "coach") -> () }
function Ui.figure(avatar: GuiObject, color: Color3, back: Color3, zIndex: number?): Figure
	local plain = Ui.silhouette(avatar, color, zIndex)
	local coach: { Frame } = {}
	for i, piece in Theme.Coin.CoachPieces do
		local shape = Instance.new("Frame")
		shape.Name = "Coach"
		shape.AnchorPoint = Vector2.new(0.5, 0.5)
		shape.Position = UDim2.fromScale(piece.X, piece.Y)
		shape.Size = UDim2.fromScale(piece.Width, piece.Height)
		shape.Rotation = piece.Turn
		shape.BackgroundColor3 = if piece.Cut then back else color
		shape.BorderSizePixel = 0
		shape.ZIndex = plain[1].ZIndex
		shape.Visible = false
		if piece.Round > 0 then
			Ui.roundCorners(shape, UDim.new(piece.Round, 0))
		end
		shape.Parent = avatar
		coach[i] = shape
	end
	local shapes = table.clone(plain)
	table.move(coach, 1, #coach, #shapes + 1, shapes)
	return {
		shapes = shapes,
		show = function(kind: "none" | "player" | "coach")
			for _, shape in plain do
				shape.Visible = kind ~= "none"
			end
			for _, shape in coach do
				shape.Visible = kind == "coach"
			end
		end,
	}
end

-- A coin drawn in code, `size` pixels across: a tan disc with a darker rim and a cream "C" (Theme.ProgressUi.Coin)
function Ui.coin(parent: Instance, size: number, zIndex: number?): Frame
	local look = Theme.ProgressUi.Coin
	local coin = Instance.new("Frame")
	coin.Name = "Coin"
	coin.Size = UDim2.fromOffset(size, size)
	coin.BackgroundColor3 = look.Face
	coin.BorderSizePixel = 0
	coin.ZIndex = zIndex or 1
	coin.Parent = parent
	Ui.roundCorners(coin, UDim.new(0.5, 0))
	local rim = Instance.new("UIStroke")
	rim.Color = look.Rim
	rim.Thickness = math.max(1, math.round(size * look.RimShare))
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Parent = coin
	local letter = Ui.label("C", coin)
	letter.Size = UDim2.fromScale(1, 1)
	letter.BackgroundTransparency = 1
	letter.TextSize = math.round(size * look.Letter)
	letter.TextColor3 = Theme.Kit.Colors.CreamWhite
	letter.ZIndex = coin.ZIndex + 1
	return coin
end

return Ui
