--!strict
-- The controls column at the right edge of the screen, stacked from the bottom (docs/STYLE.md, the UI kit): each row
-- a cream label with the control's name and a black key box, like "Lock aim [Space]". ShotController picks which rows
-- show in the top-down view. In the normal view the same column is the F reminder, "Watch from above [F]", while
-- you're near a game and it isn't your turn. A row's key box inverts while its key or mouse button is held, and its
-- label goes see-through while the spin selector holds the mouse, since nothing in the column works until it closes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Device = require(script.Parent.Device)
local PhoneHud = require(script.Parent.PhoneHud)
local SpinSelector = require(script.Parent.SpinSelector)
local UiScale = require(script.Parent.UiScale)

local Hints = {}

local C = Theme.Controls

-- One shown row: its label, its key box and key text, and the input that holds its key down
type Row = { label: Frame, key: Frame, keyText: TextLabel, edge: UIStroke, input: Enum.KeyCode | Enum.UserInputType? }

-- The column in the top-down view, once it's built, the rows it shows and the list they came from
local column: Frame? = nil
local rows: { Row } = {}
local shown: { { string } }? = nil
-- The F reminder's own screen and its one row, shown in the normal view
local watchGui: ScreenGui? = nil
local watchRow: Row? = nil
-- Whether hints show at all (the "Control hints" setting), and whether the shot camera is holding them back for now
local hintsOn = true
local paused = false
-- Whether the column's labels are dimmed now
local dimmed = false
-- Keys and mouse buttons held down now, so a key box shows pressed
local held: { [Enum.KeyCode | Enum.UserInputType]: boolean } = {}

-- What holds a row's key down: a key named on its box, or the left mouse button for the mouse's words
local KEY_INPUTS: { [string]: Enum.KeyCode | Enum.UserInputType } = {
	Space = Enum.KeyCode.Space,
	F = Enum.KeyCode.F,
	["1"] = Enum.KeyCode.One,
	["2"] = Enum.KeyCode.Two,
	Click = Enum.UserInputType.MouseButton1,
	["Click a pocket"] = Enum.UserInputType.MouseButton1,
	["Hold + drag back"] = Enum.UserInputType.MouseButton1,
	["Drag back"] = Enum.UserInputType.MouseButton1,
	["Let go"] = Enum.UserInputType.MouseButton1,
}

-- By touch, shorter words for a hint too long for its row, keyed by the words the game asks for (a display mapping only:
-- GAME_SPEC's words stay the game's). Rows keep one line, so the column and the phone's band keep their height, and the
-- text keeps its size (M25's 11 pt). Each short form waits on Daniel's OK (docs/MOBILE.md); tests/touchhints.spec
-- proves every touch row fits.
local TOUCH_WORDS: { [string]: string } = {
	["Lock aim to pull from anywhere"] = "Pull anywhere",
}

-- Screen height, in pixels, kept clear along the bottom for the gear (left) and the controls column (right)
function Hints.bottomBand(): number
	if PhoneHud.get() then
		-- One line of them, side by side
		return C.Height * Theme.Phone.HintScale + 2 * Theme.Phone.EdgePad
	end
	local stack = Theme.Ui.HintRows * C.Height + (Theme.Ui.HintRows - 1) * C.Gap
	return math.max(Theme.Ui.ButtonHeight, stack) + 2 * Theme.Ui.Padding
end

-- How wide each row is: by touch wider, for the touch hints' longer words; on a phone as its layout says (its scale
-- makes it smaller again). Every touch hint fits its row (tests/touchhints.spec), so none is cut off
local function rowWidth(): number
	local phone = PhoneHud.get()
	return if phone then phone.hintWidth elseif Device.isTouch() then C.TouchWidth else C.Width
end

local function paintKey(row: Row)
	local down = row.input ~= nil and held[row.input] == true
	row.key.BackgroundColor3 = if down then C.KeyText else C.Key
	row.keyText.TextColor3 = if down then C.Text else C.KeyText
	row.edge.Enabled = down
end

local function text(value: string, size: number, color: Color3, parent: Instance): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = Theme.Font
	label.TextSize = size
	label.TextColor3 = color
	label.Text = value
	label.Size = UDim2.fromScale(0, 1)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Parent = parent
	return label
end

-- One row: a cream label with the control's name, and its key in a black box inside the label's right end. Square
-- corners, like every kit piece.
local function hintRow(name: string, key: string, order: number): Row
	if Device.isTouch() then
		name = TOUCH_WORDS[name] or name
	end
	local label = Instance.new("Frame")
	label.BackgroundColor3 = C.Label
	label.BackgroundTransparency = if dimmed then C.DimTransparency else 0
	label.BorderSizePixel = 0
	label.Size = UDim2.fromOffset(rowWidth(), C.Height)
	label.LayoutOrder = order
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, C.Padding)
	layout.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, C.Padding)
	padding.PaddingRight = UDim.new(0, C.KeyInset)
	padding.Parent = label
	-- The name takes the room the key box leaves, left-aligned, so every row lines up on the left and its key box
	-- sits at its right end
	local nameText = text(name, C.TextSize, C.Text, label)
	nameText.LayoutOrder = 1
	nameText.AutomaticSize = Enum.AutomaticSize.None
	nameText.TextXAlignment = Enum.TextXAlignment.Left
	nameText.TextTruncate = Enum.TextTruncate.AtEnd
	local grow = Instance.new("UIFlexItem")
	grow.FlexMode = Enum.UIFlexMode.Fill
	grow.Parent = nameText
	local box = Instance.new("Frame")
	box.LayoutOrder = 2
	box.BorderSizePixel = 0
	box.Size = UDim2.fromOffset(0, C.KeyBox)
	box.AutomaticSize = Enum.AutomaticSize.X
	box.Parent = label
	local narrowest = Instance.new("UISizeConstraint")
	narrowest.MinSize = Vector2.new(C.KeyBox, C.KeyBox)
	narrowest.Parent = box
	local boxPadding = Instance.new("UIPadding")
	boxPadding.PaddingLeft = UDim.new(0, C.Padding / 2)
	boxPadding.PaddingRight = boxPadding.PaddingLeft
	boxPadding.Parent = box
	local keyText = text(key, C.KeyTextSize, C.KeyText, box)
	keyText.Size = UDim2.fromScale(1, 1)
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = C.Text
	edge.Thickness = C.KeyEdge
	edge.Parent = box
	local row: Row = { label = label, key = box, keyText = keyText, edge = edge, input = KEY_INPUTS[key] }
	paintKey(row)
	return row
end

-- A column frame at the bottom right of `parent`, stacking its rows up from the bottom
local function columnFrame(parent: Instance): Frame
	local list = Instance.new("Frame")
	list.AnchorPoint = Vector2.new(1, 1)
	-- Its right edge lines up with the sunk-ball tray's, above it
	local right = (Theme.Ui.TrayReserve - Theme.Ui.TrayWidth) / 2
	list.Position = UDim2.new(1, -right, 1, -Theme.Ui.Padding)
	list.AutomaticSize = Enum.AutomaticSize.XY
	list.BackgroundTransparency = 1
	list.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, C.Gap)
	layout.Parent = list
	return list
end

-- Dims or brightens the column's labels; only writes a change
local function setDimmed(on: boolean)
	if dimmed == on then
		return
	end
	dimmed = on
	for _, row in rows do
		row.label.BackgroundTransparency = if on then C.DimTransparency else 0
	end
end

-- Shows rows in the controls column, or hides them with nil. `list` is one of a few fixed lists, so the rows are only
-- rebuilt when a different list comes in. ShotController calls it every frame, which also keeps the dimming current.
function Hints.set(list: { { string } }?)
	setDimmed(SpinSelector.isOpen())
	if not column or list == shown then
		return
	end
	shown = list
	for _, row in rows do
		row.label:Destroy()
	end
	table.clear(rows)
	for i, entry in (list or {}) :: { { string } } do
		local row = hintRow(entry[1], entry[2], i)
		row.label.Parent = column
		rows[i] = row
	end
end

-- Builds the F reminder on its own screen, hidden: the same column, with one row
function Hints.buildWatch(playerGui: Instance)
	local gui = Instance.new("ScreenGui")
	gui.Name = "WatchHint"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	local row = hintRow("Watch from above", "F", 1)
	local list = columnFrame(gui)
	row.label.Parent = list
	gui.Parent = playerGui
	watchGui = gui
	watchRow = row
	-- By touch it names the View button, since there's no F key
	local function nameKey()
		row.keyText.Text = if Device.isTouch() then "View" else "F"
		row.label.Size = UDim2.fromOffset(rowWidth(), C.Height)
	end
	nameKey()
	Device.changed:Connect(nameKey)
	-- On a phone the bottom right is the jump button's, so the reminder goes near the top instead, no wider
	-- than its short words need
	local place = list.Position
	PhoneHud.follow(function(phone)
		UiScale.setFactor(list, if phone then phone.hints else nil)
		row.label.Size = UDim2.fromOffset(rowWidth(), C.Height)
		list.AnchorPoint = Vector2.new(1, if phone then 0 else 1)
		-- Left of the right column's ability squares
		list.Position = if phone then UDim2.new(1, -phone.sideColumn - Theme.Ui.Padding, 0, Theme.Ui.Padding) else place
	end)
end

-- Shows or hides the F reminder; ShotController asks every frame, so it only writes a change
function Hints.showWatch(on: boolean)
	local show = on and hintsOn
	if watchGui and watchGui.Enabled ~= show then
		watchGui.Enabled = show
	end
end

-- The "Control hints" setting: off hides the whole column, the F reminder included
function Hints.setEnabled(on: boolean)
	hintsOn = on
	if column then
		column.Visible = on and not paused
	end
	if watchGui and not on then
		watchGui.Enabled = false
	end
end

-- Holds the column back while the shot camera shows the table from low down (TopDownView), so the next turn's rows
-- only come in once the view is back above
function Hints.setPaused(on: boolean)
	paused = on
	if column then
		column.Visible = hintsOn and not on
	end
end

-- A key or mouse button going down or up: repaints the key boxes it holds
local function onInput(input: InputObject, down: boolean)
	local which: Enum.KeyCode | Enum.UserInputType = if input.UserInputType == Enum.UserInputType.Keyboard
		then input.KeyCode
		else input.UserInputType
	-- Typing in the chat box holds nothing down
	if down and UserInputService:GetFocusedTextBox() then
		return
	end
	if (held[which] == true) == down then
		return
	end
	if down then
		held[which] = true
	else
		held[which] = nil
	end
	for _, row in rows do
		if row.input == which then
			paintKey(row)
		end
	end
	if watchRow and watchRow.input == which then
		paintKey(watchRow)
	end
end

-- Builds the empty column, bottom right of `gui`. The HUD is built once and never reset, so the input connections
-- last as long as it does.
function Hints.build(gui: ScreenGui)
	local list = columnFrame(gui)
	column = list
	local place = list.Position
	local layout = list:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	PhoneHud.follow(function(phone)
		UiScale.setFactor(list, if phone then phone.hints else nil)
		-- On a phone, side by side along the bottom, so the table gets the height
		list.AnchorPoint = Vector2.new(if phone then 0.5 else 1, 1)
		list.Position = if phone then UDim2.new(0.5, 0, 1, -Theme.Phone.EdgePad) else place
		layout.FillDirection = if phone then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
		for _, row in rows do
			row.label.Size = UDim2.fromOffset(rowWidth(), C.Height)
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		onInput(input, true)
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		onInput(input, false)
	end)
	-- The window losing focus can swallow a release
	UserInputService.WindowFocusReleased:Connect(function()
		for which in held do
			held[which] = nil
		end
		for _, row in rows do
			paintKey(row)
		end
		if watchRow then
			paintKey(watchRow)
		end
	end)
end

return Hints
