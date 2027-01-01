--!strict
-- The end screen: once a game is decided, its players see who won and why, each player's stats, and Rematch and Back to
-- lobby, until the server's close time. When every player presses Rematch the server starts the same players again;
-- Back to lobby closes this screen. A new turn starting, or the table resetting, closes it too. Nobody is moved.
-- On the kit (docs/STYLE.md: Panel): the result in big cream words on the dark header bar, the stats under it with
-- small column names, a crown and the band colour on the winners' lines, a ribbon for each award the server gave
-- (Rules/Awards), the score between the same players once they've played a rematch, and Rematch as the one mint button.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Abilities = require(ReplicatedStorage.Shared.Progress.Abilities)
local Config = require(ReplicatedStorage.Shared.Config)
local Levels = require(ReplicatedStorage.Shared.Progress.Levels)
local Awards = require(ReplicatedStorage.Shared.Rules.Awards)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Seat = require(ReplicatedStorage.Shared.Seat)
local Theme = require(ReplicatedStorage.Shared.Theme)
local EndLines = require(script.Parent.EndLines)
local Motion = require(script.Parent.Motion)
local MotionMaths = require(script.Parent.MotionMaths)
local NextUp = require(script.Parent.NextUp)
local Panel = require(script.Parent.Panel)
local PhoneHud = require(script.Parent.PhoneHud)
local Progress = require(script.Parent.Progress)
local Settings = require(script.Parent.Settings)
local Ui = require(script.Parent.Ui)
local UiScale = require(script.Parent.UiScale)

-- A seat's line on the end screen, as GameOver sends it
type Row = {
	player: Seat.Seat,
	side: string,
	shots: number,
	kept: number,
	sunk: number,
	bestRun: number,
	fouls: number,
	awards: { string }?,
}
type Answer = { player: Seat.Seat, rematch: boolean }

local EndScreen = {}

local COLUMNS = { "Player", "Accuracy", "Sunk", "Best run", "Fouls" }

local menu = Theme.Menu
local colors = Theme.Kit.Colors

local gui: ScreenGui? = nil
-- The screen while it's up: its table, its card, the line saying who has answered, the Rematch button's holder, and
-- the countdown's and the card's fitting connections
local shown: {
	model: Model,
	card: CanvasGroup,
	status: TextLabel,
	coins: TextLabel,
	coinsRow: Frame,
	coinIcon: Frame,
	band: Frame,
	findMain: Frame,
	find: Frame,
	rematch: Frame,
	rewards: Frame,
	goals: Frame,
	welcome: TextLabel,
	countdown: TextLabel,
	lobbyText: TextButton,
	-- Whether it lists rewards beyond the Coins line, and whether it stayed up past the table's reset to show them
	rewarded: boolean,
	lingering: boolean,
	connections: { RBXScriptConnection },
	fit: () -> (),
}? =
	nil

local function close()
	if shown then
		for _, connection in shown.connections do
			connection:Disconnect()
		end
		shown.card:Destroy()
		shown = nil
	end
end

-- The winner's crown, drawn in ink: a band with three points on it, `size` square, centred in `parent`
local function crown(parent: Instance, size: number): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Crown"
	holder.Size = UDim2.fromOffset(size, size)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local band = Instance.new("Frame")
	band.AnchorPoint = Vector2.new(0.5, 1)
	band.Position = UDim2.fromScale(0.5, 0.9)
	band.Size = UDim2.fromScale(0.9, 0.38)
	band.BackgroundColor3 = colors.Ink
	band.BorderSizePixel = 0
	band.Parent = holder
	-- Each point a square turned on its corner, half hidden behind the band
	for _, point in { { 0.16, 0.5 }, { 0.5, 0.3 }, { 0.84, 0.5 } } do
		local tip = Instance.new("Frame")
		tip.AnchorPoint = Vector2.new(0.5, 0.5)
		tip.Position = UDim2.fromScale(point[1], point[2] + 0.12)
		tip.Size = UDim2.fromScale(0.34, 0.34)
		tip.Rotation = 45
		tip.BackgroundColor3 = colors.Ink
		tip.BorderSizePixel = 0
		tip.Parent = holder
	end
	return holder
end

-- One line of the stats table: the name takes the first share of the width, the numbers split the rest. Column
-- names are small warm grey capitals; a player's line is bold, with their side's square, and a winner's sits on the
-- band colour with the crown.
local function statsRow(parent: Instance, cells: { string }, order: number, side: string?, winner: boolean): Frame
	local heading = side == nil
	local row = Instance.new("Frame")
	row.Name = if heading then "Columns" else "Row"
	row.Size = UDim2.new(1, 0, 0, if heading then menu.EndColumnHeight else menu.EndRow)
	row.BackgroundColor3 = menu.EndWinnerRow
	row.BackgroundTransparency = if winner then 0 else 1
	row.BorderSizePixel = 0
	row.LayoutOrder = order
	row.Parent = parent
	if not heading then
		local rule = Instance.new("Frame")
		rule.AnchorPoint = Vector2.new(0, 1)
		rule.Position = UDim2.fromScale(0, 1)
		rule.Size = UDim2.new(1, 0, 0, menu.RowRule)
		rule.BackgroundColor3 = menu.RuleColor
		rule.BorderSizePixel = 0
		rule.Parent = row
	end
	-- Before the name: the side's square, and the crown for a winner
	local lead = 0
	if side then
		local square = Instance.new("Frame")
		square.AnchorPoint = Vector2.new(0, 0.5)
		square.Position = UDim2.new(0, menu.RowInset, 0.5, 0)
		square.Size = UDim2.fromOffset(menu.EndSideSquare, menu.EndSideSquare)
		square.BackgroundColor3 = if side == "A" then colors.Red else colors.Blue
		square.BorderSizePixel = 0
		square.Parent = row
		lead = menu.EndSideSquare + menu.Gap
		if winner then
			local mark = crown(row, menu.EndCrown)
			mark.AnchorPoint = Vector2.new(0, 0.5)
			mark.Position = UDim2.new(0, menu.RowInset + lead, 0.5, -1)
			lead += menu.EndCrown + menu.Gap / 2
		end
	end
	local numberShare = (1 - menu.EndNameShare) / (#cells - 1)
	local x = 0
	for i, text in cells do
		local width = if i == 1 then menu.EndNameShare else numberShare
		local cell = if heading
			then Panel.text(string.upper(text), row, menu.EndColumnSize, colors.Grey)
			else Panel.text(text, row, menu.EndRowSize, colors.Ink)
		local inset = if i == 1 then menu.RowInset + lead else 0
		cell.Position = UDim2.new(x, inset, 0, 0)
		cell.Size = UDim2.new(width, -inset, 1, 0)
		cell.TextXAlignment = if i == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
		cell.TextTruncate = Enum.TextTruncate.AtEnd
		x += width
	end
	return row
end

-- A plain line of warm grey words, centred
local function line(parent: Instance, order: number): TextLabel
	local label = Panel.text("", parent, menu.EndStatusSize, colors.Grey, true)
	label.Size = UDim2.new(1, 0, 0, menu.EndStatusSize + menu.EndStatusLeading)
	label.LayoutOrder = order
	return label
end

-- The score between the players of the last game this player finished, at which table, who was in it, and whether they
-- all asked for a rematch since
local score: EndLines.Score? = nil
local scoreTable: Model? = nil
local scoreSeats: { Seat.Seat } = {}
local again = false

-- Counts a finished game into the score
local function countGame(model: Model, winner: string, rows: { Row })
	local players = {}
	scoreSeats = {}
	for _, row in rows do
		table.insert(players, `{row.side}{Seat.userId(row.player) or Seat.name(row.player)}`)
		table.insert(scoreSeats, row.player)
	end
	table.sort(players)
	score = EndLines.score(score, again and scoreTable == model, table.concat(players, " "), winner)
	scoreTable, again = model, false
end

-- The score across rematches: RED 2 - 1 BLUE, the winner's number counting up from what it was with a small pop
local function scoreRow(parent: Instance, order: number, now: EndLines.Score, winner: string)
	local look = menu.EndScore
	local row = Instance.new("Frame")
	row.Name = "Score"
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, look.Height)
	row.BackgroundTransparency = 1
	row.Parent = parent
	local layout = Panel.stack(row, menu.Gap, true)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	local function word(text: string, place: number, size: number, color: Color3, width: number): TextLabel
		local label = Panel.text(text, row, size, color)
		label.LayoutOrder = place
		label.Size = UDim2.new(0, width, 1, 0)
		return label
	end
	-- The same words and side colors as the coin flip's cards
	word("RED", 1, look.SideSize, colors.Red, look.SideWidth)
	word("–", 3, look.NumberSize, colors.Grey, look.DashWidth)
	word("BLUE", 5, look.SideSize, colors.Blue, look.SideWidth)
	for _, side in { "A", "B" } do
		local value = if side == "A" then now.A else now.B
		local number =
			word(tostring(value), if side == "A" then 2 else 4, look.NumberSize, colors.Ink, look.NumberWidth)
		if side ~= winner or Settings.get().shotCamera == "reduced" then
			continue
		end
		number.Text = tostring(value - 1)
		local pop = Instance.new("UIScale")
		pop.Parent = number
		task.delay(look.CountDelay, function()
			if number.Parent then
				number.Text = tostring(value)
				pop.Scale = look.Pop
				TweenService:Create(pop, TweenInfo.new(look.PopSeconds, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			end
		end)
	end
end

-- The awards the server gave, as ribbons two to a row; nothing at all when a game earned none
local function awardRibbons(parent: Instance, order: number, rows: { Row })
	local names = {}
	for i, row in rows do
		names[i] = Seat.name(row.player)
	end
	local ribbons = EndLines.ribbons(rows :: { any }, names, Awards.ids, Theme.Awards)
	if #ribbons == 0 then
		return
	end
	local look = menu.EndRibbons
	local holder = Instance.new("Frame")
	holder.Name = "Awards"
	holder.LayoutOrder = order
	-- Exactly as tall as its rows: an AutomaticSize grid left a tall empty gap under the ribbons (U30)
	local lines = math.ceil(#ribbons / 2)
	holder.Size = UDim2.new(1, 0, 0, lines * look.Height + (lines - 1) * look.Gap)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(look.Width, look.Height)
	grid.CellPadding = UDim2.fromOffset(look.Gap, look.Gap)
	grid.FillDirectionMaxCells = 2
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center -- so an odd last one sits in the middle
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = holder
	for i, ribbon in ribbons do
		Panel.ribbon(holder, ribbon.title, ribbon.reason, look.Width, look.Height).LayoutOrder = i
	end
end

-- "Find a match" pressed while still on the table: the mode to ask Quick Play for once the table lets them go
local findAfter: string? = nil

-- The last game's payment, kept a moment in case it arrives before the end screen opens
local paid: { coins: number, why: { string }, xp: number, summary: Progress.Summary?, at: number, table: string? }? =
	nil

-- Why a game paid nothing, in words for the player (Shared/Progress/Rewards' reasons)
local NO_COINS = {
	bot = "No Coins from games with Coach",
	short = "No Coins: the game was too short",
	left = "No Coins: you left the game",
	idle = "No Coins: take a few shots to earn Coins",
	cap = "You've earned today's most Coins. More tomorrow!",
}

-- "Next up" under the rewards, once the game has paid: the same goals as the lobby's, from the record after this game
-- (Progress.onGoals redraws them as the record arrives). `ease` slides the bars in.
local function showGoals(ease: boolean)
	local screen = shown
	-- Off since U31: the lobby's level card already shows what's next
	if not screen or not screen.band.Visible or not Theme.ProgressUi.EndRewards.ShowNextUp then
		return
	end
	for _, child in screen.goals:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local goals = NextUp.current()
	local look = Theme.ProgressUi.NextUp
	if #goals > 0 then
		local title = Panel.text(look.Title, screen.goals, look.TitleSize, colors.Grey)
		title.LayoutOrder = 0
		title.Size = UDim2.fromOffset(look.EndBarWidth, look.TitleSize + 2)
		title.TextXAlignment = Enum.TextXAlignment.Left
		NextUp.rows(screen.goals, goals, look.EndBarWidth, 0, ease)
	end
	screen.goals.Visible = #goals > 0
	screen.fit()
end

-- The Coins line: what the game paid, or why it paid nothing
local function showCoins(coins: number, why: { string }, xp: number)
	local screen = shown
	if not screen then
		return
	end
	-- The words after the amount, the same however far it has counted
	local text = ""
	if coins > 0 then
		if table.find(why, "abandoned") then
			text ..= Theme.ProgressUi.EndAbandonedNote
		elseif table.find(why, "repeat") then
			text ..= Theme.ProgressUi.EndRepeatNote
		elseif table.find(why, "repeatReal") and Config.Progress.Coins.RepeatQualityShare < 1 then
			text ..= Theme.ProgressUi.EndRepeatRealNote
		end
		if table.find(why, "noWinBonus") then
			text ..= Theme.ProgressUi.EndNoWinBonusNote
		end
		if table.find(why, "cap") then
			text ..= " (today's limit reached)"
		end
	else
		text = "No Coins this game"
		for _, reason in why do
			if NO_COINS[reason] then
				text = NO_COINS[reason]
				break
			end
		end
	end
	-- The XP it gave, on the same line (Shared/Progress/Levels: only real games give any). The Coins and the XP count
	-- up together from 0 (Motion.count); a click on the card shows the totals at once.
	local notes = text
	Motion.count(screen.coins, function(share: number): string
		local words = if coins > 0 then `+{MotionMaths.count(0, coins, share)} Coins{notes}` else notes
		if xp > 0 then
			words ..= `{Theme.ProgressUi.EndXpJoin}+{MotionMaths.count(0, xp, share)} XP`
		end
		return words
	end)
	screen.coinIcon.Visible = coins > 0
	screen.coinsRow.Visible = true
	screen.band.Visible = true
	-- The new-player bonus (Progress/Rewards "welcome", off by default) explained on a line of its own
	screen.welcome.Visible = coins > 0 and table.find(why, "welcome") ~= nil
	screen.welcome.Text = string.format(Theme.ProgressUi.EndWelcomeNote, Config.Progress.Coins.NewPlayerBonus)
	showGoals(true)
	screen.fit()
end

-- What the game gave beyond its Coins (Progress.Summary, read back from the saved record): the level and its XP bar,
-- "LEVEL UP!" when it rose, each achievement earned, each mastery tier reached and any box earned. Anything listed
-- here keeps the card up after the table resets, until it's closed (`linger`). `xp` is what this game gave, where
-- the XP bar starts filling from.
local function showRewards(summary: Progress.Summary, xp: number)
	local screen = shown
	if not screen then
		return
	end
	local look = Theme.ProgressUi.EndRewards
	local holder = screen.rewards
	for _, child in holder:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	local level, into, needed = Levels.of(summary.xpTotal)
	local levelRow = Instance.new("Frame")
	levelRow.Name = "Level"
	levelRow.LayoutOrder = 1
	levelRow.Size = UDim2.new(1, 0, 0, look.RowHeight)
	levelRow.BackgroundTransparency = 1
	levelRow.Parent = holder
	local layout = Panel.stack(levelRow, menu.Gap, true)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	local levelUp = level > summary.levelFrom
	if levelUp then
		-- A holder the tag's size keeps the row's layout still while the tag inside it pops in with a small overshoot,
		-- once the XP bar has mostly filled
		local slot = Instance.new("Frame")
		slot.Name = "LevelUp"
		slot.LayoutOrder = 0
		slot.Size = UDim2.fromOffset(look.Tag.X, look.Tag.Y)
		slot.BackgroundTransparency = 1
		slot.Parent = levelRow
		local tag = Panel.text(look.LevelUpText, slot, look.TagSize, colors.Ink)
		tag.AnchorPoint = Vector2.new(0.5, 0.5)
		tag.Position = UDim2.fromScale(0.5, 0.5)
		tag.Size = UDim2.fromScale(1, 1)
		tag.BackgroundTransparency = 0
		tag.BackgroundColor3 = colors.Mint
		local grow = Instance.new("UIScale")
		grow.Parent = tag
		Motion.pop(grow, Theme.Motion.LevelUpDelay)
	end
	local title = Panel.text(`Level {level}`, levelRow, look.LevelTextSize, colors.Ink)
	title.LayoutOrder = 1
	title.AutomaticSize = Enum.AutomaticSize.X
	title.Size = UDim2.fromScale(0, 1)
	local track = Instance.new("Frame")
	track.LayoutOrder = 2
	track.Size = UDim2.fromOffset(look.BarWidth, look.Bar)
	track.BackgroundColor3 = colors.Dark
	track.BorderSizePixel = 0
	track.Parent = levelRow
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(if needed > 0 then into / needed else 1, 1)
	fill.BackgroundColor3 = colors.Mint
	fill.BorderSizePixel = 0
	fill.Parent = track
	local count = Panel.text(
		if needed > 0 then `{into} / {needed} XP` else Theme.ProgressUi.Level.MaxText,
		levelRow,
		look.TextSize,
		colors.Grey,
		true
	)
	count.LayoutOrder = 3
	count.AutomaticSize = Enum.AutomaticSize.X
	count.Size = UDim2.fromScale(0, 1)
	-- The bar fills from where this game's XP started (from empty after a level up) as its count rises with it
	if needed > 0 then
		local start = if levelUp then 0 else math.max(0, into - xp)
		Motion.fill(fill, start / needed, into / needed, nil, Theme.Motion.FillDelay)
		Motion.count(count, function(share: number): string
			return `{MotionMaths.count(start, into, share)} / {needed} XP`
		end, Theme.Motion.FillDelay)
	end
	local revealed: { GuiObject } = {}

	-- Each achievement as a tinted row: a mint square with a tick, its name, then its Coins with the coin
	for i, achievement in summary.achievements do
		local row = Instance.new("Frame")
		row.Name = "Achievement"
		row.LayoutOrder = 1 + i
		row.Size = UDim2.new(1, 0, 0, look.AchievementRowHeight)
		row.BackgroundColor3 = look.RowTint
		row.BorderSizePixel = 0
		row.Parent = holder
		table.insert(revealed, row)
		local rowLayout = Panel.stack(row, menu.Gap, true)
		rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		local inset = Instance.new("UIPadding")
		inset.PaddingLeft = UDim.new(0, menu.RowInset)
		inset.PaddingRight = inset.PaddingLeft
		inset.Parent = row
		local tick = Panel.text(look.TickText, row, look.AchievementNameSize, colors.Ink)
		tick.LayoutOrder = 1
		tick.Size = UDim2.fromOffset(look.Tick, look.Tick)
		tick.BackgroundTransparency = 0
		tick.BackgroundColor3 = colors.Mint
		local name = Panel.text(achievement.name, row, look.AchievementNameSize, colors.Ink)
		name.LayoutOrder = 2
		name.AutomaticSize = Enum.AutomaticSize.X
		name.Size = UDim2.fromScale(0, 1)
		local coin = Ui.coin(row, look.AchievementCoin)
		coin.LayoutOrder = 3
		local amount = Panel.text(`+{achievement.coins} Coins`, row, look.TextSize, colors.Ink, true)
		amount.LayoutOrder = 4
		amount.AutomaticSize = Enum.AutomaticSize.X
		amount.Size = UDim2.fromScale(0, 1)
	end
	local lines: { string } = {}
	for _, raised in summary.mastery do
		local ability = Abilities.get(raised.id)
		local tier = Config.Progress.Mastery.TierNames[raised.tier]
		if ability and tier then
			table.insert(lines, `{ability.name} mastery: {tier}`)
		end
	end
	if summary.boxes > 0 then
		table.insert(lines, if summary.boxes == 1 then look.BoxText else `{summary.boxes} {look.BoxesText}`)
	end
	for i, text in lines do
		local label = Panel.text(text, holder, look.TextSize, colors.Ink)
		label.LayoutOrder = 1 + #summary.achievements + i
		label.Size = UDim2.new(1, 0, 0, look.TextSize + menu.EndStatusLeading)
		table.insert(revealed, label)
	end
	-- The achievement, mastery and box rows fade in one after another where they sit, after the Coins start counting
	Motion.reveal(revealed, Theme.Motion.RevealDelay)
	screen.rewarded = levelUp or #lines > 0 or #summary.achievements > 0
	holder.Visible = true
	screen.fit()
end

-- The table reset while the card lists rewards: it stays, so they can be read, with no Rematch and no countdown,
-- until Close, Find a match or joining a table
local function linger()
	local screen = shown
	if not screen then
		return
	end
	screen.lingering = true
	screen.rematch.Visible = false
	screen.countdown.Text = ""
	screen.find.Visible = false
	screen.findMain.Visible = true
	screen.status.Text = Theme.ProgressUi.EndRewards.LingerText
	screen.lobbyText.Text = Theme.ProgressUi.EndRewards.CloseText
	screen.fit()
end

local function show(
	model: Model,
	headline: string,
	winner: string,
	rows: { Row },
	canRematch: boolean,
	closesAt: number
)
	close()
	countGame(model, winner, rows)
	local screen = gui
	if not screen then
		return
	end
	-- The result is the header bar's title: the biggest words on the card, read first
	local made = Panel.shell(screen, EndLines.headline(headline), menu.EndWidth, {
		headerHeight = menu.EndHeader,
		titleSize = menu.EndHeadlineSize,
		wrap = true,
		noClose = true,
		-- Its top stays put as the rewards arrive and it grows, so the buttons never move under a click (U32)
		pinTop = true,
	})
	local card = made.card
	card.Name = "EndScreen"
	local content = made.content

	local stats = Instance.new("Frame")
	stats.Name = "Stats"
	stats.Size = UDim2.fromScale(1, 0)
	stats.AutomaticSize = Enum.AutomaticSize.Y
	stats.BackgroundTransparency = 1
	stats.LayoutOrder = 1
	stats.Parent = content
	Panel.stack(stats, 0)
	statsRow(stats, COLUMNS, 0, nil, false)
	for i, row in rows do
		local accuracy = if row.shots > 0 then `{math.round(row.kept / row.shots * 100)}%` else "–"
		local cells =
			{ Seat.name(row.player), accuracy, tostring(row.sunk), tostring(row.bestRun), tostring(row.fouls) }
		statsRow(stats, cells, i, row.side, row.side == winner)
	end
	-- One game's score is only the result again, so it shows from the first rematch on
	if score and score.games > 1 then
		scoreRow(content, 5, score, winner)
	end
	awardRibbons(content, 6, rows)

	-- What this game paid, once the server says (Server/Progression; it may arrive just before GameOver)
	-- Under a "Rewards" band: the coin and the Coins line, ink bold like the level card's (hidden until it's paid)
	local look = Theme.ProgressUi.EndRewards
	local band = Panel.band(look.BandText, content, 7)
	band.Visible = false
	local coinsRow = Instance.new("Frame")
	coinsRow.Name = "CoinsRow"
	coinsRow.LayoutOrder = 8
	coinsRow.Size = UDim2.new(1, 0, 0, look.CoinsRowHeight)
	coinsRow.BackgroundTransparency = 1
	coinsRow.Visible = false
	coinsRow.Parent = content
	local coinsLayout = Panel.stack(coinsRow, menu.Gap, true)
	coinsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	coinsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	local coinIcon = Ui.coin(coinsRow, look.CoinIcon)
	coinIcon.LayoutOrder = 1
	local coins = Panel.text("", coinsRow, look.CoinsTextSize, colors.Ink)
	coins.LayoutOrder = 2
	coins.AutomaticSize = Enum.AutomaticSize.X
	coins.Size = UDim2.fromScale(0, 1)
	-- What else it gave (showRewards): the level, achievements, mastery and boxes
	local rewards = Instance.new("Frame")
	rewards.Name = "Rewards"
	rewards.Size = UDim2.fromScale(1, 0)
	rewards.AutomaticSize = Enum.AutomaticSize.Y
	rewards.BackgroundTransparency = 1
	rewards.LayoutOrder = 10
	rewards.Visible = false
	rewards.Parent = content
	Panel.stack(rewards, menu.Gap / 2)
	-- The welcome bonus's line, under the Coins line (showCoins)
	local welcome = Panel.text("", content, look.TextSize, colors.Grey, true)
	welcome.Name = "Welcome"
	welcome.LayoutOrder = 9
	welcome.Size = UDim2.new(1, 0, 0, look.TextSize + menu.EndStatusLeading)
	welcome.Visible = false
	-- "Next up" (showGoals), under the rewards
	local goals = Instance.new("Frame")
	goals.Name = "Goals"
	goals.Size = UDim2.fromScale(1, 0)
	goals.AutomaticSize = Enum.AutomaticSize.Y
	goals.BackgroundTransparency = 1
	goals.LayoutOrder = 11
	goals.Visible = false
	goals.Parent = content
	local goalsLayout = Panel.stack(goals, Theme.ProgressUi.NextUp.RowGap)
	goalsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	-- The decision comes straight after the result (U30): the buttons, who has answered and the countdown, right under
	-- the stats on a PC and first on a phone, so they're on screen without scrolling before the card closes. Only the
	-- stats sit above them (U34): the score, the award ribbons and the rewards, which differ from game to game or arrive
	-- later, all come after, so the buttons are always in the same place for the same table.
	local phone = PhoneHud.get() ~= nil
	local decide = if phone then -3 else 2
	local status = line(content, decide + 1)

	local buttons = Instance.new("Frame")
	buttons.Name = "Buttons"
	buttons.Size = UDim2.new(1, 0, 0, Panel.touch(menu.ButtonHeight) + 2 * Theme.Kit.HoverGlow + look.ButtonGap)
	buttons.BackgroundTransparency = 1
	buttons.LayoutOrder = decide
	local buttonWidth = if phone then Theme.Phone.EndButtonWidth else menu.EndButtonWidth
	buttons.Parent = content
	local buttonList = Panel.stack(buttons, menu.Gap * 2, true)
	local above = Instance.new("UIPadding")
	above.PaddingTop = UDim.new(0, if phone then 0 else look.ButtonGap)
	above.Parent = buttons
	buttonList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	buttonList.VerticalAlignment = Enum.VerticalAlignment.Center
	-- Rematch is the one mint main action; Back to lobby a pastel second-rank button beside it
	local rematch = Panel.mainButton("Rematch", buttons)
	rematch.holder.Name = "Rematch"
	rematch.holder.Size = UDim2.fromOffset(buttonWidth, Panel.touch(menu.ButtonHeight))
	rematch.holder.Visible = canRematch
	local lobby = Ui.kitButton("Back to lobby", colors.PastelBlue, buttons)
	lobby.holder.Name = "Lobby"
	lobby.holder.LayoutOrder = 1 -- after Rematch
	lobby.holder.Size = UDim2.fromOffset(buttonWidth, Panel.touch(menu.ButtonHeight))
	lobby.button.TextSize = menu.ButtonTextSize
	-- Find a match: off this table and straight into Quick Play for the same mode (the server picks the table)
	local find = Ui.kitButton(Theme.ProgressUi.EndRewards.FindText, colors.PastelBlue, buttons)
	find.holder.Name = "FindMatch"
	find.holder.LayoutOrder = 2
	find.holder.Size = UDim2.fromOffset(buttonWidth, Panel.touch(menu.ButtonHeight))
	find.button.TextSize = menu.ButtonTextSize
	-- The same button in mint, shown instead whenever Rematch is gone, so the card always has one main action
	local findMain = Panel.mainButton(look.FindText, buttons)
	findMain.holder.Name = "FindMatchMain"
	findMain.holder.LayoutOrder = 2
	findMain.holder.Size = find.holder.Size
	findMain.holder.Visible = not canRematch
	find.holder.Visible = canRematch
	local mode = if #rows > 2 then "2v2" else "1v1"

	local countdown = line(content, decide + 2)

	rematch.button.Activated:Connect(function()
		-- Pressed once: it dims, and the line above says who's still to answer
		rematch.button.Interactable = false
		rematch.button.BackgroundColor3 = menu.SpentTint
		Remotes.Rematch:FireServer(true)
	end)
	lobby.button.Activated:Connect(function()
		if not (shown and shown.lingering) then
			Remotes.Rematch:FireServer(false)
		end
		close()
	end)
	local function findMatch()
		local lingering = shown ~= nil and shown.lingering
		close()
		if lingering then
			Remotes.PlayRequest:FireServer(mode)
		else
			-- Quick Play can't place a player still on this table, so ask once it lets them go (setAtTable): with
			-- everyone answered that's at once (Match.vote), or at the end screen's time
			findAfter = mode
			Remotes.Rematch:FireServer(false)
		end
	end
	find.button.Activated:Connect(findMatch)
	findMain.button.Activated:Connect(findMatch)

	local function tick()
		if shown and shown.lingering then
			return
		end
		local left = math.ceil(closesAt - workspace:GetServerTimeNow())
		countdown.Text = `Closes in {math.max(left, 0)}`
		-- The server closes it; this is in case its message never comes
		if left < -1 then
			if shown and shown.rewarded then
				linger()
			else
				close()
			end
		end
	end
	local refit = function()
		made.fit()
	end
	shown = {
		model = model,
		card = card,
		status = status,
		coins = coins,
		coinsRow = coinsRow,
		coinIcon = coinIcon,
		band = band,
		findMain = findMain.holder,
		find = find.holder,
		rematch = rematch.holder,
		rewards = rewards,
		goals = goals,
		welcome = welcome,
		countdown = countdown,
		lobbyText = lobby.button,
		rewarded = false,
		lingering = false,
		fit = made.fit,
		connections = {
			RunService.Heartbeat:Connect(tick),
			screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit),
			-- A click or tap anywhere while it's up (on its buttons too) shows every count, bar and row at its final
			-- value at once: on the release, so a press on a button mid-opening lands where it was pressed (jumping the
			-- opening's scale on the press moved Rematch out from under the release, U32)
			UserInputService.InputEnded:Connect(function(input: InputObject)
				local kind = input.UserInputType
				if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
					Motion.finishWithin(card)
				end
			end),
		},
	}
	-- A payment that arrived just before this card, for this table only, used once
	local kept = paid
	if kept and EndLines.paidFor(kept.table, kept.at, model.Name, workspace:GetServerTimeNow(), menu.EndCoinsFresh) then
		paid = nil
		showCoins(kept.coins, kept.why, kept.xp)
		if kept.summary then
			showRewards(kept.summary, kept.xp)
		end
	end
	made.fit()
	Panel.appear(card)
	tick()
end

-- Who has answered so far, from the server: someone going back to the lobby means no rematch
local function showAnswers(model: Model, answers: { Answer })
	-- The server starts a rematch exactly when everyone in the game has said yes (Match.vote), so the score goes on
	if model == scoreTable then
		local yes = 0
		for _, answer in answers do
			if answer.rematch and table.find(scoreSeats, answer.player) then
				yes += 1
			end
		end
		again = yes == #scoreSeats
	end
	if not (shown and shown.model == model) then
		return
	end
	local me = Players.LocalPlayer
	local mine: boolean? = nil
	local wanting, leaving = {}, {}
	for _, answer in answers do
		if answer.player == me then
			mine = answer.rematch
		elseif answer.rematch then
			table.insert(wanting, Seat.name(answer.player))
		else
			table.insert(leaving, Seat.name(answer.player))
		end
	end
	if #leaving > 0 then
		shown.status.Text = `{table.concat(leaving, " and ")} went back to the lobby`
		shown.rematch.Visible = false
		shown.find.Visible = false
		shown.findMain.Visible = true
	elseif mine then
		shown.status.Text = "Waiting for the others…"
	elseif #wanting > 0 then
		shown.status.Text = `{table.concat(wanting, " and ")} {if #wanting == 1 then "wants" else "want"} a rematch`
	end
end

function EndScreen.start(playerGui: Instance)
	local screen = Instance.new("ScreenGui")
	screen.Name = "EndScreen"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = Theme.Lobby.CoverDisplayOrder -- over the HUD and the banner, under an open panel
	screen.Parent = playerGui
	gui = screen

	Remotes.GameOver.OnClientEvent:Connect(show)
	-- The card's own UIScale holds the UI scale setting, so refit it when the setting changes
	UiScale.onChanged(function()
		if shown then
			shown.fit()
		end
	end)
	Remotes.Rematch.OnClientEvent:Connect(showAnswers)
	-- The goals move as this game's payment reaches the record
	Progress.onGoals(function()
		showGoals(false)
	end)
	Progress.onCoins(function(coins: number, why: { string }, xp: number, summary: Progress.Summary?)
		-- Shown on the card that's up; kept for the card about to open only when none is, for the table the player is at
		if shown then
			paid = nil
			showCoins(coins, why, xp)
			if summary then
				showRewards(summary, xp)
			end
			return
		end
		local joined = Players.LocalPlayer:GetAttribute("JoinedTable")
		paid = {
			coins = coins,
			why = why,
			xp = xp,
			summary = summary,
			at = workspace:GetServerTimeNow(),
			table = if type(joined) == "string" then joined else nil,
		}
	end)
	-- A new turn (a rematch) or no game on the table any more closes it
	Remotes.TurnStarted.OnClientEvent:Connect(function(model: Model?, shooter: Player?, _: boolean?, seats: { Player }?)
		if shown and model == shown.model and (shooter ~= nil or seats == nil) then
			if shooter == nil and shown.rewarded then
				linger()
			else
				close()
			end
		end
	end)
end

-- Joining a table closes a card that stayed up to show its rewards
function EndScreen.setAtTable(at: boolean)
	if at and shown and shown.lingering then
		close()
	end
	if not at and findAfter then
		local mode = findAfter
		findAfter = nil
		task.delay(Theme.ProgressUi.EndRewards.FindDelay, function()
			Remotes.PlayRequest:FireServer(mode)
		end)
	end
end

return EndScreen
