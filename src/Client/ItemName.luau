--!strict
-- An item's name as it's used, on a compact dark card under the top bar, over the far rail and clear of the felt (under
-- the banner while one is up): who used it, its icon, its name and what it does. It pops in, holds, and fades out, all
-- within Theme.Ui.ItemNameSeconds, or as soon as this player starts a pull, and a newer one replaces it. Its own screen,
-- shown in either view.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Items = require(ReplicatedStorage.Shared.Items)
local Seat = require(ReplicatedStorage.Shared.Seat)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Card = require(script.Parent.Card)
local Headshot = require(script.Parent.Headshot)
local ItemIcons = require(script.Parent.ItemIcons)
local MomentSlot = require(script.Parent.MomentSlot)
local PhoneHud = require(script.Parent.PhoneHud)
local Ui = require(script.Parent.Ui)
local UiScale = require(script.Parent.UiScale)

local ItemName = {}

local look = Theme.AbilityCard

-- The card, faded as a whole, its pop, the user's picture with the figure behind it, its icon, name and line, once
-- they're built; how many names it has shown, so an older name's timer leaves a newer one up; and the fade playing
local shown: {
	group: CanvasGroup,
	pop: UIScale,
	avatar: ImageLabel,
	figure: Ui.Figure,
	icon: Frame,
	text: TextLabel,
	line: TextLabel,
}? =
	nil
local namesShown = 0
local fading: Tween? = nil

-- Builds the screen, with the box hidden
function ItemName.build(playerGui: Instance)
	local gui = Instance.new("ScreenGui")
	gui.Name = "ItemName"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true -- so it lines up under the banner
	gui.DisplayOrder = 1 -- over the HUD, under the Leave question and the end screen
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- the CanvasGroup only fades what's in it with Sibling ordering
	local holder = Instance.new("Frame") -- takes the UI scale; the card inside it pops on its own
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Size = UDim2.fromOffset(look.Width, look.Height)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	local group = Instance.new("CanvasGroup")
	group.AnchorPoint = Vector2.new(0.5, 0.5) -- so it pops from its middle
	group.Position = UDim2.fromScale(0.5, 0.5)
	group.Size = UDim2.fromScale(1, 1)
	group.BackgroundTransparency = 1
	group.Visible = false
	group.Parent = holder
	-- Where MomentSlot says, clear of the table at rest (M30): in the banner's slot (over the banner while one is up;
	-- stacked under it, as before, it reached the table), or left of the top bar's cards where there's room
	local layout: (compact: boolean) -> () = function() end
	local function place()
		local phone = PhoneHud.get()
		local slots = MomentSlot.get()
		local at = slots.ability
		holder.Position = UDim2.fromOffset(at.x, at.y)
		UiScale.setFactor(holder, (if phone then phone.moments else 1) * slots.scales.ability)
		layout(slots.compact)
	end
	local pop = Instance.new("UIScale")
	pop.Parent = group
	local box = Instance.new("Frame")
	box.Size = UDim2.fromScale(1, 1)
	Card.style(box, true, true)
	box.Parent = group
	-- Who used it, then its icon, then the words in the room that's left
	local avatar = Instance.new("ImageLabel")
	avatar.AnchorPoint = Vector2.new(0, 0.5)
	avatar.Position = UDim2.new(0, look.Padding, 0.5, 0)
	avatar.Size = UDim2.fromOffset(look.Picture, look.Picture)
	avatar.BackgroundColor3 = Theme.Colors.AvatarBack
	avatar.BorderSizePixel = 0
	avatar.ZIndex = 3
	avatar.Parent = box
	local figure = Ui.figure(avatar, Theme.Colors.AvatarFigure, Theme.Colors.AvatarBack, 3)
	local icon = Instance.new("Frame")
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, look.Padding + look.Picture + look.Gap, 0.5, 0)
	icon.Size = UDim2.fromOffset(look.Picture, look.Picture)
	icon.BackgroundTransparency = 1
	icon.ZIndex = 3
	icon.Parent = box
	local left = look.Padding + 2 * (look.Picture + look.Gap)
	local function text(top: number, height: number, size: number): TextLabel
		local label = Ui.label("", box)
		label.Position = UDim2.fromOffset(left, top)
		label.Size = UDim2.new(1, -left - look.Padding, 0, height)
		label.TextColor3 = Theme.Colors.DarkText
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextScaled = true
		label.ZIndex = 3
		local fit = Instance.new("UITextSizeConstraint")
		fit.MaxTextSize = size
		fit.Parent = label
		return label
	end
	local name = text(look.NameTop, look.NameSize, look.NameSize)
	-- Up to two lines of what it does
	local lineTop = look.NameTop + look.NameSize + look.LineGap
	local line = text(lineTop, look.Height - lineTop - look.LineBottom, look.LineSize)
	line.TextWrapped = true
	line.TextYAlignment = Enum.TextYAlignment.Top
	-- The full card, or where the band under the bar is short its compact form (M32): the picture, the icon and the
	-- name, with no description
	local nameFit = name:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint
	layout = function(compact: boolean)
		local picture = if compact then look.CompactPicture else look.Picture
		local high = if compact then look.CompactHeight else look.Height
		local size = if compact then look.CompactNameSize else look.NameSize
		holder.Size = UDim2.fromOffset(if compact then look.CompactWidth else look.Width, high)
		avatar.Size = UDim2.fromOffset(picture, picture)
		icon.Position = UDim2.new(0, look.Padding + picture + look.Gap, 0.5, 0)
		icon.Size = UDim2.fromOffset(picture, picture)
		local from = look.Padding + 2 * (picture + look.Gap)
		name.Position = UDim2.fromOffset(from, if compact then (high - size) / 2 else look.NameTop)
		name.Size = UDim2.new(1, -from - look.Padding, 0, size)
		nameFit.MaxTextSize = size
		line.Position = UDim2.fromOffset(from, lineTop)
		line.Size = UDim2.new(1, -from - look.Padding, 0, look.Height - lineTop - look.LineBottom)
		line.Visible = not compact
	end
	MomentSlot.onChanged(place)
	gui.Parent = playerGui
	shown = { group = group, pop = pop, avatar = avatar, figure = figure, icon = icon, text = name, line = line }
end

-- Fades the card out over `seconds`
local function fadeOut(group: CanvasGroup, seconds: number)
	if fading then
		fading:Cancel()
	end
	local fade = TweenService:Create(group, TweenInfo.new(seconds), { GroupTransparency = 1 })
	fade.Completed:Once(function(state: Enum.PlaybackState)
		if state == Enum.PlaybackState.Completed then
			group.Visible = false
		end
	end)
	fading = fade
	fade:Play()
end

-- This player started a pull: the card gets out of the way
function ItemName.clear()
	if shown and shown.group.Visible and shown.group.GroupTransparency == 0 then
		namesShown += 1
		fadeOut(shown.group, look.PullFadeSeconds)
	end
end

-- Shows `item`'s name, what it does, its icon and who used it, replacing any name still up. Coach shows as its own
-- figure, a user this screen doesn't know as a plain one.
function ItemName.show(item: string, user: Seat.Seat?)
	if not shown then
		return
	end
	local ui = Theme.Ui
	namesShown += 1
	local mine = namesShown
	if fading then
		fading:Cancel()
	end
	local avatar, figure = shown.avatar, shown.figure
	local userId = if user then Seat.userId(user) else nil
	avatar.Image = ""
	figure.show(if user and not userId then "coach" else "player")
	if userId then
		Headshot.get(userId, function(image: string)
			-- A newer card may be another player's by now
			if namesShown == mine then
				avatar.Image = image
				figure.show(if image == "" then "player" else "none")
			end
		end)
	end
	shown.text.Text = string.upper(Items.NAMES[item] or item)
	shown.line.Text = Items.LINES[item] or ""
	ItemIcons.draw(item, shown.icon)
	shown.group.GroupTransparency = 0
	shown.group.Visible = true
	shown.pop.Scale = ui.ItemNamePopScale
	TweenService:Create(
		shown.pop,
		TweenInfo.new(ui.ItemNamePopSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
	local group = shown.group
	task.delay(ui.ItemNameSeconds - ui.ItemNameFadeSeconds, function()
		if namesShown == mine then
			fadeOut(group, ui.ItemNameFadeSeconds)
		end
	end)
end

return ItemName
