--!strict
-- The first-join tutorial on this screen (GAME_SPEC "First join: the tutorial", docs/TUTORIAL.md). The server runs it
-- (Server/TutorialService); this screen only asks and draws. Once the opening's Play is pressed it says "ready", and
-- while the player is in their room (the InTutorial attribute) it reports F and spin, display progress only. Each
-- step from the server shows on a kit tip card at the bottom, just left of the ability bar, in the band the top-down
-- view keeps clear under the table, so it never covers the felt: "STEP 2 OF 8" and a row of step squares over the
-- tip. A note (the 8's retry) goes on the banner. A quiet dark Skip button sits where Leave does. The lobby's row and
-- the Play panel are already hidden here, since the server marks the room's table as joined. `nil` from the server
-- ends it: the card and Skip go.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Banner = require(script.Parent.Banner)
local Card = require(script.Parent.Card)
local Device = require(script.Parent.Device)
local Intro = require(script.Parent.Intro)
local Panel = require(script.Parent.Panel)
local PhoneHud = require(script.Parent.PhoneHud)
local Settings = require(script.Parent.Settings)
local Spin = require(script.Parent.Spin)
local Ui = require(script.Parent.Ui)
local UiScale = require(script.Parent.UiScale)

local Tutorial = {}

local look = Theme.Tutorial
local kit = Theme.Kit
local player = Players.LocalPlayer

local function inTutorial(): boolean
	return player:GetAttribute("InTutorial") == true
end

-- Sending: at most one event per Config.Tutorial.EventCooldown, as the server allows. Events that can't go yet wait
-- in order, each name once, and go one per cooldown.
local lastSent = -math.huge
local queue: { string } = {}
local flushing = false

local function flush()
	if flushing then
		return
	end
	flushing = true
	task.spawn(function()
		while #queue > 0 do
			local wait = lastSent + Config.Tutorial.EventCooldown - os.clock()
			if wait > 0 then
				task.wait(wait)
			end
			local event = table.remove(queue, 1) :: string
			lastSent = os.clock()
			Remotes.Tutorial:FireServer(event)
		end
		flushing = false
	end)
end

local function send(event: string)
	if not table.find(queue, event) then
		table.insert(queue, event)
	end
	flush()
end

-- The screen's pieces, once built
type Screen = {
	gui: ScreenGui,
	holder: Frame,
	card: CanvasGroup,
	step: TextLabel,
	squares: Frame,
	tip: TextLabel,
	padding: UIPadding,
	row: Frame,
	list: UIListLayout,
	stack: UIListLayout,
	skipGui: ScreenGui,
	skip: Frame,
	-- Under the tip on a step that only needs reading: its click is the step done
	next: Frame,
}
local screen: Screen? = nil
local fade: Tween? = nil
-- Screen pixels per design pixel, from the screen's height and the UI scale setting
local pixels = 1
-- The tip's width in pixels, and a count so only the latest measurement lands
local tipWidth = 1
local fits = 0

-- Sizes the tip to its wrapped lines, measured once its font has loaded
local function fitTip()
	local made = screen
	if not made then
		return
	end
	fits += 1
	local mine = fits
	local params = Instance.new("GetTextBoundsParams")
	params.Text = made.tip.Text
	params.Font = made.tip.FontFace
	params.Size = made.tip.TextSize
	params.Width = tipWidth
	task.spawn(function()
		local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
		if ok and mine == fits then
			made.tip.Size = UDim2.new(1, 0, 0, math.ceil(bounds.Y))
		end
	end)
end

-- Where the card sits and how wide: its right edge just left of the ability bar, its bottom level with the squares,
-- narrower if a small window would push it onto the gear and the Test button at the bottom left. On a phone, where
-- the squares are in the right column, it's in the middle of the bottom instead, over the hints and the near rail, as
-- wide as the jump button allows, with a Next button big enough for a thumb.
local function place()
	local made = screen
	if not made then
		return
	end
	local size = made.gui.AbsoluteSize
	-- Sized in pixels here rather than with a UIScale: wrapped text under a UIScale sizes itself wrong and is cut off
	local phone = PhoneHud.get()
	local sizes = Theme.Phone
	local scale = if phone then sizes.TipScale * phone.uiScale else size.Y / look.DesignHeight * UiScale.get()
	pixels = scale
	local right = size.X / 2 - (Theme.Abilities.BarWidth / 2 + look.BarGap) * scale
	local leftmost = (3 * Theme.Ui.Padding + Theme.Ui.ButtonHeight + Theme.Ui.TestButtonWidth) * UiScale.get()
	local width = math.max(math.min(look.CardWidth * scale, right - leftmost), 1)
	if phone then
		width = math.max(size.X - 2 * sizes.TipSide, 1)
		right = size.X - sizes.TipSide
	end
	made.holder.Position = UDim2.new(0, right, 1, if phone then -sizes.EdgePad else -look.BottomMargin * scale)
	made.holder.Size = UDim2.fromOffset(width, 0)
	local pad = UDim.new(0, math.round(look.Padding * scale))
	tipWidth = math.max(width - 2 * pad.Offset, 1)
	made.padding.PaddingLeft, made.padding.PaddingRight = pad, pad
	made.padding.PaddingTop, made.padding.PaddingBottom = pad, pad
	made.stack.Padding = UDim.new(0, math.round(look.LineGap * scale))
	made.list.Padding = UDim.new(0, math.max(math.round(look.StepSquareGap * scale), 1))
	made.row.Size = UDim2.new(1, 0, 0, math.round(look.StepTextSize * scale))
	made.step.TextSize = math.round(look.StepTextSize * scale)
	made.tip.TextSize = math.round(look.TipTextSize * scale)
	made.next.Size = if phone
		then UDim2.fromOffset(look.NextWidth, sizes.Target)
		else UDim2.fromOffset(math.round(look.NextWidth * scale), math.round(look.NextHeight * scale))
	local side = math.max(math.round(look.StepSquare * scale), 2)
	for _, square in made.squares:GetChildren() do
		if square:IsA("Frame") then
			square.Size = UDim2.fromOffset(side, side)
			local edge = square:FindFirstChildOfClass("UIStroke")
			if edge then
				edge.Thickness = math.max(math.round(look.StepCurrentEdge * scale), 1)
			end
		end
	end
	-- Skip where Leave sits at a table (Leave hides in the tutorial), so the top bar already keeps clear of it
	local ui = Theme.Ui
	if phone then
		local margin = (sizes.SideColumn - sizes.ColumnButton) / 2 * phone.uiScale
		made.skip.Position = UDim2.new(1, -margin, 0, sizes.ColumnTop)
	else
		made.skip.Position = UDim2.new(1, -ui.Padding, 0, ui.Padding)
	end
	made.skip.Size = UDim2.fromOffset(if phone then sizes.ColumnButton else ui.LeaveButtonWidth, ui.ButtonHeight)
	fitTip()
end

-- The step squares: one per step, mint up to the current one, dark after
local function drawSquares(squares: Frame, step: number, of: number)
	for _, child in squares:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for i = 1, of do
		local square = Instance.new("Frame")
		square.LayoutOrder = i
		local side = math.max(math.round(look.StepSquare * pixels), 2)
		square.Size = UDim2.fromOffset(side, side)
		square.BackgroundColor3 = if i <= step then look.StepDone else look.StepLeft
		square.BorderSizePixel = 0
		if i == step then
			-- The current step: an ink outline drawn inside the square, so the row keeps its spacing
			local edge = Instance.new("UIStroke")
			edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			edge.BorderStrokePosition = Enum.BorderStrokePosition.Inner
			edge.Color = look.StepCurrentEdgeColor
			edge.Thickness = math.max(math.round(look.StepCurrentEdge * pixels), 1)
			edge.Parent = square
		end
		square.Parent = squares
	end
end

local function build(playerGui: Instance): Screen
	local gui = Instance.new("ScreenGui")
	gui.Name = "TutorialTip"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = look.DisplayOrder
	gui.Enabled = false

	-- The holder is anchored at its bottom right and grows upward with the tip's lines
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(1, 1)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	holder.BackgroundTransparency = 1
	holder.Parent = gui

	local card = Instance.new("CanvasGroup")
	card.Size = UDim2.fromScale(1, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.Active = true -- a click on it never starts a shot
	Card.style(card, false, true)
	card.BackgroundColor3 = kit.Colors.Cream
	card.Parent = holder
	-- The contents in their own frame, so the layout leaves the brackets and dots alone
	local body = Instance.new("Frame")
	body.Size = UDim2.fromScale(1, 0)
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.BackgroundTransparency = 1
	body.ZIndex = 3
	body.Parent = card
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, look.Padding)
	padding.PaddingRight = padding.PaddingLeft
	padding.PaddingTop = padding.PaddingLeft
	padding.PaddingBottom = padding.PaddingLeft
	padding.Parent = body
	local stack = Panel.stack(body, look.LineGap)

	-- "STEP 2 OF 8" at the left, the step squares at the right
	local row = Instance.new("Frame")
	row.LayoutOrder = 1
	row.Size = UDim2.new(1, 0, 0, look.StepTextSize)
	row.BackgroundTransparency = 1
	row.Parent = body
	local step = Panel.text("", row, look.StepTextSize, kit.Colors.Grey)
	step.Size = UDim2.fromScale(0.5, 1)
	step.TextXAlignment = Enum.TextXAlignment.Left
	step.ZIndex = 3
	local squares = Instance.new("Frame")
	squares.AnchorPoint = Vector2.new(1, 0.5)
	squares.Position = UDim2.fromScale(1, 0.5)
	squares.Size = UDim2.fromScale(0.5, 1)
	squares.BackgroundTransparency = 1
	squares.Parent = row
	local list = Panel.stack(squares, look.StepSquareGap, true)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.VerticalAlignment = Enum.VerticalAlignment.Center

	local tip = Panel.text("", body, look.TipTextSize, kit.Colors.Ink)
	tip.LayoutOrder = 2
	tip.Size = UDim2.fromScale(1, 0)
	-- Its height is measured (fitTip) once the font has loaded: AutomaticSize measures before, and cuts lines off
	tip.TextWrapped = true
	tip.TextXAlignment = Enum.TextXAlignment.Left
	tip.ZIndex = 3
	local nextButton = Ui.kitButton("Next", nil, body)
	nextButton.holder.LayoutOrder = 3
	nextButton.holder.Visible = false
	nextButton.button.Activated:Connect(function()
		if inTutorial() and nextButton.holder.Visible then
			-- Once per step: the next step's card shows it again if that one needs reading too
			nextButton.holder.Visible = false
			send("ack")
		end
	end)
	gui.Parent = playerGui

	-- Skip: a quiet dark kit button in Leave's row, on its own screen with the UI scale, like Leave's
	local skipGui = Instance.new("ScreenGui")
	skipGui.Name = "TutorialSkip"
	skipGui.ResetOnSpawn = false
	skipGui.IgnoreGuiInset = true
	skipGui.DisplayOrder = look.DisplayOrder
	skipGui.Enabled = false
	local skip = Ui.kitButton("Skip", nil, skipGui)
	skip.holder.AnchorPoint = Vector2.new(1, 0)
	skip.holder.Size = UDim2.fromOffset(Theme.Ui.LeaveButtonWidth, Theme.Ui.ButtonHeight)
	skip.button.Activated:Connect(function()
		if inTutorial() then
			send("skip")
		end
	end)
	skipGui.Parent = playerGui
	UiScale.apply(skipGui)

	return {
		gui = gui,
		holder = holder,
		card = card,
		step = step,
		squares = squares,
		tip = tip,
		padding = padding,
		row = row,
		list = list,
		stack = stack,
		skipGui = skipGui,
		skip = skip.holder,
		next = nextButton.holder,
	}
end

-- Shows a step: the card fades in on a new step, at once with the Reduced motion camera
local shownStep: number? = nil
local function show(step: number, of: number, tip: string, ack: boolean?)
	local made = screen
	if not made then
		return
	end
	made.next.Visible = ack == true
	made.step.Text = `STEP {step} OF {of}`
	made.tip.Text = tip
	fitTip()
	drawSquares(made.squares, step, of)
	made.gui.Enabled = true
	made.skipGui.Enabled = true
	if step ~= shownStep then
		shownStep = step
		if fade then
			fade:Cancel()
			fade = nil
		end
		if Settings.get().shotCamera == "reduced" then
			made.card.GroupTransparency = 0
		else
			made.card.GroupTransparency = 1
			local tween = TweenService:Create(
				made.card,
				TweenInfo.new(look.TipFadeIn, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ GroupTransparency = 0 }
			)
			fade = tween
			tween:Play()
		end
	end
end

local function hide()
	shownStep = nil
	if fade then
		fade:Cancel()
		fade = nil
	end
	local made = screen
	if made then
		made.gui.Enabled = false
		made.skipGui.Enabled = false
	end
end

-- Something this screen did that a lesson waits for (the ability course: selecting and deselecting an ability, which
-- only this screen knows about). Display progress only: the server moves on only for the current step's own event.
function Tutorial.report(event: string)
	if inTutorial() then
		send(event)
	end
end

function Tutorial.start(playerGui: Instance)
	screen = build(playerGui)
	local made = screen :: Screen
	made.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	UiScale.onChanged(place)
	PhoneHud.follow(place)
	place()

	Remotes.Tutorial.OnClientEvent:Connect(
		function(step: number?, of: number?, tip: string?, note: string?, ack: boolean?, touchTip: string?)
			if typeof(step) ~= "number" or typeof(of) ~= "number" or typeof(tip) ~= "string" then
				hide()
				return
			end
			-- By touch, the tip's own wording where it has one: no keys or mouse
			local words = if Device.isTouch() and typeof(touchTip) == "string" then touchTip else tip
			show(step, of, words, ack == true)
			if typeof(note) == "string" and note ~= "" then
				Banner.show(note, look.NoteSeconds)
			end
		end
	)
	-- Out of the room by any road (Skip, the end, a reset): the card goes with it
	player:GetAttributeChangedSignal("InTutorial"):Connect(function()
		if not inTutorial() then
			hide()
		end
	end)

	-- F switches the view: the F step's progress, display only (the phones' View button reports it in ShotController)
	-- ShotController binds F with ContextActionService, which marks it processed, so only typing in a text box is skipped
	UserInputService.InputBegan:Connect(function(input: InputObject)
		local typing = UserInputService:GetFocusedTextBox() ~= nil
		if not typing and input.KeyCode == Enum.KeyCode.F and inTutorial() then
			send("viewToggled")
		end
	end)
	-- Spin chosen: once per burst of changes (a drag sets it many times), once the changes stop for a cooldown. The
	-- reset to the centre after a shot isn't a choice, so a centred point never counts.
	local changes = 0
	Spin.onChanged(function(top: number, side: number)
		changes += 1
		local mine = changes
		task.delay(Config.Tutorial.EventCooldown, function()
			if changes == mine and inTutorial() and (top ~= 0 or side ~= 0) then
				send("spinSet")
			end
		end)
	end)

	-- Ready once the opening's Play is pressed (at once if it already was, or never ran)
	Intro.onDone(function()
		send("ready")
	end)
end

return Tutorial
