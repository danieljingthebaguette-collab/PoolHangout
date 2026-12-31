--!strict
-- The shot clock, on the UI kit's timer box (docs/STYLE.md): one solid dark box filling the top bar's gap between the
-- cards, down to where the table's room starts, with tan corner brackets, so the world never shows through the gap.
-- The seconds left on the shooter's clock in tan, turning side red and a step bigger for the last few, with a side-red
-- border pulsing once a second for the very last ones; under a thin tan line, whose turn it is ("Your turn",
-- "Opponent's turn"). It counts to the server's clock end time, so every screen agrees. While the balls roll, a warm
-- grey "--" holds the seconds' place.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Card = require(script.Parent.Card)
local PhoneHud = require(script.Parent.PhoneHud)
local Ui = require(script.Parent.Ui)
local UiScale = require(script.Parent.UiScale)

local ShotClock = {}

-- The box, its seconds, its pulsing border and whose turn it is, once they're built, and the countdown's connection
-- while one runs
local box: Frame? = nil
local seconds: TextLabel? = nil
local pulse: UIStroke? = nil
local turnLabel: TextLabel? = nil
local connection: RBXScriptConnection? = nil
-- While an ability's use animation stops the clock: the server time until which the seconds stay where they are
local heldUntil = 0

-- Builds the box in the top bar's gap, hidden
function ShotClock.build(gui: ScreenGui)
	local ui = Theme.Ui
	local frame = Instance.new("Frame")
	frame.Name = "ShotClock"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, ui.Padding)
	-- As wide as the gap and a little taller than the cards, down to where the table's room starts, so a player standing
	-- across the table never shows under it
	frame.Size = UDim2.fromOffset(ui.TopBarGap - 2 * ui.ClockPlateGap, ui.CardHeight + ui.Padding)
	frame.Active = true -- pressing it doesn't start a shot
	frame.Visible = false
	Card.style(frame, true, true)
	frame.BackgroundColor3 = Theme.Colors.ClockPlate
	frame.Parent = gui
	-- The seconds, in the top part
	local label = Ui.label("", frame)
	label.Size = UDim2.new(1, 0, 0, ui.ClockDigitsHeight)
	label.TextSize = ui.ClockTextSize
	label.TextColor3 = Theme.Colors.ClockDigits
	label.ZIndex = 3
	-- A thin tan line between the seconds and whose turn it is
	local rule = Instance.new("Frame")
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.Position = UDim2.new(0.5, 0, 0, ui.ClockDigitsHeight)
	rule.Size = UDim2.new(1, -6 * ui.Padding, 0, ui.ClockRule)
	rule.BackgroundColor3 = Theme.Colors.ClockRule
	rule.BorderSizePixel = 0
	rule.ZIndex = 3
	rule.Parent = frame
	-- Whose turn it is, under the line, shrinking to fit a long name
	local whose = Ui.label("", frame)
	whose.AnchorPoint = Vector2.new(0.5, 1)
	whose.Position = UDim2.fromScale(0.5, 1)
	whose.Size = UDim2.new(1, -2 * ui.Padding, 1, -ui.ClockDigitsHeight - ui.ClockRule)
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
	PhoneHud.follow(function(phone)
		UiScale.setFactor(frame, if phone then phone.topBar else nil)
		-- As short as a phone's cards
		local digits = if phone then Theme.Phone.ClockDigitsHeight else ui.ClockDigitsHeight
		local tall = if phone then Theme.Phone.CardHeight else ui.CardHeight + ui.Padding
		frame.Position = UDim2.new(0.5, 0, 0, if phone then Theme.Phone.EdgePad else ui.Padding)
		frame.Size = UDim2.fromOffset(ui.TopBarGap - 2 * ui.ClockPlateGap, tall)
		label.Size = UDim2.new(1, 0, 0, digits)
		rule.Position = UDim2.new(0.5, 0, 0, digits)
		whose.Size = UDim2.new(1, -2 * ui.Padding, 1, -digits - ui.ClockRule)
	end)
end

local function stopCounting()
	if connection then
		connection:Disconnect()
		connection = nil
	end
end

-- Counts down to `endsAt`, in the server's time, with whose turn it is under it, or hides with nil; the seconds stay put
-- until `held` (server time), if given
function ShotClock.show(endsAt: number?, whose: string?, held: number?)
	stopCounting()
	heldUntil = held or 0
	local frame, label, stroke = box :: Frame, seconds :: TextLabel, pulse :: UIStroke
	frame.Visible = endsAt ~= nil
	stroke.Enabled = false
	local turnText = turnLabel :: TextLabel
	turnText.Text = whose or ""
	if not endsAt then
		return
	end
	local function update()
		local remaining = endsAt - math.max(workspace:GetServerTimeNow(), heldUntil)
		local left = math.max(math.ceil(remaining), 0)
		local warning = left <= Config.Shot.ClockWarningSeconds
		label.Text = tostring(left)
		label.TextColor3 = if warning then Theme.Colors.ClockWarning else Theme.Colors.ClockDigits
		label.TextSize = if warning then Theme.Ui.ClockWarningTextSize else Theme.Ui.ClockTextSize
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

-- The clock now ends at `endsAt`, keeping whose turn it is: an ability's use animation stops it until `held` (server
-- time), and the seconds stay put until then. Nothing while it's hidden.
function ShotClock.extend(endsAt: number, held: number)
	if (box :: Frame).Visible then
		ShotClock.show(endsAt, (turnLabel :: TextLabel).Text, held)
	end
end

-- The shot went: the clock stops and a warm grey "--" takes the seconds' place, while the box and whose turn it is
-- stay while the balls roll
function ShotClock.rolling()
	stopCounting()
	local frame = box :: Frame
	if not frame.Visible then
		return
	end
	local label = seconds :: TextLabel
	label.Text = Theme.Ui.ClockRollingText
	label.TextColor3 = Theme.Colors.ClockRolling
	label.TextSize = Theme.Ui.ClockTextSize;
	(pulse :: UIStroke).Enabled = false
end

return ShotClock
