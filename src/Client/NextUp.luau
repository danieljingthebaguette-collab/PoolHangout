--!strict
-- "Next up" (Phase 10): the player's nearest goals (Shared/Progress/Goals, through Client/Progress). In the lobby one
-- warm-grey line in the level card, under its XP bar (`NextUp.line`); on the end screen, rows of a line over a slim
-- mint bar (`NextUp.rows`, off since U31). Display only: it reads the record's counts and asks for nothing. Sizes in
-- Theme.ProgressUi.NextUp.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Goals = require(ReplicatedStorage.Shared.Progress.Goals)
local Theme = require(ReplicatedStorage.Shared.Theme)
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

-- One goal's row: its line over its bar
function NextUp.rowHeight(): number
	return look.TextSize + 2 + look.LineGap + look.Bar
end

-- The lobby's one line inside the level card, under its XP bar (U31: the second card's bars read as "done"): the
-- nearest goal in warm grey, "Next: 80 XP to Level 2", redrawn as the record's goals arrive, empty with none
-- The level card's Next line as rich text: "<b>Next:</b> Reach level 5 · 1/5", the goal's own words escaped
function NextUp.lineText(goal: string): string
	local safe = string.gsub(string.gsub(string.gsub(goal, "&", "&amp;"), "<", "&lt;"), ">", "&gt;")
	return `<b>{look.LinePrefix}</b> {safe}`
end

-- Its own row (U32): `width` x `height`, the words at LineSize wrapping onto a second line rather than shrinking or
-- being cut mid-goal
function NextUp.line(parent: GuiObject, position: UDim2, width: number, height: number): TextLabel
	-- Ink at the card's body size (U33: warm grey at 17 was too faint on cream), "Next:" in bold so it stands apart
	local label = Panel.text("", parent, look.LineSize, colors.Ink, true)
	label.Name = "NextUp"
	label.RichText = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextWrapped = true
	label.TextScaled = false
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Position = position
	label.Size = UDim2.fromOffset(width, height)
	label.ZIndex = 3
	local function draw()
		local goal = NextUp.current()[1]
		label.Text = if goal then NextUp.lineText(GoalText.line(goal)) else ""
	end
	Progress.onGoals(draw)
	draw()
	return label
end

return NextUp
