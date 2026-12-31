--!strict
-- The HUD around the top-down view, in the style of docs/STYLE.md, built from its parts: TopBar (each side's card),
-- ShotClock (between the cards), Banner (fouls and the winner, under the top bar), LeaveButton (top right while you're at a table), PowerMeter (left),
-- Tray (right, where sunk balls collect), Hints (the control hints, bottom right) and SettingsPanel (the gear
-- bottom-left, with the sound volume), and beside the gear "TEST MODE" while the physics test mode has the table.
-- It also starts TurnArrow, the "Turn" card over each shooter's head in the normal view, and at the bottom center of
-- the screen either your ability squares and bar (ItemSlots, while you're at a table) or the lobby's buttons
-- (LobbyButtons, while you're not), with the Abilities panel the lobby's button opens. The top bar, clock and tray follow one table at a time
-- (ActiveTable); setTable switches them.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Seat = require(ReplicatedStorage.Shared.Seat)
local Theme = require(ReplicatedStorage.Shared.Theme)
local EightBall = require(ReplicatedStorage.Shared.Rules.EightBall)
local AbilitiesPanel = require(script.Parent.AbilitiesPanel)
local AbilityReveal = require(script.Parent.AbilityReveal)
local BoxReveal = require(script.Parent.BoxReveal)
local InventoryPanel = require(script.Parent.InventoryPanel)
local AimIndicator = require(script.Parent.AimIndicator)
local Banner = require(script.Parent.Banner)
local CoinFlip = require(script.Parent.CoinFlip)
local Effects = require(script.Parent.Effects)
local EndScreen = require(script.Parent.EndScreen)
local Hints = require(script.Parent.Hints)
local ItemName = require(script.Parent.ItemName)
local ItemSlots = require(script.Parent.ItemSlots)
local LobbyButtons = require(script.Parent.LobbyButtons)
local LevelCard = require(script.Parent.LevelCard)
local ProfilePanel = require(script.Parent.ProfilePanel)
local EconomyTip = require(script.Parent.EconomyTip)
local PlayPanel = require(script.Parent.PlayPanel)
local LeaveButton = require(script.Parent.LeaveButton)
local NiceShot = require(script.Parent.NiceShot)
local OwnBalls = require(script.Parent.OwnBalls)
local PhoneHud = require(script.Parent.PhoneHud)
local PowerMeter = require(script.Parent.PowerMeter)
local Settings = require(script.Parent.Settings)
local SettingsPanel = require(script.Parent.SettingsPanel)
local ShopPanel = require(script.Parent.ShopPanel)
local FloorArrows = require(script.Parent.FloorArrows)
local HandCues = require(script.Parent.HandCues)
local Shake = require(script.Parent.Shake)
local ShotClock = require(script.Parent.ShotClock)
local TopBar = require(script.Parent.TopBar)
local TurnArrow = require(script.Parent.TurnArrow)
local TableSigns = require(script.Parent.TableSigns)
local Tray = require(script.Parent.Tray)
local Tutorial = require(script.Parent.Tutorial)
local Ui = require(script.Parent.Ui)
local UiScale = require(script.Parent.UiScale)

local Hud = {}

-- Everything the HUD shows only in the top-down view
local guis: { ScreenGui } = {}
local inView = false
-- The "TEST MODE" box, once it's built
local testLabel: TextLabel? = nil
-- The table the top bar, clock and tray follow, the HUD's main screen, and taking down the tray built for that table
local current: Model? = nil
local hudGui: ScreenGui? = nil
local removeTray: (() -> ())? = nil
-- Who was shooting at that table, so your balls pulse only as your turn starts, not on every shot you keep
local lastShooter: Instance? = nil
-- Who sits where at that table, from the last turn message, for the picture on an ability's card
local lastSeats: { Seat.Seat | false }? = nil
-- This player's seat at that table from the last turn message, for their own item bar at the bottom
local mySeat: number? = nil
-- What the last turn message said, for the callouts that mark a change: this player's group, on the 8
local lastGroup: string? = nil
local lastOnEight = false

local words = Theme.BigMoment.Words

-- The screens the UI scale setting reaches (UiScale.apply)
local SCALED = {
	"Hud",
	"PowerMeter",
	"Settings",
	"Leave",
	"Banner",
	"ItemName",
	"EndScreen",
	"Abilities",
	"WatchHint",
	"Stats",
	"Shop",
	"SettingsPage",
	"Inventory",
}

-- The banner's callouts for this player, from each turn message, marking what changed: for players in the game
-- "You're Solids" when their side gets a group, and "Call your pocket" when their turn on the 8 starts (who breaks is
-- the coin flip's)
local function callouts(
	shooter: Instance?,
	seats: { Instance | false }?,
	seat: number?,
	onEight: boolean,
	groups: { [string]: string }?,
	waiting: boolean
)
	-- A game waiting for someone to take a seat is still on
	local gameOn = seats ~= nil and (shooter ~= nil or waiting)
	local group = if seat then (groups or {})[if seat % 2 == 1 then "A" else "B"] else nil
	if group and not lastGroup and gameOn then
		local own = if group == "solids" then words.Solids else words.Stripes
		Banner.callout(own.Title, own.Reason, Theme.Ui.CalloutSeconds)
	end
	local myEight = onEight and shooter == Players.LocalPlayer
	if myEight and not lastOnEight then
		Banner.callout(words.CallPocket.Title, words.CallPocket.Reason, Theme.Ui.CalloutSeconds)
	end
	lastGroup, lastOnEight = group, myEight
end

-- The ball parts that are yours on this table: your group's, or the 8 once your group is cleared. None on an open
-- table, where nothing is yours yet. Only the ones still on the table.
local function yourBalls(tableModel: Model, group: string?, onEight: boolean): { BasePart }
	local folder = tableModel:FindFirstChild("Balls")
	local parts: { BasePart } = {}
	for id = 1, 15 do
		local yours = EightBall.isYours(group, onEight, id)
		local part = if yours and folder then folder:FindFirstChild(`Ball{id}`) else nil
		if part and part:IsA("BasePart") and part.Transparency ~= 1 then
			table.insert(parts, part)
		end
	end
	return parts
end

-- From each turn message at your table: green rings under your side's balls (your group's, then the 8 once it's
-- cleared) while the game is on, and on your own turn the aim line's wrong-ball warning. Both use EightBall's rules,
-- the same the server fouls with. Watchers, an ended game and an open table get no rings; only the shooter warns.
local function ownership(
	tableModel: Model,
	shooter: Player?,
	seat: number?,
	onEight: boolean,
	groups: { [string]: string }?,
	down: { number }?,
	waiting: boolean
)
	local side = if seat then (if seat % 2 == 1 then "A" else "B") else nil
	local group = if side and groups then groups[side] else nil
	local playing = side ~= nil and (shooter ~= nil or waiting)
	-- On the 8: the turn message says so for the shooter; for the rest of your side, once your group is all down
	local sunk: { [number]: boolean } = {}
	for _, id in (down or {}) :: { number } do
		sunk[id] = true
	end
	local cleared = group ~= nil
	for id = 1, 15 do
		if cleared and EightBall.groupOf(id) == group and not sunk[id] then
			cleared = false
		end
	end
	local mineOnEight = if shooter == Players.LocalPlayer then onEight else cleared
	if playing then
		local ids: { [number]: boolean } = {}
		for id = 1, 15 do
			if not sunk[id] and EightBall.isYours(group, mineOnEight, id) then
				ids[id] = true
			end
		end
		OwnBalls.show(tableModel, ids)
	else
		OwnBalls.clear()
	end
	AimIndicator.setFirstBallRule(if playing and shooter == Players.LocalPlayer
		then function(id: number): boolean
			local isBreak = tableModel:GetAttribute("BreakNext") == true
			return EightBall.legalFirstBall(group, mineOnEight, isBreak, id)
		end
		else nil)
end

-- Shows the HUD while you're in the top-down view. In the normal view it would sit where phones put the thumbstick.
function Hud.showTable(visible: boolean)
	inView = visible
	for _, gui in guis do
		gui.Enabled = visible
	end
	-- Prompts float over the table, so in the top-down view "1/2 joined" would sit on the felt
	ProximityPromptService.Enabled = not visible
	TurnArrow.setHidden(visible)
	TableSigns.setHidden(visible)
	FloorArrows.setHidden(visible)
	HandCues.setHidden(visible)
end

-- Shows the pull on the power meter, 0 to 1, or hides the meter with nil while you can't shoot
function Hud.setPower(share: number?)
	PowerMeter.set(share)
	if share and share > 0 then
		ItemName.clear()
	end
end

-- Marks your ability squares: `picking` is the slot waiting for a target, `usable` false dims them, and `refusal` says
-- why a slot's target was refused. What they hold comes from ItemsChanged.
function Hud.setSlots(picking: number?, usable: boolean, refusal: { slot: number, text: string }?)
	ItemSlots.setState(picking, usable, refusal)
end

-- Shows the F reminder, "Watch from above [F]", in the normal view, or hides it
function Hud.setWatchHint(on: boolean)
	Hints.showWatch(on)
end

-- What clicking an ability's row does, given its slot: the same as its key. Nil clears it.
function Hud.onSlotPress(action: ((slot: number) -> ())?)
	ItemSlots.onPress(action)
end

-- Shows control hints down the bottom right, or hides them with nil
function Hud.setHints(rows: { { string } }?)
	Hints.set(rows)
end

-- Shows "TEST MODE" while no game is on the table and the physics test mode has it, so it can't pass for a game
function Hud.setTestMode(shown: boolean)
	if testLabel then
		testLabel.Visible = shown
	end
end

-- A small dark box bottom-left, beside the gear and the test panel's Test button
local function testModeLabel(gui: ScreenGui)
	local box = Ui.label("TEST MODE", gui)
	box.AnchorPoint = Vector2.new(0, 1)
	box.Position = UDim2.new(
		0,
		Theme.Ui.ButtonHeight + Theme.Ui.TestButtonWidth + 3 * Theme.Ui.Padding,
		1,
		-Theme.Ui.Padding - (Theme.Ui.ButtonHeight - Theme.Ui.HintHeight) / 2
	)
	box.Size = UDim2.fromOffset(0, Theme.Ui.HintHeight)
	box.AutomaticSize = Enum.AutomaticSize.X
	box.BackgroundTransparency = 0
	box.BackgroundColor3 = Theme.Colors.Dark
	box.TextColor3 = Theme.Colors.DarkText
	box.Visible = false
	Ui.roundCorners(box)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, Theme.Ui.Padding)
	padding.PaddingRight = padding.PaddingLeft
	padding.Parent = box
	testLabel = box
end

-- Follows another table: its top bar and clock come with its next turn message, and its tray at once
function Hud.setTable(tableModel: Model)
	current = tableModel
	lastShooter = nil
	lastSeats = nil
	mySeat = nil
	lastGroup, lastOnEight = nil, false
	OwnBalls.clear()
	AimIndicator.setFirstBallRule(nil)
	ItemSlots.showItems(nil, nil, nil)
	TopBar.show(nil, nil, nil, nil)
	TopBar.showItems(nil, nil)
	ShotClock.show(nil)
	if removeTray then
		removeTray()
		removeTray = nil
	end
	local gui = hudGui :: ScreenGui
	task.spawn(function()
		local remove = Tray.build(gui, tableModel)
		-- Another switch while this one waited for the balls
		if current == tableModel then
			removeTray = remove
		else
			remove()
		end
	end)
end

function Hud.start(tableModel: Model)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- The saved settings first, so every part starts with them
	Settings.start(playerGui)
	-- Then whether this is a phone, so every part is built knowing it
	PhoneHud.start()
	current = tableModel

	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true -- the top-down view's reserves are measured from the screen's top
	gui.Enabled = false
	TopBar.build(gui)
	TopBar.show(nil, nil, nil, nil)
	ShotClock.build(gui)
	CoinFlip.build(playerGui)
	Hints.build(gui)
	testModeLabel(gui)
	gui.Parent = playerGui
	table.insert(guis, gui)
	hudGui = gui

	local settingsGui = Instance.new("ScreenGui")
	settingsGui.Name = "Settings"
	settingsGui.ResetOnSpawn = false
	settingsGui.Enabled = false
	settingsGui.DisplayOrder = 3 -- the open panel covers the test panel's button beside the gear
	SettingsPanel.build(settingsGui, playerGui)
	settingsGui.Parent = playerGui
	table.insert(guis, settingsGui)

	PowerMeter.build(playerGui)
	Hints.buildWatch(playerGui)
	AbilitiesPanel.build(playerGui)
	ItemSlots.build(playerGui)
	ShopPanel.build(playerGui)
	AbilityReveal.build(playerGui)
	InventoryPanel.build(playerGui)
	ProfilePanel.build(playerGui)
	BoxReveal.build(playerGui)
	PlayPanel.build(playerGui)
	LobbyButtons.build(playerGui)
	LevelCard.build(playerGui)
	EconomyTip.build(playerGui)
	-- At a table your ability squares show; in the lobby, its buttons in the same spot
	LeaveButton.build(playerGui, function(atTable: boolean)
		AbilitiesPanel.setAtTable(atTable)
		ProfilePanel.setAtTable(atTable)
		EndScreen.setAtTable(atTable)
		if atTable then
			InventoryPanel.close()
		end
		PlayPanel.setAtTable(atTable)
		AbilityReveal.setAtTable(atTable)
		ItemSlots.setAtTable(atTable)
		LobbyButtons.setAtTable(atTable)
		FloorArrows.setAtTable(atTable)
	end)
	TurnArrow.start()
	TableSigns.start()
	FloorArrows.start()
	HandCues.start()
	NiceShot.start()
	EndScreen.start(playerGui)
	Banner.start(playerGui, function(model: Model): boolean
		return inView and model == current
	end)
	Shake.start()
	ItemName.build(playerGui)
	-- The first-join tutorial's tip card and Skip, after the banner its notes go on
	Tutorial.start(playerGui)
	-- The UI scale setting reaches every HUD screen; the ability squares and lobby row scale themselves
	for _, name in SCALED do
		local screen = playerGui:FindFirstChild(name)
		if screen and screen:IsA("ScreenGui") then
			UiScale.apply(screen)
		end
	end
	-- An item used at your table: its name on a card under the top bar, for its players and anyone watching
	Remotes.ItemUsed.OnClientEvent:Connect(function(model: Model?, seat: number, item: string)
		if model and (model == current or Banner.atTable(model)) then
			local user: Seat.Seat? = nil
			if model == current and lastSeats and lastSeats[seat] then
				user = lastSeats[seat] :: Seat.Seat
			end
			ItemName.show(item, user)
		end
		-- Power Shot lasts the shooter's turn: a small flame on their card shows it's still on
		if model and model == current and item == "powerShot" then
			TopBar.setPowerShot(seat)
		end
	end)

	-- A player who has joined sees "Waiting for players" on that table's prompt, since there's no leaving until the
	-- game ends. Only on this screen, and the server's own words come back each time it changes them, so check again
	-- then.
	local player = Players.LocalPlayer
	for _, model in workspace:WaitForChild("Tables"):GetChildren() do
		task.spawn(function()
			local felt = model:WaitForChild("Felt")
			local prompt = felt:WaitForChild("JoinPrompt"):WaitForChild("ProximityPrompt") :: ProximityPrompt
			local function relabel()
				local mine = player:GetAttribute("JoinedTable") == model.Name
				if mine and prompt.ActionText == "Join table" then
					prompt.ActionText = "Waiting for players"
				elseif not mine and prompt.ActionText == "Waiting for players" then
					prompt.ActionText = "Join table"
				end
			end
			prompt:GetPropertyChangedSignal("ActionText"):Connect(relabel)
			player:GetAttributeChangedSignal("JoinedTable"):Connect(relabel)
			relabel()
		end)
	end
	-- The coin flip before a game's break, for its players and anyone at the table: who's Red, who's Blue, and which side
	-- breaks. The first turn follows; any turn message for its table, or the game ending, ends it.
	local coinTable: Model? = nil
	Remotes.CoinFlip.OnClientEvent:Connect(
		function(model: Model?, winner: string, seats: { Instance }, startsAt: number, seconds: number)
			if not model then
				return
			end
			local seat = table.find(seats, player)
			if not (seat or Banner.atTable(model)) then
				return
			end
			-- Each side's names and, for their headshots, UserIds (0 for Coach, who has none)
			local red, blue, redIds, blueIds = {}, {}, {}, {}
			for i, occupant in seats do
				table.insert(if i % 2 == 1 then red else blue, Seat.name(occupant :: any))
				table.insert(
					if i % 2 == 1 then redIds else blueIds,
					if occupant:IsA("Player") then occupant.UserId else 0
				)
			end
			coinTable = model
			CoinFlip.play({
				winner = winner,
				red = red,
				blue = blue,
				redIds = redIds,
				blueIds = blueIds,
				mine = if seat then (if seat % 2 == 1 then "A" else "B") else nil,
				startsAt = startsAt,
				seconds = seconds,
				reduced = Settings.get().shotCamera == "reduced",
			})
			-- The game is on for its players from here: Leave asks first
			if seat then
				LeaveButton.update(true, #seats > 2)
			end
		end
	)
	Remotes.TurnStarted.OnClientEvent:Connect(
		function(
			model: Model?,
			shooter: Player?,
			_: boolean?,
			seats: { Player | false }?,
			onEight: boolean?,
			groups: { [string]: string }?,
			down: { number }?,
			clockEndsAt: number?,
			waitingUntil: number?
		)
			if model and model == coinTable then
				coinTable = nil
				CoinFlip.stop()
			end
			if model ~= current then
				return
			end
			TopBar.show(shooter, seats, groups, down)
			lastSeats = seats :: any
			local seat = seats and table.find(seats, player)
			-- Whose turn it is, under the clock. While a seat waits for someone to take it, the clock counts down that wait.
			local shooterSeat = if seats and shooter then table.find(seats, shooter) else nil
			local whose = if waitingUntil
				then "Waiting for a player"
				elseif not shooter then nil
				elseif shooter == player then "Your turn"
				elseif seat and shooterSeat and seat % 2 == shooterSeat % 2 then "Teammate's turn"
				elseif seat then "Opponent's turn"
				else `{Seat.name(shooter)}'s turn`
			ShotClock.show(if shooter then clockEndsAt else waitingUntil, whose)
			callouts(shooter, seats :: any, seat, onEight == true, groups, waitingUntil ~= nil)
			-- Your turn starting: your balls pulse once, so you can see which they are
			mySeat = seat
			if shooter == player and lastShooter ~= player and seat then
				local side = if seat % 2 == 1 then "A" else "B"
				Effects.pulse(yourBalls(model :: Model, (groups or {})[side], onEight == true))
			end
			lastShooter = shooter
			ownership(model :: Model, shooter, seat, onEight == true, groups, down, waitingUntil ~= nil)
			-- In a game still being played, and in 2v2 with a teammate still in: seats alternate sides, and a teammate
			-- who left shows as this player
			local teammate = false
			for i, other in (seats or {}) :: { Player | false } do
				teammate = teammate or (seat ~= nil and other and other ~= player and i % 2 == seat % 2)
			end
			LeaveButton.update(seat ~= nil and (shooter ~= nil or waitingUntil ~= nil), teammate)
		end
	)

	Remotes.ItemsChanged.OnClientEvent:Connect(function(model: Model?, bars: { Items.Bar }?, pops: { Items.Pop }?)
		if model == current then
			TopBar.showItems(bars, pops)
			-- Your own squares and bar are at the bottom of the screen, with your pops
			local mine = if bars and mySeat then bars[mySeat] else nil
			local earned = {}
			for _, popped in (pops or {}) :: { Items.Pop } do
				if popped.seat == mySeat then
					table.insert(earned, popped.points)
				end
			end
			ItemSlots.showItems(if mine then mine.slots else nil, if mine then mine.points else nil, earned)
		end
	end)

	-- The clock stops when the shot goes, and its box stays with the seconds hidden while the balls roll
	Remotes.ShotStarted.OnClientEvent:Connect(function(model: Model?)
		if model == current then
			ShotClock.rolling()
		end
	end)

	Hud.setTable(tableModel)
end

return Hud
