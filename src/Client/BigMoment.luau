--!strict
-- A big moment's card (docs/STYLE.md: Big moments): a foul, a result or a callout, in the goal banner's timing. A line
-- wipes out from the middle, the cream card flashes in the moment's color, its brackets and reason settle in, and the
-- title types on; at the end it fades. Moments works out the timing; with Reduced motion it's all there at once. Banner
-- owns the one card and says when.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Card = require(script.Parent.Card)
local Moments = require(script.Parent.Moments)
local Settings = require(script.Parent.Settings)
local Ui = require(script.Parent.Ui)

local BigMoment = {}

local look = Theme.BigMoment

export type BigMoment = {
	-- Place this by its top middle; the tag stands over the card's top edge inside it
	holder: GuiObject,
	-- Plays a moment for `seconds`, over any still playing; `onDone` once it has faded, not if it was replaced or hidden
	play: (moment: Moments.Moment, seconds: number, onDone: () -> ()) -> (),
	hide: () -> (),
	-- The compact form (M32), from the next moment on: the title over one short line, with no tag
	setCompact: (on: boolean) -> (),
}

function BigMoment.build(parent: Instance): BigMoment
	-- One group, so it fades as one: the tag over the top edge, the line, then the card
	local group = Instance.new("CanvasGroup")
	group.Name = "BigMoment"
	group.AnchorPoint = Vector2.new(0.5, 0)
	group.Size = UDim2.fromOffset(look.Width, look.Height + look.TagHeight / 2)
	group.BackgroundTransparency = 1
	group.Visible = false
	group.Parent = parent
	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.fromScale(0.5, 1)
	card.Size = UDim2.fromOffset(look.Width, look.Height)
	Card.style(card, false, true)
	card.Parent = group
	-- The moment's color along the card's top edge: the line that wipes out first, and stays. It's clipped to the card's
	-- own width (M31), in a frame the card's size that stays shown while the card itself waits to appear
	local lineClip = Instance.new("Frame")
	lineClip.AnchorPoint = Vector2.new(0.5, 1)
	lineClip.Position = UDim2.fromScale(0.5, 1)
	lineClip.BackgroundTransparency = 1
	lineClip.ClipsDescendants = true
	lineClip.ZIndex = 5
	lineClip.Parent = group
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.Position = UDim2.fromScale(0.5, 0)
	line.BorderSizePixel = 0
	line.ZIndex = 5
	line.Parent = lineClip
	local title = Ui.label("", card)
	title.Position = UDim2.fromOffset(look.Padding, look.TitleTop)
	title.Size = UDim2.new(1, -2 * look.Padding, 0, look.TitleSize)
	title.TextScaled = true
	title.TextColor3 = Theme.Kit.Colors.Ink
	title.ZIndex = 3
	local reason = Ui.label("", card)
	reason.AnchorPoint = Vector2.new(0, 1)
	reason.Position = UDim2.new(0, look.Padding, 1, -look.ReasonBottom)
	reason.Size = UDim2.new(1, -2 * look.Padding, 0, look.ReasonSize + 2)
	reason.TextScaled = true
	reason.TextColor3 = Theme.Kit.Colors.Grey
	reason.ZIndex = 3
	-- Long names shrink to fit rather than spill out
	local titleFit = Instance.new("UITextSizeConstraint")
	titleFit.MaxTextSize = look.TitleSize
	titleFit.Parent = title
	local reasonFit = Instance.new("UITextSizeConstraint")
	reasonFit.MaxTextSize = look.ReasonSize
	reasonFit.Parent = reason
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BorderSizePixel = 0
	flash.ZIndex = 4
	flash.Parent = card
	local tag = Ui.label("", group)
	tag.AnchorPoint = Vector2.new(0.5, 0)
	tag.Position = UDim2.fromScale(0.5, 0)
	tag.Size = UDim2.fromOffset(0, look.TagHeight)
	tag.AutomaticSize = Enum.AutomaticSize.X
	tag.TextSize = look.TagTextSize
	tag.TextColor3 = Theme.Kit.Colors.Ink
	tag.BackgroundTransparency = 0
	tag.BorderSizePixel = 0
	tag.ZIndex = 6
	local tagPadding = Instance.new("UIPadding")
	tagPadding.PaddingLeft = UDim.new(0, look.TagPadding)
	tagPadding.PaddingRight = tagPadding.PaddingLeft
	tagPadding.Parent = tag

	local compact = false
	local connection: RBXScriptConnection? = nil
	local function stop()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		group.Visible = false
	end

	local function play(moment: Moments.Moment, seconds: number, onDone: () -> ())
		stop()
		local color = (look.Accents :: { [string]: Color3 })[moment.kind]
		title.Text, reason.Text, tag.Text = moment.title, moment.reason, moment.tag or ""
		line.BackgroundColor3, flash.BackgroundColor3, tag.BackgroundColor3 = color, color, color
		local letters = utf8.len(moment.title) or #moment.title
		local reduced = Settings.get().shotCamera == "reduced"
		-- A callout, a foul or a timeout is a compact card that reads at once (U30, U32): in the banner's slot, clear of
		-- the felt's far pockets
		-- The compact form reads at once too, whatever the moment
		local quick = compact or moment.kind == "callout" or moment.kind == "foul"
		local height = if compact then look.CompactHeight elseif quick then look.CalloutHeight else look.Height
		local width = if compact then look.CompactWidth elseif quick then look.CalloutWidth else look.Width
		local titleSize = if compact
			then look.CompactTitleSize
			elseif quick then look.CalloutTitleSize
			else look.TitleSize
		local reasonSize = if compact then look.CompactReasonSize else look.ReasonSize
		local tagged = moment.tag ~= nil and not compact
		group.Size = UDim2.fromOffset(width, height + look.TagHeight / 2)
		card.Size = UDim2.fromOffset(width, height)
		lineClip.Size = card.Size
		title.Position = UDim2.fromOffset(look.Padding, if compact then look.CompactTitleTop else look.TitleTop)
		title.Size = UDim2.new(1, -2 * look.Padding, 0, titleSize)
		titleFit.MaxTextSize = titleSize
		reason.Position =
			UDim2.new(0, look.Padding, 1, -(if compact then look.CompactReasonBottom else look.ReasonBottom))
		reason.Size = UDim2.new(1, -2 * look.Padding, 0, reasonSize + 2)
		reasonFit.MaxTextSize = reasonSize
		-- Compact, the reason keeps its size on one line, cut short with "…" rather than shrunk past readable
		reason.TextScaled = not compact
		reason.TextSize = reasonSize
		reason.TextTruncate = if compact then Enum.TextTruncate.AtEnd else Enum.TextTruncate.None
		local started = os.clock()
		local function draw()
			local now =
				Moments.look(os.clock() - started, seconds, letters, Theme.Kit.Times, look.FadeSeconds, reduced, quick)
			if now.done then
				stop()
				onDone()
				return
			end
			card.Visible = now.card
			line.Size = UDim2.new(math.min(now.line, 1), 0, 0, look.Line)
			flash.BackgroundTransparency = 1 - now.flash
			reason.TextTransparency = 1 - now.settle
			tag.Visible = tagged and now.settle > 0
			title.MaxVisibleGraphemes = now.letters
			group.GroupTransparency = now.out
		end
		connection = RunService.Heartbeat:Connect(draw)
		draw()
		group.Visible = true
	end

	local function setCompact(on: boolean)
		compact = on
	end

	return { holder = group, play = play, hide = stop, setCompact = setCompact }
end

return BigMoment
