--!strict
-- A labelled slider row for mouse and touch: press anywhere on the row and drag to set it. The physics test panel
-- uses it; the settings page uses the kit's segmented one, `Slider.kit`.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Device = require(script.Parent.Device)

local Slider = {}

export type Options = {
	min: number,
	max: number,
	step: number,
	value: number,
	label: (number) -> string, -- the row's text for a value
	onChange: ((number) -> ())?, -- as it's dragged
	onRelease: ((number) -> ())?, -- when it's let go
}

-- Returns the row, for the caller to place, and a function that shows a new value without calling back
function Slider.new(options: Options): (TextButton, (number) -> ())
	local row = Instance.new("TextButton")
	row.Size = UDim2.new(1, 0, 0, Theme.Ui.ButtonHeight)
	row.BackgroundTransparency = 1
	row.AutoButtonColor = false
	row.Text = ""
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 0.5)
	text.BackgroundTransparency = 1
	text.FontFace = Theme.Font
	text.TextSize = Theme.TextSize
	text.TextColor3 = Theme.Colors.Text
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Parent = row
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0, 0.5)
	bar.Position = UDim2.fromScale(0, 0.75)
	bar.Size = UDim2.new(1, 0, 0, Theme.Ui.SliderBar)
	bar.BackgroundColor3 = Theme.Colors.Track
	bar.BorderSizePixel = 0
	bar.Parent = row
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Theme.Colors.Fill
	fill.BorderSizePixel = 0
	fill.Parent = bar

	local value = options.value
	local function show(newValue: number)
		value = newValue
		fill.Size = UDim2.fromScale((value - options.min) / (options.max - options.min), 1)
		text.Text = options.label(value)
	end
	show(value)

	local function moveTo(x: number)
		local share = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
		local raw = options.min + share * (options.max - options.min)
		show(math.clamp(math.round(raw / options.step) * options.step, options.min, options.max))
		if options.onChange then
			options.onChange(value)
		end
	end

	-- The mouse button or finger dragging it. A mouse drag arrives as plain mouse movement.
	local dragging: InputObject? = nil
	local function isDragging(input: InputObject): boolean
		return dragging ~= nil
			and (
				input == dragging
				or (
					dragging.UserInputType == Enum.UserInputType.MouseButton1
					and (
						input.UserInputType == Enum.UserInputType.MouseMovement
						or input.UserInputType == Enum.UserInputType.MouseButton1
					)
				)
			)
	end
	row.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = input
			moveTo(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if isDragging(input) then
			moveTo(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if isDragging(input) then
			dragging = nil
			if options.onRelease then
				options.onRelease(value)
			end
		end
	end)

	return row, show
end

-- The kit slider (docs/STYLE.md: Slider), for a panel row's control: its value in a dark box, then 10 square
-- segments, whole ones mint up to the value and ink after. Press on the segments and drag to set it; `options.label` gives the
-- value's words, like "50%". Returns the control, Theme.Menu's SliderValueWidth + Gap + SliderWidth wide, and a
-- function that shows a new value without calling back.
function Slider.kit(options: Options): (Frame, (number) -> ())
	local menu, colors = Theme.Menu, Theme.Kit.Colors
	local frame = Instance.new("Frame")
	frame.Name = "Slider"
	frame.Size = UDim2.fromOffset(menu.SliderValueWidth + menu.Gap + menu.SliderWidth, menu.SliderHeight)
	frame.BackgroundTransparency = 1
	local box = Instance.new("TextLabel")
	box.Name = "Value"
	box.Size = UDim2.fromOffset(menu.SliderValueWidth, menu.SliderHeight)
	box.BackgroundColor3 = colors.Dark
	box.BorderSizePixel = 0
	box.FontFace = Theme.Font
	box.TextSize = menu.SliderValueSize
	box.TextColor3 = colors.CreamWhite
	box.Parent = frame
	local bar = Instance.new("TextButton")
	bar.Name = "Segments"
	bar.AnchorPoint = Vector2.new(1, 0)
	bar.Position = UDim2.fromScale(1, 0)
	bar.Size = UDim2.fromOffset(menu.SliderWidth, menu.SliderHeight)
	bar.BackgroundTransparency = 1
	bar.AutoButtonColor = false
	bar.Text = ""
	bar.Parent = frame
	local count = menu.SliderSegments
	local each = (menu.SliderWidth - (count - 1) * menu.SliderGap) / count
	local fills: { Frame } = {}
	for k = 1, count do
		local segment = Instance.new("Frame")
		segment.Position = UDim2.fromOffset((k - 1) * (each + menu.SliderGap), 0)
		segment.Size = UDim2.new(0, each, 1, 0)
		segment.BackgroundColor3 = menu.SliderInk
		segment.BorderSizePixel = 0
		segment.ClipsDescendants = true
		segment.Parent = bar
		local fill = Instance.new("Frame")
		fill.BackgroundColor3 = colors.Mint
		fill.BorderSizePixel = 0
		fill.Parent = segment
		fills[k] = fill
	end
	-- Hover: a tan edge round the segments, so they read as something to drag
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = colors.Tan
	edge.Thickness = 1
	edge.Enabled = false
	edge.Parent = bar
	bar:GetPropertyChangedSignal("GuiState"):Connect(function()
		-- A finger doesn't hover: Roblox can leave a tapped button in Hover, which would keep the edge on
		edge.Enabled = bar.GuiState == Enum.GuiState.Press
			or (bar.GuiState == Enum.GuiState.Hover and not Device.isTouch())
	end)

	local value = options.value
	local function show(newValue: number)
		value = newValue
		-- Whole segments only: one per step when the steps match the segments (UI scale: 100% lights 5), otherwise the
		-- nearest share of them
		local steps = math.round((options.max - options.min) / options.step) + 1
		local lit = if steps == count
			then math.round((value - options.min) / options.step) + 1
			else math.round((value - options.min) / (options.max - options.min) * count)
		for k, fill in fills do
			fill.Size = UDim2.fromScale(if k <= lit then 1 else 0, 1)
		end
		box.Text = options.label(value)
	end
	show(value)

	local function moveTo(x: number)
		local share = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
		local raw = options.min + share * (options.max - options.min)
		show(math.clamp(math.round(raw / options.step) * options.step, options.min, options.max))
		if options.onChange then
			options.onChange(value)
		end
	end
	local dragging: InputObject? = nil
	local function isDragging(input: InputObject): boolean
		return dragging ~= nil
			and (
				input == dragging
				or (
					dragging.UserInputType == Enum.UserInputType.MouseButton1
					and (
						input.UserInputType == Enum.UserInputType.MouseMovement
						or input.UserInputType == Enum.UserInputType.MouseButton1
					)
				)
			)
	end
	bar.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = input
			moveTo(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if isDragging(input) then
			moveTo(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if isDragging(input) then
			dragging = nil
			if options.onRelease then
				options.onRelease(value)
			end
		end
	end)
	return frame, show
end

return Slider
