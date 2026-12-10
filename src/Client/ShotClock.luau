--!strict
-- The shot clock, on the UI kit's timer box (docs/STYLE.md): one solid dark box filling the top bar's gap between the
-- cards, as deep as the top bar, with tan corner brackets. The seconds left on the shooter's clock in tan, turning side
-- red and bigger for the last few, with a side-red border pulsing once a second for the very last ones; under a thin tan
-- line, whose turn it is ("Your turn", "Opponent's turn"). It counts to the server's clock end time, so every screen
-- agrees. While the balls roll the box stays, with its seconds hidden, so the world never shows through the gap.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Card = require(script.Parent.Card)
local TopBar = require(script.Parent.TopBar)
local Ui = require(script.Parent.Ui)

local ShotClock = {}

-- The box, its seconds, its pulsing border and whose turn it is, once they're built, and the countdown's connection
-- while one runs
local box: Frame? = nil
local seconds: TextLabel? = nil
local pulse: UIStroke? = nil
local turnLabel: TextLabel? = nil
local connection: RBXScriptConnection? = nil

-- Builds the box in the top bar's gap, hidden
function ShotClock.build(gui: ScreenGui)
	local ui = Theme.Ui
	local frame = Instance.new("Frame")
	frame.Name = "ShotClock"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, ui.Padding)
	frame.Size = UDim2.fromOffset(ui.TopBarGap - 2 * ui.ClockPlateGap, ui.CardHeight)
	frame.Active = true -- pressing it doesn't start a shot
	frame.Visible = false
	Card.style(frame, true, true)
	frame.BackgroundColor3 = Theme.Colors.ClockPlate
	frame.Parent = gui
	-- The foot under it, wider: under the cards' inner ends, stopping just short of the item strips there, and down to
	-- where the table's room starts, so a player standing across the table never shows round "Your turn". The two make
	-- one T-shaped box, with brackets at its outer corners only.
	local foot = Instance.new("Frame")
	foot.Name = "Foot"
	foot.AnchorPoint = Vector2.new(0.5, 0)
	foot.Position = UDim2.fromScale(0.5, 1)
	foot.Size = UDim2.fromOffset(ui.TopBarGap + 2 * (ui.Padding - ui.ClockFootClear), TopBar.height() - ui.CardHeight)
	foot.Active = true
	Card.style(foot, true, true)
	foot.BackgroundColor3 = Theme.Colors.ClockPlate
	foot.Parent = frame
	for _, arm in frame:GetChildren() do
		if arm.Name == "Bracket" and (arm :: Frame).AnchorPoint.Y == 1 then
			arm:Destroy()
		end
	end
	for _, arm in foot:GetChildren() do
		if arm.Name == "Bracket" and (arm :: Frame).AnchorPoint.Y == 0 then
			arm:Destroy()
		end
	end
	-- The seconds, in the top part, as tall as the cards
	local label = Ui.label("", frame)
	label.Size = UDim2.fromScale(1, 1)
	label.TextSize = ui.LargeTextSize
	label.TextColor3 = Theme.Colors.ClockDigits
	label.ZIndex = 3
	-- A thin tan line between the seconds and whose turn it is
	local rule = Instance.new("Frame")
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.Position = UDim2.fromScale(0.5, 0)
	rule.Size = UDim2.new(1, -6 * ui.Padding, 0, ui.ClockRule)
	rule.BackgroundColor3 = Theme.Colors.ClockRule
	rule.BorderSizePixel = 0
	rule.ZIndex = 3
	rule.Parent = foot
	-- Whose turn it is, in the foot, shrinking to fit a long name
	local whose = Ui.label("", foot)
	whose.AnchorPoint = Vector2.new(0.5, 1)
	whose.Position = UDim2.fromScale(0.5, 1)
	whose.Size = UDim2.new(1, -2 * ui.Padding, 1, -ui.ClockRule)
	whose.TextScaled = true
	whose.TextColor3 = Theme.Colors.ClockTurnText
	whose.ZIndex = 3
	local most = Instance.new("UITextSizeConstraint")
	most.MaxTextSize = ui.ClockTurnTextSize
	most.Parent = whose
	-- A border of its own, on a frame just as big, so it never fights the card's look
	local edge = Instance.new("Frame")
	edge.Size = UDim2.fromScale(1, 1)
	edge.BackgroundTransparency = 1
	edge.ZIndex = 4
	edge.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Colors.ClockWarning
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Enabled = false
	stroke.Parent = edge
	box, seconds, pulse, turnLabel = frame, label, stroke, whose
end

local function stopCounting()
	if connection then
		connection:Disconnect()
		connection = nil
	end
end

-- Counts down to `endsAt`, in the server's time, with whose turn it is under it, or hides with nil
function ShotClock.show(endsAt: number?, whose: string?)
	stopCounting()
	local frame, label, stroke = box :: Frame, seconds :: TextLabel, pulse :: UIStroke
	frame.Visible = endsAt ~= nil
	stroke.Enabled = false
	label.Visible = true
	local turnText = turnLabel :: TextLabel
	turnText.Text = whose or ""
	if not endsAt then
		return
	end
	local function update()
		local remaining = endsAt - workspace:GetServerTimeNow()
		local left = math.max(math.ceil(remaining), 0)
		local warning = left <= Config.Shot.ClockWarningSeconds
		label.Text = tostring(left)
		label.TextColor3 = if warning then Theme.Colors.ClockWarning else Theme.Colors.ClockDigits
		label.TextSize = if warning then Theme.Ui.ClockWarningTextSize else Theme.Ui.LargeTextSize
		-- The last few seconds: a side-red border that starts each second thick and solid, then thins and fades
		local pulsing = remaining > 0 and remaining <= Theme.Ui.ClockPulseSeconds
		stroke.Enabled = pulsing
		if pulsing then
			local through = remaining % 1
			stroke.Thickness = Theme.Ui.ClockPulseThickness * through
			stroke.Transparency = 1 - through
		end
	end
	update()
	connection = RunService.Heartbeat:Connect(update)
end

-- The shot went: the clock stops and its seconds hide, but the box and whose turn it is stay while the balls roll
function ShotClock.rolling()
	stopCounting()
	local frame = box :: Frame
	if not frame.Visible then
		return
	end
	(seconds :: TextLabel).Visible = false;
	(pulse :: UIStroke).Enabled = false
end

return ShotClock
