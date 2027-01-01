--!strict
-- The top bar: a card for each side, left and right of the gap kept in the middle for the shot clock. Each shows its
-- players' avatars and names, whose turn it is, and with a game on, its group and that group's balls. Inside the card,
-- under each other player's avatar, that seat's 2 item slots and its ability bar, with a "+4" rising from the bar each
-- time it fills, and a small flame on the avatar while that seat's Power Shot is on. Both cards shrink together so the
-- right one stays clear of the Leave button. Every screen draws it from the server's TurnStarted, ItemsChanged and
-- ItemUsed messages, so they all agree.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Seat = require(ReplicatedStorage.Shared.Seat)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Card = require(script.Parent.Card)
local ItemIcons = require(script.Parent.ItemIcons)
local PhoneHud = require(script.Parent.PhoneHud)
local Ui = require(script.Parent.Ui)
local UiScale = require(script.Parent.UiScale)

local TopBar = {}

-- Under an avatar, inside the card: its seat's item slots and ability bar
type Strip = { frame: Frame, slots: { Frame }, bar: Ui.AbilityBar }

-- One side's card: the card and its glow, up to two players' avatars with their rings, item strips and Power Shot
-- flames, the names, and the row with the group and its balls
type SideCard = {
	left: boolean,
	halo: Frame,
	card: Frame,
	outline: UIStroke,
	avatars: { ImageLabel },
	figures: { Ui.Figure },
	rings: { UIStroke },
	strips: { Strip },
	flames: { Frame },
	text: Frame,
	square: Frame,
	nameRow: Frame,
	names: { TextLabel },
	row: Frame,
	group: TextLabel,
}
-- The screen and the left and right cards, once they're built, and how wide the cards are drawn
local screen: ScreenGui? = nil
local sideCards: { SideCard } = {}
local cardWidth = Theme.Ui.CardWidth
-- Draws the last TurnStarted again, after the cards change width
local redraw: (() -> ())? = nil
-- Avatar pictures by user id, so each is only asked for once, and the user each avatar shows
local thumbnails: { [number]: string } = {}
local shownUsers: { [ImageLabel]: number } = {}
-- Coach's badge on each avatar, shown instead of a figure while the seat is Coach's
local badges: { [ImageLabel]: Frame } = {}

local function coachBadge(avatar: ImageLabel): Frame
	local badge = Instance.new("Frame")
	badge.Name = "CoachBadge"
	badge.Size = UDim2.fromScale(1, 1)
	badge.BackgroundColor3 = Theme.Colors.CoachBadge
	badge.BorderSizePixel = 0
	badge.ZIndex = avatar.ZIndex + 1
	badge.Visible = false
	badge.Parent = avatar
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = Theme.Colors.AbilityTileEdge
	edge.Thickness = Theme.Colors.CoachBadgeEdge
	edge.Parent = badge
	Ui.figure(badge, Theme.Colors.CoachBadgeFigure, Theme.Colors.CoachBadge, badge.ZIndex + 1).show("coach")
	badges[avatar] = badge
	avatar.Destroying:Once(function()
		badges[avatar] = nil
	end)
	return badge
end
-- The side each card shows, "A" or "B", from the last turn message, and the bars from the last ItemsChanged. Nil with no
-- game on.
local cardSides: { string }? = nil
local shownBars: { Items.Bar }? = nil
-- This player's seat from the last turn message: their own strip doesn't show on their card, since their abilities and
-- their bar are at the bottom of the screen (ItemSlots)
local mySeat: number? = nil
-- The seat whose Power Shot is on, from ItemUsed, until the turn passes from it
local powerSeat: number? = nil

-- The cards' own sizes, before their scale: a phone's are shorter, with smaller avatars
type CardSizes = { height: number, top: number, avatarTop: number, avatar: number }
local function cardSizes(): CardSizes
	local ui, look = Theme.Ui, Theme.Phone
	if PhoneHud.get() then
		return {
			height = look.CardHeight,
			top = look.EdgePad,
			avatarTop = look.CardAvatarTop,
			avatar = look.CardAvatarScale,
		}
	end
	return { height = ui.CardHeight, top = ui.Padding, avatarTop = ui.CardAvatarTop, avatar = 1 }
end

local function slotSize(): number
	return (Theme.Ui.CardAvatar - Theme.Ui.ItemSlotGap) / 2
end

-- An avatar's item strip, inside the card under the avatar: two slots side by side, as wide as the avatar together,
-- and the bar under them. Hidden until there are items to show.
local function itemStrip(card: Frame, anchorX: number, fromEdge: number): Strip
	local ui = Theme.Ui
	local size = slotSize()
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(anchorX, 0)
	frame.Position = UDim2.new(anchorX, fromEdge, 0, ui.CardAvatarTop + ui.CardAvatar + ui.CardSlotGap)
	frame.Size = UDim2.fromOffset(ui.CardAvatar, size + ui.ItemSlotGap + ui.CardBarHeight)
	frame.BackgroundTransparency = 1
	frame.ZIndex = 3 -- over the card's corner brackets
	frame.Visible = false
	frame.Parent = card
	local slots = {}
	for i = 1, Config.Items.Slots do
		local slot = Instance.new("Frame")
		slot.Position = UDim2.fromOffset((i - 1) * (size + ui.ItemSlotGap), 0)
		slot.Size = UDim2.fromOffset(size, size)
		slot.BackgroundColor3 = Theme.Colors.AbilityTile
		slot.BorderSizePixel = 0
		slot.ZIndex = 3
		slot.Parent = frame
		-- STYLE.md: an empty square is an opaque dark tile with a cream border, never a bare black hole (U27)
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Color = Theme.Colors.AbilityTileEdge
		edge.Thickness = 1
		edge.Parent = slot
		slots[i] = slot
	end
	local bar = Ui.abilityBar(frame, ui.CardAvatar, ui.CardBarHeight, ui.CardBarPadding, ui.CardBarSegmentGap)
	bar.frame.Position = UDim2.fromOffset(0, size + ui.ItemSlotGap)
	return { frame = frame, slots = slots, bar = bar }
end

-- A "+4" that rises from a strip's bar and fades, so players learn what fills it
local function pop(strip: Strip, points: number)
	local ui = Theme.Ui
	local label = Ui.label(`+{points}`, strip.frame)
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.fromScale(0.5, 1)
	label.Size = UDim2.new(1, 0, 0, ui.ItemPopTextSize)
	label.TextSize = ui.ItemPopTextSize
	label.TextColor3 = Theme.Colors.AbilityFill
	label.ZIndex = 4
	local edge = Instance.new("UIStroke")
	edge.Color = Theme.Colors.Text
	edge.Parent = label
	local info = TweenInfo.new(ui.ItemPopSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(label, info, { Position = UDim2.new(0.5, 0, 1, -ui.ItemPopRise), TextTransparency = 1 }):Play()
	TweenService:Create(edge, info, { Transparency = 1 }):Play()
	task.delay(ui.ItemPopSeconds, label.Destroy, label)
end

-- A small dark box with a flame, in the avatar's bottom corner on the names' side: that seat's Power Shot is on
local function flame(avatar: ImageLabel, left: boolean): Frame
	local ui = Theme.Ui
	local badge = Instance.new("Frame")
	badge.AnchorPoint = Vector2.new(if left then 0 else 1, 1)
	badge.Position = UDim2.fromScale(if left then 0 else 1, 1)
	badge.Size = UDim2.fromOffset(ui.PowerBadge, ui.PowerBadge)
	badge.BackgroundColor3 = Theme.Colors.PowerBadge
	badge.BorderSizePixel = 0
	badge.ZIndex = 4
	badge.Visible = false
	badge.Parent = avatar
	local icon = Instance.new("Frame")
	icon.Position = UDim2.fromOffset(ui.PowerBadgeInset, ui.PowerBadgeInset)
	icon.Size = UDim2.new(1, -2 * ui.PowerBadgeInset, 1, -2 * ui.PowerBadgeInset)
	icon.BackgroundTransparency = 1
	icon.ZIndex = 4
	icon.Parent = badge
	ItemIcons.draw("powerShot", icon)
	return badge
end

-- A side's card. The two are mirrored, so the avatars sit by the gap. Hidden until it has players to show. `layout`
-- places and sizes it.
local function sideCard(gui: ScreenGui, left: boolean): SideCard
	local anchorX = if left then 1 else 0
	local inward = if left then -1 else 1
	-- The soft glow round the card while it's this side's turn. Behind it rather than in it, since the card clips what's
	-- inside it.
	local halo = Instance.new("Frame")
	halo.AnchorPoint = Vector2.new(anchorX, 0)
	halo.BackgroundColor3 = Theme.Colors.TurnGlow
	halo.BackgroundTransparency = Theme.Ui.TurnHaloTransparency
	halo.BorderSizePixel = 0
	halo.ZIndex = 0
	halo.Visible = false
	halo.Parent = gui

	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(anchorX, 0)
	card.Size = UDim2.fromOffset(cardWidth, Theme.Ui.CardHeight)
	card.Active = true -- pressing it doesn't start a shot
	card.Visible = false
	Card.style(card, false, true)
	card.Parent = gui
	local outline = Instance.new("UIStroke")
	outline.Color = Theme.Colors.TurnGlow
	outline.Thickness = Theme.Ui.TurnGlow
	outline.Enabled = false
	outline.Parent = card

	-- Two avatars side by side from the edge by the gap, for 2v2. The shooter's gets a gold ring. Each has its item
	-- strip under it, inside the card.
	local size = Theme.Ui.CardAvatar
	local avatars, figures, rings, strips, flames = {}, {}, {}, {}, {}
	for i = 1, 2 do
		local fromEdge = inward * (Theme.Ui.Padding + (i - 1) * (size + Theme.Ui.Padding / 2))
		strips[i] = itemStrip(card, anchorX, fromEdge)
		local avatar = Instance.new("ImageLabel")
		avatar.AnchorPoint = Vector2.new(anchorX, 0)
		avatar.Position = UDim2.new(anchorX, fromEdge, 0, (Theme.Ui.CardHeight - size) / 2)
		avatar.Size = UDim2.fromOffset(size, size)
		avatar.BackgroundColor3 = Theme.Colors.AvatarBack
		avatar.BorderSizePixel = 0
		avatar.Visible = false
		avatar.Parent = card
		-- Coach, a bot, has no headshot: its own figure shows instead, and a plain one while a player's loads
		figures[i] = Ui.figure(avatar, Theme.Colors.AvatarFigure, Theme.Colors.AvatarBack)
		local ring = Instance.new("UIStroke")
		ring.Color = Theme.Colors.TurnGlow
		ring.Thickness = Theme.Ui.TurnGlow
		ring.Enabled = false
		ring.Parent = avatar
		avatars[i], rings[i] = avatar, ring
		flames[i] = flame(avatar, left)
	end

	-- The names, with the group and its balls under them, beside the avatars
	local align = if left then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	local text = Instance.new("Frame")
	text.AnchorPoint = Vector2.new(anchorX, 0.5)
	text.BackgroundTransparency = 1
	text.Parent = card
	local stack = Instance.new("UIListLayout")
	stack.VerticalAlignment = Enum.VerticalAlignment.Center
	stack.SortOrder = Enum.SortOrder.LayoutOrder
	stack.Parent = text
	-- The names, with the side's red or blue square on the avatars' side of them
	local nameRow = Instance.new("Frame")
	nameRow.Size = UDim2.new(1, 0, 0, Theme.Ui.LargeTextSize)
	nameRow.BackgroundTransparency = 1
	nameRow.Parent = text
	local squareSize = Theme.Ui.SideSquare
	local square = Instance.new("Frame")
	square.AnchorPoint = Vector2.new(if left then 1 else 0, 0.5)
	square.Position = UDim2.fromScale(if left then 1 else 0, 0.5)
	square.Size = UDim2.fromOffset(squareSize, squareSize)
	square.BorderSizePixel = 0
	square.Visible = false
	square.Parent = nameRow
	-- A line for each player, so in 2v2 a long name never pushes the other off the card. Each shrinks to fit a narrow
	-- card, then is cut short with "…".
	local names = {}
	for i = 1, 2 do
		local name = Ui.label("", nameRow)
		name.TextXAlignment = align
		name.TextTruncate = Enum.TextTruncate.AtEnd
		name.TextScaled = true
		local fit = Instance.new("UITextSizeConstraint")
		fit.MaxTextSize = Theme.Ui.LargeTextSize
		fit.MinTextSize = Theme.Ui.CardNameMinTextSize
		fit.Parent = name
		names[i] = name
	end
	local row = Instance.new("Frame")
	row.LayoutOrder = 1
	row.Size = UDim2.new(1, 0, 0, Theme.TextSize)
	row.BackgroundTransparency = 1
	row.Parent = text
	local line = Instance.new("UIListLayout")
	line.FillDirection = Enum.FillDirection.Horizontal
	line.HorizontalAlignment = if left then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Left
	line.VerticalAlignment = Enum.VerticalAlignment.Center
	line.SortOrder = Enum.SortOrder.LayoutOrder
	line.Padding = UDim.new(0, 2)
	line.Parent = row
	local group = Ui.label("", row)
	group.Size = UDim2.fromScale(0, 1)
	group.AutomaticSize = Enum.AutomaticSize.X
	local gap = Instance.new("UIPadding")
	gap.PaddingRight = UDim.new(0, Theme.Ui.Padding / 2)
	gap.Parent = group

	return {
		left = left,
		halo = halo,
		card = card,
		outline = outline,
		avatars = avatars,
		figures = figures,
		rings = rings,
		strips = strips,
		flames = flames,
		text = text,
		square = square,
		nameRow = nameRow,
		names = names,
		row = row,
		group = group,
	}
end

-- Puts a player's picture on an avatar. Asking Roblox for it can wait or fail; the card works without it.
local function showAvatar(avatar: ImageLabel, figure: Ui.Figure, userId: number?)
	local function showFigure()
		figure.show(if avatar.Image == "" then "player" else "none")
	end
	local badge = badges[avatar] or coachBadge(avatar)
	badge.Visible = not userId
	if not userId then
		-- Coach, the bot, has no avatar picture: its badge covers the avatar
		shownUsers[avatar] = nil
		avatar.Image = ""
		figure.show("none")
		return
	elseif shownUsers[avatar] == userId then
		return
	end
	shownUsers[avatar] = userId
	avatar.Image = thumbnails[userId] or ""
	showFigure()
	if thumbnails[userId] then
		return
	end
	task.spawn(function()
		local ok, image = pcall(
			Players.GetUserThumbnailAsync,
			Players,
			userId,
			Enum.ThumbnailType.HeadShot,
			Enum.ThumbnailSize.Size150x150
		)
		if ok then
			thumbnails[userId] = image
			if shownUsers[avatar] == userId then
				avatar.Image = image
				showFigure()
			end
		end
	end)
end

-- Shows a side on its card: its players, whether it's their turn (the card glows and the shooter's avatar gets a
-- ring), and with a game on, its group with that group's balls, sunk ones greyed out, and the 8 once all seven are
-- down. No players hides the card.
local function showSide(
	side: SideCard,
	players: { Seat.Seat },
	shooter: Seat.Seat?,
	group: string?,
	down: { [number]: boolean }?,
	sideColor: Color3?
)
	side.card.Visible = #players > 0
	side.square.Visible = sideColor ~= nil
	if sideColor then
		side.square.BackgroundColor3 = sideColor
	end
	-- The names make room for the square
	local room = if sideColor then Theme.Ui.SideSquare + Theme.Ui.Padding / 2 else 0
	local lines = math.max(#players, 1)
	side.nameRow.Size =
		UDim2.new(1, 0, 0, if lines > 1 then lines * Theme.Ui.CardNameTwoHeight else Theme.Ui.LargeTextSize)
	for i, name in side.names do
		local player: Seat.Seat? = players[i]
		name.Visible = player ~= nil
		name.Text = if player then Seat.name(player) else ""
		name.Position = UDim2.new(0, if side.left then 0 else room, (i - 1) / lines, 0)
		name.Size = UDim2.new(1, -room, 1 / lines, 0)
	end
	local turn = shooter ~= nil and table.find(players, shooter) ~= nil
	side.halo.Visible = side.card.Visible and turn
	side.outline.Enabled = turn
	for i, avatar in side.avatars do
		local player: Seat.Seat? = players[i]
		avatar.Visible = player ~= nil
		side.rings[i].Enabled = player ~= nil and shooter ~= nil and player == shooter
		if player then
			showAvatar(avatar, side.figures[i], Seat.userId(player))
		end
	end
	-- The text starts beside the last avatar shown
	local avatarSize = Theme.Ui.CardAvatar * cardSizes().avatar
	local used = Theme.Ui.Padding * 3 / 2 + math.max(#players, 1) * (avatarSize + Theme.Ui.Padding / 2)
	side.text.Position = UDim2.new(if side.left then 1 else 0, (if side.left then -1 else 1) * used, 0.5, 0)
	side.text.Size = UDim2.new(1, -used - Theme.Ui.Padding * 2, 1, 0)

	side.row.Visible = down ~= nil
	side.group.Text = if group == "solids" then "Solids" elseif group == "stripes" then "Stripes" else "Open table"
	for _, child in side.row:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	if not (down and (group == "solids" or group == "stripes")) then
		return
	end
	local first = if group == "solids" then 1 else 9
	local ids = {}
	for id = first, first + 6 do
		table.insert(ids, id)
	end
	local cleared = true
	for _, id in ids do
		cleared = cleared and down[id] == true
	end
	if cleared then
		table.insert(ids, 8)
	end
	-- The icons shrink to share what the group's name leaves of the row on a narrow card
	local wordWidth =
		TextService:GetTextSize(side.group.Text, Theme.TextSize, Enum.Font.RobotoCondensed, Vector2.new(1e4, 1e4)).X
	local rowWidth = cardWidth - used - Theme.Ui.Padding * 2
	local free = rowWidth - wordWidth - Theme.Ui.Padding - 2 * #ids
	local iconSize = math.clamp(math.floor(free / #ids), Theme.Ui.CardBallMinSize, Theme.Ui.CardBallSize)
	for i, id in ids do
		local icon = Ui.ballIcon(id)
		icon.Size = UDim2.fromOffset(iconSize, iconSize)
		icon.LayoutOrder = i
		if down[id] then
			icon.BackgroundColor3 = Theme.Colors.SunkBall
			local band = icon:FindFirstChildOfClass("UIGradient")
			if band then
				band.Enabled = false
			end
		end
		icon.Parent = side.row
	end
end

-- Draws each shown avatar's item strip from the last bars, the pops just earned, and the Power Shot flame. Seats go
-- A1, B1, A2, B2, so a side's avatars are its seats in that order. On a card with any strip showing, its avatars sit at
-- the card's top, with the strips under them; on one without, they're centred.
local function showStrips(pops: { Items.Pop }?)
	local ui = Theme.Ui
	for k, card in sideCards do
		local side = cardSides and cardSides[k]
		local anyStrip = false
		for i, strip in card.strips do
			local seat = if side == "A" then 2 * i - 1 elseif side == "B" then 2 * i else nil
			local bar = if seat and shownBars then shownBars[seat] else nil
			strip.frame.Visible = bar ~= nil and card.card.Visible and card.avatars[i].Visible and seat ~= mySeat
			anyStrip = anyStrip or strip.frame.Visible
		end
		local sizes = cardSizes()
		local top = if anyStrip then sizes.avatarTop else (sizes.height - ui.CardAvatar * sizes.avatar) / 2
		for i, strip in card.strips do
			local seat = if side == "A" then 2 * i - 1 elseif side == "B" then 2 * i else nil
			local bar = if seat and shownBars then shownBars[seat] else nil
			local avatar = card.avatars[i]
			avatar.Position = UDim2.new(avatar.Position.X, UDim.new(0, top))
			card.flames[i].Visible = seat ~= nil and seat == powerSeat and avatar.Visible
			if bar then
				for slot, holder in strip.slots do
					local item = bar.slots[slot]
					ItemIcons.draw(if item then item :: string else "", holder)
				end
				strip.bar.set(bar.points, bar.points >= Config.Items.BarPoints)
				for _, earned in (pops or {}) :: { Items.Pop } do
					if earned.seat == seat and strip.frame.Visible then
						pop(strip, earned.points)
					end
				end
			end
		end
	end
end

-- Draws every seat's item slots and bar from an ItemsChanged message, with a pop for each bar's points just earned.
-- No bars hides them.
function TopBar.showItems(bars: { Items.Bar }?, pops: { Items.Pop }?)
	shownBars = bars
	if not bars then
		powerSeat = nil
	end
	showStrips(pops)
end

-- From ItemUsed: `seat` turned its Power Shot on, so its avatar shows a flame until the turn passes from it
function TopBar.setPowerShot(seat: number)
	powerSeat = seat
	showStrips(nil)
end

-- How far down the screen the top bar reaches, for the top-down view's reserve and what sits under it
function TopBar.height(): number
	local phone = PhoneHud.get()
	if phone then
		-- Its readers add the padding under it, which a phone's band already has
		return phone.topBand / phone.uiScale - Theme.Ui.Padding
	end
	return Theme.Ui.Padding + Theme.Ui.CardHeight
end

-- A card's avatars and the item strips under them at a phone's size, or back at a PC's
local function sizeAvatars(side: SideCard, sizes: CardSizes)
	local ui = Theme.Ui
	local inward = if side.left then -1 else 1
	local size = ui.CardAvatar * sizes.avatar
	for i, avatar in side.avatars do
		local fromEdge = inward * (ui.Padding + (i - 1) * (size + ui.Padding / 2))
		local strip = side.strips[i].frame
		avatar.Position = UDim2.new(avatar.Position.X.Scale, fromEdge, 0, avatar.Position.Y.Offset)
		strip.Position = UDim2.new(strip.Position.X.Scale, fromEdge, 0, sizes.avatarTop + size + ui.CardSlotGap)
		for _, item in { avatar :: GuiObject, strip } do
			local scale = item:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
			scale.Scale = sizes.avatar
			scale.Parent = item
		end
	end
end

-- Places both cards either side of the gap and sizes them: as wide as Theme allows, but both narrower by the same
-- amount when the right one would come within LeaveClear of the Leave button at the top right. The gap, the cards
-- and Leave all grow with the UI scale.
-- The cards' scale, half the gap between them and each card's width, on a screen `screenWidth` wide
local function widths(screenWidth: number): (number, number, number)
	local ui = Theme.Ui
	-- On a phone the cards are smaller than the rest of the HUD, and PhoneLayout has worked out their width
	local phone = PhoneHud.get()
	local scale = UiScale.get() * (if phone then phone.topBar else 1)
	local gapHalf = ui.TopBarGap / 2 * scale
	local room = (screenWidth / 2 - gapHalf - ui.Padding) / scale - ui.LeaveButtonWidth - ui.LeaveClear
	return scale, gapHalf, if phone then phone.cardWidth else math.max(math.floor(math.min(ui.CardWidth, room)), 1)
end

-- How far the bar reaches either side of the screen's middle, its turn glow included, in pixels (Client/MomentSlot)
function TopBar.halfWidth(screenWidth: number): number
	local scale, gapHalf, width = widths(screenWidth)
	return gapHalf + (width + Theme.Ui.TurnHalo) * scale
end

local function layout()
	local gui = screen
	if not gui then
		return
	end
	local ui = Theme.Ui
	local scale, gapHalf, width = widths(gui.AbsoluteSize.X)
	cardWidth = width
	local reach = ui.TurnHalo
	local sizes = cardSizes()
	for _, side in sideCards do
		local inward = if side.left then -1 else 1
		side.card.Position = UDim2.new(0.5, inward * gapHalf, 0, sizes.top)
		side.card.Size = UDim2.fromOffset(cardWidth, sizes.height)
		side.halo.Position = UDim2.new(0.5, inward * (gapHalf - reach * scale), 0, sizes.top - reach * scale)
		side.halo.Size = UDim2.fromOffset(cardWidth + 2 * reach, sizes.height + 2 * reach)
	end
	if redraw then
		redraw()
	end
end

-- Builds both cards in `gui`, hidden
function TopBar.build(gui: ScreenGui)
	screen = gui
	sideCards = { sideCard(gui, true), sideCard(gui, false) }
	layout()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	UiScale.onChanged(layout)
	PhoneHud.follow(function(phone)
		for _, side in sideCards do
			sizeAvatars(side, cardSizes())
			UiScale.setFactor(side.card, if phone then phone.topBar else nil)
			UiScale.setFactor(side.halo, if phone then phone.topBar else nil)
		end
		layout()
	end)
end

-- Draws the bar from a TurnStarted message: this player's side on the left and the other side on the right, or side A
-- on the left for anyone watching. With no game on, only this player's own card shows.
function TopBar.show(
	shooter: Seat.Seat?,
	seats: { Seat.Seat | false }?,
	groups: { [string]: string }?,
	downIds: { number }?
)
	redraw = function()
		TopBar.show(shooter, seats, groups, downIds)
	end
	local me = Players.LocalPlayer
	if not seats then
		cardSides = nil
		mySeat = nil
		powerSeat = nil
		showSide(sideCards[1], { me }, nil, nil, nil)
		showSide(sideCards[2], {}, nil, nil, nil)
		showStrips(nil)
		return
	end
	-- Power Shot lasts the shooter's turn: once the turn is someone else's, or nobody's, its flame goes
	local shooterSeat = if shooter then table.find(seats, shooter) else nil
	if powerSeat ~= shooterSeat then
		powerSeat = nil
	end
	-- Seats go A1, B1, A2, B2. A 2v2 player who left shows as the teammate playing for them, so only once; a seat
	-- waiting for someone to take it (false) shows nobody.
	local sides: { [string]: { Seat.Seat } } = { A = {}, B = {} }
	for i, entry in seats do
		local side = sides[if i % 2 == 1 then "A" else "B"]
		if entry ~= false then
			local player = entry :: Seat.Seat
			if not table.find(side, player) then
				table.insert(side, player)
			end
		end
	end
	local seat = table.find(seats, me)
	mySeat = seat
	local mine = if seat and seat % 2 == 0 then "B" else "A"
	local theirs = if mine == "A" then "B" else "A"
	local down: { [number]: boolean } = {}
	for _, id in (downIds or {}) :: { number } do
		down[id] = true
	end
	-- Side A plays Red and side B Blue (GAME_SPEC: Starting a game)
	local function color(side: string): Color3
		return if side == "A" then Theme.Colors.SideA else Theme.Colors.SideB
	end
	showSide(sideCards[1], sides[mine], shooter, (groups or {})[mine], down, color(mine))
	showSide(sideCards[2], sides[theirs], shooter, (groups or {})[theirs], down, color(theirs))
	cardSides = { mine, theirs }
	showStrips(nil)
end

return TopBar
