--!strict
-- Physics test mode (see Config.Debug.PhysicsTest and PhysicsTestLive): R or the Rack button racks Table1, and the
-- sliders tune the physics live for everyone. Shots use the real controls (ShotController). Its Give buttons put an
-- item in your slots during a game. The panel stays closed until you open it with the Test button. K, at any table,
-- steps the Shot camera setting through cinematic, reduced and classic (Settings, so it's saved like the page's), for
-- reviewing it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Card = require(script.Parent.Card)
local Intro = require(script.Parent.Intro)
local Settings = require(script.Parent.Settings)
local Slider = require(script.Parent.Slider)
local TopDownView = require(script.Parent.TopDownView)
local Ui = require(script.Parent.Ui)

local PhysicsTestPanel = {}

local panelGui: ScreenGui? = nil

local CAMERA_MODES = { "cinematic", "reduced", "classic" }
-- Labels showing the shot camera's mode, kept up to date when it changes
local cameraLabels: { TextButton } = {}

local function showCameraMode()
	for _, label in cameraLabels do
		label.Text = `Shot camera: {TopDownView.shotMode()} (K)`
	end
end

-- The next shot camera mode, set the same way as from the settings page
local function nextCameraMode()
	local now = table.find(CAMERA_MODES, TopDownView.shotMode()) or 0
	local mode = CAMERA_MODES[now % #CAMERA_MODES + 1]
	Settings.set("shotCamera", mode)
	print(`[Test] shot camera: {mode}`)
end

-- The Test button and panel show only in the top-down view, clear of the phones' thumbstick in the normal view.
-- R racks in any view.
function PhysicsTestPanel.show(visible: boolean)
	if panelGui then
		panelGui.Enabled = visible
	end
end

local function style(textItem: TextLabel | TextButton, text: string)
	-- Both have these text properties, but the type checker can't write to a mix of two classes
	local item: TextLabel = textItem :: any
	item.Size = UDim2.new(1, 0, 0, Theme.Ui.ButtonHeight)
	item.BackgroundTransparency = 1
	item.FontFace = Theme.Font
	item.TextSize = Theme.TextSize
	item.TextColor3 = Theme.Colors.Text
	item.Text = text
end

local function addCorner(item: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, Theme.Ui.Corner)
	corner.Parent = item
end

local function button(text: string, order: number, onPress: () -> ()): TextButton
	local item = Instance.new("TextButton")
	style(item, text)
	item.BackgroundTransparency = 0
	item.BackgroundColor3 = Theme.Colors.Button
	item.LayoutOrder = order
	addCorner(item)
	item.Activated:Connect(onPress)
	return item
end

function PhysicsTestPanel.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PhysicsTest"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.DisplayOrder = 2 -- the open panel covers the power meter
	panelGui = gui

	-- A cream card, closed until you open it with the Test button, beside the settings gear, so it doesn't cover the
	-- HUD. Its contents scroll when it's taller than the screen, as on a phone held sideways.
	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0, 1)
	card.Position = UDim2.new(0, Theme.Ui.Padding, 1, -Theme.Ui.ButtonHeight - 2 * Theme.Ui.Padding)
	card.Visible = false
	card.Active = true
	Card.style(card)
	card.Parent = gui
	-- The list scrolls in its own frame, so its layout leaves the card's brackets alone
	local panel = Instance.new("ScrollingFrame")
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundTransparency = 1
	panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	panel.CanvasSize = UDim2.new()
	panel.ScrollBarThickness = Theme.Ui.Padding
	panel.ScrollBarImageColor3 = Theme.Colors.Text
	panel.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	panel.BorderSizePixel = 0
	panel.Parent = card
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, Theme.Ui.Padding)
	padding.PaddingBottom = padding.PaddingTop
	padding.PaddingLeft = padding.PaddingTop
	padding.PaddingRight = padding.PaddingTop
	padding.Parent = panel
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, Theme.Ui.Padding / 2)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = panel
	-- As tall as its contents, up to the room above the Test button
	local function fit()
		local room = gui.AbsoluteSize.Y - Theme.Ui.ButtonHeight - 3 * Theme.Ui.Padding
		local height = list.AbsoluteContentSize.Y + 2 * Theme.Ui.Padding
		card.Size = UDim2.fromOffset(Theme.Ui.PanelWidth, math.min(height, room))
	end
	list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	-- A dark kit button like the gear beside it, so gold stays the turn's alone
	local toggle = Ui.kitButton("Test", nil, gui)
	toggle.holder.AnchorPoint = Vector2.new(0, 1)
	toggle.holder.Position = UDim2.new(0, Theme.Ui.ButtonHeight + 2 * Theme.Ui.Padding, 1, -Theme.Ui.Padding)
	toggle.holder.Size = UDim2.fromOffset(Theme.Ui.TestButtonWidth, Theme.Ui.ButtonHeight)
	toggle.button.Activated:Connect(function()
		card.Visible = not card.Visible
	end)

	button("Rack (R)", 0, function()
		Remotes.TestRack:FireServer()
	end).Parent = panel
	local cameraButton = button("", 0, nextCameraMode)
	cameraButton.Parent = panel
	table.insert(cameraLabels, cameraButton)
	showCameraMode()
	-- The settings page changes it too
	Settings.onChanged(showCameraMode)

	for i, range in Config.Debug.TestSliders do
		local row, show = Slider.new({
			min = range.min,
			max = range.max,
			step = range.step,
			value = Remotes.TestTune:GetAttribute(range.name) or (Config :: any)[range.group][range.name],
			label = function(value: number): string
				return `{range.name}   {string.format("%g", value)}`
			end,
			-- Sent once on letting go, so dragging doesn't flood the server
			onRelease = function(value: number)
				Remotes.TestTune:FireServer(range.name, value)
			end,
		})
		row.LayoutOrder = i
		row.Parent = panel
		local function showKept()
			show(Remotes.TestTune:GetAttribute(range.name) :: number)
		end
		Remotes.TestTune:GetAttributeChangedSignal(range.name):Connect(showKept)
		-- The server turned a change down, like a pocket size during a game
		Remotes.TestTune.OnClientEvent:Connect(showKept)
	end

	-- The server prints them, so they show in Studio's Output however the game is running
	local printButton = button("Print values", #Config.Debug.TestSliders + 1, function()
		Remotes.TestPrint:FireServer()
	end)
	printButton.Parent = panel

	-- Gives you an item in your game, into your first empty slot: the five, then the storyboard abilities in
	-- development (Config.Abilities.Dev), which the server only gives testers
	local giveList = table.clone(Config.Items.List)
	for _, item in Config.Abilities.Dev do
		table.insert(giveList, item)
	end
	for i, item in giveList do
		button(`Give {Items.NAMES[item :: Items.Item]}`, #Config.Debug.TestSliders + 1 + i, function()
			Remotes.GiveItem:FireServer(item)
		end).Parent =
			panel
	end
	-- Gives you Coins, to test unlocks (Server/Progression: testers only)
	button("Give 500 Coins", #Config.Debug.TestSliders + 2 + #giveList, function()
		Remotes.TestCoins:FireServer()
	end).Parent =
		panel
	-- Cosmetics in Studio only, on test saves (Server/Cosmetics: dev); a published server ignores them
	if RunService:IsStudio() then
		local tools: { { any } } = {
			{ "Give Style Box", "box", "styleBox" },
			{ "Give Cue Box", "box", "cueBox" },
			{ "Own all cosmetics", "all", true },
			{ "Reset cosmetics", "reset", true },
			{ "Next shop day", "day", 1 },
			{ "Fail next 2 saves", "failSaves", 2 },
		}
		for i, tool in tools do
			button(tool[1], #Config.Debug.TestSliders + 2 + #giveList + i, function()
				Remotes.DevCosmetics:FireServer(tool[2], tool[3])
			end).Parent =
				panel
		end
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		-- Not during the opening (Client/Intro), which owns the keys until Play
		if gameProcessed or Intro.active() then
			return
		elseif input.KeyCode == Enum.KeyCode.R then
			Remotes.TestRack:FireServer()
		elseif input.KeyCode == Enum.KeyCode.K then
			nextCameraMode()
		end
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return PhysicsTestPanel
