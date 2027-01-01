--!strict
-- The touch side of a shot (docs/MOBILE.md): it follows the fingers on the table, works out what they do with
-- Shared/TouchGesture and hands that to ShotController, which aims, pulls, shoots and places exactly as it does for
-- the mouse. It has the Lock button too, which gives way to Cancel (and Turn, for a Barrier) while an ability waits for
-- its target: the finger shows what it would pick, and lifting it picks. And it has the View button, which does what F
-- does. TouchLayout places them all, clear of a notch. Nothing here asks the server for anything, and nothing here runs
-- unless Client/Device says touch.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PhysicsTestAccess = require(ReplicatedStorage.Shared.PhysicsTestAccess)
local TableSpace = require(ReplicatedStorage.Shared.TableSpace)
local Theme = require(ReplicatedStorage.Shared.Theme)
local TouchGesture = require(ReplicatedStorage.Shared.TouchGesture)
local Device = require(script.Parent.Device)
local PhoneHud = require(script.Parent.PhoneHud)
local TouchLayout = require(script.Parent.TouchLayout)
local Ui = require(script.Parent.Ui)
local UiScale = require(script.Parent.UiScale)

-- What ShotController lends it
export type Host = {
	felt: BasePart,
	-- The screen the Lock button goes on, which shows only while you can shoot
	gui: ScreenGui,
	-- From the cue ball's center back to the cue's butt, at rest
	cueBack: number,
	-- Where a finger is on the table, in table space
	point: (input: InputObject) -> (number, number),
	-- What's going on now, for a finger going down
	context: () -> TouchGesture.Context,
	-- Whether this finger's pull or aim drag is still on: the Lock button, the menu or the turn ending drops it
	holds: (input: InputObject) -> boolean,
	act: (input: InputObject, action: TouchGesture.Action) -> (),
	lock: () -> (),
	-- Switches between the top-down view and the normal one, like F
	view: () -> (),
	-- Backs out of choosing an ability's target, and turns a Barrier a step
	back: () -> (),
	turn: () -> (),
}

export type Controls = {
	began: (input: InputObject, gameProcessed: boolean) -> (),
	moved: (input: InputObject) -> (),
	ended: (input: InputObject) -> (),
	-- Drops the touch under way, with nothing fired
	cancel: () -> (),
	-- The Lock button says what a tap on it does next
	setLocked: (locked: boolean) -> (),
	-- Whether the top-down view is on, where the View button joins the others beside the meter
	setView: (on: boolean) -> (),
	-- Each frame: whether an ability has the table, and whether it can be backed out of and turned now
	setTargeting: (targeting: boolean, cancels: boolean, turns: boolean) -> (),
	-- Where the finger choosing a target is, or was when it lifted; nil before the first
	target: () -> (number?, number?),
	-- `least` studs, or how far a fingertip reaches on the table if that's more
	reach: (least: number) -> number,
	destroy: () -> (),
}

local TouchControls = {}

-- Each table's controls place their buttons again when the UI scale changes
local placers: { [() -> ()]: boolean } = {}
UiScale.onChanged(function()
	for place in placers do
		place()
	end
end)

local function toArea(rect: Rect): TouchLayout.Area
	return { left = rect.Min.X, top = rect.Min.Y, right = rect.Max.X, bottom = rect.Max.Y }
end

function TouchControls.new(host: Host): Controls
	local radius = Config.Table.BallRadius
	local cancelRadius = Config.Shot.CancelRadius * radius
	local gesture = TouchGesture.new({
		grab = Config.Aim.GrabRadius * radius,
		cueBack = host.cueBack,
		placeGrab = Config.Aim.PlaceGrabRadius * radius,
		deadZone = Config.Aim.DragDeadZone * radius,
		tapSlop = 0, -- in pixels, so worked out for each touch, like the others' fingertip reach
		cancel = cancelRadius,
		full = Config.Shot.FullPullDistance,
	})

	-- View is on its own screen, since the others' shows only while you can shoot
	local viewGui = Instance.new("ScreenGui")
	viewGui.Name = "TouchView"
	viewGui.ResetOnSpawn = false
	viewGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- The kit's quiet dark button, since gold is only for whose turn it is and the called pocket
	local function button(text: string, parent: ScreenGui, action: () -> ()): Ui.KitButton
		local item = Ui.kitButton(text, nil, parent)
		item.holder.Name = text
		item.button.Activated:Connect(action)
		return item
	end
	local viewButton = button("View", viewGui, host.view)
	local lockButton = button("Lock", host.gui, host.lock)
	local cancelButton = button("Cancel", host.gui, host.back)
	local turnButton = button("Turn", host.gui, host.turn)
	local lockBorder = lockButton.button:FindFirstChildOfClass("UIStroke") :: UIStroke
	local shownLocked = false
	local targeting, cancels, turns, viewOn = false, false, false, false
	-- Whether Turn takes View's place (the smallest phones), from the last layout
	local turnOverView = false
	local function showButtons()
		local shown = TouchLayout.shown(Device.isTouch(), targeting, cancels, turns, turnOverView)
		viewButton.holder.Visible = shown.view
		lockButton.holder.Visible = shown.lock
		cancelButton.holder.Visible = shown.cancel
		turnButton.holder.Visible = shown.turn
	end
	local function place()
		-- Both screens cover the same part of the real one; GetInsetArea counts from below Roblox's top bar
		local screen = GuiService:GetInsetArea(Enum.ScreenInsets.None)
		local covers = GuiService:GetInsetArea(viewGui.ScreenInsets)
		local ui = Theme.Ui
		local scale = UiScale.get()
		local phone = PhoneHud.get()
		local layout = TouchLayout.compute(
			toArea(Rect.new(covers.Min - screen.Min, covers.Max - screen.Min)),
			toArea(Device.safeArea()),
			{
				meter = ui.MeterReserve,
				width = ui.LockButtonWidth,
				height = ui.ButtonHeight,
				gap = ui.Padding,
				least = Config.Touch.MinTarget,
			},
			scale,
			if phone
				then {
					top = phone.touchTop,
					width = phone.touchWidth,
					gap = phone.touchGap,
					column = phone.sideColumn,
				}
				else nil
		)
		for item, spot in
			{
				[viewButton] = if viewOn then layout.view else layout.viewNormal,
				[lockButton] = layout.lock,
				[cancelButton] = layout.lock,
				[turnButton] = layout.turn,
			}
		do
			item.holder.Position = UDim2.fromOffset(spot.x, spot.y)
			item.holder.Size = UDim2.fromOffset(layout.width, layout.height)
			item.button.TextSize = Theme.TextSize * scale
		end
		if layout.turnOverView ~= turnOverView then
			turnOverView = layout.turnOverView
			showButtons()
		end
	end
	placers[place] = true
	local stopFollowing = PhoneHud.follow(function()
		place()
	end)
	showButtons()
	place()
	local watching = {
		Device.changed:Connect(function()
			showButtons()
			place()
		end),
		viewGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place),
	}

	local targetX: number?, targetY: number? = nil, nil

	local function act(input: InputObject, actions: { TouchGesture.Action })
		for _, action in actions do
			if action.kind == "hover" then
				targetX, targetY = action.x, action.y
			end
			host.act(input, action)
		end
	end

	-- Forgets a touch that can't go on: ShotController dropped its pull or aim, or what it was doing is over
	local function dropStale()
		local finger = gesture.finger :: InputObject?
		if not finger then
			return
		elseif (gesture.mode == "pull" or gesture.mode == "aim") and not host.holds(finger) then
			act(finger, TouchGesture.cancel(gesture))
		else
			act(finger, TouchGesture.keep(gesture, host.context()))
		end
	end

	-- How far some pixels on the screen reach along the table's middle, in studs
	local function studs(pixels: number): number
		local camera = workspace.CurrentCamera
		local middle = camera:WorldToViewportPoint(TableSpace.toWorld(host.felt, 0, 0, 0).Position)
		local along = camera:WorldToViewportPoint(TableSpace.toWorld(host.felt, 1, 0, 0).Position)
		local perStud = Vector2.new(along.X - middle.X, along.Y - middle.Y).Magnitude
		return if perStud > 0 then pixels / perStud else 0
	end
	local function reach(least: number): number
		return math.max(least, studs(Config.Touch.FingerReach))
	end

	-- The cards springing open (or fading shut) now: Active CanvasGroups straight under a screen, which in play are only
	-- Panel.shell's (a panel or the end screen; tests/touchcards.spec keeps that list), and only while they fade, so a
	-- card at rest, and every HUD piece, never blocks the table. In a touch's own coordinates, under Roblox's top bar.
	-- Read once per touch, never per frame.
	local function cardsOnScreen(): { TouchLayout.Box }
		local found: { TouchLayout.Box } = {}
		local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if not playerGui then
			return found
		end
		local inset = GuiService:GetGuiInset().Y
		for _, screen in playerGui:GetChildren() do
			if screen:IsA("ScreenGui") and screen.Enabled then
				local shift = if screen.IgnoreGuiInset then inset else 0
				for _, child in screen:GetChildren() do
					if
						child:IsA("CanvasGroup")
						and child.Active
						and child.Visible
						and TouchLayout.springing(child.GroupTransparency)
					then
						local at, size = child.AbsolutePosition, child.AbsoluteSize
						table.insert(found, { x = at.X, y = at.Y - shift, width = size.X, height = size.Y })
					end
				end
			end
		end
		return found
	end

	local controls: Controls
	controls = {
		began = function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or not Device.isTouch() then
				return
			end
			-- A press on a card still springing open (drawn smaller than it will be, so Roblox doesn't count the touch as
			-- on it) is the card's, never an aim or a pull: a hold or drag from it never reaches the table
			if TouchLayout.covered(input.Position.X, input.Position.Y, cardsOnScreen(), 1 / Theme.Motion.OpenFrom) then
				return
			end
			dropStale()
			-- A touch whose lift never arrived mustn't lock out this one
			local before = gesture.finger :: InputObject?
			if
				before
				and (
					before.UserInputState == Enum.UserInputState.End
					or before.UserInputState == Enum.UserInputState.Cancel
				)
			then
				controls.cancel()
			end
			-- The full pull comes from the test panel's slider when there is one, read fresh for each touch
			local settings = gesture.settings
			settings.full = PhysicsTestAccess.shot().FullPullDistance
			settings.tapSlop = studs(Config.Touch.TapSlop)
			-- Never smaller than a tap's wobble, or a tap on the cue ball could shoot
			settings.cancel = math.max(cancelRadius, studs(Config.Touch.CancelReach), settings.tapSlop)
			settings.grab = reach(Config.Aim.GrabRadius * radius)
			settings.placeGrab = reach(Config.Aim.PlaceGrabRadius * radius)
			-- The aim line ahead, where a first move straight back pulls (Shared/TouchGesture)
			settings.line = studs(Config.Touch.LineReach)
			settings.lineTurn = math.rad(Config.Touch.LineAngle)
			local x, y = host.point(input)
			act(input, TouchGesture.down(gesture, input, x, y, host.context()))
		end,
		moved = function(input: InputObject)
			if input ~= gesture.finger then
				return
			end
			dropStale()
			local x, y = host.point(input)
			act(input, TouchGesture.move(gesture, input, x, y))
		end,
		ended = function(input: InputObject)
			if input ~= gesture.finger then
				return
			end
			dropStale()
			local x, y = host.point(input)
			local cancelled = input.UserInputState == Enum.UserInputState.Cancel
			act(input, TouchGesture.up(gesture, input, x, y, cancelled))
		end,
		cancel = function()
			local finger = gesture.finger :: InputObject?
			if finger then
				act(finger, TouchGesture.cancel(gesture))
			end
		end,
		setLocked = function(locked: boolean)
			if locked == shownLocked then
				return
			end
			shownLocked = locked
			lockButton.button.Text = if locked then "Unlock" else "Lock"
			-- Mint while the aim is held, so it shows at a glance
			lockBorder.Color = if locked then Theme.Kit.Colors.Mint else Theme.Kit.Colors.Cream
		end,
		setView = function(on: boolean)
			viewOn = on
			place()
		end,
		setTargeting = function(newTargeting: boolean, newCancels: boolean, newTurns: boolean)
			if newTargeting ~= targeting or newCancels ~= cancels or newTurns ~= turns then
				targeting, cancels, turns = newTargeting, newCancels, newTurns
				showButtons()
			end
			if not targeting then
				targetX, targetY = nil, nil
			end
			dropStale()
		end,
		target = function(): (number?, number?)
			return targetX, targetY
		end,
		reach = reach,
		destroy = function()
			placers[place] = nil
			stopFollowing()
			for _, connection in watching do
				connection:Disconnect()
			end
			viewGui:Destroy()
			for _, item in { lockButton, cancelButton, turnButton } do
				item.holder:Destroy()
			end
		end,
	}
	-- On to a mouse (one plugged in mid-drag): the lift won't be listened to, and a kept drag would hold the aim
	table.insert(
		watching,
		Device.changed:Connect(function()
			if not Device.isTouch() then
				controls.cancel()
			end
		end)
	)
	return controls
end

return TouchControls
