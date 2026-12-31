--!strict
-- The shared foundation for showing a reward the server already decided (docs/PROGRESSION.md): ability unlocks
-- (Client/AbilityReveal) and cosmetic boxes (Client/BoxReveal) each draw their own stage (a capsule, a 3D box) on it,
-- and it gives them the same overlay, dark scrim, Skip button, Reduced motion, step timing, sound and final card.
--
-- A reveal only shows a result; it never chooses one. Its steps are the same whatever the result is until the moment
-- the result shows, so nothing suggests a near miss. Skip, or a click on the scrim, jumps to the final card; with
-- Reduced motion (the Shot camera setting) it starts there. When the card shows, the screens behind (the shop, the
-- collection, the inventory) are let catch up (`onShown`). Every size, colour and timing is in Theme.Menu and
-- Theme.Cosmetics.Opening, so the art pass can restyle it without touching reward selection or saving.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Panel = require(script.Parent.Panel)
local PhoneHud = require(script.Parent.PhoneHud)
local Settings = require(script.Parent.Settings)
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
}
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

local current: {}? = nil

-- Whether reveals start at their end (the Reduced motion shot camera setting)
function RewardReveal.reduced(): boolean
	return Settings.get().shotCamera == "reduced"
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
local function buildCard(screen: ScreenGui, spec: Card, rarityColor: Color3, after: () -> ()): CanvasGroup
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
	local function line(text: string, order: number, size: number, color: Color3, regular: boolean?)
		local label = Panel.text(text, card, size, color, regular)
		label.LayoutOrder = order
		label.Size = UDim2.fromScale(1, 0)
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.TextWrapped = true
	end
	line(spec.status, 2, menu.RevealNewSize, if spec.duplicate then colors.Grey else rarityColor)
	line(spec.name, 3, menu.RevealNameSize, colors.Ink)
	line(spec.kind, 4, menu.RevealRaritySize, rarityColor)
	line(spec.line, 5, menu.RevealLineSize, colors.Grey, true)
	line(spec.footer, 6, menu.RevealLineSize, colors.Ink, true)
	local buttons = Instance.new("Frame")
	buttons.Name = "Buttons"
	buttons.LayoutOrder = 7
	buttons.Size = UDim2.new(1, 0, 0, Panel.touch(menu.ButtonHeight))
	buttons.BackgroundTransparency = 1
	buttons.Parent = card
	local row = Panel.stack(buttons, menu.Gap, true)
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	for i, button in spec.buttons do
		local made = if button.main then Panel.mainButton(button.text, buttons) else Ui.kitButton(button.text, nil, buttons)
		made.holder.Name = button.text
		made.holder.LayoutOrder = i
		made.holder.Size = UDim2.fromOffset(menu.RowButton.X, Panel.touch(menu.ButtonHeight))
		made.button.Activated:Connect(function()
			button.action()
			after()
		end)
	end
	if phone then
		-- Drawn smaller when it's taller than the screen allows, so its buttons are always on it
		local scale = Instance.new("UIScale")
		scale.Parent = card
		local function fit()
			local tall = stack.AbsoluteContentSize.Y / scale.Scale + 4 * menu.AbilitiesIntroPadding
			scale.Scale = math.min(1, screen.AbsoluteSize.Y * menu.ScreenShare / math.max(tall, 1))
		end
		card.Position = UDim2.fromScale(0.5, 0.5)
		stack:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
		fit()
	end
	return card
end

-- Starts a reveal on `screen` that ends on `spec`'s card. `onShown` runs once the card shows (the screens behind may
-- catch up), `onClosed` when it closes. The caller draws its stage on reveal.stage and calls reveal.run with its steps.
function RewardReveal.new(screen: ScreenGui, spec: Card, onShown: () -> (), onClosed: (() -> ())?): Reveal
	screen:ClearAllChildren()
	screen.Enabled = true
	local token = {}
	current = token
	local rarityColor: Color3 = (menu.Rarity :: any)[spec.rarity] or colors.Cream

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

	-- Close is defined below; the card's buttons reach it through this
	local closeNow: () -> () = function() end
	local card = buildCard(screen, spec, rarityColor, function()
		closeNow()
	end)

	local skip = Ui.kitButton("Skip", nil, screen)
	skip.holder.Name = "Skip"
	skip.holder.AnchorPoint = Vector2.new(0.5, 1)
	-- This screen isn't scaled, so on a phone a thumb's 44 points are just that
	local look = Theme.Phone
	local phone = PhoneHud.get()
	skip.holder.Position = UDim2.new(0.5, 0, 1, if phone then -look.RevealSkipFromBottom else -menu.RevealSkipFromBottom)
	skip.holder.Size = UDim2.fromOffset(menu.RowButton.X, if phone then look.Target else menu.RowButton.Y)

	local finished = false
	local closed = false
	local reveal: Reveal
	local function live(): boolean
		return not finished and current == token
	end
	local function close()
		if closed then
			return
		end
		closed = true
		if current == token then
			current = nil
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
		if finished or current ~= token then
			return
		end
		finished = true
		stage.Visible = false
		skip.holder.Visible = false
		card.Visible = true
		TweenService:Create(card, TweenInfo.new(menu.RevealOpenSeconds), { GroupTransparency = 0 }):Play()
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
