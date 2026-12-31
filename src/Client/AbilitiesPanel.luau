--!strict
-- The Abilities panel, the player's permanent collection (docs/PROGRESSION.md), opened by the lobby's Abilities button
-- (LobbyButtons, Z). At the top their Coins and their loadout: one square per slot holding an equipped ability's icon,
-- clicked to take it off. Then filters by rarity and by kind (Placement or Enhancer), and every ability, owned or not,
-- with its icon, name, rarity, kind, mastery tier (Shared/Progress/Mastery) and line, and a button: Equip, Unequip,
-- "Unlock in Shop" or "Coming soon". The achievements moved to the Profile (Client/ProfilePanel).
--
-- It only asks: equipping sends the whole new loadout to the server, which checks it (Shared/Progress/Loadout) and
-- answers with the player's state, so what shows is always what the server holds. The loadout can't change at a table.
-- Its close button, Esc, Z and joining a table close it. A plain first look on the kit for the art pass to restyle:
-- every size and colour is in Theme.Menu.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Abilities = require(ReplicatedStorage.Shared.Progress.Abilities)
local Config = require(ReplicatedStorage.Shared.Config)
local Mastery = require(ReplicatedStorage.Shared.Progress.Mastery)
local Device = require(script.Parent.Device)
local ItemIcons = require(script.Parent.ItemIcons)
local Panel = require(script.Parent.Panel)
local Progress = require(script.Parent.Progress)
local Ui = require(script.Parent.Ui)

local AbilitiesPanel = {}

local EARN = "Unlock abilities with Coins in the Shop. Equip the ones you want to bring into games."
local USE = "In a game your bar fills and gives you one of your equipped abilities. Press 1 or 2 to use it."
local USE_TOUCH = "In a game your bar fills and gives you one of your equipped abilities. Tap its square to use it."

local menu = Theme.Menu
local colors = Theme.Kit.Colors
local progressUi = Theme.ProgressUi

local page: Panel.Panel? = nil
local atTable = false
-- Filters: "All" or a rarity, and "All" or a category
local rarityFilter = "All"
local categoryFilter = "All"
-- Rebuilds the parts that follow the player's state
local refresh: () -> () = function() end
local notice: TextLabel? = nil

local function say(text: string)
	if notice then
		notice.Text = text
	end
end

-- Text that wraps to the width it's given and grows down to fit
local function paragraph(
	text: string,
	parent: Instance,
	order: number,
	size: number,
	color: Color3,
	regular: boolean?
): TextLabel
	local label = Panel.text(text, parent, size, color, regular)
	label.LayoutOrder = order
	label.Size = UDim2.fromScale(1, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	return label
end

local function box(parent: Instance, order: number, color: Color3?): Frame
	local frame = Instance.new("Frame")
	frame.LayoutOrder = order
	frame.Size = UDim2.fromScale(1, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundColor3 = color or colors.Band
	frame.BackgroundTransparency = if color then 0 else 1
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local function pad(frame: GuiObject, size: number)
	local inset = Instance.new("UIPadding")
	inset.PaddingLeft = UDim.new(0, size)
	inset.PaddingRight = inset.PaddingLeft
	inset.PaddingTop = inset.PaddingLeft
	inset.PaddingBottom = inset.PaddingLeft
	inset.Parent = frame
end

-- An icon on a dark square
local function iconBox(id: string, parent: Instance, size: number, order: number, dim: boolean?): Frame
	local square = Instance.new("Frame")
	square.LayoutOrder = order
	square.Size = UDim2.fromOffset(size, size)
	square.BackgroundColor3 = colors.Dark
	square.BorderSizePixel = 0
	square.Parent = parent
	local icon = Instance.new("Frame")
	icon.Position = UDim2.fromOffset(menu.AbilitiesIconInset, menu.AbilitiesIconInset)
	icon.Size = UDim2.new(1, -2 * menu.AbilitiesIconInset, 1, -2 * menu.AbilitiesIconInset)
	icon.BackgroundTransparency = 1
	icon.Parent = square
	ItemIcons.draw(id, icon)
	if dim then
		local veil = Instance.new("Frame")
		veil.Size = UDim2.fromScale(1, 1)
		veil.BackgroundColor3 = colors.Dark
		veil.BackgroundTransparency = 0.45
		veil.BorderSizePixel = 0
		veil.ZIndex = 2
		veil.Parent = square
	end
	return square
end

-- "COMMON" in the rarity's colour on a dark tag
local function rarityTag(rarity: string, parent: Instance, order: number): TextLabel
	local tag = Panel.text(string.upper(rarity), parent, menu.RarityTagSize, (menu.Rarity :: any)[rarity])
	tag.LayoutOrder = order
	tag.Size = UDim2.fromOffset(menu.RarityTag.X, menu.RarityTag.Y)
	tag.BackgroundTransparency = 0
	tag.BackgroundColor3 = colors.Dark
	return tag
end

-- How far an owned ability's mastery is (Shared/Progress/Mastery), as a tag as tall as the rarity tag: "MASTERY 3/5"
-- in warm grey on the band colour before the first tier, then the tier's name in its colour on a dark tag
local function masteryTag(id: string, parent: Instance, order: number)
	local state = Progress.get()
	local uses = if state and state.mastery then state.mastery[id] or 0 else 0
	local tier, into, needed = Mastery.tier(uses)
	local look = progressUi.Mastery
	-- A clear gap from the kind before it
	local spacer = Instance.new("Frame")
	spacer.LayoutOrder = order
	spacer.Size = UDim2.fromOffset(look.Gap - menu.Gap / 2, 1)
	spacer.BackgroundTransparency = 1
	spacer.Parent = parent
	local name = Config.Progress.Mastery.TierNames[tier]
	local tag = if tier == 0 or not name
		then Panel.text(`MASTERY {into}/{needed}`, parent, look.TagSize, colors.Grey)
		else Panel.text(string.upper(name), parent, look.TagSize, look.Colors[tier] or colors.Cream)
	tag.Name = "Mastery"
	tag.LayoutOrder = order + 1
	tag.Size = UDim2.fromOffset(if tier == 0 then look.NoneWidth else look.Tag.X, menu.RarityTag.Y)
	tag.BackgroundTransparency = 0
	tag.BackgroundColor3 = if tier == 0 then look.NoneFill else colors.Dark
	Panel.tooltip(tag, `Used {uses} {if uses == 1 then "time" else "times"} in real games`)
end

-- Sends a new loadout, after the checks a player can see coming
local function equip(ids: { string })
	if atTable then
		say("Change your loadout after the game.")
		return
	end
	say("")
	Progress.equip(ids)
end

local function toggleEquip(id: string)
	local state = Progress.get()
	if not state then
		return
	end
	local ids = table.clone(state.loadout)
	local at = table.find(ids, id)
	if at then
		if #ids <= 1 then
			say("Keep at least one ability equipped.")
			return
		end
		table.remove(ids, at)
	else
		if #ids >= state.slots then
			say(`Your loadout is full: take one off first (up to {state.slots}).`)
			return
		end
		table.insert(ids, id)
	end
	equip(ids)
end

-- A row of kit filter tabs, one chosen at a time
local function filterRow(parent: Instance, order: number, names: { string }, chosen: () -> string, set: (string) -> ())
	local strip = Panel.filterRow(parent, order)
	local shows: { [string]: (on: boolean) -> () } = {}
	local function paint()
		for name, show in shows do
			show(chosen() == name)
		end
	end
	for i, name in names do
		local tab, show = Panel.filterTab(name, strip, i, menu.FilterWidth)
		shows[name] = show
		tab.Activated:Connect(function()
			set(name)
			paint()
			refresh()
		end)
	end
	paint()
end

-- The loadout's squares: an equipped ability's icon, or empty; clicking a full one takes it off
local function buildLoadout(parent: Frame, state: Progress.State)
	parent:ClearAllChildren()
	local layout = Panel.stack(parent, menu.LoadoutSlotGap, true)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	for slot = 1, state.slots do
		local id = state.loadout[slot]
		local square = Instance.new("TextButton")
		square.LayoutOrder = slot
		square.Size = UDim2.fromOffset(menu.LoadoutSlot, menu.LoadoutSlot)
		square.BackgroundColor3 = colors.Dark
		square.BorderSizePixel = 0
		square.AutoButtonColor = false
		square.Text = ""
		square.Parent = parent
		local edge = Instance.new("UIStroke")
		edge.Color = colors.Cream
		edge.Thickness = 2
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Parent = square
		local icon = Instance.new("Frame")
		icon.Position = UDim2.fromOffset(menu.AbilitiesIconInset, menu.AbilitiesIconInset)
		icon.Size = UDim2.new(1, -2 * menu.AbilitiesIconInset, 1, -2 * menu.AbilitiesIconInset)
		icon.BackgroundTransparency = 1
		icon.Parent = square
		local ability = if id then Abilities.get(id) else nil
		Panel.tooltip(
			square,
			if ability then `{ability.name}: click to take it off` else "Empty: equip an ability below"
		)
		if id then
			ItemIcons.draw(id, icon)
			square.Activated:Connect(function()
				toggleEquip(id)
			end)
		end
		Ui.keyTab(tostring(slot), square, menu.LoadoutKeySize + 8, menu.LoadoutKeySize)
	end
end

-- One ability's row: icon, name with its rarity tag and kind, its line, and its button
local function abilityRow(ability: Abilities.Ability, parent: Instance, order: number)
	local owned = Progress.owns(ability.id)
	local equipped = Progress.equipped(ability.id)
	local row = box(parent, order, colors.Band)
	row.Name = ability.id
	pad(row, menu.Gap / 2)
	local layout = Panel.stack(row, menu.AbilitiesIconGap, true)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	iconBox(ability.id, row, menu.AbilitiesIcon, 1, not owned)
	local words = Instance.new("Frame")
	words.LayoutOrder = 2
	words.Size = UDim2.new(1, -menu.AbilitiesIcon - menu.RowButton.X - 2 * menu.AbilitiesIconGap, 0, 0)
	words.AutomaticSize = Enum.AutomaticSize.Y
	words.BackgroundTransparency = 1
	words.Parent = row
	Panel.stack(words, 2)
	local head = Instance.new("Frame")
	head.LayoutOrder = 1
	head.Size = UDim2.new(1, 0, 0, menu.RarityTag.Y + 4)
	head.BackgroundTransparency = 1
	head.Parent = words
	local headLayout = Panel.stack(head, menu.Gap / 2, true)
	headLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	local name = Panel.text(ability.name, head, menu.AbilitiesNameSize, if owned then colors.Ink else menu.LockedTint)
	name.AutomaticSize = Enum.AutomaticSize.X
	name.Size = UDim2.fromScale(0, 1)
	rarityTag(ability.rarity, head, 2)
	local kind = Panel.text(ability.category, head, menu.RarityTagSize, colors.Grey, true)
	kind.LayoutOrder = 3
	kind.AutomaticSize = Enum.AutomaticSize.X
	kind.Size = UDim2.fromScale(0, 1)
	if owned and ability.live then
		masteryTag(ability.id, head, 4)
	end
	paragraph(ability.line, words, 2, menu.AbilitiesLineSize, colors.Grey, true)
	-- The button: what the player can do with it now
	local action = Instance.new("Frame")
	action.LayoutOrder = 3
	action.Size = UDim2.fromOffset(menu.RowButton.X, Panel.touch(menu.RowButton.Y))
	action.BackgroundTransparency = 1
	action.Parent = row
	if not ability.live then
		local soon = Panel.text("Coming soon", action, menu.RowButtonTextSize, colors.Grey, true)
		soon.Size = UDim2.fromScale(1, 1)
	elseif not owned then
		local locked = Panel.text("Unlock in Shop", action, menu.RowButtonTextSize, colors.Grey, true)
		locked.Size = UDim2.fromScale(1, 1)
	else
		local made = if equipped then Ui.kitButton("Unequip", nil, action) else Panel.mainButton("Equip", action)
		made.holder.Size = UDim2.fromScale(1, 1)
		made.button.TextSize = menu.RowButtonTextSize
		made.button.Activated:Connect(function()
			toggleEquip(ability.id)
		end)
	end
end

function AbilitiesPanel.toggle()
	if page then
		page.toggle()
	end
end

-- Joining a table closes the panel and locks the loadout. Hud calls it whenever that changes, from LeaveButton.
function AbilitiesPanel.setAtTable(at: boolean)
	atTable = at
	if at and page then
		page.close()
	end
end

function AbilitiesPanel.build(playerGui: Instance)
	local made = Panel.new(playerGui, "Abilities", "Abilities", menu.CollectionWidth)
	local intro = box(made.content, 1, colors.Band)
	pad(intro, menu.AbilitiesIntroPadding)
	Panel.stack(intro, menu.Gap / 2)
	paragraph(EARN, intro, 1, menu.AbilitiesIntroSize, colors.Ink, true)
	local use = paragraph(USE, intro, 2, menu.AbilitiesIntroSize, colors.Ink, true)
	local function sayUse()
		use.Text = if Device.isTouch() then USE_TOUCH else USE
	end
	sayUse()
	Device.changed:Connect(sayUse)

	local coins = paragraph("", made.content, 2, menu.CoinsSize, colors.Ink)
	local loadoutBand = Panel.band("Your loadout", made.content, 3)
	local loadout = Instance.new("Frame")
	loadout.Name = "Loadout"
	loadout.LayoutOrder = 4
	loadout.Size = UDim2.new(1, 0, 0, menu.LoadoutSlot + menu.LoadoutKeySize)
	loadout.BackgroundTransparency = 1
	loadout.Parent = made.content
	notice = paragraph("", made.content, 5, menu.NoticeSize, colors.Grey, true)

	Panel.band("Collection", made.content, 6)
	local rarities = { "All" }
	for _, rarity in Abilities.RARITIES do
		table.insert(rarities, rarity)
	end
	filterRow(made.content, 7, rarities, function()
		return rarityFilter
	end, function(name: string)
		rarityFilter = name
	end)
	local categories = { "All" }
	for _, category in Abilities.CATEGORIES do
		table.insert(categories, category)
	end
	filterRow(made.content, 8, categories, function()
		return categoryFilter
	end, function(name: string)
		categoryFilter = name
	end)
	local list = box(made.content, 9)
	list.Name = "List"
	Panel.stack(list, menu.Gap / 2)

	refresh = function()
		local state = Progress.get()
		if not state then
			coins.Text = menu.LoadingText
			return
		end
		coins.Text = `{state.coins} Coins` .. if state.saving then "" else "  ·  not saved this session"
		loadoutBand.Visible = true
		buildLoadout(loadout, state)
		list:ClearAllChildren()
		Panel.stack(list, menu.Gap / 2)
		local order = 0
		for _, ability in Abilities.LIST do
			local shown = (rarityFilter == "All" or ability.rarity == rarityFilter)
				and (categoryFilter == "All" or ability.category == categoryFilter)
			if shown then
				order += 1
				abilityRow(ability, list, order)
			end
		end
	end
	Progress.onChanged(function()
		refresh()
	end)
	Progress.onResult(function(result: Progress.Result)
		if result.kind == "refused" and made.isOpen() then
			say(result.why or "")
		elseif result.kind == "equip" then
			say("")
		end
	end)
	made.onOpen = function()
		say(if atTable then "Change your loadout after the game." else "")
		refresh()
	end
	refresh()
	page = made
end

return AbilitiesPanel
