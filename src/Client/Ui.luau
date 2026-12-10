--!strict
-- Small builders the HUD and the shot controls share, in the look docs/STYLE.md describes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)

local Ui = {}

-- Rounds an item's corners, by Theme's corner size unless given another
function Ui.roundCorners(item: GuiObject, radius: UDim?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or UDim.new(0, Theme.Ui.Corner)
	corner.Parent = item
end

-- See-through text in Theme's font, size and ink
function Ui.label(text: string, parent: Instance): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.FontFace = Theme.Font
	item.TextSize = Theme.TextSize
	item.TextColor3 = Theme.Colors.Text
	item.Text = text
	item.Parent = parent
	return item
end

-- A bright button with ink text
function Ui.accentButton(text: string, color: Color3, parent: Instance): TextButton
	local button = Instance.new("TextButton")
	button.BackgroundColor3 = color
	button.FontFace = Theme.Font
	button.TextSize = Theme.TextSize
	button.TextColor3 = Theme.Colors.Text
	button.Text = text
	button.Parent = parent
	Ui.roundCorners(button)
	return button
end

-- A small ball for the tray and the cards, drawn like the table's balls (docs/STYLE.md: Balls): a solid in its color,
-- a stripe cream with a band of its color, and an ink edge. With `numbered`, a cream circle with its number in ink, for
-- icons big enough to read it (the tray's).
function Ui.ballIcon(id: number, numbered: boolean?): Frame
	local icon = Instance.new("Frame")
	icon.Size = UDim2.fromScale(0.8, 1 / 15)
	icon.BorderSizePixel = 0
	Ui.roundCorners(icon, UDim.new(0.5, 0))
	local fit = Instance.new("UIAspectRatioConstraint")
	fit.AspectRatio = 1
	fit.Parent = icon
	local outline = Instance.new("UIStroke")
	outline.Color = Theme.Colors.BallInk
	outline.Thickness = Theme.Ui.BallIconEdge
	outline.Parent = icon
	if id >= 9 then
		icon.BackgroundColor3 = Color3.new(1, 1, 1)
		-- Sharp steps in a gradient draw the band, and the rounded corners clip it to the circle
		local cream, color = Theme.Colors.BallMark, Theme.BallColors[id]
		local from = (1 - Theme.Ui.BallIconBand) / 2
		local band = Instance.new("UIGradient")
		band.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, cream),
			ColorSequenceKeypoint.new(from, cream),
			ColorSequenceKeypoint.new(from + 0.001, color),
			ColorSequenceKeypoint.new(1 - from - 0.001, color),
			ColorSequenceKeypoint.new(1 - from, cream),
			ColorSequenceKeypoint.new(1, cream),
		})
		band.Rotation = 90
		band.Parent = icon
	else
		icon.BackgroundColor3 = Theme.BallColors[id]
	end
	if numbered then
		local circle = Instance.new("Frame")
		circle.Name = "Number"
		circle.AnchorPoint = Vector2.new(0.5, 0.5)
		circle.Position = UDim2.fromScale(0.5, 0.5)
		circle.Size = UDim2.fromScale(Theme.Ui.BallIconNumber, Theme.Ui.BallIconNumber)
		circle.BackgroundColor3 = Theme.Colors.BallMark
		circle.BorderSizePixel = 0
		circle.Parent = icon
		Ui.roundCorners(circle, UDim.new(0.5, 0))
		local ring = Instance.new("UIStroke")
		ring.Color = Theme.Colors.BallInk
		ring.Thickness = Theme.Ui.BallIconNumberRing
		ring.Parent = circle
		local number = Ui.label(tostring(id), circle)
		number.Size = UDim2.fromScale(1, 1)
		number.TextScaled = true
		number.TextColor3 = Theme.Colors.BallInk
	end
	return icon
end

-- A head and shoulders in `color` on `avatar`, for Coach (a bot has no headshot) and while a headshot loads. The
-- shoulders run off the bottom, so `avatar` clips what's inside it. Returns the two shapes, to show and hide.
function Ui.silhouette(avatar: GuiObject, color: Color3, zIndex: number?): { Frame }
	local look = Theme.Coin
	avatar.ClipsDescendants = true
	local head = Instance.new("Frame")
	head.Name = "Head"
	head.AnchorPoint = Vector2.new(0.5, 0.5)
	head.Position = UDim2.fromScale(0.5, look.SilhouetteHeadY)
	head.Size = UDim2.fromScale(look.SilhouetteHead, look.SilhouetteHead)
	local body = Instance.new("Frame")
	body.Name = "Shoulders"
	body.AnchorPoint = Vector2.new(0.5, 0)
	body.Position = UDim2.fromScale(0.5, look.SilhouetteBodyTop)
	body.Size = UDim2.fromScale(look.SilhouetteBody, look.SilhouetteBody)
	for _, shape in { head, body } do
		shape.BackgroundColor3 = color
		shape.BorderSizePixel = 0
		if zIndex then
			shape.ZIndex = zIndex
		end
		Ui.roundCorners(shape, UDim.new(0.5, 0))
		shape.Parent = avatar
	end
	return { head, body }
end

return Ui
