--!strict
-- The top-down view's reserves round the table (moved here from TopDownView in M30), and where the cards under the top
-- bar go so that none covers the table at rest: Banner's line and big moments and ItemName's ability card. The choice
-- is MomentMaths'; this reads the screen, the UI scale and the HUD's sizes for it. TopDownView keeps `extraTop` clear
-- over its top reserve, so the table and the cards agree.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Device = require(script.Parent.Device)
local Hints = require(script.Parent.Hints)
local ItemSlots = require(script.Parent.ItemSlots)
local MomentMaths = require(script.Parent.MomentMaths)
local PhoneHud = require(script.Parent.PhoneHud)
local TopBar = require(script.Parent.TopBar)
local UiScale = require(script.Parent.UiScale)

local MomentSlot = {}

-- Screen space, in pixels, the view keeps clear around the table for the HUD: the meter (and on phones the Lock
-- button) on the left, the sunk-ball tray on the right, the top bar's cards and their item strips above, and the
-- gear and the control hints below
-- Read fresh each time, in screen pixels: the phone layout changes the top bar and the hints, Device.isTouch() can
-- change with the input in use, and a notch's safe-area insets come on top at the sides
function MomentSlot.reserves(viewport: Vector2): (number, number, number, number)
	local s = UiScale.get()
	local safe = Device.safeArea()
	local insetLeft = math.max(safe.Min.X, 0)
	local insetRight = if safe.Max.X > 0 then math.max(viewport.X - safe.Max.X, 0) else 0
	local phone = PhoneHud.get()
	if phone then
		-- A phone keeps one column each side, the meter and spin on the left, the squares and touch buttons on the
		-- right; sideColumn already has the UI scale in it
		return phone.sideColumn + insetLeft,
			phone.sideColumn + insetRight,
			(TopBar.height() + Theme.Ui.Padding) * s,
			math.max(Hints.bottomBand() * s, ItemSlots.reserve(viewport.Y))
	end
	local left = Theme.Ui.MeterReserve + (if Device.isTouch() then Theme.Ui.LockButtonWidth + Theme.Ui.Padding else 0)
	-- A tablet's home bar at the bottom (0 on a PC)
	local insetBottom = if safe.Max.Y > 0 then math.max(viewport.Y - safe.Max.Y, 0) else 0
	return left * s + insetLeft,
		Theme.Ui.TrayReserve * s + insetRight,
		(TopBar.height() + Theme.Ui.Padding) * s,
		math.max(Hints.bottomBand() * s, ItemSlots.reserve(viewport.Y)) + insetBottom
end

-- The last answer and the numbers it came from: the top-down view asks every frame it moves
local last: { key: string, slots: MomentMaths.Slots }? = nil

-- Where the cards go on this screen now
function MomentSlot.get(): MomentMaths.Slots
	local camera = workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
	local left, right, top, bottom = MomentSlot.reserves(viewport)
	local s = UiScale.get()
	local phone = PhoneHud.get()
	local drawn = s * (if phone then phone.moments else 1)
	local look, card, ui = Theme.BigMoment, Theme.AbilityCard, Theme.Ui
	-- The biggest card the banner's slot shows: a callout or a foul, or a result for anyone watching, with its tag's half;
	-- the one-line banner fits the slot's room on its own
	local bannerWide = math.max(look.CalloutWidth, look.Width)
	local bannerHigh = math.max(look.CalloutHeight, look.Height) + look.TagHeight / 2
	-- Right of the bar: clear of Leave, and on a PC of Roblox's player list; left of it: clear of Roblox's own buttons
	local safe = Device.safeArea()
	local insetRight = if safe.Max.X > 0 then math.max(viewport.X - safe.Max.X, 0) else 0
	local rightClear = if phone
		then phone.sideColumn + insetRight
		else math.max(
			ui.Padding + ui.LeaveButtonWidth * s + ui.LeaveClear,
			if StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList)
				then Theme.ProgressUi.Level.PlayerListClearance
				else 0
		)
	local input: MomentMaths.Input = {
		width = viewport.X,
		height = viewport.Y,
		left = left,
		right = right,
		top = top,
		bottom = bottom,
		tanHalf = math.tan(math.rad(Config.Camera.TopDownFieldOfView / 2)),
		fitLength = Config.Table.Length / 2 + Config.Camera.TopDownMargin,
		fitWidth = Config.Table.Width / 2 + Config.Camera.TopDownMargin,
		clearLength = Config.Table.Length / 2 + look.SlotRail,
		clearWidth = Config.Table.Width / 2 + look.SlotRail,
		railHeight = look.SlotRailTop,
		barTop = if phone then Theme.Phone.EdgePad else ui.Padding,
		barHalf = TopBar.halfWidth(viewport.X),
		under = TopBar.height() * s + ui.Padding,
		besideLeft = math.max(Theme.Phone.RobloxButtons, math.max(safe.Min.X, 0)),
		besideRight = viewport.X - rightClear,
		banner = { w = bannerWide * drawn, h = bannerHigh * drawn },
		ability = { w = card.Width * drawn, h = card.Height * drawn },
		bannerMin = look.SlotMinText / (look.ReasonSize * drawn),
		abilityMin = look.SlotMinText / (card.LineSize * drawn),
		gap = look.SlotGap,
		freeShare = look.SlotFreeShare,
		reserveShare = look.SlotReserveShare,
	}
	local key = table.concat({
		input.width,
		input.height,
		left,
		right,
		top,
		bottom,
		input.barHalf,
		input.under,
		input.barTop,
		input.besideLeft,
		input.besideRight,
		drawn,
	}, ",")
	if last and last.key == key then
		return last.slots
	end
	local slots = MomentMaths.compute(input)
	last = { key = key, slots = slots }
	return slots
end

-- Calls `listener` whenever the slots may have moved: the screen's size, the UI scale or the phone layout changing
local listeners: { () -> () } = {}
local watching = false
local function changed()
	for _, listener in listeners do
		task.spawn(listener)
	end
end
function MomentSlot.onChanged(listener: () -> ())
	table.insert(listeners, listener)
	if watching then
		task.spawn(listener)
		return
	end
	watching = true
	-- For the HUD's lifetime, like UiScale's and PhoneHud's own listeners
	local sizeConnection: RBXScriptConnection? = nil
	local function follow()
		if sizeConnection then
			sizeConnection:Disconnect()
		end
		local camera = workspace.CurrentCamera
		sizeConnection = if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(changed) else nil
		changed()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(follow)
	follow()
	UiScale.onChanged(changed)
	PhoneHud.follow(changed)
	Device.changed:Connect(changed) -- touch or the mouse: the reserves change
	-- The player list coming or going, and the top bar's own insets, move the room beside the bar
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(changed)
end

return MomentSlot
