--!strict
-- The one-time economy pointer (docs/TUTORIAL.md "The economy pointer"): after a player's first paid game, while the
-- server's state says `economyTip` and the lobby row shows with nothing over it (no panel, no end screen), a small
-- cream kit card just above the row: "You earned Coins! Spend them in the Shop (C) on new abilities, then pick your 3
-- in Abilities (Z)", with the Shop and Abilities buttons pulsing once, and Got it. Got it, or opening the Shop or the
-- Abilities panel, tells the server it's been seen (Tutorial "economySeen"), and it never shows again. It pays nothing
-- and asks for nothing. Every size and colour is in Theme.ProgressUi.Tip.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Card = require(script.Parent.Card)
local LobbyButtons = require(script.Parent.LobbyButtons)
local PhoneHud = require(script.Parent.PhoneHud)
local Panel = require(script.Parent.Panel)
local Progress = require(script.Parent.Progress)
local Ui = require(script.Parent.Ui)
local UiScale = require(script.Parent.UiScale)

local EconomyTip = {}

local TITLE = "You earned Coins!"
local TEXT = "Spend them in the Shop (C) on new abilities, then pick your 3 in Abilities (Z)"
-- The panels whose opening counts as seen (Panel.new's names) and the lobby buttons that pulse
local PANELS = { "Shop", "Abilities" }
local PULSE = { "Shop", "Abilities" }

local tip = Theme.ProgressUi.Tip
local kit = Theme.Kit
local colors = kit.Colors

-- Whether the server wants it shown, and whether this player has closed it this session (the server's answer follows)
local wanted = false
local seen = false
local pulsed = false

function EconomyTip.build(playerGui: Instance)
	local screen = Instance.new("ScreenGui")
	screen.Name = "EconomyTip"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- Behind Theme.Lobby.CoverDisplayOrder, so the row doesn't take it for a panel and fade out under it
	screen.DisplayOrder = Theme.Lobby.CoverDisplayOrder - 2

	-- Sits just above the lobby row: its bottom padding is the row's height, key tabs included
	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.fromScale(0.5, 1)
	holder.Size = UDim2.fromOffset(tip.Width, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	holder.BackgroundTransparency = 1
	holder.Parent = screen
	local below = Instance.new("UIPadding")
	below.PaddingBottom = UDim.new(
		0,
		math.max(Theme.Lobby.BottomMargin, kit.HoverGlow) + kit.Button.Height + kit.Button.KeyTag / 2 + tip.Above
	)
	below.Parent = holder
	Panel.stack(holder, 0)
	local scale = Instance.new("UIScale")
	scale.Parent = holder

	local card = Instance.new("CanvasGroup")
	card.Name = "Card"
	card.Size = UDim2.fromOffset(tip.Width, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.GroupTransparency = 1
	card.Visible = false
	card.Parent = holder
	Card.style(card, false, true)
	card.BackgroundColor3 = colors.Cream
	-- The card's brackets and dots are its own children, so the words and the button sit in a child frame with the
	-- layout (Card.style). With the layout on the card itself, its decorations joined the row and pushed the words
	-- and Got it past the card's edge, where the card cut them off: a blank card (seen live 2026-12-27)
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Size = UDim2.fromScale(1, 0)
	content.AutomaticSize = Enum.AutomaticSize.Y
	content.BackgroundTransparency = 1
	content.Parent = card
	local inset = Instance.new("UIPadding")
	inset.PaddingLeft = UDim.new(0, tip.Padding)
	inset.PaddingRight = inset.PaddingLeft
	inset.PaddingTop = inset.PaddingLeft
	inset.PaddingBottom = inset.PaddingLeft
	inset.Parent = content
	local row = Panel.stack(content, tip.Gap, true)
	row.VerticalAlignment = Enum.VerticalAlignment.Center

	local words = Instance.new("Frame")
	words.Name = "Words"
	words.LayoutOrder = 1
	words.Size = UDim2.fromOffset(tip.Width - 2 * tip.Padding - tip.Button.X - tip.Gap, 0)
	words.AutomaticSize = Enum.AutomaticSize.Y
	words.BackgroundTransparency = 1
	words.ZIndex = 3
	words.Parent = content
	Panel.stack(words, tip.Padding / 2)
	local tag = Panel.text(tip.TagText, words, tip.TagSize, colors.Ink)
	tag.Name = "Tag"
	tag.LayoutOrder = 1
	tag.Size = UDim2.fromOffset(tip.Tag.X, tip.Tag.Y)
	tag.BackgroundTransparency = 0
	tag.BackgroundColor3 = colors.Mint
	tag.ZIndex = 3
	local title = Panel.text(TITLE, words, tip.TitleSize, colors.Ink)
	title.Name = "Title"
	title.LayoutOrder = 2
	title.Size = UDim2.new(1, 0, 0, tip.TitleSize + 2)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 3
	local line = Panel.text(TEXT, words, tip.TextSize, colors.Grey, true)
	line.Name = "Line"
	line.LayoutOrder = 3
	line.Size = UDim2.fromScale(1, 0)
	line.AutomaticSize = Enum.AutomaticSize.Y
	line.TextWrapped = true
	line.TextXAlignment = Enum.TextXAlignment.Left
	line.ZIndex = 3

	local button = Ui.kitButton("Got it", nil, content)
	button.holder.Name = "GotIt"
	button.holder.LayoutOrder = 2
	button.holder.Size = UDim2.fromOffset(tip.Button.X, Panel.touch(tip.Button.Y))
	button.button.TextSize = tip.ButtonTextSize

	local function fit()
		local phone = PhoneHud.get()
		scale.Scale = if phone then phone.lobby else screen.AbsoluteSize.Y / kit.DesignHeight * UiScale.get()
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	UiScale.onChanged(fit)
	-- On a phone above both of the lobby's rows, at their scale
	PhoneHud.follow(function()
		below.PaddingBottom = UDim.new(0, LobbyButtons.height() + tip.Above)
		fit()
	end)

	local showing = false
	local fade: Tween? = nil
	local function refresh()
		local now = wanted and not seen and LobbyButtons.isShown()
		if now == showing then
			return
		end
		showing = now
		if fade then
			fade:Cancel()
		end
		card.Visible = true
		local seconds = if now then kit.Times.PanelIn else kit.Times.PanelOut
		local tween = TweenService:Create(card, TweenInfo.new(seconds), { GroupTransparency = if now then 0 else 1 })
		tween.Completed:Connect(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed and not showing then
				card.Visible = false
			end
		end)
		fade = tween
		tween:Play()
		-- The two buttons pulse once, the first time it shows
		if now and not pulsed then
			pulsed = true
			task.delay(seconds + tip.PulseDelay, function()
				if showing then
					LobbyButtons.pulse(PULSE)
				end
			end)
		end
	end

	local function dismiss()
		if seen or not wanted then
			return
		end
		seen = true
		Remotes.Tutorial:FireServer("economySeen")
		refresh()
	end
	button.button.Activated:Connect(dismiss)

	Progress.onChanged(function(state: Progress.State)
		wanted = state.economyTip == true
		refresh()
	end)
	LobbyButtons.onShown(function()
		refresh()
	end)
	-- Opening the Shop or the Abilities panel counts as seen
	local function watch(panel: Instance)
		if not (panel:IsA("ScreenGui") and table.find(PANELS, panel.Name)) then
			return
		end
		local function watchChild(child: Instance)
			if child:IsA("GuiObject") then
				child:GetPropertyChangedSignal("Visible"):Connect(function()
					if child.Visible then
						dismiss()
					end
				end)
			end
		end
		panel.ChildAdded:Connect(watchChild)
		for _, child in panel:GetChildren() do
			watchChild(child)
		end
	end
	playerGui.ChildAdded:Connect(watch)
	for _, panel in playerGui:GetChildren() do
		watch(panel)
	end

	screen.Parent = playerGui
	fit()
	refresh()
end

return EconomyTip
