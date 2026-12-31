--!strict
-- Your 2 ability squares, bottom center of the screen whenever you're at a table, in either view, on the UI kit
-- (docs/STYLE.md: Ability squares): side by side, each an opaque dark tile with a cream border and its key, 1 or 2, on
-- a kit key tab mostly inside its bottom edge, holding the ability's icon when you have one. Your ability bar sits
-- under them, a dark box with 4 segments filling mint toward your next ability, with a "+4" for each fill, and a moving
-- rainbow while it's full with both slots taken. While you pick a target that square is outlined in gold with an ink
-- ring, the squares dim while you can't use one, and a kit badge above them says why a target was refused. Clicking a
-- square does what its key does (onPress). Sized for a 1080-pixel-high screen and scaled to the real one. Hud fills
-- the squares and bar from ItemsChanged; ShotController sets picking, usable and the refusal.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local ItemIcons = require(script.Parent.ItemIcons)
local Motion = require(script.Parent.Motion)
local PhoneHud = require(script.Parent.PhoneHud)
local Ui = require(script.Parent.Ui)
local UiScale = require(script.Parent.UiScale)

local ItemSlots = {}

type Square = { button: TextButton, outline: UIStroke, ink: Frame, icon: Frame, veil: Frame, tab: TextLabel }

-- Everything, once it's built
local gui: ScreenGui? = nil
local squares: { Square } = {}
local abilityBar: Ui.AbilityBar? = nil
-- A phone's bar, as wide as the one column its squares stand in
local phoneBar: Ui.AbilityBar? = nil
local refusalBox: Frame? = nil
local refusalLabel: TextLabel? = nil
-- What a click on a square does, given its slot: the same as pressing its key
local pressed: ((slot: number) -> ())? = nil
-- What each square holds, and the state ShotController last set, so nothing is redrawn when nothing changed
local held: { string | false } = {}
local shownState: string? = nil

local look = Theme.Abilities

-- How tall the squares and bar stand above the screen's bottom edge, in real pixels, for the top-down view to keep
-- clear
function ItemSlots.reserve(screenHeight: number): number
	local phone = PhoneHud.get()
	if phone then
		return phone.bottomBand
	end
	local scale = screenHeight / look.DesignHeight * UiScale.get()
	return (look.BottomMargin + look.SlotSize + look.BarGap + look.BarBoxHeight) * scale + Theme.Ui.Padding
end

local function square(parent: Frame, slot: number, x: number): Square
	local button = Instance.new("TextButton")
	button.Text = ""
	button.AutoButtonColor = false
	button.Position = UDim2.fromOffset(x, 0)
	button.Size = UDim2.fromOffset(look.SlotSize, look.SlotSize)
	button.BackgroundColor3 = Theme.Colors.AbilityTile
	button.BorderSizePixel = 0
	button.Parent = parent
	button.Activated:Connect(function()
		if pressed then
			pressed(slot)
		end
	end)
	-- The cream border, turning gold and thicker while this square picks a target
	local outline = Instance.new("UIStroke")
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outline.Color = Theme.Colors.AbilityTileEdge
	outline.Thickness = look.TileEdge
	outline.Parent = button
	-- The ink ring just outside the gold, so it reads on the felt and the cream cards alike
	local ink = Instance.new("Frame")
	ink.AnchorPoint = Vector2.new(0.5, 0.5)
	ink.Position = UDim2.fromScale(0.5, 0.5)
	ink.Size = UDim2.new(1, 2 * look.PickEdge, 1, 2 * look.PickEdge)
	ink.BackgroundTransparency = 1
	ink.Visible = false
	ink.Parent = button
	local inkLine = Instance.new("UIStroke")
	inkLine.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	inkLine.Color = Theme.Colors.AbilityPickingEdge
	inkLine.Thickness = look.PickInk
	inkLine.Parent = ink
	local icon = Instance.new("Frame")
	icon.Position = UDim2.fromOffset(look.IconInset, look.IconInset)
	icon.Size = UDim2.new(1, -2 * look.IconInset, 1, -2 * look.IconInset)
	icon.BackgroundTransparency = 1
	icon.Parent = button
	local veil = Instance.new("Frame")
	veil.Size = UDim2.fromScale(1, 1)
	veil.BackgroundColor3 = Theme.Colors.AbilityTile
	veil.BackgroundTransparency = look.DimTransparency
	veil.BorderSizePixel = 0
	veil.ZIndex = 2
	veil.Visible = false
	veil.Parent = button
	-- The key on a kit key tab, most of it inside the square's bottom edge
	local tab = Ui.keyTab(tostring(slot), button, look.KeyTab, look.KeyTabTextSize)
	tab.AnchorPoint = Vector2.new(0.5, look.KeyTabInside)
	tab.Position = UDim2.fromScale(0.5, 1)
	return { button = button, outline = outline, ink = ink, icon = icon, veil = veil, tab = tab }
end

-- Builds the squares, the bar and the refusal badge on their own screen, hidden until you're at a table
function ItemSlots.build(playerGui: Instance)
	local screen = Instance.new("ScreenGui")
	screen.Name = "AbilitySlots"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true -- measured from the screen's real bottom, like the top-down view's reserves
	screen.Enabled = false
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 1)
	box.Position = UDim2.new(0.5, 0, 1, -look.BottomMargin)
	box.Size = UDim2.fromOffset(look.BarWidth, look.SlotSize + look.BarGap + look.BarBoxHeight)
	box.BackgroundTransparency = 1
	box.Parent = screen
	local scale = Instance.new("UIScale")
	scale.Parent = box
	local function fit()
		local phone = PhoneHud.get()
		if phone then
			scale.Scale = phone.slots * phone.uiScale
			box.Position = UDim2.new(1, -phone.sideColumn / 2, 0, phone.slotsTop)
			return
		end
		scale.Scale = screen.AbsoluteSize.Y / look.DesignHeight * UiScale.get()
		box.Position = UDim2.new(0.5, 0, 1, -look.BottomMargin)
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	UiScale.onChanged(fit)

	local across = 2 * look.SlotSize + look.SlotGap
	local left = (look.BarWidth - across) / 2
	squares = {}
	for slot = 1, Config.Items.Slots do
		squares[slot] = square(box, slot, left + (slot - 1) * (look.SlotSize + look.SlotGap))
	end

	-- The bar, in segments of Config.Items.BarPoints / BarSegments points each
	local bar = Ui.abilityBar(box, look.BarWidth, look.BarBoxHeight, look.BarPadding, look.BarTrackGap)
	bar.frame.Position = UDim2.fromOffset(0, look.SlotSize + look.BarGap)
	abilityBar = bar
	-- In the box's units, which a phone's squares are drawn at Slot / SlotSize of
	local units = look.SlotSize / Theme.Phone.Slot
	local gapUnits = Theme.Phone.SlotGap * units
	local narrow = Ui.abilityBar(box, look.SlotSize, Theme.Phone.SlotBar * units, look.BarPadding, look.BarTrackGap)
	narrow.frame.Position = UDim2.fromOffset(0, 2 * (look.SlotSize + gapUnits))
	narrow.frame.Visible = false
	phoneBar = narrow

	-- Why a target was refused, just above the squares: a kit badge, a dark box with a red-pink square and the reason
	local badge = Instance.new("Frame")
	badge.AnchorPoint = Vector2.new(0.5, 1)
	badge.Position = UDim2.new(0.5, 0, 0, -look.RefusalGap)
	badge.Size = UDim2.fromOffset(0, look.BadgeHeight)
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.BackgroundColor3 = Theme.Colors.RefusalBox
	badge.BorderSizePixel = 0
	badge.Visible = false
	badge.Parent = box
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, look.BadgePadding)
	padding.PaddingRight = padding.PaddingLeft
	padding.Parent = badge
	local line = Instance.new("UIListLayout")
	line.FillDirection = Enum.FillDirection.Horizontal
	line.VerticalAlignment = Enum.VerticalAlignment.Center
	line.SortOrder = Enum.SortOrder.LayoutOrder
	line.Padding = UDim.new(0, look.BadgePadding)
	line.Parent = badge
	local mark = Instance.new("Frame")
	mark.Size = UDim2.fromOffset(look.BadgeSquare, look.BadgeSquare)
	mark.BackgroundColor3 = Theme.Colors.RefusalSquare
	mark.BorderSizePixel = 0
	mark.Parent = badge
	local note = Ui.label("", badge)
	note.LayoutOrder = 1
	note.Size = UDim2.fromScale(0, 1)
	note.AutomaticSize = Enum.AutomaticSize.X
	note.TextSize = look.BadgeTextSize
	note.TextColor3 = Theme.Colors.RefusalText
	refusalBox, refusalLabel = badge, note
	-- On a phone: squares big enough for a thumb whatever the screen's height, one over the other in the right column so
	-- the table gets the height, no key tabs (there are no keys), and the badge beside them, a size bigger than the
	-- squares' scale would make it
	local badgeScale = Instance.new("UIScale")
	badgeScale.Parent = badge
	PhoneHud.follow(function(phone)
		box.AnchorPoint = Vector2.new(0.5, if phone then 0 else 1)
		box.Size = if phone
			then UDim2.fromOffset(look.SlotSize, 2 * (look.SlotSize + gapUnits) + Theme.Phone.SlotBar * units)
			else UDim2.fromOffset(look.BarWidth, look.SlotSize + look.BarGap + look.BarBoxHeight)
		fit()
		badge.AnchorPoint = if phone then Vector2.new(1, 0) else Vector2.new(0.5, 1)
		badge.Position = if phone then UDim2.fromOffset(-gapUnits, 0) else UDim2.new(0.5, 0, 0, -look.RefusalGap)
		badgeScale.Scale = if phone then phone.badge else 1
		bar.frame.Visible = phone == nil
		narrow.frame.Visible = phone ~= nil
		for slot, sq in squares do
			sq.tab.Visible = phone == nil
			sq.button.Position = if phone
				then UDim2.fromOffset(0, (slot - 1) * (look.SlotSize + gapUnits))
				else UDim2.fromOffset(left + (slot - 1) * (look.SlotSize + look.SlotGap), 0)
		end
	end)

	screen.Parent = playerGui
	fit()
	gui = screen
	held, shownState = {}, nil
end

-- Shows the squares and bar while this player is at a table, joined or playing, in either view; never in the
-- tutorial's pool course, which has no abilities (they come in the ability course after it)
local atTableNow = false
local function showSquares()
	if gui then
		gui.Enabled = atTableNow and Players.LocalPlayer:GetAttribute("TutorialCourse") ~= "pool"
	end
end
Players.LocalPlayer:GetAttributeChangedSignal("TutorialCourse"):Connect(showSquares)

function ItemSlots.setAtTable(atTable: boolean)
	atTableNow = atTable
	showSquares()
end

-- A "+4" that rises from the bar's end and fades, so you learn what fills it
local function pop(points: number)
	local phone = PhoneHud.get()
	local bar = if phone then phoneBar else abilityBar
	if not bar then
		return
	end
	-- Off the bar's right end, or its left on a phone, where the screen's edge is at the right
	local from, away = if phone then 0 else 1, if phone then -Theme.Ui.Padding / 2 else Theme.Ui.Padding / 2
	local label = Ui.label(`+{points}`, bar.frame)
	label.AnchorPoint = Vector2.new(1 - from, 0.5)
	label.Position = UDim2.new(from, away, 0.5, 0)
	-- As readable as the refusal badge on a phone, where the squares' scale is small
	local textSize = Theme.Ui.ItemPopTextSize * (if phone then phone.badge else 1)
	label.Size = UDim2.fromOffset(0, textSize)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.TextSize = textSize
	label.TextColor3 = Theme.Colors.AbilityFill
	local edge = Instance.new("UIStroke")
	edge.Color = Theme.Colors.Text
	edge.Parent = label
	-- It springs in where it starts (Motion.pop), then rises and fades over the rest of ItemPopSeconds; with Reduced
	-- motion it only fades
	local popIn = math.min(Theme.Motion.ItemPopIn, Theme.Ui.ItemPopSeconds)
	local grow = Instance.new("UIScale")
	grow.Parent = label
	Motion.pop(grow, 0, popIn)
	local info = TweenInfo.new(Theme.Ui.ItemPopSeconds - popIn, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local rise = if Motion.reduced() then label.Position else UDim2.new(from, away, 0.5, -Theme.Ui.ItemPopRise)
	local fades = {
		TweenService:Create(label, info, { Position = rise, TextTransparency = 1 }),
		TweenService:Create(edge, info, { Transparency = 1 }),
	}
	task.delay(popIn, function()
		if label.Parent then
			for _, fade in fades do
				fade:Play()
			end
		end
	end)
	task.delay(Theme.Ui.ItemPopSeconds, label.Destroy, label)
end

-- Fills the squares and the bar from ItemsChanged: your slots (each an ability's name, or false when empty), your
-- bar's points and the pops just earned. Nil empties them, as before a game.
function ItemSlots.showItems(slots: { string | false }?, points: number?, pops: { number }?)
	for slot, sq in squares do
		local item = if slots and slots[slot] then slots[slot] :: string else nil
		held[slot] = item or false
		ItemIcons.draw(item or "", sq.icon)
	end
	-- Full only while both slots are taken: otherwise the item would have arrived
	local full = (points or 0) >= Config.Items.BarPoints
	if abilityBar then
		abilityBar.set(points or 0, full)
	end
	if phoneBar then
		phoneBar.set(points or 0, full)
	end
	for _, earned in (pops or {}) :: { number } do
		pop(earned)
	end
	shownState = nil
end

-- From ShotController every frame in the top-down view: `picking` (1 or 2) outlines that square in gold, `usable`
-- false dims the squares, and `refusal` shows why a slot's target was refused above them. Only touches what changed.
function ItemSlots.setState(picking: number?, usable: boolean, refusal: { slot: number, text: string }?)
	local state = `{picking} {usable} {refusal and refusal.text}`
	if state == shownState then
		return
	end
	shownState = state
	for slot, sq in squares do
		local isPicking = picking == slot
		sq.outline.Color = if isPicking then Theme.Colors.AbilityPicking else Theme.Colors.AbilityTileEdge
		sq.outline.Thickness = if isPicking then look.PickEdge else look.TileEdge
		sq.ink.Visible = isPicking
		sq.veil.Visible = not usable and held[slot] ~= false
	end
	if refusalBox and refusalLabel then
		refusalBox.Visible = refusal ~= nil
		refusalLabel.Text = if refusal then refusal.text else ""
	end
end

-- What clicking a square does, given its slot, or nothing with nil. ShotController sets it to the same as the keys.
function ItemSlots.onPress(action: ((slot: number) -> ())?)
	pressed = action
end

return ItemSlots
