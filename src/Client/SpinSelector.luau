--!strict
-- The spin selector (GAME_SPEC: Spin): a small cue ball above the power meter showing where the cue will strike it.
-- Clicking it opens a large cue ball beside the meter, with a dot to drag: above the centre for follow, below for
-- draw, left or right for side spin, never past Config.Spin.MaxOffset (a ring on the large ball shows how far). A
-- clear backdrop behind it takes the clicks, so nothing reaches the table while it's open, and clicking it, or the
-- small ball again, closes it. It only chooses: it never fires a shot. It lives on the power meter's screen
-- (PowerMeter), so it shows, hides and scales with the meter. The point itself is in Spin. PC only until the Mobile
-- phase. A plain look until Daniel approves one.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Spin = require(script.Parent.Spin)

local SpinSelector = {}

local selector: { backdrop: TextButton, large: TextButton }? = nil

local function circle(item: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = item
end

local function edge(item: GuiObject)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = Theme.Ui.SpinEdge
	stroke.Color = Theme.Colors.BallInk
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = item
end

-- A cream ball with its red dot, as a button so a click on it never reaches the table
local function ball(size: number, parent: Instance): (TextButton, Frame)
	local button = Instance.new("TextButton")
	button.Text = ""
	button.AutoButtonColor = false
	button.Size = UDim2.fromOffset(size, size)
	button.BackgroundColor3 = Theme.Colors.SpinBall
	button.BorderSizePixel = 0
	circle(button)
	edge(button)
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromScale(Theme.Ui.SpinDot, Theme.Ui.SpinDot)
	dot.BackgroundColor3 = Theme.Colors.SpinDot
	dot.BorderSizePixel = 0
	dot.ZIndex = 3
	circle(dot)
	edge(dot)
	dot.Parent = button
	button.Parent = parent
	return button, dot
end

local function guideLine(horizontal: boolean, parent: Instance)
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, 0.5)
	line.Size = if horizontal then UDim2.new(0.8, 0, 0, 1) else UDim2.new(0, 1, 0.8, 0)
	line.BackgroundColor3 = Theme.Colors.SpinGuide
	line.BorderSizePixel = 0
	line.ZIndex = 7
	line.Parent = parent
end

-- Builds the selector on the power meter's screen, centred over the meter (`meterTop` is the meter's top as a share
-- of the screen's height)
function SpinSelector.build(gui: ScreenGui, meterTop: number)
	local backdrop = Instance.new("TextButton")
	backdrop.Name = "SpinBackdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Theme.Colors.SpinBackdrop
	backdrop.BackgroundTransparency = Theme.Ui.SpinBackdropTransparency
	backdrop.BorderSizePixel = 0
	backdrop.Visible = false
	backdrop.ZIndex = 5
	backdrop.Parent = gui

	local icon, iconDot = ball(Theme.Ui.SpinIcon, gui)
	icon.Name = "SpinIcon"
	icon.AnchorPoint = Vector2.new(0.5, 1)
	icon.Position = UDim2.new(0, Theme.Ui.MeterReserve / 2, meterTop, -Theme.Ui.Padding)
	icon.ZIndex = 7
	iconDot.ZIndex = 8

	local large, largeDot = ball(Theme.Ui.SpinLarge, gui)
	large.Name = "SpinLarge"
	large.AnchorPoint = Vector2.new(0, 0.5)
	large.Position = UDim2.new(0, Theme.Ui.MeterReserve + Theme.Ui.Padding, 0.5, 0)
	large.Visible = false
	large.ZIndex = 6
	largeDot.ZIndex = 8
	guideLine(true, large)
	guideLine(false, large)
	-- The ring the dot stays inside
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(Config.Spin.MaxOffset, Config.Spin.MaxOffset)
	ring.BackgroundTransparency = 1
	ring.ZIndex = 7
	circle(ring)
	local ringStroke = Instance.new("UIStroke")
	ringStroke.Thickness = 1
	ringStroke.Color = Theme.Colors.SpinGuide
	ringStroke.Parent = ring
	ring.Parent = large

	-- Both dots show the chosen point: a ball's radius is half its size, so `top` radii up is top / 2 of it
	local function show(top: number, side: number)
		local at = UDim2.fromScale(0.5 + side / 2, 0.5 - top / 2)
		iconDot.Position = at
		largeDot.Position = at
	end
	show(Spin.get())
	Spin.onChanged(show)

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

	local dragging = false
	large.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			pick(input.Position)
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			pick(input.Position)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if dragging and input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
			-- Dropped by the centre: no spin at all, the plain shot exactly
			local top, side = Spin.get()
			if math.sqrt(top * top + side * side) < Theme.Ui.SpinSnap * Config.Spin.MaxOffset then
				Spin.reset()
			end
		end
	end)

	local function setOpen(open: boolean)
		backdrop.Visible = open
		large.Visible = open
		if not open then
			dragging = false
		end
	end
	icon.Activated:Connect(function()
		setOpen(not large.Visible)
	end)
	backdrop.Activated:Connect(function()
		setOpen(false)
	end)
	selector = { backdrop = backdrop, large = large }
end

-- Closes the large ball, as when the meter hides (the turn ends, the view closes, the balls roll)
function SpinSelector.close()
	if selector then
		selector.backdrop.Visible = false
		selector.large.Visible = false
	end
end

-- Whether the large ball is open
function SpinSelector.isOpen(): boolean
	return selector ~= nil and selector.large.Visible
end

return SpinSelector
