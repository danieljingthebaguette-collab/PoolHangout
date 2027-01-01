--!strict
-- The shared foundation for showing a reward the server already decided (docs/PROGRESSION.md): ability unlocks
-- (Client/AbilityReveal) and cosmetic boxes (Client/BoxReveal) each draw their own stage (a capsule, a 3D box) on it,
-- and it gives them the same overlay, dark scrim, Skip button, Reduced motion, step timing, sound and final card.
--
-- A reveal only shows a result; it never chooses one. Its steps are the same whatever the result is until the moment
-- the result shows, so nothing suggests a near miss. Skip, or a click on the scrim, jumps to the final card; with
-- Reduced motion (the Shot camera setting) it starts there, fading in. The card springs in (Client/Motion) with a NEW!
-- tag and, when given, the collection it fills counting up. When the card shows, the screens behind (the shop, the
-- collection, the inventory) are let catch up (`onShown`). Every size, colour and timing is in Theme.Menu and
-- Theme.Cosmetics.Opening, so the art pass can restyle it without touching reward selection or saving.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local EffectLevel = require(script.Parent.EffectLevel)
local Panel = require(script.Parent.Panel)
local PhoneHud = require(script.Parent.PhoneHud)
local RevealSlot = require(script.Parent.RevealSlot)
local Settings = require(script.Parent.Settings)
local Motion = require(script.Parent.Motion)
local MotionMaths = require(script.Parent.MotionMaths)
local Ui = require(script.Parent.Ui)

local RewardReveal = {}

local menu = Theme.Menu
local colors = Theme.Kit.Colors

export type Button = { text: string, main: boolean?, action: () -> () }
export type Card = {
	rarity: string,
	-- Draws the reward's picture in the square it's given
	picture: (Frame) -> (),
	-- "NEW!" or what a duplicate gave back
	status: string,
	duplicate: boolean,
	name: string,
	-- "RARE · Cue", under the name in the rarity's colour
	kind: string,
	line: string,
	footer: string,
	buttons: { Button },
	-- The collection the reward belongs to, shown under its kind and counting up as the card shows: "Cues 4/9" (`from`
	-- owned before, `to` after, of `total`)
	progress: { label: string, from: number, to: number, total: number }?,
}
-- Everything a card shows that moves once it's up: the collection count and its bar (nil without `progress`)
type Built = { card: CanvasGroup, setScale: (number) -> (), settle: () -> (), payoff: () -> () }
export type Reveal = {
	screen: ScreenGui,
	-- The stage: the steps draw on this, under the card
	stage: Frame,
	rarityColor: Color3,
	-- Whether this reveal is still the one showing and hasn't finished: steps stop as soon as it's false
	live: () -> boolean,
	-- Waits `seconds` and says whether to go on
	wait: (number) -> boolean,
	finish: () -> (),
	close: () -> (),
	-- Calls `step(reveal)` in its own thread, then finishes
	run: (step: (Reveal) -> ()) -> (),
}

-- The one reveal playing, on any of the reveal screens (AbilityReveal's, BoxReveal's): a new one closes it first
local slot = RevealSlot.new()

-- Whether reveals start at their end (the Reduced motion shot camera setting)
function RewardReveal.reduced(): boolean
	return Settings.get().shotCamera == "reduced"
end

-- A rarity's colour as words on the cream card (Theme.Menu.RarityText), at body contrast; the glow's colour otherwise
function RewardReveal.rarityText(rarity: string): Color3
	return (menu.RarityText :: any)[rarity] or colors.Ink
end

-- A rarity's colour (Theme.Menu.Rarity), or its opening tier's stand-in, or cream
function RewardReveal.rarityColor(rarity: string): Color3
	local tier = (Theme.Cosmetics.Opening.Tiers :: any)[rarity]
	return (menu.Rarity :: any)[rarity] or (tier and tier.Color) or colors.Cream
end

function RewardReveal.sound(id: string, volume: number)
	local clip = Instance.new("Sound")
	clip.SoundId = id
	clip.Volume = volume * Settings.get().sound
	SoundService:PlayLocalSound(clip)
	task.delay(3, clip.Destroy, clip)
end

-- A full-screen overlay for reveals, over the panel that opened it
function RewardReveal.screen(playerGui: Instance, name: string): ScreenGui
	local screen = Instance.new("ScreenGui")
	screen.Name = name
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.Enabled = false
	screen.DisplayOrder = Theme.Lobby.PanelDisplayOrder + 1
	screen.Parent = playerGui
	return screen
end

-- `after` runs once a button's own action has: the reveal closes then, never before, so closing can't cut the action off
local function buildCard(screen: ScreenGui, spec: Card, rarityColor: Color3, after: () -> ()): Built
	local card = Instance.new("CanvasGroup")
	card.Name = "Result"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.48)
	card.Size = UDim2.fromOffset(menu.RevealCardWidth, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = colors.Band
	card.BorderSizePixel = 0
	card.GroupTransparency = 1
	card.Visible = false
	card.Parent = screen
	local edge = Instance.new("UIStroke")
	edge.Color = rarityColor
	edge.Thickness = 4
	edge.Parent = card
	local inset = Instance.new("UIPadding")
	inset.PaddingTop = UDim.new(0, menu.AbilitiesIntroPadding * 2)
	inset.PaddingBottom = inset.PaddingTop
	inset.PaddingLeft = UDim.new(0, menu.AbilitiesIntroPadding * 2)
	inset.PaddingRight = inset.PaddingLeft
	inset.Parent = card
	local stack = Panel.stack(card, menu.Gap)
	stack.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local back = Instance.new("Frame")
	back.Name = "Picture"
	back.LayoutOrder = 1
	local phone = PhoneHud.get()
	local icon = if phone then Theme.Phone.RevealIcon else menu.RevealIcon
	back.Size = UDim2.fromOffset(icon, icon)
	back.BackgroundColor3 = colors.Dark
	back.BorderSizePixel = 0
	back.Parent = card
	local backEdge = Instance.new("UIStroke")
	backEdge.Color = rarityColor
	backEdge.Thickness = 3
	backEdge.Parent = back
	local picture = Instance.new("Frame")
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	picture.Size = UDim2.fromScale(0.8, 0.8)
	picture.BackgroundTransparency = 1
	picture.Parent = back
	spec.picture(picture)
	local function line(text: string, order: number, size: number, color: Color3, regular: boolean?): TextLabel
		local label = Panel.text(text, card, size, color, regular)
		label.LayoutOrder = order
		label.Size = UDim2.fromScale(1, 0)
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.TextWrapped = true
		return label
	end
	if spec.duplicate then
		line(spec.status, 2, menu.RevealNewSize, colors.Grey)
	else
		-- Something new: a tag in the rarity's colour with ink words
		local tag = Panel.text(spec.status, card, menu.RevealNewSize, colors.Ink)
		tag.Name = "New"
		tag.LayoutOrder = 2
		tag.Size = UDim2.fromOffset(0, menu.RevealTagHeight)
		tag.AutomaticSize = Enum.AutomaticSize.X
		tag.BackgroundTransparency = 0
		tag.BackgroundColor3 = rarityColor
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, menu.RevealTagPadding)
		pad.PaddingRight = pad.PaddingLeft
		pad.Parent = tag
	end
	local nameLabel = line(spec.name, 3, menu.RevealNameSize, colors.Ink)
	-- A Rare or Epic reward's payoff, played once the card shows (never before the lid: this card is the result)
	local payoffLook = menu.RevealPayoff
	local function payoff()
		if not payoffLook.Tiers[spec.rarity] then
			return
		end
		-- The preview's own dark square lets the glow show through
		for _, item in picture:GetDescendants() do
			if item:IsA("ViewportFrame") then
				item.BackgroundTransparency = 1
			end
		end
		for i = payoffLook.GlowRings, 1, -1 do
			local ring = Instance.new("Frame")
			ring.Name = "PayoffGlow"
			ring.AnchorPoint = Vector2.new(0.5, 0.5)
			ring.Position = UDim2.fromScale(0.5, 0.5)
			local share = 0.35 + 0.65 * i / payoffLook.GlowRings
			ring.Size = UDim2.fromScale(share, share)
			ring.BackgroundColor3 = rarityColor
			ring.BackgroundTransparency = 1 - (1 - payoffLook.GlowTransparency) * (1 - (i - 1) / payoffLook.GlowRings)
			ring.BorderSizePixel = 0
			ring.ZIndex = 0
			ring.Parent = back
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0.5, 0)
			round.Parent = ring
		end
		if RewardReveal.reduced() then
			return
		end
		-- The name settles from a little bigger
		local pop = Instance.new("UIScale")
		pop.Scale = payoffLook.NamePop
		pop.Parent = nameLabel
		TweenService:Create(
			pop,
			TweenInfo.new(payoffLook.NamePopSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		):Play()
		-- Sparkles round the preview, each twinkling once, as many as the effects level allows
		local count = math.min((payoffLook.Sparkles :: any)[spec.rarity] or 0, EffectLevel.caps().particles)
		for k = 1, count do
			local angle = (k / count) * math.pi * 2 + 0.4
			local spark = Instance.new("Frame")
			spark.Name = "PayoffSparkle"
			spark.AnchorPoint = Vector2.new(0.5, 0.5)
			spark.Position = UDim2.fromScale(0.5 + math.cos(angle) * 0.44, 0.5 + math.sin(angle) * 0.44)
			spark.Size = UDim2.fromOffset(0, 0)
			spark.Rotation = 45
			spark.BackgroundColor3 = if k % 2 == 0 then colors.Cream else rarityColor
			spark.BorderSizePixel = 0
			spark.ZIndex = 4
			spark.Parent = back
			local size = payoffLook.SparkleSize
			local grow = TweenInfo.new(
				payoffLook.SparkleSeconds / 2,
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out,
				0,
				true,
				(k - 1) * payoffLook.SparkleStagger
			)
			TweenService:Create(spark, grow, { Size = UDim2.fromOffset(size, size) }):Play()
			task.delay(payoffLook.SparkleSeconds + (k - 1) * payoffLook.SparkleStagger + 0.05, function()
				spark:Destroy()
			end)
		end
	end
	line(spec.kind, 4, menu.RevealRaritySize, RewardReveal.rarityText(spec.rarity))
	-- The collection: its count and a bar, both starting where they were before this reward and filling to now
	local settleProgress: () -> () = function() end
	local progress = spec.progress
	if progress then
		local holder = Instance.new("Frame")
		holder.Name = "Collection"
		holder.LayoutOrder = 5
		holder.Size = UDim2.new(1, 0, 0, menu.RevealProgressSize + menu.RevealProgressBar.Y + menu.Gap / 2)
		holder.BackgroundTransparency = 1
		holder.Parent = card
		local count = Panel.text("", holder, menu.RevealProgressSize, colors.Ink)
		count.Size = UDim2.new(1, 0, 0, menu.RevealProgressSize)
		local function words(n: number): string
			return `{progress.label} {n}/{progress.total}`
		end
		count.Text = words(progress.to)
		local track = Instance.new("Frame")
		track.AnchorPoint = Vector2.new(0.5, 1)
		track.Position = UDim2.fromScale(0.5, 1)
		track.Size = UDim2.fromOffset(menu.RevealProgressBar.X, menu.RevealProgressBar.Y)
		track.BackgroundColor3 = colors.Dark
		track.BorderSizePixel = 0
		track.Parent = holder
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(progress.to / math.max(progress.total, 1), 1)
		fill.BackgroundColor3 = rarityColor
		fill.BorderSizePixel = 0
		fill.Parent = track
		settleProgress = function()
			local total = math.max(progress.total, 1)
			Motion.fill(fill, progress.from / total, progress.to / total, nil, Theme.Motion.FillDelay)
			Motion.count(count, function(share: number): string
				return words(MotionMaths.count(progress.from, progress.to, share))
			end, Theme.Motion.FillDelay)
		end
	end
	line(spec.line, 6, menu.RevealLineSize, colors.Grey, true)
	line(spec.footer, 7, menu.RevealLineSize, colors.Ink, true)
	local buttons = Instance.new("Frame")
	local holders: { Frame } = {}
	buttons.Name = "Buttons"
	buttons.LayoutOrder = 8
	buttons.Size = UDim2.new(1, 0, 0, Panel.touch(menu.ButtonHeight))
	buttons.BackgroundTransparency = 1
	buttons.Parent = card
	local row = Panel.stack(buttons, menu.Gap, true)
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	for i, button in spec.buttons do
		local made = if button.main
			then Panel.mainButton(button.text, buttons)
			else Ui.kitButton(button.text, nil, buttons)
		made.holder.Name = button.text
		made.holder.LayoutOrder = i
		made.holder.Size = UDim2.fromOffset(menu.RowButton.X, Panel.touch(menu.ButtonHeight))
		table.insert(holders, made.holder)
		made.button.Activated:Connect(function()
			button.action()
			after()
		end)
	end
	-- One scale: the phone's fit (1 on PC) times the card's opening spring (1 at rest)
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local fitted, spring = 1, 1
	if phone then
		-- Drawn smaller when it's taller than the screen allows, so its buttons are always on it
		local function fit()
			if spring ~= 1 then
				return
			end
			local tall = stack.AbsoluteContentSize.Y / fitted + 4 * menu.AbilitiesIntroPadding
			fitted = math.min(1, screen.AbsoluteSize.Y * menu.ScreenShare / math.max(tall, 1))
			scale.Scale = fitted
			-- The buttons stay a thumb's size on screen however small the card is drawn (M22): taller before the scale.
			-- Only a real change resizes them, so the content's new size settles in a step or two
			local high =
				math.max(Panel.touch(menu.ButtonHeight), math.ceil(Theme.Phone.Target / math.max(fitted, 0.01)))
			if math.abs(buttons.Size.Y.Offset - high) >= 1 then
				buttons.Size = UDim2.new(1, 0, 0, high)
				for _, holder in holders do
					holder.Size = UDim2.fromOffset(menu.RowButton.X, high)
				end
			end
		end
		card.Position = UDim2.fromScale(0.5, 0.5)
		stack:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
		fit()
	end
	return {
		card = card,
		setScale = function(factor: number)
			spring = factor
			scale.Scale = fitted * spring
		end,
		settle = settleProgress,
		payoff = payoff,
	}
end

-- Starts a reveal on `screen` that ends on `spec`'s card. `onShown` runs once the card shows (the screens behind may
-- catch up), `onClosed` when it closes. The caller draws its stage on reveal.stage and calls reveal.run with its steps.
function RewardReveal.new(screen: ScreenGui, spec: Card, onShown: () -> (), onClosed: (() -> ())?): Reveal
	-- Close is defined below; the slot and the card's buttons reach it through this. Taking the slot closes the reveal
	-- before this one (its screen too), so it can never stay up without its card
	local closeNow: () -> () = function() end
	local token = slot.take(function()
		closeNow()
	end)
	screen:ClearAllChildren()
	screen.Enabled = true
	local rarityColor: Color3 = RewardReveal.rarityColor(spec.rarity)

	local scrim = Instance.new("TextButton")
	scrim.Name = "Scrim"
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.BackgroundColor3 = colors.Dark
	scrim.BackgroundTransparency = menu.RevealScrim
	scrim.AutoButtonColor = false
	scrim.Text = ""
	scrim.Parent = screen

	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.Size = UDim2.fromScale(1, 1)
	stage.BackgroundTransparency = 1
	stage.Parent = screen

	local built = buildCard(screen, spec, rarityColor, function()
		closeNow()
	end)
	local card = built.card

	local skip = Ui.kitButton("Skip", nil, screen)
	skip.holder.Name = "Skip"
	skip.holder.AnchorPoint = Vector2.new(0.5, 1)
	-- This screen isn't scaled, so on a phone a thumb's 44 points are just that
	local look = Theme.Phone
	local phone = PhoneHud.get()
	skip.holder.Position =
		UDim2.new(0.5, 0, 1, if phone then -look.RevealSkipFromBottom else -menu.RevealSkipFromBottom)
	skip.holder.Size = UDim2.fromOffset(menu.RowButton.X, if phone then look.Target else menu.RowButton.Y)

	local finished = false
	local closed = false
	local reveal: Reveal
	local function live(): boolean
		return not finished and slot.holds(token)
	end
	local function close()
		if closed then
			return
		end
		closed = true
		slot.drop(token)
		-- Its own screen, whatever plays now, as long as the screen still holds this reveal (a newer one on the same
		-- screen has already cleared it and drawn its own)
		if stage.Parent == screen then
			screen.Enabled = false
			screen:ClearAllChildren()
		end
		onShown()
		if onClosed then
			onClosed()
		end
	end
	closeNow = close
	local function finish()
		if finished or not slot.holds(token) then
			return
		end
		finished = true
		stage.Visible = false
		skip.holder.Visible = false
		-- The card springs in (a plain fade with Reduced motion), then its collection count fills
		if RewardReveal.reduced() then
			card.Visible = true
			TweenService:Create(card, TweenInfo.new(menu.RevealOpenSeconds), { GroupTransparency = 0 }):Play()
		else
			Motion.open(card, built.setScale)
		end
		built.settle()
		built.payoff()
		RewardReveal.sound(Config.Sounds.Pocket, 0.8)
		onShown()
	end
	skip.button.Activated:Connect(finish)
	scrim.Activated:Connect(function()
		if finished then
			close()
		else
			finish()
		end
	end)
	reveal = {
		screen = screen,
		stage = stage,
		rarityColor = rarityColor,
		live = live,
		wait = function(seconds: number): boolean
			local start = os.clock()
			while os.clock() - start < seconds do
				if not live() then
					return false
				end
				task.wait()
			end
			return live()
		end,
		finish = finish,
		close = close,
		run = function(step: (Reveal) -> ())
			if RewardReveal.reduced() then
				finish()
				return
			end
			task.spawn(function()
				step(reveal)
				finish()
			end)
		end,
	}
	return reveal
end

return RewardReveal
