--!strict
-- The Inventory panel (docs/PROGRESSION.md: Cosmetics), opened by the lobby's Inventory button (B). Separate from the
-- ability collection (Z). A tab for each kind (Cues, Ball sets, Shot effects, Victories, Emotes), a rarity filter, and
-- every cosmetic of that kind in a grid: owned ones bright, locked ones dimmed with where they come from, the equipped
-- one outlined in mint, and "NEW" on any owned one the player hasn't looked at yet. Two more filters: owned or locked,
-- and one collection (the set button cycles through them), with how many of that set are owned. Choosing one shows it big in a
-- turning 3D preview (drag to turn it) with its name, rarity and line, and Equip (or "Equipped"; the default of each
-- kind is always owned, and equipping it is how you take the others off).
--
-- It only asks: the server checks and saves what's equipped, and its answer redraws the panel. The marks of new items
-- in a tab clear once the tab has been shown.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Abilities = require(ReplicatedStorage.Shared.Progress.Abilities)
local Cosmetics = require(ReplicatedStorage.Shared.Progress.Cosmetics)
local CosmeticIcons = require(script.Parent.CosmeticIcons)
local CosmeticPreview = require(script.Parent.CosmeticPreview)
local CosmeticStore = require(script.Parent.CosmeticStore)
local Device = require(script.Parent.Device)
local Panel = require(script.Parent.Panel)

local InventoryPanel = {}

local menu = Theme.Menu
local colors = Theme.Kit.Colors

local SOURCES = {
	default = "Everyone has it",
	box = "Found in boxes",
	shop = "In the shop",
}

local page: Panel.Panel? = nil
local kindIndex = 1
local rarityFilter = "All"
local ownFilter = "All" -- or "Owned", "Locked"
local setFilter: string? = nil -- one of Cosmetics.COLLECTIONS, or every set
local chosen: string? = nil
local refresh: () -> () = function() end

local function label(text: string, parent: Instance, order: number, size: number, color: Color3, regular: boolean?)
	local made = Panel.text(text, parent, size, color, regular)
	made.LayoutOrder = order
	made.Size = UDim2.fromScale(1, 0)
	made.AutomaticSize = Enum.AutomaticSize.Y
	made.TextWrapped = true
	made.TextXAlignment = Enum.TextXAlignment.Left
	return made
end

local function kind(): string
	return Cosmetics.KINDS[kindIndex]
end

local function owns(cosmetic: Cosmetics.Cosmetic): boolean
	return CosmeticStore.owns(cosmetic.id, cosmetic.source == "default")
end

local function isEquipped(cosmetic: Cosmetics.Cosmetic): boolean
	local state = CosmeticStore.get()
	local id = if state then state.equipped[cosmetic.kind] else nil
	return (id or Cosmetics.DEFAULTS[cosmetic.kind]) == cosmetic.id
end

-- One item's square in the grid
local function tile(cosmetic: Cosmetics.Cosmetic, parent: Instance, order: number)
	local owned = owns(cosmetic)
	local square = Instance.new("TextButton")
	square.Name = cosmetic.id
	square.LayoutOrder = order
	square.BackgroundColor3 = colors.Dark
	square.BorderSizePixel = 0
	square.AutoButtonColor = false
	square.Text = ""
	square.Parent = parent
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Thickness = if chosen == cosmetic.id then 4 elseif isEquipped(cosmetic) then 3 else 2
	edge.Color = if chosen == cosmetic.id
		then colors.Cream
		elseif isEquipped(cosmetic) then colors.Mint
		elseif not owned then colors.Grey
		else (menu.Rarity :: any)[cosmetic.rarity]
	edge.Parent = square
	local icon = Instance.new("Frame")
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.fromScale(0.5, 0.06)
	icon.Size = UDim2.fromScale(0.68, 0.68)
	icon.BackgroundTransparency = 1
	icon.Parent = square
	CosmeticIcons.draw(cosmetic.id, icon)
	local name = Panel.text(cosmetic.name, square, menu.InventoryNameSize, colors.Cream)
	name.AnchorPoint = Vector2.new(0, 1)
	name.Position = UDim2.new(0, 4, 1, -4)
	name.Size = UDim2.new(1, -8, 0, menu.InventoryNameSize + 2)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	if not owned then
		local veil = Instance.new("Frame")
		veil.Size = UDim2.fromScale(1, 1)
		veil.BackgroundColor3 = colors.Dark
		veil.BackgroundTransparency = menu.InventoryLockedVeil
		veil.BorderSizePixel = 0
		veil.ZIndex = 3
		veil.Parent = square
		-- A padlock over the icon, drawn in code: a shackle (a cream ring's top half) over a cream body with a keyhole
		local lock = Instance.new("Frame")
		lock.Name = "Lock"
		lock.AnchorPoint = Vector2.new(0.5, 0.5)
		lock.Position = UDim2.fromScale(0.5, 0.4)
		lock.Size = UDim2.fromScale(menu.InventoryLock, menu.InventoryLock)
		lock.BackgroundTransparency = 1
		lock.ZIndex = 4
		lock.Parent = square
		local keep = Instance.new("UIAspectRatioConstraint")
		keep.Parent = lock
		local shackle = Instance.new("Frame")
		shackle.AnchorPoint = Vector2.new(0.5, 0)
		shackle.Position = UDim2.fromScale(0.5, 0)
		shackle.Size = UDim2.fromScale(0.6, 0.6)
		shackle.BackgroundTransparency = 1
		shackle.ZIndex = 4
		shackle.Parent = lock
		local ring = Instance.new("UIStroke")
		ring.Color = colors.Cream
		ring.Thickness = 3
		ring.Parent = shackle
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = shackle
		local body = Instance.new("Frame")
		body.AnchorPoint = Vector2.new(0.5, 1)
		body.Position = UDim2.fromScale(0.5, 1)
		body.Size = UDim2.fromScale(0.9, 0.6)
		body.BackgroundColor3 = colors.Cream
		body.BorderSizePixel = 0
		body.ZIndex = 5
		body.Parent = lock
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.15, 0)
		corner.Parent = body
		local hole = Instance.new("Frame")
		hole.AnchorPoint = Vector2.new(0.5, 0.5)
		hole.Position = UDim2.fromScale(0.5, 0.5)
		hole.Size = UDim2.fromScale(0.16, 0.4)
		hole.BackgroundColor3 = colors.Dark
		hole.BorderSizePixel = 0
		hole.ZIndex = 6
		hole.Parent = body
	end
	if owned and CosmeticStore.isFresh(cosmetic.id) and not isEquipped(cosmetic) then
		local new = Panel.text("NEW", square, menu.InventoryNewSize, colors.Ink)
		new.Name = "New"
		new.Position = UDim2.fromOffset(4, 4)
		new.Size = UDim2.fromOffset(menu.InventoryNewSize * 3, menu.InventoryNewSize + 4)
		new.BackgroundTransparency = 0
		new.BackgroundColor3 = colors.Mint
		new.ZIndex = 4
	end
	-- Equipped reads on the grid even while this tile is the chosen one, whose cream outline replaces the mint
	if owned and isEquipped(cosmetic) then
		local tag = Panel.text("EQUIPPED", square, menu.InventoryNewSize, colors.Ink)
		tag.Name = "Equipped"
		tag.AnchorPoint = Vector2.new(1, 0)
		tag.Position = UDim2.new(1, -4, 0, 4)
		tag.Size = UDim2.fromOffset(menu.InventoryNewSize * 6, menu.InventoryNewSize + 4)
		tag.BackgroundTransparency = 0
		tag.BackgroundColor3 = colors.Mint
		tag.ZIndex = 4
	end
	square.Activated:Connect(function()
		chosen = cosmetic.id
		refresh()
	end)
end

-- The chosen item, big: its preview, words and button
local function detail(parent: Frame, cosmetic: Cosmetics.Cosmetic)
	parent:ClearAllChildren()
	local layout = Panel.stack(parent, menu.Gap, true)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	local view =
		CosmeticPreview.view(cosmetic.id, parent, UDim2.fromOffset(menu.InventoryPreview, menu.InventoryPreview))
	view.LayoutOrder = 1
	local words = Instance.new("Frame")
	words.LayoutOrder = 2
	words.Size = UDim2.new(1, -menu.InventoryPreview - menu.Gap, 0, menu.InventoryPreview)
	words.BackgroundTransparency = 1
	words.Parent = parent
	Panel.stack(words, menu.Gap / 2)
	label(cosmetic.name, words, 1, menu.RevealNameSize, colors.Ink)
	label(
		`{string.upper(cosmetic.rarity)} · {Cosmetics.KIND_NAMES[cosmetic.kind]} · {cosmetic.collection}`,
		words,
		2,
		menu.RevealRaritySize,
		(menu.RarityText :: any)[cosmetic.rarity] or colors.Ink
	)
	label(cosmetic.line, words, 3, menu.RevealLineSize, colors.Grey, true)
	local owned = owns(cosmetic)
	label(if owned then "Owned" else SOURCES[cosmetic.source] or "", words, 4, menu.RevealLineSize, colors.Ink, true)
	if cosmetic.kind == "emote" and owned then
		local how = if Device.isTouch()
			then "Tap Emote in the lobby to play it."
			else "Play your emote with G in the lobby."
		label(how, words, 5, menu.RevealLineSize, colors.Grey, true)
	end
	local action = Instance.new("Frame")
	action.LayoutOrder = 6
	action.Size = UDim2.fromOffset(menu.RowButton.X, Panel.touch(menu.ButtonHeight))
	action.BackgroundTransparency = 1
	action.Parent = words
	if not owned then
		return
	end
	if isEquipped(cosmetic) then
		-- A real state, in the grid's EQUIPPED tag style: ink on mint, filling the button's place (U27)
		local flat = Panel.text("EQUIPPED", action, menu.RowButtonTextSize, colors.Ink)
		flat.Name = "Equipped"
		flat.Size = UDim2.fromScale(1, 1)
		flat.TextXAlignment = Enum.TextXAlignment.Center
		flat.BackgroundTransparency = 0
		flat.BackgroundColor3 = colors.Mint
	else
		local made = Panel.mainButton("Equip", action)
		made.holder.Size = UDim2.fromScale(1, 1)
		made.button.Activated:Connect(function()
			CosmeticStore.equip(cosmetic.kind, cosmetic.id)
		end)
	end
end

function InventoryPanel.toggle()
	if page then
		page.toggle()
	end
end

function InventoryPanel.close()
	if page then
		page.close()
	end
end

function InventoryPanel.build(playerGui: Instance)
	local made = Panel.new(playerGui, "Inventory", "Inventory", menu.InventoryWidth)
	local names = {}
	for _, k in Cosmetics.KINDS do
		table.insert(names, Cosmetics.KIND_NAMES[k])
	end
	local strip = Panel.tabs(made.content, 1, names, function(index: number)
		kindIndex = index
		chosen = nil
		refresh()
	end)
	for _, tab in strip:GetChildren() do
		if tab:IsA("TextButton") then
			tab.Size = UDim2.new(
				1 / #names,
				-menu.TabStripPadding - menu.TabStripPadding / #names,
				0,
				Panel.touch(menu.TabHeight)
			)
		end
	end
	-- Each filter row starts with what it filters, so its "All" reads as "all rarities" or "owned and locked" (U33)
	local function rowLabel(text: string, row: Instance)
		local name = Panel.text(text, row, menu.FilterTextSize, colors.Grey)
		name.Name = "RowLabel"
		name.LayoutOrder = 0
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.Size = UDim2.new(0, menu.FilterLabelWidth, 1, 0)
	end
	-- The rarity filter
	local filters = Panel.filterRow(made.content, 2)
	filters.Name = "Rarity"
	rowLabel(menu.FilterRarityLabel, filters)
	local rarityShows: { [string]: (on: boolean) -> () } = {}
	local rarities = { "All" }
	for _, rarity in Abilities.RARITIES do
		table.insert(rarities, rarity)
	end
	for i, name in rarities do
		local tab, show = Panel.filterTab(name, filters, i, menu.FilterWidth)
		rarityShows[name] = show
		tab.Activated:Connect(function()
			rarityFilter = name
			refresh()
		end)
	end
	-- Owned or locked, and the collection
	local second = Instance.new("Frame")
	second.Name = "Show"
	second.LayoutOrder = 3
	second.Size = UDim2.new(1, 0, 0, Panel.touch(menu.FilterHeight))
	second.BackgroundTransparency = 1
	second.Parent = made.content
	Panel.stack(second, menu.TabStripPadding, true)
	rowLabel(menu.FilterShowLabel, second)
	local ownShows: { [string]: (on: boolean) -> () } = {}
	for i, name in { "All", "Owned", "Locked" } do
		local tab, show = Panel.filterTab(name, second, i, menu.FilterWidth)
		ownShows[name] = show
		tab.Activated:Connect(function()
			ownFilter = name
			refresh()
		end)
	end
	local setTab, showSet = Panel.filterTab("Set", second, 4, menu.FilterWidth * 2)
	setTab.Activated:Connect(function()
		local at = if setFilter then table.find(Cosmetics.COLLECTIONS, setFilter) else 0
		setFilter = Cosmetics.COLLECTIONS[(at or 0) + 1]
		refresh()
	end)
	local chosenBox = Instance.new("Frame")
	chosenBox.Name = "Chosen"
	chosenBox.LayoutOrder = 4
	chosenBox.Size = UDim2.new(1, 0, 0, menu.InventoryPreview)
	chosenBox.BackgroundTransparency = 1
	chosenBox.Parent = made.content
	local count = label("", made.content, 5, menu.NoticeSize, colors.Grey, true)
	local gridFrame = Instance.new("Frame")
	gridFrame.Name = "Grid"
	gridFrame.LayoutOrder = 6
	gridFrame.Size = UDim2.fromScale(1, 0)
	gridFrame.AutomaticSize = Enum.AutomaticSize.Y
	gridFrame.BackgroundTransparency = 1
	gridFrame.Parent = made.content
	local empty = label("", made.content, 7, menu.NoticeSize, colors.Grey, true)
	-- The server's answer when it refuses an equip, until the next refresh
	local notice = label("", made.content, 8, menu.NoticeSize, colors.Red, true)
	CosmeticStore.onResult(function(result: CosmeticStore.Result)
		if result.kind == "refused" and made.isOpen() then
			Panel.note(notice, result.why or menu.RefusedText, true)
		end
	end)

	refresh = function()
		notice.Text = ""
		for name, show in rarityShows do
			show(rarityFilter == name)
		end
		for name, show in ownShows do
			show(ownFilter == name)
		end
		setTab.Text = if setFilter then `Set: {setFilter}` else "Set: all"
		showSet(setFilter ~= nil)
		gridFrame:ClearAllChildren()
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(menu.InventoryTile, menu.InventoryTile)
		grid.CellPadding = UDim2.fromOffset(menu.Gap, menu.Gap)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = gridFrame
		local all = Cosmetics.ofKind(kind())
		local shown = {}
		local ownedCount = 0
		for _, cosmetic in all do
			if owns(cosmetic) then
				ownedCount += 1
			end
			local ownedOne = owns(cosmetic)
			if
				(rarityFilter == "All" or cosmetic.rarity == rarityFilter)
				and (ownFilter == "All" or (ownFilter == "Owned") == ownedOne)
				and (not setFilter or cosmetic.collection == setFilter)
			then
				table.insert(shown, cosmetic)
			end
		end
		-- Owned first, then by rarity, as the catalog lists them
		table.sort(shown, function(a: Cosmetics.Cosmetic, b: Cosmetics.Cosmetic): boolean
			local ao, bo = owns(a), owns(b)
			if ao ~= bo then
				return ao
			end
			return (table.find(all, a) or 0) < (table.find(all, b) or 0)
		end)
		for i, cosmetic in shown do
			tile(cosmetic, gridFrame, i)
		end
		-- A set's progress counts every kind, so it reads as the whole collection
		local setText = ""
		if setFilter then
			local inSet, ownedInSet = 0, 0
			for _, cosmetic in Cosmetics.LIST do
				if cosmetic.collection == setFilter then
					inSet += 1
					ownedInSet += if owns(cosmetic) then 1 else 0
				end
			end
			setText = ` · {setFilter} set: {ownedInSet} of {inSet}`
		end
		local noun = string.gsub(string.lower(names[kindIndex]), "^victory$", "victories")
		count.Text = if CosmeticStore.get() then `{ownedCount} of {#all} {noun} owned{setText}` else menu.LoadingText
		Panel.note(empty, if #shown == 0 and CosmeticStore.get() then menu.NoMatchText else "")
		local pick = if chosen then Cosmetics.get(chosen) else nil
		if not pick or pick.kind ~= kind() then
			local state = CosmeticStore.get()
			pick = Cosmetics.get(if state then state.equipped[kind()] else nil)
				or Cosmetics.get(Cosmetics.DEFAULTS[kind()])
		end
		-- The turning preview only while the panel shows
		if pick and made.isOpen() then
			detail(chosenBox, pick)
		end
		-- Owned items shown here aren't new any more
		if made.isOpen() then
			local seen = {}
			for _, cosmetic in all do
				if CosmeticStore.isFresh(cosmetic.id) then
					table.insert(seen, cosmetic.id)
				end
			end
			if #seen > 0 then
				task.delay(1.5, function()
					if made.isOpen() and kind() == all[1].kind then
						CosmeticStore.seen(seen)
					end
				end)
			end
		end
	end
	CosmeticStore.onChanged(function()
		refresh()
	end)
	made.onOpen = function()
		refresh()
	end
	made.onClose = function()
		chosenBox:ClearAllChildren()
	end
	page = made
end

return InventoryPanel
