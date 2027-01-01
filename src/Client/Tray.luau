--!strict
-- The tray on the right of the top-down view, from below the Leave button down to the control hints: a solid dark
-- box with tan corner brackets (the UI kit's timer look). Each object
-- ball joins it when its part is hidden (it dropped) and leaves when it's shown again (a rack). The first ball sunk sits
-- at the bottom.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Card = require(script.Parent.Card)
local Hints = require(script.Parent.Hints)
local HudMaths = require(script.Parent.HudMaths)
local PhoneHud = require(script.Parent.PhoneHud)
local Ui = require(script.Parent.Ui)
local UiScale = require(script.Parent.UiScale)

local Tray = {}

-- A table's 15 object balls by number, waiting for them, or nil if any hasn't come in time (the table may have gone:
-- a tutorial room closing)
local function findBalls(tableModel: Model): { BasePart }?
	local giveUp = os.clock() + Theme.Ui.TrayWaitSeconds
	local balls = tableModel:WaitForChild("Balls", Theme.Ui.TrayWaitSeconds)
	if not balls then
		return nil
	end
	local parts: { BasePart } = {}
	for id = 1, 15 do
		local part = balls:WaitForChild(`Ball{id}`, math.max(giveUp - os.clock(), 0))
		if not (part and part:IsA("BasePart")) then
			return nil
		end
		parts[id] = part
	end
	return parts
end

-- Builds the tray in `gui` for a table's balls, waiting for them first; without them, there's no tray. Returns a
-- function that takes it down again.
function Tray.build(gui: ScreenGui, tableModel: Model): () -> ()
	local balls = findBalls(tableModel)
	if not balls then
		return function() end
	end
	local ui = Theme.Ui
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.Active = true -- pressing it doesn't start a shot
	Card.style(box, true, true)
	box.BackgroundColor3 = Theme.Colors.Tray
	box.Parent = gui
	-- Its room is exactly the height the Leave button over it and the hints under it leave, both of which grow with the UI
	-- scale. So it takes no scale of its own: that would stretch it past the hints and off the screen (HudMaths.tray).
	-- The dark box is only as tall as the balls in it, at least one ball's room, standing on the room's foot (U31: a
	-- full-height slab holding two balls read as a black bar down the screen). Each ball is sized to fit 15 in the room.
	local icons: { [number]: Frame } = {}
	local sunk = 0
	local function place()
		local s = UiScale.get()
		local width = ui.TrayWidth * s
		local fit = HudMaths.tray(gui.AbsoluteSize.Y, s, {
			padding = ui.Padding,
			leaveHeight = ui.ButtonHeight,
			bottomBand = Hints.bottomBand(),
			width = width,
			gap = ui.TrayGap,
		})
		UiScale.setFactor(box, 1 / s)
		local held = math.max(sunk, 1)
		local height = math.min(fit.height, 2 * ui.Padding + held * (fit.ball + ui.TrayGap))
		box.Position = UDim2.new(1, -ui.TrayReserve / 2, 0, fit.top + fit.height - height)
		box.Size = UDim2.fromOffset(width, height)
		for _, icon in icons do
			icon.Size = UDim2.fromOffset(fit.ball, fit.ball)
		end
	end
	place()

	local sized = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	local unscaled = UiScale.onChanged(place)
	-- The stack sits in its own frame, so its layout leaves the brackets alone
	local stack = Instance.new("Frame")
	stack.Size = UDim2.fromScale(1, 1)
	stack.BackgroundTransparency = 1
	stack.Parent = box
	local list = Instance.new("UIListLayout")
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, Theme.Ui.TrayGap)
	list.Parent = stack
	local padding = Instance.new("UIPadding")
	padding.PaddingBottom = UDim.new(0, Theme.Ui.Padding)
	padding.PaddingTop = padding.PaddingBottom
	padding.Parent = stack

	local connections: { RBXScriptConnection } = {}
	for id, part in balls do
		local function update()
			local down = part.Transparency == 1
			if down and not icons[id] then
				sunk += 1
				local icon = Ui.ballIcon(id, true)
				-- Later balls sort above earlier ones, so the stack grows up from the bottom
				icon.LayoutOrder = -sunk
				icon.Parent = stack
				icons[id] = icon
				place()
			elseif not down and icons[id] then
				icons[id]:Destroy()
				icons[id] = nil
				sunk = math.max(sunk - 1, 0)
				place()
			end
		end
		update()
		table.insert(connections, part:GetPropertyChangedSignal("Transparency"):Connect(update))
	end
	-- The ability course sets most balls aside before it starts: none of them was sunk, so the tray has nothing to say
	local player = Players.LocalPlayer
	-- Nor is there one on a phone: its column holds the ability squares and the touch buttons, and each side's card
	-- already greys out its sunk balls
	local function course()
		box.Visible = player:GetAttribute("TutorialCourse") ~= "abilities" and PhoneHud.get() == nil
	end
	course()
	local unfollow = PhoneHud.follow(course)
	table.insert(connections, player:GetAttributeChangedSignal("TutorialCourse"):Connect(course))
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		unfollow()
		sized:Disconnect()
		unscaled()
		UiScale.setFactor(box, nil)
		box:Destroy()
	end
end

return Tray
