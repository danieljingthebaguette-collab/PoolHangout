--!strict
-- The shop's cosmetic tabs (docs/PROGRESSION.md: Cosmetics): Daily Shop, Boxes and Cosmetics. Everything costs Coins
-- earned by playing, never Robux. Each buy asks twice: the first click turns the button into "Buy for 250?", and
-- only a second click within a few seconds sends it. Prices, today's offers, what each box can give and what the
-- player owns all come from the server (CosmeticStore); the server checks every buy again and answers, so what
-- shows is what it holds. No discounts, no "only 2 left", no limited stock: today's offers simply change at
-- midnight UTC, with a countdown to then from the server's clock.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Boxes = require(ReplicatedStorage.Shared.Progress.Boxes)
local Cosmetics = require(ReplicatedStorage.Shared.Progress.Cosmetics)
local Card = require(script.Parent.Card)
local CosmeticIcons = require(script.Parent.CosmeticIcons)
local CosmeticStore = require(script.Parent.CosmeticStore)
local OddsLines = require(script.Parent.OddsLines)
local Panel = require(script.Parent.Panel)
local Progress = require(script.Parent.Progress)
local Ui = require(script.Parent.Ui)

local CosmeticShop = {}

local menu = Theme.Menu
local colors = Theme.Kit.Colors
-- How long a "Buy for …?" button waits for its second click

local function label(text: string, parent: Instance, order: number, size: number, color: Color3, regular: boolean?)
	local made = Panel.text(text, parent, size, color, regular)
	made.LayoutOrder = order
	made.Size = UDim2.fromScale(1, 0)
	made.AutomaticSize = Enum.AutomaticSize.Y
	made.TextWrapped = true
	made.TextXAlignment = Enum.TextXAlignment.Left
	return made
end

-- A card's height: taller on a phone, by as much as its buy button is
local function cardHeight(): number
	return menu.ShopCardHeight + menu.RarityTag.Y + Panel.touch(menu.ShopBuyHeight) - menu.ShopBuyHeight
end

local function coins(): number
	local state = Progress.get()
	return if state then state.coins else 0
end

-- A buy button that asks before it spends: "{price} Coins", then "Buy for {price}?", then `send`. Shows "Owned"
-- (flat) when `owned`. Only an affordable buy is mint: one the player can't afford is dark with grey words, "Need {price}
-- Coins", and a press still explains, "Need {n} more" (U36).
local function buyButton(parent: Instance, price: number, owned: boolean, send: () -> ()): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Buy"
	holder.Size = UDim2.new(1, 0, 0, Panel.touch(menu.ShopBuyHeight))
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	if owned then
		local flat = Panel.text("Owned", holder, menu.ShopSoonSize, colors.Grey)
		flat.Size = UDim2.fromScale(1, 1)
		flat.BackgroundTransparency = 0
		flat.BackgroundColor3 = colors.Band
		return holder
	end
	local short = coins() < price
	local idle = if short then `Need {price} Coins` else `{price} Coins`
	local made = if short then Ui.kitButton(idle, nil, holder) else Panel.mainButton(idle, holder)
	made.holder.Size = UDim2.fromScale(1, 1)
	made.button.TextSize = menu.ShopSoonSize
	if short then
		made.button.TextColor3 = colors.Grey
	end
	Panel.confirm(made, idle, `Buy for {price}?`, send, function(): string?
		return if coins() < price then `Need {price - coins()} more` else nil
	end)
	return holder
end

-- A cosmetic's card: its icon on a dark tile with its kind's tag, its name, its rarity, and its buy button
local function itemCard(id: string, price: number, where: string, parent: Instance, order: number, width: UDim)
	local cosmetic = Cosmetics.get(id)
	if not cosmetic then
		return
	end
	local pad = menu.ShopCardPadding
	local box = Instance.new("Frame")
	box.Name = id
	box.LayoutOrder = order
	box.Size = UDim2.new(width, UDim.new(0, cardHeight()))
	Card.style(box, false, true)
	box.BackgroundColor3 = colors.Band
	box.Parent = parent
	local tile = Instance.new("Frame")
	tile.Name = "Preview"
	tile.Position = UDim2.fromOffset(pad, pad)
	tile.Size = UDim2.new(1, -2 * pad, 0, menu.ShopPreview)
	tile.BackgroundColor3 = menu.ShopPreviewBack
	tile.BorderSizePixel = 0
	tile.ClipsDescendants = true
	tile.Parent = box
	local icon = Instance.new("Frame")
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromOffset(menu.ShopPreview * 0.85, menu.ShopPreview * 0.85)
	if cosmetic.kind == "effect" then
		-- A shot effect is a streak, wider than tall: it takes the tile's width (U27)
		icon.Size = UDim2.new(menu.ShopEffectWidth, 0, 0, menu.ShopPreview * 0.85)
	end
	icon.BackgroundTransparency = 1
	icon.Parent = tile
	CosmeticIcons.draw(id, icon)
	local tag = Panel.text(string.upper(Cosmetics.KIND_NAMES[cosmetic.kind]), tile, menu.ShopTagSize, colors.Dark)
	tag.AutomaticSize = Enum.AutomaticSize.X
	tag.Size = UDim2.fromOffset(0, menu.ShopTagHeight)
	tag.BackgroundTransparency = 0
	tag.BackgroundColor3 = colors.Cream
	local words = Instance.new("Frame")
	words.Position = UDim2.fromOffset(pad + menu.ShopTextInset, pad + menu.ShopPreview + menu.ShopNameGap)
	words.Size = UDim2.new(1, -2 * (pad + menu.ShopTextInset), 0, menu.ShopNameSize + menu.RarityTag.Y + 8)
	words.BackgroundTransparency = 1
	words.Parent = box
	Panel.stack(words, 4)
	local name = label(cosmetic.name, words, 1, menu.ShopNameSize, colors.Ink)
	name.TextWrapped = false
	name.TextTruncate = Enum.TextTruncate.AtEnd
	label(string.upper(cosmetic.rarity), words, 2, menu.RarityTagSize, (menu.RarityText :: any)[cosmetic.rarity])
	local buy = buyButton(box, price, CosmeticStore.owns(id, cosmetic.source == "default"), function()
		CosmeticStore.buy(id, where)
	end)
	buy.AnchorPoint = Vector2.new(0, 1)
	buy.Position = UDim2.new(0, pad, 1, -pad)
	buy.Size = UDim2.new(1, -2 * pad, 0, Panel.touch(menu.ShopBuyHeight))
end

-- A row of cards, wrapping onto new rows
local function grid(parent: Instance, order: number, columns: number): (Frame, UDim)
	local frame = Instance.new("Frame")
	frame.Name = "Grid"
	frame.LayoutOrder = order
	frame.Size = UDim2.fromScale(1, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundTransparency = 1
	frame.Parent = parent
	local layout = Instance.new("UIGridLayout")
	layout.CellPadding = UDim2.fromOffset(menu.ShopCardGap, menu.ShopCardGap)
	layout.CellSize = UDim2.new(1 / columns, -menu.ShopCardGap, 0, cardHeight())
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame
	return frame, UDim.new(1, 0)
end

local function countdown(): string
	local state = CosmeticStore.get()
	if not state then
		return ""
	end
	local left = math.max(0, math.floor(state.dailyEndsAt - workspace:GetServerTimeNow()))
	return `New items in {left // 3600}h {left % 3600 // 60}m {left % 60}s`
end

-- Builds the three tabs into their bodies; returns a function the shop calls every second while it's open
function CosmeticShop.build(daily: Frame, boxes: Frame, direct: Frame): () -> ()
	local notice: { TextLabel } = {}
	local function say(text: string, refused: boolean?)
		for _, line in notice do
			Panel.note(line, text, refused)
		end
	end
	local function head(body: Frame, title: string, line: string): TextLabel
		local band = Panel.band(title, body, 1)
		local balance = Panel.text("", band, menu.ShopCountdownSize, colors.Ink)
		balance.Name = "Coins"
		balance.AnchorPoint = Vector2.new(1, 0)
		balance.Position = UDim2.new(1, -menu.BandInset, 0, 0)
		balance.Size = UDim2.fromScale(0.5, 1)
		balance.TextXAlignment = Enum.TextXAlignment.Right
		label(line, body, 2, menu.ShopOddsSize, colors.Grey, true)
		table.insert(notice, label("", body, 3, menu.NoticeSize, colors.Ink, true))
		return balance
	end
	local balances = {
		head(
			daily,
			"Today's items",
			"Four cosmetics a day for Coins, the same in every server. They change at midnight UTC."
		),
		head(
			boxes,
			"Boxes",
			"Each box gives one cosmetic you don't own yet, with the chances shown. Earn one free every few games you finish."
		),
		head(direct, "Cosmetics", "Buy any shop cosmetic directly. Box-only items come from boxes."),
	}
	local clock = label("", daily, 4, menu.ShopCountdownSize, colors.Grey, true)
	clock.Name = "Countdown"
	local dailyGrid = grid(daily, 5, menu.ShopDailyColumns)
	local boxList = Instance.new("Frame")
	boxList.Name = "List"
	boxList.LayoutOrder = 4
	boxList.Size = UDim2.fromScale(1, 0)
	boxList.AutomaticSize = Enum.AutomaticSize.Y
	boxList.BackgroundTransparency = 1
	boxList.Parent = boxes
	Panel.stack(boxList, menu.Gap)
	local directList = Instance.new("Frame")
	directList.Name = "List"
	directList.LayoutOrder = 4
	directList.Size = UDim2.fromScale(1, 0)
	directList.AutomaticSize = Enum.AutomaticSize.Y
	directList.BackgroundTransparency = 1
	directList.Parent = direct
	Panel.stack(directList, menu.Gap)

	local function boxRow(state: CosmeticStore.BoxState, order: number)
		local box = Boxes.get(state.id)
		if not box then
			return
		end
		-- The card, a fixed height: its brackets and dots stay out of the layout inside it
		local card = Instance.new("Frame")
		card.Name = state.id
		card.LayoutOrder = order
		card.Size = UDim2.new(1, 0, 0, menu.ShopWideHeight)
		Card.style(card, false, true)
		card.BackgroundColor3 = colors.Band
		card.Parent = boxList
		local row = Instance.new("Frame")
		row.Name = "Inner"
		row.Size = UDim2.fromScale(1, 1)
		row.BackgroundTransparency = 1
		row.Parent = card
		local inset = Instance.new("UIPadding")
		inset.PaddingLeft = UDim.new(0, menu.ShopCardPadding)
		inset.PaddingRight = inset.PaddingLeft
		inset.PaddingTop = inset.PaddingLeft
		inset.PaddingBottom = inset.PaddingLeft
		inset.Parent = row
		local layout = Panel.stack(row, menu.Gap, true)
		layout.VerticalAlignment = Enum.VerticalAlignment.Top
		local tile = Instance.new("Frame")
		tile.LayoutOrder = 1
		tile.Size = UDim2.fromOffset(menu.ShopPreview, menu.ShopPreview)
		tile.BackgroundColor3 = menu.ShopPreviewBack
		tile.BorderSizePixel = 0
		tile.Parent = row
		local icon = Instance.new("Frame")
		icon.Size = UDim2.fromScale(1, 1)
		icon.BackgroundTransparency = 1
		icon.Parent = tile
		CosmeticIcons.box(box.look, icon)
		local words = Instance.new("Frame")
		words.LayoutOrder = 2
		words.Size = UDim2.new(1, -menu.ShopPreview - menu.ShopBuyWidth - 2 * menu.Gap, 0, 0)
		words.AutomaticSize = Enum.AutomaticSize.Y
		words.BackgroundTransparency = 1
		words.Parent = row
		Panel.stack(words, 3)
		label(box.name, words, 1, menu.ShopNameSize, colors.Ink)
		-- Ink like the body text: warm grey on the cream row read too faint (U34)
		label(box.line, words, 2, menu.ShopKindSize, colors.Ink, true)
		-- Every chance, adding up to 100%, or why it's empty
		if #state.odds == 0 then
			label(
				`You own everything in it: opening one gives {state.refund} Coins back.`,
				words,
				3,
				menu.ShopOddsSize,
				colors.Ink,
				true
			)
		else
			-- One ink line per rarity (U31): "Common 60%: Maple, Walnut, Pastel"
			local entries: { OddsLines.Entry } = {}
			for _, chance in state.odds do
				local cosmetic = Cosmetics.get(chance.id)
				if cosmetic then
					table.insert(entries, { name = cosmetic.name, rarity = cosmetic.rarity, chance = chance.chance })
				end
			end
			for i, text in OddsLines.lines(entries) do
				label(text, words, 2 + i, menu.ShopOddsSize, colors.Ink, true)
			end
		end
		local actions = Instance.new("Frame")
		actions.LayoutOrder = 3
		actions.Size = UDim2.fromOffset(menu.ShopBuyWidth, 2 * Panel.touch(menu.ShopBuyHeight) + menu.Gap / 2)
		actions.BackgroundTransparency = 1
		actions.Parent = row
		Panel.stack(actions, menu.Gap / 2)
		local open = Ui.kitButton(if state.held > 0 then `Open ({state.held})` else "None held", nil, actions)
		open.holder.LayoutOrder = 1
		open.holder.Size = UDim2.new(1, 0, 0, Panel.touch(menu.ShopBuyHeight))
		open.button.TextSize = menu.ShopSoonSize
		open.button.Activated:Connect(function()
			if state.held > 0 then
				say("")
				CosmeticStore.open(state.id)
			end
		end)
		if state.price then
			local buy = buyButton(actions, state.price, false, function()
				CosmeticStore.buyBox(state.id)
			end)
			buy.LayoutOrder = 2
		end
	end

	local function refresh()
		local state = CosmeticStore.get()
		for _, balance in balances do
			balance.Text = `{coins()} Coins`
		end
		for _, child in dailyGrid:GetChildren() do
			if not child:IsA("UIGridLayout") then
				child:Destroy()
			end
		end
		for _, child in boxList:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for _, child in directList:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		if not state then
			return
		end
		for i, offer in state.daily do
			itemCard(offer.id, offer.price, "daily", dailyGrid, i, UDim.new(1, 0))
		end
		for i, box in state.boxes do
			boxRow(box, i)
		end
		-- Direct: by kind, each kind's grid of what the shop sells
		local order = 0
		for _, kind in Cosmetics.KINDS do
			local items: { { id: string, price: number } } = {}
			for _, cosmetic in Cosmetics.ofKind(kind) do
				local price = state.prices[cosmetic.id]
				if type(price) == "number" then
					table.insert(items, { id = cosmetic.id, price = price })
				end
			end
			if #items > 0 then
				order += 1
				local section = Instance.new("Frame")
				section.Name = kind
				section.LayoutOrder = order
				section.Size = UDim2.fromScale(1, 0)
				section.AutomaticSize = Enum.AutomaticSize.Y
				section.BackgroundTransparency = 1
				section.Parent = directList
				Panel.stack(section, menu.Gap / 2)
				label(Cosmetics.KIND_NAMES[kind], section, 1, menu.ShopNameSize, colors.Ink)
				local kindGrid = grid(section, 2, menu.ShopDailyColumns)
				for i, item in items do
					itemCard(item.id, item.price, "direct", kindGrid, i, UDim.new(1, 0))
				end
			end
		end
	end
	CosmeticStore.onChanged(function()
		refresh()
	end)
	-- The buy buttons are drawn for the Coins the player had, so a change in Coins redraws them (U36)
	local drawnFor = coins()
	Progress.onChanged(function()
		for _, balance in balances do
			balance.Text = `{coins()} Coins`
		end
		if coins() ~= drawnFor then
			drawnFor = coins()
			refresh()
		end
	end)
	CosmeticStore.onResult(function(result: CosmeticStore.Result)
		if result.kind == "refused" then
			say(result.why or menu.RefusedText, true)
			refresh()
		elseif result.kind == "buy" then
			local cosmetic = if result.id then Cosmetics.get(result.id) else nil
			say(if cosmetic then `{cosmetic.name} is yours: equip it in your Inventory (B).` else "")
		elseif result.kind == "box" then
			say("Box bought: open it whenever you like.")
		elseif result.kind == "earned" then
			local box = if result.box then Boxes.get(result.box) else nil
			say(if box then `You earned a {box.name} for playing!` else "")
		end
	end)
	refresh()
	return function()
		clock.Text = countdown()
	end
end

return CosmeticShop
