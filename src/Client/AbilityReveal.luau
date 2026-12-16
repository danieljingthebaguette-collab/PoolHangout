--!strict
-- The reveal after an ability unlock (docs/PROGRESSION.md). It only shows what the server already decided
-- (ProgressResult): a capsule shakes the same way whatever is inside, glows in the result's rarity, opens, and the
-- ability rises out with its icon, name, rarity, line and "NEW!" (or the Coins given back for a duplicate), then
-- "Added to your collection" with Equip and Close. There's no spinning through other abilities and no "almost", so it
-- can't suggest a near miss. Skip (or a click anywhere) jumps to the end, and with Reduced motion it starts there.
-- Sizes, colours and timings are in Theme.Menu, so the art pass can restyle it without touching the steps.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Abilities = require(ReplicatedStorage.Shared.Progress.Abilities)
local ItemIcons = require(script.Parent.ItemIcons)
local Panel = require(script.Parent.Panel)
local Progress = require(script.Parent.Progress)
local Settings = require(script.Parent.Settings)
local Ui = require(script.Parent.Ui)

local AbilityReveal = {}

local menu = Theme.Menu
local colors = Theme.Kit.Colors

local gui: ScreenGui? = nil
-- The reveal showing now: a token, so a newer one (or Close) stops an older one's steps
local current: {}? = nil
local atTable = false

local function reduced(): boolean
	return Settings.get().shotCamera == "reduced"
end

local function sound(id: string, volume: number)
	local clip = Instance.new("Sound")
	clip.SoundId = id
	clip.Volume = volume * Settings.get().sound
	SoundService:PlayLocalSound(clip)
	task.delay(3, clip.Destroy, clip)
end

local function close()
	current = nil
	Progress.release()
	if gui then
		gui.Enabled = false
		gui:ClearAllChildren()
	end
end

-- Shows the reveal for `result` (kind "roll" or "unlock")
function AbilityReveal.show(result: Progress.Result)
	local ability = Abilities.get(result.id)
	if not ability or not gui then
		return
	end
	local screen = gui
	screen:ClearAllChildren()
	screen.Enabled = true
	local token = {}
	current = token
	local rarityColor: Color3 = (menu.Rarity :: any)[ability.rarity]

	local scrim = Instance.new("TextButton")
	scrim.Name = "Scrim"
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.BackgroundColor3 = colors.Dark
	scrim.BackgroundTransparency = menu.RevealScrim
	scrim.AutoButtonColor = false
	scrim.Text = ""
	scrim.Parent = screen

	-- The capsule: the same for every result until it opens
	local capsule = Instance.new("Frame")
	capsule.Name = "Capsule"
	capsule.AnchorPoint = Vector2.new(0.5, 0.5)
	capsule.Position = UDim2.fromScale(0.5, 0.45)
	capsule.Size = UDim2.fromOffset(menu.RevealCapsule, menu.RevealCapsule)
	capsule.BackgroundColor3 = colors.Dark
	capsule.BorderSizePixel = 0
	capsule.Parent = screen
	Ui.roundCorners(capsule, UDim.new(0.2, 0))
	local glow = Instance.new("UIStroke")
	glow.Color = colors.Cream
	glow.Thickness = 4
	glow.Parent = capsule
	local mark = Panel.text("?", capsule, menu.RevealNameSize * 2, colors.Cream)
	mark.Size = UDim2.fromScale(1, 1)

	-- The result card, hidden until the capsule opens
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
	local iconBack = Instance.new("Frame")
	iconBack.LayoutOrder = 1
	iconBack.Size = UDim2.fromOffset(menu.RevealIcon, menu.RevealIcon)
	iconBack.BackgroundColor3 = colors.Dark
	iconBack.BorderSizePixel = 0
	iconBack.Parent = card
	local iconEdge = Instance.new("UIStroke")
	iconEdge.Color = rarityColor
	iconEdge.Thickness = 3
	iconEdge.Parent = iconBack
	local icon = Instance.new("Frame")
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(0.8, 0.8)
	icon.BackgroundTransparency = 1
	icon.Parent = iconBack
	ItemIcons.draw(ability.id, icon)
	local function line(text: string, order: number, size: number, color: Color3, regular: boolean?): TextLabel
		local label = Panel.text(text, card, size, color, regular)
		label.LayoutOrder = order
		label.Size = UDim2.fromScale(1, 0)
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.TextWrapped = true
		return label
	end
	local status = if result.duplicate
		then `Already owned: {result.refund or 0} Coins back`
		else "NEW!"
	line(status, 2, menu.RevealNewSize, if result.duplicate then colors.Grey else rarityColor)
	line(ability.name, 3, menu.RevealNameSize, colors.Ink)
	line(`{string.upper(ability.rarity)} · {ability.category}`, 4, menu.RevealRaritySize, rarityColor)
	line(ability.line, 5, menu.RevealLineSize, colors.Grey, true)
	line(
		if result.duplicate then "It's in your collection." else "Added to your collection.",
		6,
		menu.RevealLineSize,
		colors.Ink,
		true
	)
	local buttons = Instance.new("Frame")
	buttons.LayoutOrder = 7
	buttons.Size = UDim2.new(1, 0, 0, menu.ButtonHeight)
	buttons.BackgroundTransparency = 1
	buttons.Parent = card
	local row = Panel.stack(buttons, menu.Gap, true)
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local state = Progress.get()
	local canEquip = not result.duplicate
		and ability.live
		and not atTable
		and state ~= nil
		and #state.loadout < state.slots
		and not Progress.equipped(ability.id)
	if canEquip then
		local equip = Panel.mainButton("Equip", buttons)
		equip.holder.Size = UDim2.fromOffset(menu.RowButton.X, menu.ButtonHeight)
		equip.button.Activated:Connect(function()
			local now = Progress.get()
			if now then
				local ids = table.clone(now.loadout)
				table.insert(ids, ability.id)
				Progress.equip(ids)
			end
			close()
		end)
	end
	local done = Ui.kitButton("Close", nil, buttons)
	done.holder.LayoutOrder = 2
	done.holder.Size = UDim2.fromOffset(menu.RowButton.X, menu.ButtonHeight)
	done.button.Activated:Connect(close)

	local skip = Ui.kitButton("Skip", nil, screen)
	skip.holder.AnchorPoint = Vector2.new(1, 0)
	skip.holder.Position = UDim2.new(1, -24, 0, 64)
	skip.holder.Size = UDim2.fromOffset(menu.RowButton.X, menu.RowButton.Y)

	-- The end: the card showing, the capsule gone
	local finished = false
	local function finish()
		if finished or current ~= token then
			return
		end
		finished = true
		capsule.Visible = false
		skip.holder.Visible = false
		card.Visible = true
		card.GroupTransparency = 0
		sound(Config.Sounds.Pocket, 0.8)
		-- The result is showing, so the shop and collection behind can catch up
		Progress.release()
	end
	skip.button.Activated:Connect(finish)
	scrim.Activated:Connect(function()
		if finished then
			close()
		else
			finish()
		end
	end)
	if reduced() then
		finish()
		return
	end
	task.spawn(function()
		-- Shake: the same for every result
		local start = os.clock()
		while os.clock() - start < menu.RevealShakeSeconds do
			if finished or current ~= token then
				return
			end
			local t = (os.clock() - start) / menu.RevealShakeSeconds
			capsule.Rotation = math.sin(t * math.pi * 10) * 8 * t
			task.wait()
		end
		capsule.Rotation = 0
		if finished or current ~= token then
			return
		end
		-- Glow in the result's rarity: the result is decided, this only shows it
		TweenService:Create(glow, TweenInfo.new(menu.RevealGlowSeconds), { Color = rarityColor, Thickness = 10 }):Play()
		task.wait(menu.RevealGlowSeconds)
		if finished or current ~= token then
			return
		end
		-- Open: the capsule grows and fades as the card fades in
		local open = TweenInfo.new(menu.RevealOpenSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(capsule, open, {
			Size = UDim2.fromOffset(menu.RevealCapsule * 1.4, menu.RevealCapsule * 1.4),
			BackgroundTransparency = 1,
		}):Play()
		TweenService:Create(mark, open, { TextTransparency = 1 }):Play()
		card.Visible = true
		TweenService:Create(card, open, { GroupTransparency = 0 }):Play()
		task.wait(menu.RevealOpenSeconds)
		finish()
	end)
end

function AbilityReveal.setAtTable(at: boolean)
	atTable = at
end

function AbilityReveal.build(playerGui: Instance)
	local screen = Instance.new("ScreenGui")
	screen.Name = "AbilityReveal"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.Enabled = false
	screen.DisplayOrder = Theme.Lobby.PanelDisplayOrder + 1 -- over the shop that opened it
	screen.Parent = playerGui
	gui = screen
	Progress.onResult(function(result: Progress.Result)
		if result.kind == "roll" or result.kind == "unlock" then
			AbilityReveal.show(result)
		end
	end)
end

return AbilityReveal
