--!strict
-- The lobby's level and Coins cards (BUILD_PLAN: "Level and coins in the top-right corner"), top right under
-- Roblox's top bar while the lobby row shows (never at a table, so never over the felt in the top-down view). A cream kit
-- card with the level's number on a dark square, "Level 3" and an XP bar filling mint with "120 / 200 XP" under it,
-- then, under a band line, the player's Coins. It only shows what the server last sent (Client/Progress); levels are
-- for show and unlock nothing (Shared/Progress/Levels). Clicking it opens the Profile (Client/ProfilePanel). Every size and
-- colour is in Theme.ProgressUi.Level.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Levels = require(ReplicatedStorage.Shared.Progress.Levels)
local Card = require(script.Parent.Card)
local LobbyButtons = require(script.Parent.LobbyButtons)
local NextUp = require(script.Parent.NextUp)
local PhoneHud = require(script.Parent.PhoneHud)
local Panel = require(script.Parent.Panel)
local Progress = require(script.Parent.Progress)
local ProfilePanel = require(script.Parent.ProfilePanel)
local Ui = require(script.Parent.Ui)
local UiScale = require(script.Parent.UiScale)

local LevelCard = {}

local look = Theme.ProgressUi.Level
local colors = Theme.Kit.Colors

-- 1240 → "1,240"
local function grouped(n: number): string
	local text = tostring(math.floor(n))
	local out = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

function LevelCard.build(playerGui: Instance)
	local screen = Instance.new("ScreenGui")
	screen.Name = "LevelCard"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = false -- under Roblox's top bar
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Enabled = true

	-- One kit card: the level row over the Coins row, a band line between them
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(1, 0)
	-- Clear of Roblox's player list (Theme: PlayerListClearance), which would otherwise take the clicks on the card's top
	local function place()
		-- (On a phone the list starts closed, and there's no room to stand clear of it)
		local listOn = StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList) and not PhoneHud.get()
		card.Position = UDim2.new(1, -look.Margin - (if listOn then look.PlayerListClearance else 0), 0, look.Margin)
	end
	-- (Game scripts can't listen for core GUI changes, and this game never turns the list off, so it's checked here and
	-- whenever the screen changes size)
	place()
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	card.Size = UDim2.fromOffset(look.Width, look.Height + look.NextHeight + look.Rule + look.CoinHeight)
	card.ClipsDescendants = true
	card.Parent = screen
	Card.style(card, false, true)
	card.BackgroundColor3 = colors.Cream
	local scale = Instance.new("UIScale")
	scale.Parent = card

	-- The level row: the number on a dark square, then "Level 3", the bar and the XP
	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.Position = UDim2.fromOffset(look.Padding, (look.Height - look.Badge) / 2)
	badge.Size = UDim2.fromOffset(look.Badge, look.Badge)
	badge.BackgroundColor3 = colors.Dark
	badge.BorderSizePixel = 0
	badge.ZIndex = 3
	badge.Parent = card
	local badgeLabel = Panel.text("LEVEL", badge, look.BadgeLabelSize, colors.Cream)
	badgeLabel.Size = UDim2.new(1, 0, 0, look.BadgeLabelSize + 2)
	badgeLabel.Position = UDim2.fromOffset(0, 4)
	badgeLabel.ZIndex = 4
	local number = Panel.text("1", badge, look.BadgeNumberSize, colors.CreamWhite)
	number.Name = "Number"
	number.AnchorPoint = Vector2.new(0, 1)
	number.Position = UDim2.new(0, 0, 1, -2)
	number.Size = UDim2.new(1, 0, 0, look.BadgeNumberSize + 2)
	number.ZIndex = 4

	local left = look.Padding * 2 + look.Badge
	local inner = look.Width - left - look.Padding * 1.5
	local gap = 4
	local stack = (look.TitleSize + 2) + gap + look.Bar + gap + (look.XpTextSize + 2)
	local top = (look.Height - stack) / 2
	local title = Panel.text("Level 1", card, look.TitleSize, colors.Ink)
	title.Name = "Title"
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Position = UDim2.fromOffset(left, top)
	title.Size = UDim2.fromOffset(inner, look.TitleSize + 2)
	title.ZIndex = 3
	local track = Instance.new("Frame")
	track.Name = "Bar"
	track.Position = UDim2.fromOffset(left, top + look.TitleSize + 2 + gap)
	track.Size = UDim2.fromOffset(inner, look.Bar)
	track.BackgroundColor3 = colors.Dark
	track.BorderSizePixel = 0
	track.ZIndex = 3
	track.Parent = card
	local edge = Instance.new("UIStroke")
	edge.Color = colors.MintEdge
	edge.Thickness = 1
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Parent = track
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Position = UDim2.fromOffset(look.BarInset, look.BarInset)
	fill.Size = UDim2.new(0, 0, 1, -2 * look.BarInset)
	fill.BackgroundColor3 = colors.Mint
	fill.BorderSizePixel = 0
	fill.ZIndex = 4
	fill.Parent = track
	local xpText = Panel.text("", card, look.XpTextSize, colors.Grey, true)
	xpText.Name = "Xp"
	xpText.TextXAlignment = Enum.TextXAlignment.Left
	xpText.Position = UDim2.fromOffset(left, top + look.TitleSize + 2 + gap + look.Bar + gap)
	xpText.Size = UDim2.fromOffset(inner, look.XpTextSize + 2)
	xpText.ZIndex = 3
	-- What's next, in warm grey on its own row under the level row, the card's full width (the lobby's old Next up
	-- card, folded in; U32 gave it a row, as squeezed beside the badge it overlapped the XP count and was cut off)
	local nextLine =
		NextUp.line(card, UDim2.fromOffset(look.Padding, look.Height), look.Width - 2 * look.Padding, look.NextHeight)

	local rule = Instance.new("Frame")
	rule.Name = "Rule"
	rule.Position = UDim2.fromOffset(look.Padding, look.Height + look.NextHeight)
	rule.Size = UDim2.new(1, -2 * look.Padding, 0, look.Rule)
	rule.BackgroundColor3 = colors.Band
	rule.BorderSizePixel = 0
	rule.ZIndex = 3
	rule.Parent = card

	-- The Coins row, the coin in line with the level's square
	local row = Instance.new("Frame")
	row.Name = "Coins"
	row.Position =
		UDim2.fromOffset(look.Padding + (look.Badge - look.Coin) / 2, look.Height + look.NextHeight + look.Rule)
	row.Size = UDim2.new(1, -2 * look.Padding, 0, look.CoinHeight)
	row.BackgroundTransparency = 1
	row.ZIndex = 3
	row.Parent = card
	local rowLayout = Panel.stack(row, look.Padding + (look.Badge - look.Coin) / 2, true)
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	local coin = Ui.coin(row, look.Coin, 3)
	coin.LayoutOrder = 1
	local amount = Panel.text("0", row, look.CoinTextSize, colors.Ink)
	amount.Name = "Amount"
	amount.LayoutOrder = 2
	amount.AutomaticSize = Enum.AutomaticSize.X
	amount.Size = UDim2.fromScale(0, 1)
	amount.ZIndex = 3
	local word = Panel.text("Coins", row, look.CoinWordSize, colors.Grey, true)
	word.LayoutOrder = 3
	word.AutomaticSize = Enum.AutomaticSize.X
	word.Size = UDim2.fromScale(0, 1)
	word.ZIndex = 3

	-- The whole card is a button that opens the Profile, a touch darker under the mouse
	local press = Instance.new("TextButton")
	press.Name = "OpenProfile"
	press.Text = ""
	press.AutoButtonColor = false
	press.BackgroundTransparency = 1
	press.Size = UDim2.fromScale(1, 1)
	press.ZIndex = 10
	press.Parent = card
	press.MouseEnter:Connect(function()
		card.BackgroundColor3 = colors.Cream:Lerp(colors.Dark, 1 - Theme.ProgressUi.Profile.ClickTint)
	end)
	press.MouseLeave:Connect(function()
		card.BackgroundColor3 = colors.Cream
	end)
	press.Activated:Connect(function()
		card.BackgroundColor3 = colors.Cream
		ProfilePanel.open()
	end)

	-- The Next row shows on a PC only: on a phone the card would reach down over the View button (phonelayout.spec)
	local function rows()
		local room = if PhoneHud.get() then 0 else look.NextHeight
		nextLine.Visible = room > 0
		card.Size = UDim2.fromOffset(look.Width, look.Height + room + look.Rule + look.CoinHeight)
		rule.Position = UDim2.fromOffset(look.Padding, look.Height + room)
		row.Position = UDim2.fromOffset(look.Padding + (look.Badge - look.Coin) / 2, look.Height + room + look.Rule)
	end
	rows()

	local function fit()
		local phone = PhoneHud.get()
		if phone then
			scale.Scale = phone.level * phone.uiScale
			return
		end
		local inset = GuiService:GetGuiInset()
		scale.Scale = (screen.AbsoluteSize.Y + inset.Y) / Theme.Kit.DesignHeight * UiScale.get()
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	UiScale.onChanged(fit)
	PhoneHud.follow(function()
		rows()
		place()
		fit()
	end)

	local tween: Tween? = nil
	local shownLevel: number? = nil
	Progress.onChanged(function(state: Progress.State)
		local xp = state.xp or 0
		local at, into, needed = Levels.of(xp)
		number.Text = tostring(at)
		title.Text = `Level {at}`
		xpText.Text = if needed > 0 then `{grouped(into)} / {grouped(needed)} XP` else look.MaxText
		amount.Text = grouped(state.coins)
		local share = if needed > 0 then into / needed else 1
		local target = UDim2.new(share, -2 * look.BarInset * share, 1, -2 * look.BarInset)
		if tween then
			tween:Cancel()
		end
		-- XP arriving slides the bar; a new level starts it again from empty
		if shownLevel ~= nil and shownLevel ~= at then
			fill.Size = UDim2.new(0, 0, 1, -2 * look.BarInset)
		end
		if shownLevel == nil then
			fill.Size = target
		else
			local slide = TweenService:Create(
				fill,
				TweenInfo.new(look.FillSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = target }
			)
			tween = slide
			slide:Play()
		end
		shownLevel = at
	end)

	-- Shown exactly while the lobby row is: not at a table, past the opening, and no panel or end screen open (a
	-- panel shows the Coins itself, and on a narrow screen it would reach under the card)
	card.Visible = LobbyButtons.isShown()
	LobbyButtons.onShown(function(shown: boolean)
		card.Visible = shown
	end)

	screen.Parent = playerGui
	fit()
end

return LevelCard
