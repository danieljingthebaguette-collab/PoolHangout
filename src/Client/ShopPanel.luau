--!strict
-- A mock shop, from Illegal Soccer's structure with our own items: the lobby's Shop button (C) opens it. First the Abilities tab (AbilityShop),
-- which really unlocks abilities with Coins; then three mock tabs:
-- Daily Shop (a row of today's items, which leave at midnight UTC, and a bigger featured one), Bundles, and Passes.
-- Prices are in coins, and every buy button just says "Coming soon": nothing is for sale (GAME_SPEC), and a note at
-- the top says it's a preview. On the kit (docs/STYLE.md: Panel, Tab row): each item a kit card with a band-coloured body, a small
-- preview drawn in code on a dark tile, its price in plain words and a flat "Coming soon" box under it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)
local AbilityShop = require(script.Parent.AbilityShop)
local Card = require(script.Parent.Card)
local Panel = require(script.Parent.Panel)

local ShopPanel = {}

type Offer = { name: string, kind: string, price: number, color: Color3, line: string? }

-- Example items, made up for the mock
local TODAY: { Offer } = {
	{ name = "Maple Classic", kind = "Cue", price = 250, color = Color3.fromRGB(196, 140, 84) },
	{ name = "Ember", kind = "Cue", price = 400, color = Color3.fromRGB(230, 96, 40) },
	{ name = "Pastel Set", kind = "Balls", price = 600, color = Color3.fromRGB(214, 175, 222) },
	{ name = "Royal Felt", kind = "Felt", price = 500, color = Color3.fromRGB(40, 80, 170) },
	{ name = "Gold Drop", kind = "Pocket effect", price = 900, color = Color3.fromRGB(248, 215, 52) },
}
local FEATURED: Offer = {
	name = "Glacier",
	kind = "Cue",
	price = 1200,
	color = Color3.fromRGB(150, 215, 255),
	line = "An icy blue cue with a cream ferrule and a dark tip.",
}
local BUNDLES: { Offer } = {
	{
		name = "Lodge Starter: cue, ball set and felt",
		kind = "Bundle",
		price = 900,
		color = Color3.fromRGB(122, 70, 40),
	},
	{
		name = "Sunset Kit: cue, felt and pocket effect",
		kind = "Bundle",
		price = 1500,
		color = Color3.fromRGB(237, 120, 60),
	},
}
local PASSES: { Offer } = {
	{
		name = "Club Pass: a cue and a felt each month",
		kind = "Pass",
		price = 2000,
		color = Color3.fromRGB(56, 160, 120),
	},
	{ name = "Effects Pass: every pocket effect", kind = "Pass", price = 1800, color = Color3.fromRGB(51, 132, 250) },
}

local menu = Theme.Menu
local colors = Theme.Kit.Colors

local page: Panel.Panel? = nil

-- A plain shape on a preview, placed by scale
local function shape(
	parent: Instance,
	color: Color3,
	position: UDim2,
	size: UDim2,
	round: boolean?,
	rotation: number?
): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = position
	frame.Size = size
	frame.Rotation = rotation or 0
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	if round then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
	end
	return frame
end

-- A ball for the previews: round, in `color`, with an ink edge, `size` a share of the tile's height
local function ball(parent: Instance, color: Color3, x: number, y: number, size: number): Frame
	local made = shape(parent, color, UDim2.fromScale(x, y), UDim2.fromScale(size, size), true)
	local fit = Instance.new("UIAspectRatioConstraint")
	fit.DominantAxis = Enum.DominantAxis.Height
	fit.Parent = made
	local edge = Instance.new("UIStroke")
	edge.Color = colors.Ink
	edge.Thickness = menu.ShopBallEdge
	edge.Parent = made
	return made
end

-- A cue across the tile: its butt in the item's color, a cream ferrule and a dark tip
local function cue(parent: Instance, color: Color3, y: number, length: number)
	local stick = shape(
		parent,
		color,
		UDim2.fromScale(0.5, y),
		UDim2.new(length, 0, 0, menu.ShopCueThickness),
		false,
		menu.ShopCueTilt
	)
	local ferrule = shape(stick, colors.Cream, UDim2.fromScale(0.94, 0.5), UDim2.fromScale(0.08, 1))
	ferrule.ZIndex = stick.ZIndex
	local tip = shape(stick, colors.Grey, UDim2.fromScale(0.99, 0.5), UDim2.fromScale(0.03, 1))
	tip.ZIndex = stick.ZIndex
	local wrap = shape(stick, colors.Ink, UDim2.fromScale(0.16, 0.5), UDim2.fromScale(0.18, 1))
	wrap.BackgroundTransparency = 0.55
end

-- A small preview of the item drawn in code on a dark tile (no item art yet): a cue, a ball set, a felt, a pocket
-- effect, a bundle's cue and ball, or a pass's ticket, in the item's color
local function preview(offer: Offer, tile: Frame)
	local color = offer.color
	if offer.kind == "Cue" then
		cue(tile, color, 0.55, 0.86)
	elseif offer.kind == "Balls" then
		ball(tile, color, 0.3, 0.58, 0.42)
		ball(tile, colors.Cream, 0.5, 0.5, 0.42)
		ball(tile, color:Lerp(colors.Ink, 0.25), 0.7, 0.58, 0.42)
	elseif offer.kind == "Felt" then
		local rail = shape(tile, Theme.ItemIcons.PocketRim, UDim2.fromScale(0.5, 0.55), UDim2.fromScale(0.72, 0.58))
		shape(rail, color, UDim2.fromScale(0.5, 0.5), UDim2.new(1, -menu.ShopFeltRail, 1, -menu.ShopFeltRail))
		ball(rail, colors.Cream, 0.68, 0.5, 0.26)
	elseif offer.kind == "Pocket effect" then
		-- A pocket in a soft cream glow, with a ring of the effect's colour inside its wooden rim
		local glow = ball(tile, colors.Cream, 0.5, 0.55, 0.66)
		glow.BackgroundTransparency = menu.ShopGlowTransparency
		ball(tile, Theme.ItemIcons.PocketRim, 0.5, 0.55, 0.46)
		ball(tile, color, 0.5, 0.55, 0.34)
		ball(tile, Theme.ItemIcons.PocketHole, 0.5, 0.55, 0.28)
	elseif offer.kind == "Bundle" then
		cue(tile, color, 0.42, 0.8)
		ball(tile, colors.Cream, 0.4, 0.7, 0.3)
		ball(tile, color, 0.62, 0.72, 0.3)
	else
		-- A pass: a cream ticket with a band of its color and a notch each side
		local ticket = shape(tile, colors.Cream, UDim2.fromScale(0.5, 0.55), UDim2.fromScale(0.6, 0.5), false, -8)
		shape(ticket, color, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.22, 1))
		for _, x in { 0, 1 } do
			ball(ticket, menu.ShopPreviewBack, x, 0.5, 0.36)
		end
	end
end

-- The preview tile, with the item's kind on a small dark tag in its top-left corner
local function tile(offer: Offer, parent: Instance, position: UDim2, size: UDim2): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Preview"
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = menu.ShopPreviewBack
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = true
	frame.Parent = parent
	preview(offer, frame)
	local tag = Panel.text(string.upper(offer.kind), frame, menu.ShopTagSize, colors.Dark)
	tag.AutomaticSize = Enum.AutomaticSize.X
	tag.Size = UDim2.fromOffset(0, menu.ShopTagHeight)
	tag.BackgroundTransparency = 0
	tag.BackgroundColor3 = colors.Cream
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, menu.ShopTagPadding)
	pad.PaddingRight = pad.PaddingLeft
	pad.Parent = tag
	return frame
end

-- The price box, flat and still since nothing is for sale: "Coming soon" in warm grey on the band colour with a thin
-- tan edge, always, with no hover or press
local function soonBox(parent: Instance): TextLabel
	local box = Panel.text("Coming soon", parent, menu.ShopSoonSize, colors.Grey)
	box.Name = "ComingSoon"
	box.BackgroundTransparency = 0
	box.BackgroundColor3 = colors.Band
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = colors.Tan
	edge.Thickness = 1
	edge.Parent = box
	return box
end

-- The price as plain warm grey words, over the price box
local function price(offer: Offer, parent: Instance): TextLabel
	local label = Panel.text(`{offer.price} coins`, parent, menu.ShopPriceSize, colors.Grey, true)
	label.Name = "Price"
	label.Size = UDim2.new(1, 0, 0, menu.ShopPriceSize + 2)
	label.TextXAlignment = Enum.TextXAlignment.Left
	return label
end

-- An item's name, bold, on one line or wrapping
local function name(offer: Offer, parent: Instance, size: number, wrap: boolean): TextLabel
	local label = Panel.text(offer.name, parent, size, colors.Ink)
	label.Name = "Name"
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.TextWrapped = wrap
	label.TextTruncate = if wrap then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd
	return label
end

-- A kit card for an item, its body the band colour inside its brackets
local function cardBox(offer: Offer, parent: Instance, order: number, width: UDim, height: number): Frame
	local box = Instance.new("Frame")
	box.Name = offer.name
	box.LayoutOrder = order
	box.Size = UDim2.new(width, UDim.new(0, height))
	Card.style(box, false, true)
	box.BackgroundColor3 = colors.Band
	box.Parent = parent
	return box
end

-- One of today's items: its preview on top, its name, its price, and the price box at the foot
local function card(offer: Offer, parent: Instance, order: number, width: UDim)
	local pad = menu.ShopCardPadding
	local inset = pad + menu.ShopTextInset
	local box = cardBox(offer, parent, order, width, menu.ShopCardHeight)
	tile(offer, box, UDim2.fromOffset(pad, pad), UDim2.new(1, -2 * pad, 0, menu.ShopPreview))
	local title = name(offer, box, menu.ShopNameSize, false)
	title.Position = UDim2.fromOffset(inset, pad + menu.ShopPreview + menu.ShopNameGap)
	title.Size = UDim2.new(1, -2 * inset, 0, menu.ShopNameSize + 2)
	local cost = price(offer, box)
	cost.AnchorPoint = Vector2.new(0, 1)
	cost.Position = UDim2.new(0, inset, 1, -pad - menu.ShopBuyHeight - menu.ShopPriceGap)
	cost.Size = UDim2.new(1, -2 * inset, 0, menu.ShopPriceSize + 2)
	local soon = soonBox(box)
	soon.AnchorPoint = Vector2.new(0, 1)
	soon.Position = UDim2.new(0, pad, 1, -pad)
	soon.Size = UDim2.new(1, -2 * pad, 0, menu.ShopBuyHeight)
end

-- A bundle or pass card: the preview at its left; its name, kind and price beside it, and the price box under them
local function wideCard(offer: Offer, parent: Instance, order: number, width: UDim)
	local pad = menu.ShopCardPadding
	local box = cardBox(offer, parent, order, width, menu.ShopWideHeight)
	local side = menu.ShopWideHeight - 2 * pad
	tile(offer, box, UDim2.fromOffset(pad, pad), UDim2.fromOffset(side * 1.25, side))
	local left = pad + side * 1.25 + menu.Gap
	local words = Instance.new("Frame")
	words.Name = "Words"
	words.Position = UDim2.fromOffset(left, pad + 4)
	words.Size = UDim2.new(1, -left - pad, 0, side - menu.ShopBuyHeight - 8)
	words.BackgroundTransparency = 1
	words.Parent = box
	Panel.stack(words, 2)
	local title = name(offer, words, menu.ShopNameSize, true)
	title.LayoutOrder = 1
	title.Size = UDim2.fromScale(1, 0)
	title.AutomaticSize = Enum.AutomaticSize.Y
	local kind = Panel.text(offer.kind, words, menu.ShopKindSize, colors.Grey, true)
	kind.LayoutOrder = 2
	kind.Size = UDim2.new(1, 0, 0, menu.ShopKindSize + 2)
	kind.TextXAlignment = Enum.TextXAlignment.Left
	local cost = price(offer, box)
	cost.AnchorPoint = Vector2.new(0, 1)
	cost.Position = UDim2.new(0, left, 1, -pad - menu.ShopBuyHeight - menu.ShopPriceGap)
	cost.Size = UDim2.new(1, -left - pad, 0, menu.ShopPriceSize + 2)
	local soon = soonBox(box)
	soon.AnchorPoint = Vector2.new(0, 1)
	soon.Position = UDim2.new(0, left, 1, -pad)
	soon.Size = UDim2.new(1, -left - pad, 0, menu.ShopBuyHeight)
	local most = Instance.new("UISizeConstraint")
	most.MaxSize = Vector2.new(menu.ShopBuyWidth, math.huge)
	most.Parent = soon
end

-- The featured item, across the whole card: a big preview at the left; its name, kind and a line about it beside
-- it; its price and the price box at the bottom right
local function featuredCard(offer: Offer, parent: Instance, order: number, width: UDim)
	local pad = menu.ShopFeaturedPadding
	local box = cardBox(offer, parent, order, width, menu.ShopFeaturedTile.Y + 2 * pad)
	tile(offer, box, UDim2.fromOffset(pad, pad), UDim2.fromOffset(menu.ShopFeaturedTile.X, menu.ShopFeaturedTile.Y))
	local left = pad + menu.ShopFeaturedTile.X + 2 * menu.Gap
	local words = Instance.new("Frame")
	words.Name = "Words"
	words.Position = UDim2.fromOffset(left, pad)
	words.Size = UDim2.new(1, -left - pad, 1, -2 * pad - menu.ShopFeaturedBuy.Y - menu.ShopPriceSize - 8)
	words.BackgroundTransparency = 1
	words.Parent = box
	Panel.stack(words, 4)
	local title = name(offer, words, menu.ShopFeaturedNameSize, false)
	title.LayoutOrder = 1
	title.Size = UDim2.new(1, 0, 0, menu.ShopFeaturedNameSize + 2)
	local kind = Panel.text(offer.kind, words, menu.ShopFeaturedKindSize, colors.Grey, true)
	kind.LayoutOrder = 2
	kind.Size = UDim2.new(1, 0, 0, menu.ShopFeaturedKindSize + 2)
	kind.TextXAlignment = Enum.TextXAlignment.Left
	local about = Panel.text(offer.line or "", words, menu.ShopFeaturedLineSize, colors.Ink, true)
	about.LayoutOrder = 3
	about.Size = UDim2.fromScale(1, 0)
	about.AutomaticSize = Enum.AutomaticSize.Y
	about.TextWrapped = true
	about.TextXAlignment = Enum.TextXAlignment.Left
	local soon = soonBox(box)
	soon.AnchorPoint = Vector2.new(1, 1)
	soon.Position = UDim2.new(1, -pad, 1, -pad)
	soon.Size = UDim2.fromOffset(menu.ShopFeaturedBuy.X, menu.ShopFeaturedBuy.Y)
	local cost = price(offer, box)
	cost.AnchorPoint = Vector2.new(1, 1)
	cost.Position = UDim2.new(1, -pad, 1, -pad - menu.ShopFeaturedBuy.Y - menu.ShopPriceGap)
	cost.Size = UDim2.fromOffset(menu.ShopFeaturedBuy.X, menu.ShopPriceSize + 2)
	cost.TextXAlignment = Enum.TextXAlignment.Right
end

-- A row laid out left to right
local function row(parent: Instance, order: number, height: number): Frame
	local frame = Instance.new("Frame")
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, 0, 0, height)
	frame.BackgroundTransparency = 1
	frame.Parent = parent
	Panel.stack(frame, menu.ShopCardGap, true)
	return frame
end

-- Time left until the daily items change, at midnight UTC
local function leavesIn(): string
	local left = 86400 - os.time() % 86400
	return `Leaves in {left // 3600}h {left % 3600 // 60}m`
end

-- Opens the shop, or closes it if it's open
function ShopPanel.toggle()
	if page then
		page.toggle()
	end
end

function ShopPanel.build(playerGui: Instance)
	local made = Panel.new(playerGui, "Shop", "Shop", menu.ShopWidth)
	local bodies: { Frame } = {}
	local function body(order: number): Frame
		local frame = Instance.new("Frame")
		frame.Name = `Tab{order}`
		frame.LayoutOrder = 3
		frame.Size = UDim2.fromScale(1, 0)
		frame.AutomaticSize = Enum.AutomaticSize.Y
		frame.BackgroundTransparency = 1
		frame.Visible = order == 1
		frame.Parent = made.content
		Panel.stack(frame, menu.Gap)
		bodies[order] = frame
		return frame
	end
	-- The preview note: a dark tag and a plain line, so nobody expects to buy anything yet. It's about the mock tabs;
	-- abilities really unlock, so it hides on theirs.
	local note = Instance.new("Frame")
	Panel.tabs(made.content, 1, { "Abilities", "Daily Shop", "Bundles", "Passes" }, function(index: number)
		for i, frame in bodies do
			frame.Visible = i == index
		end
		note.Visible = index ~= 1
	end)
	note.Name = "Note"
	note.LayoutOrder = 2
	note.Size = UDim2.new(1, 0, 0, menu.ShopNoteHeight)
	note.BackgroundColor3 = colors.Band
	note.BorderSizePixel = 0
	note.Parent = made.content
	local noteLayout = Panel.stack(note, menu.Gap, true)
	noteLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	local notePad = Instance.new("UIPadding")
	notePad.PaddingLeft = UDim.new(0, menu.BandInset / 2)
	notePad.Parent = note
	local tag = Panel.text("PREVIEW", note, menu.ShopNoteTagSize, colors.CreamWhite)
	tag.Size = UDim2.fromOffset(menu.ShopNoteTag, menu.ShopNoteTagHeight)
	tag.BackgroundTransparency = 0
	tag.BackgroundColor3 = colors.Dark
	local line =
		Panel.text("Nothing is for sale yet: items and prices are examples.", note, menu.ShopNoteSize, colors.Ink)
	line.LayoutOrder = 1
	line.Size = UDim2.new(1, -menu.ShopNoteTag - 2 * menu.Gap, 1, 0)
	line.TextXAlignment = Enum.TextXAlignment.Left

	-- Daily Shop: today's row, then the featured item
	-- Abilities: really unlocked with Coins (AbilityShop)
	AbilityShop.build(body(1))

	local daily = body(2)
	-- The band names the row; the countdown sits at its right end in plain warm grey
	local today = Panel.band("Today's items", daily, 1)
	local countdown = Panel.text(leavesIn(), today, menu.ShopCountdownSize, colors.Grey, true)
	countdown.Name = "Countdown"
	countdown.AnchorPoint = Vector2.new(1, 0)
	countdown.Position = UDim2.new(1, -menu.BandInset, 0, 0)
	countdown.Size = UDim2.fromScale(0.5, 1)
	countdown.TextXAlignment = Enum.TextXAlignment.Right
	-- Widths share the body's room, so a scroll bar's inset never pushes the last card out of view
	local cardWidth = UDim.new(1 / #TODAY, -(#TODAY - 1) * menu.ShopCardGap / #TODAY)
	local todayRow = row(daily, 2, menu.ShopCardHeight)
	for i, offer in TODAY do
		card(offer, todayRow, i, cardWidth)
	end
	Panel.band("Featured", daily, 3)
	local featuredRow = row(daily, 4, menu.ShopFeaturedTile.Y + 2 * menu.ShopFeaturedPadding)
	featuredCard(FEATURED, featuredRow, 1, UDim.new(1, 0))

	-- Bundles and Passes: wide cards, two to a row
	for order, offers in { [3] = BUNDLES, [4] = PASSES } do
		local frame = body(order)
		local cards = row(frame, 1, menu.ShopWideHeight)
		for i, offer in offers do
			wideCard(offer, cards, i, UDim.new(0.5, -menu.ShopCardGap / 2))
		end
	end
	-- The countdown ticks while the shop is open, from the moment it opens
	local ticking: thread? = nil
	made.onOpen = function()
		if ticking then
			task.cancel(ticking)
		end
		ticking = task.spawn(function()
			while true do
				countdown.Text = leavesIn()
				task.wait(menu.ShopCountdownSeconds)
			end
		end)
	end
	made.onClose = function()
		if ticking then
			task.cancel(ticking)
			ticking = nil
		end
	end
	page = made
end

return ShopPanel
