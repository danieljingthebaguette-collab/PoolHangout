--!strict
-- "Next up" (Phase 10): the player's nearest goals (Shared/Progress/Goals, through Client/Progress), each a plain line
-- (Client/GoalText) over a slim mint bar. In the lobby a small cream kit card under the level card, shown exactly while
-- the level card is (never at a table, under a panel, an end screen or a reveal), and nothing at all while there are no
-- goals; on the end screen the same rows under its rewards (`NextUp.rows`). Display only: it reads the record's counts
-- and asks for nothing. Sizes in Theme.ProgressUi.NextUp.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Goals = require(ReplicatedStorage.Shared.Progress.Goals)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Card = require(script.Parent.Card)
local GoalText = require(script.Parent.GoalText)
local Motion = require(script.Parent.Motion)
local Panel = require(script.Parent.Panel)
local Progress = require(script.Parent.Progress)

local NextUp = {}

local look = Theme.ProgressUi.NextUp
local colors = Theme.Kit.Colors

-- The goals to show now
function NextUp.current(): { GoalText.Goal }
	local all = Progress.goals() :: { any }
	return GoalText.pick(Goals.top(all, look.Count) :: { any }, all, look.Count)
end

-- One row per goal into `parent` (a vertical list), `width` wide, from LayoutOrder `order` on; `ease` slides each bar
-- in from empty. Returns the rows, so a caller can clear them.
function NextUp.rows(parent: Instance, goals: { GoalText.Goal }, width: number, order: number, ease: boolean): { Frame }
	local made: { Frame } = {}
	for i, goal in goals do
		local row = Instance.new("Frame")
		row.Name = "Goal"
		row.LayoutOrder = order + i
		row.Size = UDim2.fromOffset(width, NextUp.rowHeight())
		row.BackgroundTransparency = 1
		row.Parent = parent
		local label = Panel.text(GoalText.line(goal), row, look.TextSize, colors.Ink, not GoalText.ready(goal))
		label.Name = "Line"
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.Size = UDim2.new(1, 0, 0, look.TextSize + 2)
		-- One line at the level card's size, shrinking only as far as MinTextSize for a long one, then cut with "…"
		label.TextScaled = true
		local fit = Instance.new("UITextSizeConstraint")
		fit.MaxTextSize = look.TextSize
		fit.MinTextSize = look.MinTextSize
		fit.Parent = label
		local track = Instance.new("Frame")
		track.Name = "Bar"
		track.Position = UDim2.fromOffset(0, look.TextSize + 2 + look.LineGap)
		track.Size = UDim2.new(1, 0, 0, look.Bar)
		track.BackgroundColor3 = colors.Dark
		track.BorderSizePixel = 0
		track.Parent = row
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = colors.Mint
		fill.BorderSizePixel = 0
		fill.Parent = track
		local share = GoalText.share(goal)
		if ease then
			Motion.fill(fill, 0, share, look.FillSeconds)
		else
			fill.Size = UDim2.fromScale(share, 1)
		end
		table.insert(made, row)
	end
	return made
end

-- The lobby card's height for `count` goals: its padding, the title and each row with the gaps between
function NextUp.height(count: number): number
	return 2 * look.Padding + (look.TitleSize + 2) + count * (NextUp.rowHeight() + look.RowGap)
end

-- One goal's row: its line over its bar
function NextUp.rowHeight(): number
	return look.TextSize + 2 + look.LineGap + look.Bar
end

-- The lobby card on the level card's screen, under `below` (the level card), scaled with it by `scale`.
-- `visible()` says whether the level card shows; `onVisible` hears it change.
function NextUp.build(
	screen: ScreenGui,
	below: Frame,
	scale: UIScale,
	visible: () -> boolean,
	onVisible: ((boolean) -> ()) -> ()
)
	-- The kit card holds only its brackets and dots (Card.style) and one content frame: the list layout lives in the
	-- content, never on the card, or it would stack the card's decorations as rows and push the goals out of sight
	-- (found in Studio 2026-12-31, the economy pointer's bug of 2026-12-27). Its height is set from its rows.
	local card = Instance.new("Frame")
	card.Name = "NextUp"
	card.AnchorPoint = Vector2.new(1, 0)
	card.Size = UDim2.fromOffset(look.Width, 0)
	card.Visible = false
	card.Parent = screen
	Card.style(card, false, true)
	card.BackgroundColor3 = colors.Cream
	local own = Instance.new("UIScale")
	own.Parent = card
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Position = UDim2.fromOffset(look.Padding, look.Padding)
	content.Size = UDim2.new(1, -2 * look.Padding, 1, -2 * look.Padding)
	content.BackgroundTransparency = 1
	content.ZIndex = 3
	content.Parent = card
	Panel.stack(content, look.RowGap)
	local title = Panel.text(look.Title, content, look.TitleSize, colors.Grey)
	title.LayoutOrder = 0
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Size = UDim2.new(1, 0, 0, look.TitleSize + 2)

	-- Right under the level card, right edges lined up, whatever its scale and wherever the player list puts it
	local function place()
		own.Scale = scale.Scale
		card.Position = UDim2.new(
			below.Position.X.Scale,
			below.Position.X.Offset,
			0,
			below.Position.Y.Offset + below.AbsoluteSize.Y + look.Gap * scale.Scale
		)
	end
	below:GetPropertyChangedSignal("Position"):Connect(place)
	below:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	scale:GetPropertyChangedSignal("Scale"):Connect(place)
	place()

	local rows: { Frame } = {}
	local count = 0
	local function show()
		card.Visible = count > 0 and visible()
	end
	local function draw()
		for _, row in rows do
			row:Destroy()
		end
		local goals = NextUp.current()
		count = #goals
		-- The bars ease in only while the card is on screen; otherwise they're simply at their value when it opens
		rows = NextUp.rows(content, goals, look.Width - 2 * look.Padding, 0, card.Visible)
		card.Size = UDim2.fromOffset(look.Width, NextUp.height(#goals))
		show()
	end
	Progress.onGoals(function()
		draw()
	end)
	onVisible(function()
		show()
	end)
	draw()
end

return NextUp
