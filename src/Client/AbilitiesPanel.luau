--!strict
-- The Abilities panel, a kit panel in the middle of the screen that the lobby's Abilities button (LobbyButtons) opens:
-- how you earn and use abilities, in plain words on a band-coloured box, then every ability in Config.Items.List order
-- with its icon, name and line. Narrow, so no line runs past about 40 characters. Players see "Abilities"; the code
-- says items. Its close button, Esc (Roblox's menu opening), Z and joining a table close it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Theme = require(ReplicatedStorage.Shared.Theme)
local ItemIcons = require(script.Parent.ItemIcons)
local Panel = require(script.Parent.Panel)

local AbilitiesPanel = {}

-- Two short lines, one each for earning and using them
local EARN = "Play to fill your bar and earn them."
local USE = "On your turn, press 1 or 2 to use one."

local menu = Theme.Menu
local colors = Theme.Kit.Colors

-- The panel, once it's built
local page: Panel.Panel? = nil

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

-- How you earn and use them: two short paragraphs on a band-coloured box
local function intro(parent: Instance, order: number)
	local box = Instance.new("Frame")
	box.Name = "Intro"
	box.LayoutOrder = order
	box.Size = UDim2.fromScale(1, 0)
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.BackgroundColor3 = colors.Band
	box.BorderSizePixel = 0
	box.Parent = parent
	local inset = Instance.new("UIPadding")
	inset.PaddingLeft = UDim.new(0, menu.AbilitiesIntroPadding)
	inset.PaddingRight = inset.PaddingLeft
	inset.PaddingTop = inset.PaddingLeft
	inset.PaddingBottom = inset.PaddingLeft
	inset.Parent = box
	Panel.stack(box, menu.Gap / 2)
	paragraph(EARN, box, 1, menu.AbilitiesIntroSize, colors.Ink, true)
	paragraph(USE, box, 2, menu.AbilitiesIntroSize, colors.Ink, true)
end

-- One ability's row: its icon on a dark square, then its name with its line under it in warm grey
local function abilityRow(item: Items.Item, parent: Instance, order: number)
	local row = Instance.new("Frame")
	row.Name = item
	row.LayoutOrder = order
	row.Size = UDim2.fromScale(1, 0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.BackgroundTransparency = 1
	row.Parent = parent
	local layout = Panel.stack(row, menu.AbilitiesIconGap, true)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(menu.AbilitiesIcon, menu.AbilitiesIcon)
	box.BackgroundColor3 = colors.Dark
	box.BorderSizePixel = 0
	box.Parent = row
	local icon = Instance.new("Frame")
	icon.Position = UDim2.fromOffset(menu.AbilitiesIconInset, menu.AbilitiesIconInset)
	icon.Size = UDim2.new(1, -2 * menu.AbilitiesIconInset, 1, -2 * menu.AbilitiesIconInset)
	icon.BackgroundTransparency = 1
	icon.Parent = box
	ItemIcons.draw(item, icon)
	local words = Instance.new("Frame")
	words.LayoutOrder = 1
	words.Size = UDim2.new(1, -menu.AbilitiesIcon - menu.AbilitiesIconGap, 0, 0)
	words.AutomaticSize = Enum.AutomaticSize.Y
	words.BackgroundTransparency = 1
	words.Parent = row
	Panel.stack(words, 0)
	paragraph(Items.NAMES[item] or item, words, 1, menu.AbilitiesNameSize, colors.Ink)
	paragraph(Items.LINES[item] or "", words, 2, menu.AbilitiesLineSize, colors.Grey, true)
end

-- Opens the panel, or closes it if it's open
function AbilitiesPanel.toggle()
	if page then
		page.toggle()
	end
end

-- Joining a table closes the panel. Hud calls it whenever that changes, from LeaveButton.
function AbilitiesPanel.setAtTable(atTable: boolean)
	if atTable and page then
		page.close()
	end
end

function AbilitiesPanel.build(playerGui: Instance)
	local made = Panel.new(playerGui, "Abilities", "Abilities", menu.AbilitiesWidth)
	intro(made.content, 1)
	Panel.band(`All {#Config.Items.List} abilities`, made.content, 2)
	for i, item in Config.Items.List do
		abilityRow(item, made.content, 2 + i)
	end
	page = made
end

return AbilitiesPanel
