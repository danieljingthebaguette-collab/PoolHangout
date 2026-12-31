--!strict
-- The lobby's row of buttons, bottom center of the screen while this player isn't at a table (where their ability
-- squares sit at one): Play (P), the one main action in mint, which opens the Play panel, Abilities (Z), which opens the Abilities panel, Invite (X), which opens Roblox's
-- invite-friends prompt, Shop (C), the mock shop, and Settings (V), the settings page. Pastel kit buttons, each with
-- its key on a cream tab half over its top edge (docs/STYLE.md: Lobby buttons). A centered row, so Inventory can join
-- it after launch. Sized for a 1080-pixel-high screen and scaled to the real one. It fades out under an open panel or
-- the end screen.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")

local Theme = require(ReplicatedStorage.Shared.Theme)
local AbilitiesPanel = require(script.Parent.AbilitiesPanel)
local InventoryPanel = require(script.Parent.InventoryPanel)
local PhoneHud = require(script.Parent.PhoneHud)
local PlayPanel = require(script.Parent.PlayPanel)
local SettingsPanel = require(script.Parent.SettingsPanel)
local ShopPanel = require(script.Parent.ShopPanel)
local Ui = require(script.Parent.Ui)
local UiScale = require(script.Parent.UiScale)

local LobbyButtons = {}

local ACTION = "LobbyButtons"

local kit = Theme.Kit
local size = kit.Button
local gui: ScreenGui? = nil
-- Whether a panel or the end screen covers the row, and who wants to know when the row shows or hides
local rowCovered = false
local shownListeners: { (boolean) -> () } = {}

local function shownChanged()
	local shown = gui ~= nil and gui.Enabled and not rowCovered
	for _, listener in shownListeners do
		task.spawn(listener, shown)
	end
end

-- Roblox's invite-friends prompt, if this player can send invites. Asking can wait or fail; then nothing opens.
local function invite()
	task.spawn(function()
		local player = Players.LocalPlayer
		local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
		if ok and can then
			pcall(SocialService.PromptGameInvite, SocialService, player)
		end
	end)
end

-- Each button, in order: its words, its key, its pastel (and border, for the mint main action) and what it does
type Entry = {
	text: string,
	key: Enum.KeyCode,
	pastel: ColorSequence,
	edge: Color3?,
	press: () -> (),
	flash: (() -> ())?,
	holder: Frame?,
	tab: TextLabel?,
}
local BUTTONS: { Entry } = {
	{
		text = "Play",
		key = Enum.KeyCode.P,
		pastel = Theme.Menu.Mint,
		edge = Theme.Menu.MintEdge,
		press = PlayPanel.toggle,
	},
	{ text = "Abilities", key = Enum.KeyCode.Z, pastel = kit.Colors.PastelLilac, press = AbilitiesPanel.toggle },
	{ text = "Inventory", key = Enum.KeyCode.B, pastel = kit.Colors.PastelPeach, press = InventoryPanel.toggle },
	{ text = "Invite", key = Enum.KeyCode.X, pastel = kit.Colors.PastelBlue, press = invite },
	{ text = "Shop", key = Enum.KeyCode.C, pastel = kit.Colors.PastelBeige, press = ShopPanel.toggle },
	{ text = "Settings", key = Enum.KeyCode.V, pastel = kit.Colors.PastelSage, press = SettingsPanel.toggle },
}

local function button(parent: Instance, order: number, entry: Entry)
	local made = Ui.kitButton(entry.text, entry.pastel, parent)
	made.holder.LayoutOrder = order
	made.holder.Size = UDim2.fromOffset(size.Width, size.Height)
	made.button.TextSize = size.TextSize
	local border = made.button:FindFirstChildOfClass("UIStroke")
	if border and entry.edge then
		border.Color = entry.edge
	end
	made.button.Activated:Connect(entry.press)
	entry.tab = Ui.keyTab(entry.key.Name, made.holder, size.KeyTag, size.KeyTagTextSize)
	entry.flash = made.flash
	entry.holder = made.holder
end

-- Fades the row out while any screen in front of the HUD (an open panel, the end screen) shows something, and back
-- in when none does
local function watchCovers(playerGui: Instance, group: CanvasGroup)
	local covers: { ScreenGui } = {}
	local covered = false
	local tween: Tween? = nil
	local function refresh()
		local now = false
		for _, screen in covers do
			if screen.Enabled then
				for _, child in screen:GetChildren() do
					if child:IsA("GuiObject") and child.Visible then
						now = true
					end
				end
			end
		end
		if now == covered then
			return
		end
		covered = now
		rowCovered = now
		shownChanged()
		if tween then
			tween:Cancel()
		end
		group.Visible = true
		local seconds = if now then kit.Times.PanelIn else kit.Times.PanelOut
		local fade = TweenService:Create(group, TweenInfo.new(seconds), { GroupTransparency = if now then 1 else 0 })
		fade.Completed:Connect(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed and covered then
				group.Visible = false
			end
		end)
		tween = fade
		fade:Play()
	end
	local function watchChild(child: Instance)
		if child:IsA("GuiObject") then
			child:GetPropertyChangedSignal("Visible"):Connect(refresh)
		end
		refresh()
	end
	local function watch(screen: Instance)
		if not screen:IsA("ScreenGui") or screen.DisplayOrder < Theme.Lobby.CoverDisplayOrder then
			return
		end
		table.insert(covers, screen)
		screen.ChildAdded:Connect(watchChild)
		screen.ChildRemoved:Connect(refresh)
		screen:GetPropertyChangedSignal("Enabled"):Connect(refresh)
		for _, child in screen:GetChildren() do
			watchChild(child)
		end
	end
	playerGui.ChildAdded:Connect(watch)
	for _, screen in playerGui:GetChildren() do
		watch(screen)
	end
end

-- How tall the buttons stand above the screen's bottom edge, their margin and key tabs included, before their scale: one
-- row on a PC, and on a phone rows of Theme.Phone.LobbyColumns
function LobbyButtons.height(): number
	local bottom = math.max(Theme.Lobby.BottomMargin, kit.HoverGlow)
	local rows = if PhoneHud.get() then math.ceil(#BUTTONS / Theme.Phone.LobbyColumns) else 1
	return bottom + rows * size.Height + (rows - 1) * size.Gap + size.KeyTag / 2
end

function LobbyButtons.build(playerGui: Instance)
	local screen = Instance.new("ScreenGui")
	screen.Name = "LobbyButtons"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Enabled = false
	-- One group, so the row fades as one; padded so the key tabs and the hover glow fit inside it, and its bottom
	-- padding is the row's margin from the screen's edge
	local side = kit.HoverGlow
	local top = size.KeyTag / 2 + kit.HoverGlow
	local bottom = math.max(Theme.Lobby.BottomMargin, kit.HoverGlow)
	local group = Instance.new("CanvasGroup")
	group.AnchorPoint = Vector2.new(0.5, 1)
	group.Position = UDim2.fromScale(0.5, 1)
	group.Size =
		UDim2.fromOffset(#BUTTONS * size.Width + (#BUTTONS - 1) * size.Gap + 2 * side, size.Height + top + bottom)
	group.BackgroundTransparency = 1
	group.Parent = screen
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, side)
	padding.PaddingRight = padding.PaddingLeft
	padding.PaddingTop = UDim.new(0, top)
	padding.PaddingBottom = UDim.new(0, bottom)
	padding.Parent = group
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, size.Gap)
	layout.Parent = group
	local scale = Instance.new("UIScale")
	scale.Parent = group
	local function fit()
		local phone = PhoneHud.get()
		-- On a phone always the same size, clear of the thumbstick and the jump button
		scale.Scale = if phone then phone.lobby else screen.AbsoluteSize.Y / kit.DesignHeight * UiScale.get()
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	UiScale.onChanged(fit)
	for i, entry in BUTTONS do
		button(group, i, entry)
	end
	-- On a phone narrower buttons in rows, without key tabs (there are no keys)
	PhoneHud.follow(function(phone)
		local columns = if phone then Theme.Phone.LobbyColumns else #BUTTONS
		local width = if phone then phone.lobbyWidth else size.Width
		layout.Wraps = phone ~= nil
		group.Size = UDim2.fromOffset(
			columns * width + (columns - 1) * size.Gap + 2 * side,
			LobbyButtons.height() - size.KeyTag / 2 + top
		)
		for _, entry in BUTTONS do
			if entry.holder and entry.tab then
				entry.holder.Size = UDim2.fromOffset(width, size.Height)
				entry.tab.Visible = phone == nil
			end
		end
		fit()
	end)
	screen.Parent = playerGui
	fit()
	gui = screen
	screen:GetPropertyChangedSignal("Enabled"):Connect(shownChanged)
	watchCovers(playerGui, group)
end

-- Shows the row, and its keys work, only while this player isn't at a table
function LobbyButtons.setAtTable(atTable: boolean)
	if gui then
		gui.Enabled = not atTable
	end
	ContextActionService:UnbindAction(ACTION)
	if not atTable then
		local keys = {}
		for _, entry in BUTTONS do
			table.insert(keys, entry.key)
		end
		ContextActionService:BindAction(ACTION, function(_, state: Enum.UserInputState, input: InputObject)
			if state == Enum.UserInputState.Begin then
				for _, entry in BUTTONS do
					if entry.key == input.KeyCode then
						if entry.flash then
							entry.flash()
						end
						entry.press()
					end
				end
			end
			return Enum.ContextActionResult.Sink
		end, false, table.unpack(keys))
	end
end

-- Whether the row shows right now: not at a table, past the opening, and no panel or end screen over it. `listener`
-- hears every change
function LobbyButtons.isShown(): boolean
	return gui ~= nil and gui.Enabled and not rowCovered
end

function LobbyButtons.onShown(listener: (boolean) -> ())
	table.insert(shownListeners, listener)
end

-- Draws the eye to buttons once (the economy pointer): a mint ring grows out of each and fades
function LobbyButtons.pulse(texts: { string })
	local tip = Theme.ProgressUi.Tip
	for _, entry in BUTTONS do
		local holder = entry.holder
		if holder and table.find(texts, entry.text) then
			local ring = Instance.new("Frame")
			ring.Name = "Pulse"
			ring.AnchorPoint = Vector2.new(0.5, 0.5)
			ring.Position = UDim2.fromScale(0.5, 0.5)
			ring.Size = UDim2.fromScale(1, 1)
			ring.BackgroundTransparency = 1
			ring.ZIndex = 20
			ring.Parent = holder
			local stroke = Instance.new("UIStroke")
			stroke.Color = tip.PulseColor
			stroke.Thickness = tip.PulseThickness
			stroke.Parent = ring
			local info = TweenInfo.new(tip.PulseSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			local grow = 2 * tip.PulseGrow
			TweenService:Create(ring, info, { Size = UDim2.new(1, grow, 1, grow) }):Play()
			local fade = TweenService:Create(stroke, info, { Transparency = 1 })
			fade.Completed:Connect(function()
				ring:Destroy()
			end)
			fade:Play()
		end
	end
end

return LobbyButtons
