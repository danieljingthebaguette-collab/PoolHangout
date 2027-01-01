--!strict
-- The menus' shell and their kit pieces (docs/STYLE.md: Panel, Toggle, Tab row, Tooltip, Ribbon), so the Shop, Settings and
-- Abilities panels and the end screen look like one game. `Panel.new` makes a panel in the middle of the screen, on its
-- own screen over the rest of the HUD: a cream kit card with tan brackets and dots, a dark header bar with the title
-- in cream and a square cream-white close button, and a body under it that the caller fills, scrolling when it's taller
-- than the screen allows. Opening one panel closes any other; its close button, Esc (Roblox's menu opening) and the
-- caller's own key close it. Opening springs it in about its middle as it fades, and closing fades it out as it shrinks
-- a little (Client/Motion), both instant with the Reduced motion shot camera. Sizes are Theme.Menu's, for a 1080-pixel-high screen, scaled to the real one and the UI
-- scale setting.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Card = require(script.Parent.Card)
local KitMaths = require(script.Parent.KitMaths)
local Motion = require(script.Parent.Motion)
local PhoneHud = require(script.Parent.PhoneHud)
local Device = require(script.Parent.Device)
local Settings = require(script.Parent.Settings)
local Ui = require(script.Parent.Ui)
local UiScale = require(script.Parent.UiScale)

local Panel = {}

local menu = Theme.Menu
local kit = Theme.Kit

export type Panel = {
	gui: ScreenGui,
	card: CanvasGroup,
	-- The list under the header, laid out top to bottom by LayoutOrder, Theme.Menu.Gap apart
	content: Frame,
	toggle: () -> (),
	open: () -> (),
	close: () -> (),
	isOpen: () -> boolean,
	-- Set by the caller: called as the panel opens and as it closes
	onOpen: (() -> ())?,
	onClose: (() -> ())?,
}

export type Shell = {
	card: CanvasGroup,
	header: Frame,
	title: TextLabel,
	-- The close button, if the shell has one
	shut: TextButton?,
	-- The scrolling body and the list inside it
	body: ScrollingFrame,
	content: Frame,
	-- Sizes the card to its contents and the screen; call it once the card is on a screen
	fit: () -> (),
}

-- Whether motion is cut down: the Reduced motion shot camera also stops the menus' fades
local function reduced(): boolean
	return Settings.get().shotCamera == "reduced"
end
Motion.setReducedCheck(reduced)

-- A button's height, or a row of them: `size`, or on a phone or any touch screen (a tablet too, M29), at least
-- enough for a thumb. Read as each piece is built.
function Panel.touch(size: number): number
	return if PhoneHud.get() or Device.isTouch() then math.max(size, Theme.Phone.MenuTarget) else size
end

-- Text in the kit's font (bold) or its second-line font (regular)
function Panel.text(text: string, parent: Instance, size: number, color: Color3, regular: boolean?): TextLabel
	local label = Ui.label(text, parent)
	label.TextSize = size
	label.BorderSizePixel = 0 -- no edge when a caller gives it a background
	label.TextColor3 = color
	if regular then
		label.FontFace = kit.LineFont
	end
	return label
end

-- The square cream-white close button with an ink cross drawn in code, `size` on a side. It lightens on hover and
-- darkens on a press.
function Panel.closeButton(parent: Instance, size: number): TextButton
	local button = Instance.new("TextButton")
	button.Name = "Close"
	button.Size = UDim2.fromOffset(size, size)
	button.BackgroundColor3 = kit.Colors.CreamWhite
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Text = ""
	button.Parent = parent
	for _, angle in { 45, -45 } do
		local arm = Instance.new("Frame")
		arm.AnchorPoint = Vector2.new(0.5, 0.5)
		arm.Position = UDim2.fromScale(0.5, 0.5)
		arm.Size = UDim2.fromOffset(menu.CloseCross, menu.CloseLine)
		arm.Rotation = angle
		arm.BackgroundColor3 = kit.Colors.Ink
		arm.BorderSizePixel = 0
		arm.Parent = button
	end
	button:GetPropertyChangedSignal("GuiState"):Connect(function()
		button.BackgroundColor3 = if button.GuiState == Enum.GuiState.Press
			then menu.ClosePress
			elseif Ui.isLit(button) then menu.CloseHover
			else kit.Colors.CreamWhite
	end)
	return button
end

-- A list of `parent`'s children, top to bottom by LayoutOrder, `gap` apart
function Panel.stack(parent: Instance, gap: number, horizontal: boolean?): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, gap)
	if horizontal then
		layout.FillDirection = Enum.FillDirection.Horizontal
	end
	layout.Parent = parent
	return layout
end

-- Each shell's card and what sets its opening spring's factor on top of its fitted scale (Panel.appear, Motion.open)
local springs: { [CanvasGroup]: (factor: number) -> () } = {}
local function springOf(card: CanvasGroup): (factor: number) -> ()
	return springs[card] or function() end
end

export type ShellOptions = {
	headerHeight: number?,
	titleSize: number?,
	wrap: boolean?,
	noClose: boolean?,
	pinTop: boolean?, -- the top edge stays at Theme.Menu.TopShare, however tall the contents (lobby panels)
}

-- The card itself, for a panel or the end screen: `width` wide at 1080p, with a header bar of `headerHeight` holding
-- `title` (wrapping, with `wrap`) and, unless `noClose`, the close button. Put it on a screen, then call `fit`.
function Panel.shell(parent: Instance, title: string, width: number, options: ShellOptions?): Shell
	local opts: ShellOptions = options or {}
	local headerHeight = opts.headerHeight or menu.Header
	-- A CanvasGroup, so the whole card fades as one. Active, so a click on it never reaches the table.
	local card = Instance.new("CanvasGroup")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Active = true
	Card.style(card, false, true)
	-- Its own UIScale before it's on a screen, so a screen that scales its children (UiScale.apply) skips it. It holds
	-- the fitted scale times the opening spring's factor (1 at rest).
	local scale = Instance.new("UIScale")
	scale.Parent = card
	card.Parent = parent
	-- While it springs, its size holds (contents measured mid-spring would jitter it) and it refits as it settles
	local fitted, spring = 1, 1
	local fit: () -> ()
	springs[card] = function(factor: number)
		spring = factor
		scale.Scale = fitted * spring
		if factor == 1 then
			fit()
		end
	end

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, headerHeight)
	header.BackgroundColor3 = kit.Colors.Dark
	header.BorderSizePixel = 0
	header.ZIndex = 3
	header.Parent = card
	local closeRoom = if opts.noClose then 0 else menu.Close + 2 * menu.CloseMargin
	local heading = Panel.text(title, header, opts.titleSize or menu.TitleSize, kit.Colors.Cream)
	heading.Name = "Title"
	heading.Position = UDim2.fromOffset(menu.TitleInset, 0)
	heading.Size = UDim2.new(1, -menu.TitleInset - math.max(closeRoom, menu.TitleInset), 1, 0)
	heading.TextXAlignment = if opts.noClose then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	heading.TextWrapped = opts.wrap == true
	heading.TextTruncate = if opts.wrap then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd
	heading.ZIndex = 3
	local shut: TextButton? = nil
	if not opts.noClose then
		local button = Panel.closeButton(header, menu.Close)
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.new(1, -menu.CloseMargin, 0.5, 0)
		button.ZIndex = 4
		for _, arm in button:GetChildren() do
			if arm:IsA("GuiObject") then
				arm.ZIndex = 4
			end
		end
		shut = button
	end

	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.Position = UDim2.fromOffset(0, headerHeight)
	body.Size = UDim2.new(1, 0, 1, -headerHeight)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.ScrollBarThickness = menu.ScrollBar
	body.ScrollBarImageColor3 = kit.Colors.Tan
	body.ScrollBarImageTransparency = 0
	-- Plain tan bars, not the default rounded art, and the contents kept clear of the bar while it shows
	body.TopImage = menu.ScrollImage
	body.MidImage = menu.ScrollImage
	body.BottomImage = menu.ScrollImage
	body.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	body.ZIndex = 3
	body.Parent = card
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Size = UDim2.fromScale(1, 0)
	content.AutomaticSize = Enum.AutomaticSize.Y
	content.BackgroundTransparency = 1
	content.Parent = body
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, menu.Padding)
	padding.PaddingRight = padding.PaddingLeft
	padding.PaddingTop = UDim.new(0, menu.Padding - menu.Gap / 2)
	padding.PaddingBottom = UDim.new(0, menu.Padding)
	padding.Parent = content
	local layout = Panel.stack(content, menu.Gap)

	-- By touch the close button is big enough for a thumb however small the card is drawn, in a header that holds it.
	-- Returns the header's height at scale `s`.
	local grown = false
	local function sizeHeader(s: number): number
		if not shut or (not grown and not Device.isTouch()) then
			return headerHeight
		end
		grown = Device.isTouch()
		local close, tall = menu.Close, headerHeight
		if grown then
			close, tall = KitMaths.touchHeader(menu.Close, headerHeight, Theme.Phone.Target, s)
		end
		shut.Size = UDim2.fromOffset(close, close)
		header.Size = UDim2.new(1, 0, 0, tall)
		local room = math.max(close + 2 * menu.CloseMargin, menu.TitleInset)
		heading.Size = UDim2.new(1, -menu.TitleInset - room, 1, 0)
		body.Position = UDim2.fromOffset(0, tall)
		body.Size = UDim2.new(1, 0, 1, -tall)
		return tall
	end

	-- Its size: as tall as the header and the body's contents, shrunk only by scrolling. Its scale: the UI scale
	-- setting times the screen's height over 1080 (at least MinScale), and never wider than the screen allows.
	function fit()
		local screen = card.Parent
		if spring ~= 1 or not (screen and screen:IsA("LayerCollector")) then
			return
		end
		local room = screen.AbsoluteSize
		if room.Y <= 0 then
			return
		end
		local s = KitMaths.menuScale(room.X, room.Y, UiScale.get(), width, menu)
		-- The contents' size is measured after the card's own scale, so take it back out
		local contentHeight = layout.AbsoluteContentSize.Y / fitted + menu.Padding * 2 - menu.Gap / 2
		local tallest = room.Y * menu.ScreenShare / s
		if opts.pinTop then
			local _, room2 = KitMaths.pinned(room.Y, 0, menu)
			tallest = room2 / s
		end
		local top = sizeHeader(s)
		local height = math.min(top + contentHeight, tallest)
		card.Size = UDim2.fromOffset(width, height)
		if opts.pinTop then
			local centre = KitMaths.pinned(room.Y, height * s, menu)
			card.Position = UDim2.new(0.5, 0, 0, centre)
		end
		fitted = s
		scale.Scale = s
		body.ScrollingEnabled = top + contentHeight > tallest
	end
	local touched = Device.changed:Connect(fit)
	card.Destroying:Connect(function()
		touched:Disconnect()
		springs[card] = nil
	end)
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
	card:GetPropertyChangedSignal("Parent"):Connect(fit)
	return {
		card = card,
		header = header,
		title = heading,
		shut = shut,
		body = body,
		content = content,
		fit = fit,
	}
end

-- Shows a shell's card where it sits, springing in about its middle as it fades (Motion.open), or at once with
-- Reduced motion. Closing it, or opening it again, finishes this first.
function Panel.appear(card: CanvasGroup)
	Motion.open(card, springOf(card))
end

-- Hides a shell's card with a quick fade as it shrinks a little (Motion.close), or at once with Reduced motion
function Panel.disappear(card: CanvasGroup)
	Motion.close(card, springOf(card))
end

-- Every panel made, so opening one closes the others
local panels: { Panel } = {}

function Panel.new(playerGui: Instance, name: string, title: string, width: number): Panel
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = Theme.Lobby.PanelDisplayOrder -- an open panel covers the rest of the HUD and the end screen
	-- On a phone no wider than Theme.Phone.MenuWidth, so it's drawn big enough for every target to stay 44 points (M22)
	width = if PhoneHud.get() then math.min(width, Theme.Phone.MenuWidth) else width
	local made = Panel.shell(gui, title, width, { pinTop = true })
	local card = made.card
	card.Visible = false
	local shown = false

	local self: Panel
	local function close()
		if not shown then
			return
		end
		shown = false
		if self.onClose then
			self.onClose()
		end
		Panel.disappear(card)
	end
	local function open()
		if shown then
			return
		end
		for _, other in panels do
			if other ~= self then
				other.close()
			end
		end
		shown = true
		made.body.CanvasPosition = Vector2.zero
		made.fit()
		Panel.appear(card)
		if self.onOpen then
			self.onOpen()
		end
	end

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(made.fit)
	UiScale.onChanged(function()
		made.fit()
	end)
	gui.Parent = playerGui
	made.fit()

	if made.shut then
		made.shut.Activated:Connect(close)
	end
	-- Esc opens Roblox's menu, which the game can't bind, so close as it opens; and on an Escape press if one arrives
	GuiService.MenuOpened:Connect(close)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Escape then
			close()
		end
	end)
	self = {
		gui = gui,
		card = card,
		content = made.content,
		toggle = function()
			if shown then
				close()
			else
				open()
			end
		end,
		open = open,
		close = close,
		isOpen = function(): boolean
			return shown
		end,
	}
	table.insert(panels, self)
	return self
end

-- A section band across the body: the kit's band colour with its name in warm grey capitals
-- A panel's status line (loading, nothing to show, a refusal): sets `label`'s words, fading new words in where it sits
-- (Motion; instant with Reduced motion). Refusals are red, the rest warm grey; the size is Menu.NoticeSize.
function Panel.note(label: TextLabel, text: string, refused: boolean?)
	label.TextSize = menu.NoticeSize
	label.TextColor3 = if refused then kit.Colors.Red else kit.Colors.Grey
	if label.Text == text then
		return
	end
	label.Text = text
	if text ~= "" then
		Motion.run(label, menu.NoteFadeSeconds, function(t: number)
			label.TextTransparency = 1 - t
		end, function()
			label.TextTransparency = 0
		end)
	end
end

-- A button that asks before it spends (GAME_SPEC "The shop"): the first press turns `idle` into `ask`, a second within
-- Menu.ConfirmSeconds shows Menu.SendingText and calls `send`, otherwise it goes back. `before` may refuse the first
-- press with words of its own (like "Need 220 more"), shown for the same time.
function Panel.confirm(made: Ui.KitButton, idle: string, ask: string, send: () -> (), before: (() -> string?)?)
	local asking: { ready: boolean? }? = nil
	local function back(token: {})
		task.delay(menu.ConfirmSeconds, function()
			if asking == token and made.button.Parent then
				asking = nil
				made.button.Text = idle
			end
		end)
	end
	made.button.Activated:Connect(function()
		if asking and asking.ready then
			asking = nil
			made.button.Text = menu.SendingText
			send()
			return
		end
		local token: { ready: boolean? } = {}
		asking = token
		local why = before and before()
		if why then
			made.button.Text = why
		else
			token.ready = true
			made.button.Text = ask
		end
		back(token)
	end)
end

function Panel.band(text: string, parent: Instance, order: number): Frame
	local band = Instance.new("Frame")
	band.Name = "Band"
	band.LayoutOrder = order
	band.Size = UDim2.new(1, 0, 0, menu.Band)
	band.BackgroundColor3 = kit.Colors.Band
	band.BorderSizePixel = 0
	band.Parent = parent
	local label = Panel.text(string.upper(text), band, menu.BandTextSize, kit.Colors.Grey)
	label.Position = UDim2.fromOffset(menu.BandInset, 0)
	label.Size = UDim2.new(1, -2 * menu.BandInset, 1, 0)
	label.TextXAlignment = Enum.TextXAlignment.Left
	return band
end

export type Row = { frame: Frame, title: TextLabel, line: TextLabel, control: Frame, rule: Frame }

-- A setting's row: its bold title over a grey second line at the left, a thin rule under it, and `control`, a frame
-- `controlWidth` wide at its right end for the caller's toggle, slider or button
function Panel.row(title: string, line: string, parent: Instance, order: number, controlWidth: number): Row
	local row = Instance.new("Frame")
	row.Name = "Row"
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, Panel.touch(menu.Row))
	row.BackgroundTransparency = 1
	row.Parent = parent
	local words = UDim2.new(1, -menu.RowInset - controlWidth - menu.Gap, 0, 0)
	local name = Panel.text(title, row, menu.RowTitleSize, kit.Colors.Ink)
	name.Position = UDim2.new(0, menu.RowInset, 0.5, -menu.RowTitleSize + menu.RowTitleDrop)
	name.Size = words + UDim2.fromOffset(0, menu.RowTitleSize)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local second = Panel.text(line, row, menu.RowLineSize, kit.Colors.Grey, true)
	second.Position = UDim2.new(0, menu.RowInset, 0.5, menu.RowLineGap)
	second.Size = words + UDim2.fromOffset(0, menu.RowLineSize + menu.RowLineSlack)
	second.TextXAlignment = Enum.TextXAlignment.Left
	second.TextTruncate = Enum.TextTruncate.AtEnd
	local rule = Instance.new("Frame")
	rule.AnchorPoint = Vector2.new(0, 1)
	rule.Position = UDim2.fromScale(0, 1)
	rule.Size = UDim2.new(1, 0, 0, menu.RowRule)
	rule.BackgroundColor3 = menu.RuleColor
	rule.BorderSizePixel = 0
	rule.Parent = row
	local control = Instance.new("Frame")
	control.Name = "Control"
	control.AnchorPoint = Vector2.new(1, 0.5)
	control.Position = UDim2.fromScale(1, 0.5)
	control.Size = UDim2.new(0, controlWidth, 1, 0)
	control.BackgroundTransparency = 1
	control.Parent = row
	return { frame = row, title = name, line = second, control = control, rule = rule }
end

-- The kit toggle (docs/STYLE.md: Toggle), centred at the right of `parent`: a light track with a square knob, mint
-- on the right when on, ink on the left when off. Returns the button and a function that shows a value.
function Panel.toggle(parent: Instance): (TextButton, (on: boolean) -> ())
	local track = Instance.new("TextButton")
	track.Name = "Toggle"
	track.AnchorPoint = Vector2.new(1, 0.5)
	track.Position = UDim2.fromScale(1, 0.5)
	track.Size = UDim2.fromOffset(menu.ToggleWidth, menu.ToggleHeight)
	track.BackgroundColor3 = Color3.new(1, 1, 1)
	track.BorderSizePixel = 0
	track.AutoButtonColor = false
	track.Text = ""
	track.Parent = parent
	local gradient = Instance.new("UIGradient")
	gradient.Color = kit.Colors.ToggleTrack
	gradient.Rotation = 90
	gradient.Parent = track
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = kit.Colors.Cream
	edge.Thickness = kit.Border
	edge.Parent = track
	local word = Panel.text("", track, menu.ToggleTextSize, kit.Colors.Grey)
	word.Size = UDim2.new(1, -menu.ToggleKnob - 2 * menu.ToggleWordInset, 1, 0)
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0, 0.5)
	knob.Size = UDim2.fromOffset(menu.ToggleKnob, menu.ToggleKnob)
	knob.BorderSizePixel = 0
	knob.Parent = track
	local knobEdge = Instance.new("UIStroke")
	knobEdge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	knobEdge.Color = kit.Colors.MintEdge
	knobEdge.Thickness = menu.ToggleKnobEdge
	knobEdge.Parent = knob
	local inset = (menu.ToggleHeight - menu.ToggleKnob) / 2
	local current: boolean? = nil
	local function show(on: boolean)
		-- Settings.onChanged calls every row's show, so do nothing unless this one's value changed
		if on == current then
			return
		end
		local first = current == nil
		current = on
		local where = if on then UDim2.new(1, -inset - menu.ToggleKnob, 0.5, 0) else UDim2.new(0, inset, 0.5, 0)
		knob.BackgroundColor3 = if on then kit.Colors.Mint else kit.Colors.Ink
		knobEdge.Enabled = on
		word.Text = if on then "ON" else "OFF"
		word.Position = if on
			then UDim2.fromOffset(menu.ToggleWordInset, 0)
			else UDim2.fromOffset(menu.ToggleKnob + menu.ToggleWordInset, 0)
		if first or reduced() then
			knob.Position = where
		else
			TweenService:Create(knob, TweenInfo.new(menu.ToggleSeconds), { Position = where }):Play()
		end
	end
	-- Hover: the track's edge goes tan, so it reads as clickable
	track:GetPropertyChangedSignal("GuiState"):Connect(function()
		edge.Color = if Ui.isLit(track) then kit.Colors.Tan else kit.Colors.Cream
	end)
	if PhoneHud.get() then
		-- The same toggle under a clear button big enough for a thumb
		local hit = Instance.new("TextButton")
		hit.Name = "ToggleHit"
		hit.AnchorPoint = track.AnchorPoint
		hit.Position = track.Position
		hit.Size = UDim2.fromOffset(Panel.touch(menu.ToggleWidth), Panel.touch(menu.ToggleHeight))
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.ZIndex = track.ZIndex + 2
		hit.Parent = parent
		return hit, show
	end
	return track, show
end

-- A mint kit button, for the one main action: the kit button with a mint fill and the kit's pale mint edge
function Panel.mainButton(text: string, parent: Instance): Ui.KitButton
	local made = Ui.kitButton(text, menu.Mint, parent)
	made.button.TextSize = menu.ButtonTextSize
	local edge = made.button:FindFirstChildOfClass("UIStroke")
	if edge then
		edge.Color = menu.MintEdge
	end
	return made
end

-- The tab row (docs/STYLE.md: Tab row): dark tabs in a strip; the hovered tab lightens, the selected one turns
-- cream with ink words, and `onSelect` swaps the content at once. Returns the strip and a function that selects a tab.
function Panel.tabs(
	parent: Instance,
	order: number,
	names: { string },
	onSelect: (index: number) -> ()
): (Frame, (number) -> ())
	local strip = Instance.new("Frame")
	strip.Name = "Tabs"
	strip.LayoutOrder = order
	strip.Size = UDim2.new(1, 0, 0, Panel.touch(menu.TabHeight) + 2 * menu.TabStripPadding)
	strip.BackgroundColor3 = menu.TabStrip
	strip.BorderSizePixel = 0
	strip.Parent = parent
	local inner = Instance.new("UIPadding")
	inner.PaddingLeft = UDim.new(0, menu.TabStripPadding)
	inner.PaddingTop = UDim.new(0, menu.TabStripPadding)
	inner.Parent = strip
	Panel.stack(strip, menu.TabStripPadding, true)
	local tabs: { TextButton } = {}
	local selected = 1
	local function paint(i: number)
		local tab = tabs[i]
		if i == selected then
			tab.BackgroundColor3 = kit.Colors.Cream
			tab.TextColor3 = kit.Colors.Ink
		else
			tab.BackgroundColor3 = if Ui.isLit(tab) then menu.TabHover else menu.TabIdle
			tab.TextColor3 = menu.TabText
		end
	end
	local function choose(index: number)
		selected = index
		for i in tabs do
			paint(i)
		end
		onSelect(index)
	end
	for i, name in names do
		local tab = Instance.new("TextButton")
		tab.Name = name
		tab.LayoutOrder = i
		tab.Size = UDim2.fromOffset(menu.TabWidth, Panel.touch(menu.TabHeight))
		tab.BorderSizePixel = 0
		tab.AutoButtonColor = false
		tab.FontFace = Theme.Font
		tab.TextSize = menu.TabTextSize
		tab.Text = name
		tab.Parent = strip
		tabs[i] = tab
		tab:GetPropertyChangedSignal("GuiState"):Connect(function()
			paint(i)
		end)
		tab.Activated:Connect(function()
			choose(i)
		end)
	end
	choose(1)
	return strip, choose
end

-- A filter's small tab, for a row of them (Panel.filterRow): dark, lighter while hovered, cream with ink words when
-- `show(true)` marks it chosen
function Panel.filterTab(
	text: string,
	parent: Instance,
	order: number,
	width: number
): (TextButton, (on: boolean) -> ())
	local tab = Instance.new("TextButton")
	tab.Name = text
	tab.LayoutOrder = order
	tab.Size = UDim2.fromOffset(width, Panel.touch(menu.FilterHeight))
	tab.BorderSizePixel = 0
	tab.AutoButtonColor = false
	tab.FontFace = Theme.Font
	tab.TextSize = menu.FilterTextSize
	tab.Text = text
	tab.Parent = parent
	local chosen = false
	local function paint()
		tab.BackgroundColor3 = if chosen then kit.Colors.Cream elseif Ui.isLit(tab) then menu.TabHover else menu.TabIdle
		tab.TextColor3 = if chosen then kit.Colors.Ink else menu.TabText
	end
	tab:GetPropertyChangedSignal("GuiState"):Connect(paint)
	paint()
	return tab, function(on: boolean)
		chosen = on
		paint()
	end
end

-- The row filter tabs sit in, side by side
function Panel.filterRow(parent: Instance, order: number): Frame
	local strip = Instance.new("Frame")
	strip.Name = "Filters"
	strip.LayoutOrder = order
	strip.Size = UDim2.new(1, 0, 0, Panel.touch(menu.FilterHeight))
	strip.BackgroundTransparency = 1
	strip.Parent = parent
	Panel.stack(strip, menu.TabStripPadding, true)
	return strip
end

-- The tooltip showing now, if any, and what it explains
local tip: { target: GuiObject, card: TextLabel, following: RBXScriptConnection }? = nil

local function hideTip()
	if tip then
		tip.following:Disconnect()
		tip.card:Destroy()
		tip = nil
	end
end

-- Whether all of `target`'s middle can be seen: every parent up to the screen shows, and a scrolling body isn't hiding it
local function inSight(target: GuiObject): boolean
	local middle = target.AbsolutePosition + target.AbsoluteSize / 2
	local at: Instance? = target
	while at and at:IsA("GuiObject") do
		if not at.Visible then
			return false
		elseif at:IsA("ScrollingFrame") then
			local top = at.AbsolutePosition.Y
			if middle.Y < top or middle.Y > top + at.AbsoluteSize.Y then
				return false
			end
		end
		at = at.Parent
	end
	return at ~= nil and at:IsA("ScreenGui") and at.Enabled
end

-- The kit tooltip (docs/STYLE.md: Tooltip): while the mouse is over `target`, `text` on a small cream card over it with
-- a pointer toward it. It goes with the mouse, and when its target does. Mouse only: a finger would cover it.
function Panel.tooltip(target: GuiObject, text: string)
	target.MouseEnter:Connect(function()
		local screen = target:FindFirstAncestorWhichIsA("ScreenGui")
		if not screen or not UserInputService.MouseEnabled then
			return
		end
		hideTip()
		local look = kit.Tooltip
		local s = UiScale.get() * math.max(screen.AbsoluteSize.Y / menu.DesignHeight, menu.MinScale)
		local card = Instance.new("TextLabel")
		card.Name = "Tooltip"
		card.AutomaticSize = Enum.AutomaticSize.X
		card.Size = UDim2.fromOffset(0, look.Height * s)
		card.BackgroundColor3 = kit.Colors.Cream
		card.BorderSizePixel = 0
		card.FontFace = kit.LineFont
		card.TextSize = look.TextSize * s
		card.TextColor3 = kit.Colors.Ink
		card.Text = text
		card.ZIndex = menu.TipZ + 1
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, menu.TipPadding * s)
		padding.PaddingRight = padding.PaddingLeft
		padding.Parent = card
		-- An ink edge and pointer, so a cream tooltip shows on a cream panel
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Color = kit.Colors.Ink
		edge.Thickness = menu.TipEdge
		edge.Parent = card
		-- A square turned on its corner, half behind the card
		local pointer = Instance.new("Frame")
		pointer.AnchorPoint = Vector2.new(0.5, 0.5)
		pointer.Rotation = 45
		pointer.Size = UDim2.fromOffset(look.Pointer * s * math.sqrt(2), look.Pointer * s * math.sqrt(2))
		pointer.BackgroundColor3 = kit.Colors.Ink
		pointer.BorderSizePixel = 0
		pointer.ZIndex = menu.TipZ
		pointer.Parent = card
		card.Parent = screen
		local function follow()
			if not inSight(target) then
				hideTip()
				return
			end
			local from = target.AbsolutePosition - screen.AbsolutePosition
			local size = card.AbsoluteSize
			local x, y, point, under = KitMaths.tip(
				{ x = from.X, y = from.Y, width = target.AbsoluteSize.X, height = target.AbsoluteSize.Y },
				size.X,
				size.Y,
				(look.Pointer + menu.TipGap) * s,
				menu.TipMargin,
				2 * look.Pointer * s,
				screen.AbsoluteSize.X
			)
			card.Position = UDim2.fromOffset(x, y)
			-- The card's own padding shifts what's inside it
			pointer.Position = UDim2.new(0, point - menu.TipPadding * s, if under then 0 else 1, 0)
		end
		tip = { target = target, card = card, following = RunService.RenderStepped:Connect(follow) }
		follow()
	end)
	target.MouseLeave:Connect(function()
		if tip and tip.target == target then
			hideTip()
		end
	end)
end

-- The kit ribbon (docs/STYLE.md: Ribbon): a cream card with a cut ribbon tail each side, `title` in bold over a grey
-- one-line `reason`, `width` wide with its tails and `height` tall. Words too long shrink to fit.
function Panel.ribbon(parent: Instance, title: string, reason: string, width: number, height: number): Frame
	local look = menu.Ribbon
	local holder = Instance.new("Frame")
	holder.Name = "Ribbon"
	holder.Size = UDim2.fromOffset(width, height)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	-- Each tail is two squares, each with its outer corner nearest the middle cut away corner to corner, so together
	-- they end in a V. Turn is the way that corner lies.
	for _, side in { { x = 0, top = 135, foot = 225 }, { x = 1, top = 45, foot = 315 } } do
		for half, turn in { side.top, side.foot } do
			local tail = Instance.new("Frame")
			tail.Name = "Tail"
			tail.AnchorPoint = Vector2.new(side.x, if half == 1 then 1 else 0)
			tail.Position = UDim2.fromScale(side.x, 0.5)
			tail.Size = UDim2.fromOffset(look.Tail, look.Tail)
			tail.BackgroundColor3 = look.TailColor
			tail.BorderSizePixel = 0
			tail.ZIndex = 3
			tail.Parent = holder
			local cut = Instance.new("UIGradient")
			cut.Rotation = turn
			cut.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.499, 0),
				NumberSequenceKeypoint.new(0.501, 1),
				NumberSequenceKeypoint.new(1, 1),
			})
			cut.Parent = tail
		end
	end
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Position = UDim2.fromOffset(look.Tail, 0)
	card.Size = UDim2.new(1, -2 * look.Tail, 1, 0)
	card.BackgroundColor3 = kit.Colors.CreamWhite
	card.BorderSizePixel = 0
	card.ZIndex = 4
	card.Parent = holder
	local edge = Instance.new("UIStroke")
	edge.Color = kit.Colors.Tan
	edge.Thickness = look.Edge
	edge.Parent = card
	local function words(text: string, size: number, color: Color3, regular: boolean, top: number)
		local label = Panel.text(text, card, size, color, regular)
		label.Position = UDim2.new(0, look.Inset, 0.5, top)
		label.Size = UDim2.new(1, -2 * look.Inset, 0, size + 2)
		label.TextScaled = true
		label.ZIndex = 5
		local most = Instance.new("UITextSizeConstraint")
		most.MaxTextSize = size
		most.Parent = label
	end
	words(title, look.TitleSize, kit.Colors.Ink, false, -look.TitleSize)
	words(reason, look.ReasonSize, kit.Colors.Grey, true, look.ReasonDrop)
	return holder
end

return Panel
