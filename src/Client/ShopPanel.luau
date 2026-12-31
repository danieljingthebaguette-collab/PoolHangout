--!strict
-- The shop, opened by the lobby's Shop button (C). Everything in it costs Coins earned by playing; nothing costs
-- Robux (docs/PROGRESSION.md). Tabs, from Illegal Soccer's structure with our own items:
-- - Abilities (Client/AbilityShop): unlock abilities, at random with every chance shown or directly
-- - Daily Shop, Boxes and Cosmetics (Client/CosmeticShop): today's four cosmetics, the cosmetic boxes with their
--   chances, and every shop cosmetic to buy directly
-- - Passes and Gifts: not decided yet, so they only say so
-- Opening it never touches a game: the lobby row (and so the shop) only shows away from a table.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)
local AbilityShop = require(script.Parent.AbilityShop)
local CosmeticShop = require(script.Parent.CosmeticShop)
local Panel = require(script.Parent.Panel)

local ShopPanel = {}

local TABS = { "Abilities", "Daily Shop", "Boxes", "Cosmetics", "Passes", "Gifts" }
local SOON = {
	[5] = "Passes aren't decided yet, so there's nothing to buy here.",
	[6] = "Gifting isn't decided yet, so there's nothing to buy here.",
}
local NOTE = "Nothing is for sale for Robux. Coins come only from playing."

local menu = Theme.Menu
local colors = Theme.Kit.Colors

local page: Panel.Panel? = nil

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
	local strip = Panel.tabs(made.content, 1, TABS, function(index: number)
		for i, frame in bodies do
			frame.Visible = i == index
		end
	end)
	-- Six tabs share the strip's width
	for _, tab in strip:GetChildren() do
		if tab:IsA("TextButton") then
			tab.Size = UDim2.new(
				1 / #TABS,
				-menu.TabStripPadding - menu.TabStripPadding / #TABS,
				0,
				Panel.touch(menu.TabHeight)
			)
		end
	end
	-- On every tab: nothing is for sale for real money
	local note = Instance.new("Frame")
	note.Name = "Note"
	note.LayoutOrder = 2
	note.Size = UDim2.new(1, 0, 0, menu.ShopNoteHeight)
	note.BackgroundColor3 = colors.Band
	note.BorderSizePixel = 0
	note.Parent = made.content
	local tag = Panel.text("COINS ONLY", note, menu.ShopNoteTagSize, colors.Cream)
	tag.AnchorPoint = Vector2.new(0, 0.5)
	tag.Position = UDim2.new(0, menu.BandInset, 0.5, 0)
	tag.Size = UDim2.fromOffset(menu.ShopNoteTag, menu.ShopNoteTagHeight)
	tag.BackgroundTransparency = 0
	tag.BackgroundColor3 = colors.Dark
	local words = Panel.text(NOTE, note, menu.ShopNoteSize, colors.Ink)
	words.Position = UDim2.fromOffset(menu.BandInset + menu.ShopNoteTag + menu.Gap, 0)
	words.Size = UDim2.new(1, -2 * menu.BandInset - menu.ShopNoteTag - menu.Gap, 1, 0)
	words.TextXAlignment = Enum.TextXAlignment.Left
	words.TextTruncate = Enum.TextTruncate.AtEnd
	AbilityShop.build(body(1))
	local tick = CosmeticShop.build(body(2), body(3), body(4))
	for order, line in SOON do
		local frame = body(order)
		Panel.band(TABS[order], frame, 1)
		local soon = Panel.text(`Coming soon. {line}`, frame, menu.ShopNoteSize, colors.Grey, true)
		soon.LayoutOrder = 2
		soon.Size = UDim2.new(1, 0, 0, menu.ShopNoteHeight)
		soon.TextXAlignment = Enum.TextXAlignment.Left
	end
	-- The daily countdown ticks while the shop is open
	local ticking: thread? = nil
	made.onOpen = function()
		if ticking then
			task.cancel(ticking)
		end
		ticking = task.spawn(function()
			while true do
				tick()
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
