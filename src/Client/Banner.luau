--!strict
-- The banner, at the top center under the top bar. A foul, a timeout, who won, and this screen's own callouts
-- (Banner.callout: "You're Solids", "Call your pocket") are big moments, on BigMoment's card; every other message from
-- the server, and a note from this screen (Banner.show), is one line on a small cream card. Who breaks is the coin flip's (CoinFlip). It has its own screen, shown in either view, since "Starting..."
-- comes before anyone's in the top-down view. It's for everyone at the table: watching from above, waiting to play, or standing near
-- it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(ReplicatedStorage.Shared.Theme)
local BigMoment = require(script.Parent.BigMoment)
local Card = require(script.Parent.Card)
local MomentSlot = require(script.Parent.MomentSlot)
local Moments = require(script.Parent.Moments)
local PhoneHud = require(script.Parent.PhoneHud)
local Ui = require(script.Parent.Ui)
local UiScale = require(script.Parent.UiScale)

local Banner = {}

-- The banner's card and text, once it's built, and how many messages it has shown, so an older message's timer leaves
-- a newer one up
local banner: { box: Frame, text: TextLabel, big: BigMoment.BigMoment, place: () -> () }? = nil
-- Whether the big moment up now is a result, whose taller card has its own size in the slot (MomentSlot)
local showingResult = false
local bannersShown = 0
-- One message: a plain line, or a big moment
type Message = string | Moments.Moment
-- A callout waiting for the message up now to go, shown next
local pending: { message: Message, seconds: number }? = nil
-- What wants to know when the banner's height changes (ItemName, which sits under it)
local listeners: { () -> () } = {}

local function changed()
	for _, listener in listeners do
		listener()
	end
end

-- How far the banner reaches under the top bar now, in the HUD's pixels, before its scale: 0 with nothing up
function Banner.reach(): number
	if not banner then
		return 0
	elseif banner.big.holder.Visible then
		return banner.big.holder.Size.Y.Offset
	end
	return if banner.box.Visible then Theme.Ui.BannerHeight else 0
end

function Banner.onChanged(listener: () -> ())
	table.insert(listeners, listener)
end

-- The card, hidden until a message comes
local function bannerCard(gui: ScreenGui)
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0)
	local big = BigMoment.build(gui)
	-- Where MomentSlot says, clear of the table at rest (M30): under the top bar's cards and their item strips, beside
	-- them, or over their middle, at the size that fits. The one-line banner fits the slot's room on its own.
	local function place()
		local slots = MomentSlot.get()
		local phone = PhoneHud.get()
		local moments = if phone then phone.moments else 1
		local at = slots.banner
		box.Position = UDim2.fromOffset(at.x, at.y)
		big.holder.Position = box.Position
		-- Where the band under the bar is short, the big moments' compact form (M32)
		big.setCompact(slots.compact)
		UiScale.setFactor(big.holder, moments * (if showingResult then slots.scales.result else slots.scales.banner))
		UiScale.setFactor(box, moments * slots.scales.line)
	end
	MomentSlot.onChanged(place)
	box.Size = UDim2.fromOffset(Theme.Ui.BannerWidth, Theme.Ui.BannerHeight)
	box.Visible = false
	Card.style(box)
	box.Parent = gui
	local text = Ui.label("", box)
	text.Size = UDim2.new(1, -4 * Theme.Ui.Padding, 1, -Theme.Ui.Padding)
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position = UDim2.fromScale(0.5, 0.5)
	-- Long names shrink the text to fit rather than spill out
	text.TextScaled = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = Theme.Ui.LargeTextSize
	fit.Parent = text
	banner = { box = box, text = text, big = big, place = place }
end

-- Shows a message for `seconds`, replacing any message still up
local function showBanner(message: Message, seconds: number)
	local parts = banner
	if not parts then
		return
	end
	bannersShown += 1
	local shown = bannersShown
	-- The next one waiting, once this one has had its time
	local function over()
		if bannersShown ~= shown then
			return
		end
		parts.box.Visible = false
		local nextUp = pending
		pending = nil
		if nextUp then
			showBanner(nextUp.message, nextUp.seconds)
		else
			changed()
		end
	end
	if type(message) == "string" then
		parts.big.hide()
		parts.text.Text = message
		parts.box.Visible = true
		task.delay(seconds, over)
	else
		parts.box.Visible = false
		-- A callout, a foul or a timeout is the compact card (BigMoment); anything else is a result's
		showingResult = message.kind ~= "callout" and message.kind ~= "foul"
		parts.place()
		parts.big.play(message, seconds, over)
	end
	changed()
end

-- At once, or once the message up now has gone, so it never hides a foul or a result
local function queue(message: Message, seconds: number)
	if Banner.reach() > 0 then
		pending = { message = message, seconds = seconds }
	else
		showBanner(message, seconds)
	end
end

-- A plain note from this screen, shown for `seconds`
function Banner.show(message: string, seconds: number)
	queue(message, seconds)
end

-- A callout from this screen as a big moment, shown for `seconds`
function Banner.callout(title: string, reason: string, seconds: number)
	queue({ kind = "callout", title = title, reason = reason }, seconds)
end

-- Whether this player is watching a table in the top-down view, from Banner.start
local inView: ((Model) -> boolean)? = nil

-- Whether this player is at a table, so its messages are for them: watching it in the top-down view, joined, or
-- standing near it
function Banner.atTable(tableModel: Model): boolean
	local player = Players.LocalPlayer
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local felt = tableModel:FindFirstChild("Felt")
	return (inView ~= nil and inView(tableModel))
		or player:GetAttribute("JoinedTable") == tableModel.Name
		or (
			root ~= nil
			and root:IsA("BasePart")
			and felt ~= nil
			and felt:IsA("BasePart")
			and (root.Position - felt.Position).Magnitude <= Config.Join.BannerDistance
		)
end

-- Builds the banner's screen and shows the server's messages for a table while this player is at it. `inViewOf` says
-- whether they're watching a table in the top-down view.
function Banner.start(playerGui: Instance, inViewOf: (Model) -> boolean)
	inView = inViewOf
	local bannerGui = Instance.new("ScreenGui")
	bannerGui.Name = "Banner"
	bannerGui.ResetOnSpawn = false
	bannerGui.IgnoreGuiInset = true -- so it lines up under the top bar's cards
	bannerGui.DisplayOrder = 1 -- over the HUD, where MomentSlot puts it over the top bar's middle
	bannerGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- a CanvasGroup only fades what's in it with Sibling ordering
	bannerCard(bannerGui)
	bannerGui.Parent = playerGui
	Remotes.Banner.OnClientEvent:Connect(function(model: Model?, message: string, seconds: number)
		if model and Banner.atTable(model) then
			showBanner(Moments.parse(message) or message, seconds)
		end
	end)
end

return Banner
