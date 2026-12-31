--!strict
-- The spin selector (GAME_SPEC: Spin): a small cue ball above the power meter, under a dark "Spin" tag, showing where
-- the cue will strike it. Clicking it opens a card beside it with a large cue ball and a dot to drag: above the centre
-- for follow, below for draw, left or right for side spin, never past Config.Spin.MaxOffset (the shaded ring shows how
-- far). Reset puts the dot back in the centre. A clear backdrop behind the card takes the clicks, so nothing reaches
-- the table while it's open, and clicking off the card, its close button or the small ball again closes it. It only
-- chooses: it never fires a shot. It lives on the power meter's screen (PowerMeter), so it shows, hides and scales with
-- the meter. The point itself is in Spin. By touch a tap opens it and a finger drags the dot, on a card moved clear of
-- the Lock button; the backdrop keeps touches off the table there too. A first look until Daniel approves one.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Device = require(script.Parent.Device)
local PhoneHud = require(script.Parent.PhoneHud)
local PhoneLayout = require(script.Parent.PhoneLayout)
local TouchLayout = require(script.Parent.TouchLayout)
local Spin = require(script.Parent.Spin)
local UiScale = require(script.Parent.UiScale)

local SpinSelector = {}

local selector: { backdrop: TextButton, card: Frame }? = nil

local function circle(item: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = item
end

local function stroke(item: GuiObject, thickness: number, color: Color3, transparency: number?)
	local line = Instance.new("UIStroke")
	line.Thickness = thickness
	line.Color = color
	line.Transparency = transparency or 0
	line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	line.Parent = item
end

local function text(item: any, value: string, size: number, color: Color3)
	item.Text = value
	item.FontFace = Theme.Font
	item.TextSize = size
	item.TextColor3 = color
end

-- A cream ball with an ink edge like the table's balls, and its ink dot with a cream ring. A button, so a click on it
-- never reaches the table.
local function ball(size: number, dotShare: number, parent: Instance): (TextButton, Frame)
	local button = Instance.new("TextButton")
	button.Text = ""
	button.AutoButtonColor = false
	button.Size = UDim2.fromOffset(size, size)
	button.BackgroundColor3 = Theme.Colors.SpinBall
	button.BorderSizePixel = 0
	circle(button)
	stroke(button, math.max(2, Theme.Ui.SpinEdge * size / 2), Theme.Colors.BallInk)
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromScale(dotShare, dotShare)
	dot.BackgroundColor3 = Theme.Colors.SpinDot
	dot.BorderSizePixel = 0
	circle(dot)
	stroke(dot, Theme.Ui.SpinDotRing, Theme.Colors.SpinDotRing)
	dot.Parent = button
	button.Parent = parent
	return button, dot
end

local function crossLine(horizontal: boolean, parent: Instance)
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, 0.5)
	line.Size = if horizontal then UDim2.new(0.8, 0, 0, 1) else UDim2.new(0, 1, 0.8, 0)
	line.BackgroundColor3 = Theme.Colors.SpinGuide
	line.BackgroundTransparency = 0.5
	line.BorderSizePixel = 0
	line.Parent = parent
end

-- Builds the selector on the power meter's screen, centred over the meter (`meterTop` is the meter's top as a share
-- of the screen's height)
function SpinSelector.build(gui: ScreenGui, meterTop: number)
	local ui = Theme.Ui
	local pad = ui.Padding

	-- Clear: it only takes the clicks off the card, so they close it instead of reaching the table
	local backdrop = Instance.new("TextButton")
	backdrop.Name = "SpinBackdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundTransparency = 1
	backdrop.Visible = false
	backdrop.ZIndex = 5
	backdrop.Parent = gui

	local iconTop = -(pad + ui.SpinIcon)
	local icon, iconDot = ball(ui.SpinIcon, ui.SpinIconDot, gui)
	icon.Name = "SpinIcon"
	icon.AnchorPoint = Vector2.new(0.5, 1)
	icon.Position = UDim2.new(0, ui.MeterReserve / 2, meterTop, -pad)
	local tag = Instance.new("TextLabel")
	tag.Name = "SpinTag"
	tag.AnchorPoint = Vector2.new(0.5, 1)
	tag.Position = UDim2.new(0, ui.MeterReserve / 2, meterTop, iconTop - pad / 2)
	tag.Size = UDim2.fromOffset(ui.MeterReserve - pad, ui.SpinTag)
	tag.BackgroundColor3 = Theme.Colors.SpinHeader
	tag.BorderSizePixel = 0
	text(tag, "Spin", ui.SpinTag - 4, Theme.Colors.SpinHeaderText)
	tag.Parent = gui

	-- The card, top-aligned with the small ball and growing right, so it covers the rail and little of the felt
	local width = ui.SpinLarge + 2 * pad
	local card = Instance.new("Frame")
	card.Name = "SpinCard"
	card.Active = true
	card.Position = UDim2.new(0, ui.MeterReserve / 2 + ui.SpinIcon / 2 + pad, meterTop, iconTop)
	card.Size = UDim2.fromOffset(width, ui.SpinHeader + ui.SpinLarge + ui.SpinButton + 4 * pad)
	card.BackgroundColor3 = Theme.Colors.SpinCard
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = gui

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, 0, 0, ui.SpinHeader)
	header.BackgroundColor3 = Theme.Colors.SpinHeader
	header.BorderSizePixel = 0
	header.TextXAlignment = Enum.TextXAlignment.Left
	text(header, "  Spin", Theme.TextSize, Theme.Colors.SpinHeaderText)
	header.Parent = card
	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -4, 0.5, 0)
	close.Size = UDim2.fromOffset(ui.SpinHeader - 8, ui.SpinHeader - 8)
	close.BackgroundColor3 = Theme.Colors.SpinClose
	close.BorderSizePixel = 0
	close.AutoButtonColor = true
	text(close, "×", Theme.TextSize, Theme.Colors.SpinCloseText)
	close.Parent = header

	local large, largeDot = ball(ui.SpinLarge, ui.SpinDot, card)
	large.Name = "SpinLarge"
	large.Position = UDim2.fromOffset(pad, ui.SpinHeader + pad)
	-- Where the dot may go: a shaded disc with a ring round it, under a faint cross
	local area = Instance.new("Frame")
	area.AnchorPoint = Vector2.new(0.5, 0.5)
	area.Position = UDim2.fromScale(0.5, 0.5)
	area.Size = UDim2.fromScale(Config.Spin.MaxOffset, Config.Spin.MaxOffset)
	area.BackgroundColor3 = Theme.Colors.SpinArea
	area.BorderSizePixel = 0
	circle(area)
	stroke(area, ui.SpinRing, Theme.Colors.SpinGuide)
	area.Parent = large
	crossLine(true, large)
	crossLine(false, large)

	local reset = Instance.new("TextButton")
	reset.Name = "Reset"
	reset.Position = UDim2.fromOffset(pad, ui.SpinHeader + ui.SpinLarge + 2 * pad)
	reset.Size = UDim2.fromOffset(ui.SpinLarge, ui.SpinButton)
	reset.BackgroundColor3 = Theme.Colors.SpinHeader
	reset.BorderSizePixel = 0
	text(reset, "Reset", Theme.TextSize, Theme.Colors.SpinHeaderText)
	reset.Parent = card

	-- By touch (a phone or a tablet) a thumb-sized close button and Reset stand beside the ball, with no header, so the
	-- card stays short and nothing on it is under 44 px
	local function layout(phone: PhoneLayout.Layout?)
		local look = Theme.Phone
		local beside = 2 * pad + ui.SpinLarge
		local compact = phone ~= nil or Device.isTouch()
		header.Visible = not compact
		large.Position = UDim2.fromOffset(pad, if compact then pad else ui.SpinHeader + pad)
		if compact then
			card.Size = UDim2.fromOffset(beside + look.SpinButtonWidth + pad, ui.SpinLarge + 2 * pad)
			close.Parent = card
			close.AnchorPoint = Vector2.zero
			close.Position = UDim2.fromOffset(beside, pad)
			close.Size = UDim2.fromOffset(look.SpinButtonWidth, look.SpinButton)
			reset.Position = UDim2.fromOffset(beside, pad + ui.SpinLarge - look.SpinButton)
			reset.Size = close.Size
		else
			card.Size = UDim2.fromOffset(width, ui.SpinHeader + ui.SpinLarge + ui.SpinButton + 4 * pad)
			close.Parent = header
			close.AnchorPoint = Vector2.new(1, 0.5)
			close.Position = UDim2.new(1, -4, 0.5, 0)
			close.Size = UDim2.fromOffset(ui.SpinHeader - 8, ui.SpinHeader - 8)
			reset.Position = UDim2.fromOffset(pad, ui.SpinHeader + ui.SpinLarge + 2 * pad)
			reset.Size = UDim2.fromOffset(ui.SpinLarge, ui.SpinButton)
		end
	end
	local followed: PhoneLayout.Layout? = nil
	PhoneHud.follow(function(phone)
		followed = phone
		layout(phone)
	end)
	-- A tablet has no phone layout to follow, so a mouse coming or going lays it out again
	Device.changed:Connect(function()
		layout(followed)
	end)

	-- Both dots show the chosen point: a ball's radius is half its size, so `top` radii up is top / 2 of it
	local function show(top: number, side: number)
		local at = UDim2.fromScale(0.5 + side / 2, 0.5 - top / 2)
		iconDot.Position = at
		largeDot.Position = at
	end
	show(Spin.get())
	Spin.onChanged(show)

	-- The meter's screen layers by ZIndex across the whole screen (Global), so every piece is set above the backdrop
	-- here, in drawing order; left at 1, the backdrop would take their clicks and close the card
	for item, z in
		{
			[icon] = 7,
			[iconDot] = 8,
			[tag] = 7,
			[card] = 6,
			[header] = 7,
			[close] = 8,
			[large] = 7,
			[area] = 8,
			[reset] = 7,
			[largeDot] = 10,
		} :: { [GuiObject]: number }
	do
		item.ZIndex = z
	end
	for _, line in large:GetChildren() do
		if line:IsA("Frame") and line ~= area and line ~= largeDot then
			line.ZIndex = 9
		end
	end

	-- The point under the pointer, in ball radii from the large ball's centre (Spin keeps it inside the ring)
	local function pick(position: Vector3)
		local size = large.AbsoluteSize.X
		if size <= 0 then
			return
		end
		local radius = size / 2
		local centre = large.AbsolutePosition + large.AbsoluteSize / 2
		Spin.set(-(position.Y - centre.Y) / radius, (position.X - centre.X) / radius)
	end

	-- Dropped by the centre: no spin at all, the plain shot exactly
	local function snap()
		local top, side = Spin.get()
		if math.sqrt(top * top + side * side) < ui.SpinSnap * Config.Spin.MaxOffset then
			Spin.reset()
		end
	end

	local dragging = false
	-- The finger dragging the dot; any other is ignored
	local finger: InputObject? = nil
	large.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			pick(input.Position)
		elseif input.UserInputType == Enum.UserInputType.Touch and Device.isTouch() then
			-- A finger whose lift never arrived doesn't hold the dot for good
			if
				not finger
				or finger.UserInputState == Enum.UserInputState.End
				or finger.UserInputState == Enum.UserInputState.Cancel
			then
				finger = input
				pick(input.Position)
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if (dragging and input.UserInputType == Enum.UserInputType.MouseMovement) or input == finger then
			-- The card can close under a finger still down (the turn ending); the dot stays put then
			if input ~= finger or card.Visible then
				pick(input.Position)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if dragging and input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
			snap()
		elseif input == finger then
			finger = nil
			snap()
		end
	end)

	local mouseLeft = card.Position.X.Offset
	local function setOpen(open: boolean)
		if open then
			-- By touch, right of the Lock button rather than over it; on a phone that's in the right column
			local phone = PhoneHud.get()
			local left = if phone
				then phone.sideColumn
				elseif Device.isTouch() then (ui.MeterReserve + ui.LockButtonWidth) * UiScale.get() + pad
				else mouseLeft
			card.Position = UDim2.new(0, left, meterTop, iconTop)
		end
		backdrop.Visible = open
		card.Visible = open
		if not open then
			dragging, finger = false, nil
		end
	end
	icon.Activated:Connect(function()
		setOpen(not card.Visible)
	end)
	-- By touch, a clear button over the small ball, never under a fingertip (Config.Touch.MinTarget) on the screen
	-- however small the UI scale draws the ball. Hidden with a mouse, so a PC click is the ball's own, exactly as before.
	local hit = Instance.new("TextButton")
	hit.Name = "SpinHit"
	hit.Text = ""
	hit.AutoButtonColor = false
	hit.BackgroundTransparency = 1
	hit.AnchorPoint = Vector2.new(0.5, 0.5)
	hit.Position = UDim2.fromScale(0.5, 0.5)
	hit.ZIndex = 9
	hit.Parent = icon
	local function sizeHit()
		local shown = icon.AbsoluteSize.X
		local size = if shown > 0 then TouchLayout.hitSize(ui.SpinIcon, shown, Config.Touch.MinTarget) else ui.SpinIcon
		hit.Size = UDim2.fromOffset(size, size)
		hit.Visible = Device.isTouch()
	end
	icon:GetPropertyChangedSignal("AbsoluteSize"):Connect(sizeHit)
	Device.changed:Connect(sizeHit)
	sizeHit()
	hit.Activated:Connect(function()
		setOpen(not card.Visible)
	end)
	backdrop.Activated:Connect(function()
		setOpen(false)
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	reset.Activated:Connect(function()
		Spin.reset()
	end)
	selector = { backdrop = backdrop, card = card }
end

-- Closes the card, as when the meter hides (the turn ends, the view closes, the balls roll)
function SpinSelector.close()
	if selector then
		selector.backdrop.Visible = false
		selector.card.Visible = false
	end
end

-- Whether the card is open
function SpinSelector.isOpen(): boolean
	return selector ~= nil and selector.card.Visible
end

return SpinSelector
