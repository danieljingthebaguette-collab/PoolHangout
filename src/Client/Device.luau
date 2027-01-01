--!strict
-- What this player is playing on: by touch or not, on a phone or not, and the part of the screen clear of a notch or
-- rounded corners. Everything that differs by device reads it here, and `changed` fires when any of it changes, like
-- when a mouse is plugged in, the window is resized or the phone is turned round.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local TouchDevice = require(script.Parent.TouchDevice)

local Device = {}

local changedEvent = Instance.new("BindableEvent")
Device.changed = changedEvent.Event :: RBXScriptSignal

-- STUDIO ONLY, A LAYOUT AND SCREENSHOT AID: Workspace's "TestInput" attribute ("Touch" or "Desktop") holds the touch
-- HUD (or the desktop one) while Studio's Device Simulator is driven by mouse and keyboard, since every such input puts
-- PreferredInput back to KeyboardAndMouse. Outside Studio it's never read, so a live server can't change detection.
-- It only changes which layout draws: a mouse click is still a mouse click, never a touch, so touch gestures (aim,
-- pull, ball in hand, targets, the spin dot) still need a real finger (docs/MOBILE.md "Real-touch session").
local STUDIO = RunService:IsStudio()
local TEST_INPUT = "TestInput"
local function testInput(): boolean?
	if not STUDIO then
		return nil
	end
	return TouchDevice.testInput(workspace:GetAttribute(TEST_INPUT))
end

function Device.isTouch(): boolean
	local forced = testInput()
	if forced ~= nil then
		return forced
	end
	return TouchDevice.isTouch(
		UserInputService.PreferredInput.Name,
		UserInputService.TouchEnabled,
		UserInputService.MouseEnabled
	)
end

local function viewport(): Vector2
	local camera = workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.zero
end

function Device.isPhone(): boolean
	local size = viewport()
	return TouchDevice.isPhone(Device.isTouch(), size.X, size.Y, Config.Touch.PhoneShortSide)
end

local function readSafeArea(): Rect
	-- GetInsetArea counts from below the top bar, so take the whole screen's corner off
	local screen = GuiService:GetInsetArea(Enum.ScreenInsets.None)
	local safe = GuiService:GetInsetArea(Enum.ScreenInsets.DeviceSafeInsets)
	return Rect.new(safe.Min - screen.Min, safe.Max - screen.Min)
end

-- Kept from the last check, since the top-down view asks every frame
local safeArea = readSafeArea()

-- In pixels from the screen's real top left, like a ScreenGui with IgnoreGuiInset: the whole screen on a PC. It
-- doesn't leave out Roblox's top bar.
function Device.safeArea(): Rect
	return safeArea
end

local last = ""
local function look()
	local safe = readSafeArea()
	safeArea = safe
	local now = `{Device.isTouch()} {Device.isPhone()} {safe}`
	if now ~= last then
		last = now
		changedEvent:Fire()
	end
end

-- Now, and once more a frame later, in case Roblox moves the insets just after the change it reported
local again = false
local function check()
	look()
	if not again then
		again = true
		RunService.Heartbeat:Once(function()
			again = false
			look()
		end)
	end
end

-- The game has one of these for as long as the player is in it, so only the camera's connection is ever replaced
local sizeChanged: RBXScriptConnection? = nil
local function watchCamera()
	if sizeChanged then
		sizeChanged:Disconnect()
	end
	local camera = workspace.CurrentCamera
	sizeChanged = if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(check) else nil
	check()
end
for _, property in { "PreferredInput", "TouchEnabled", "MouseEnabled" } do
	UserInputService:GetPropertyChangedSignal(property):Connect(check)
end
-- Turning a phone end over end moves its notch without resizing the screen
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(check)
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
-- Studio only: setting or clearing TestInput relayouts the HUD at once, through `changed`
if STUDIO then
	workspace:GetAttributeChangedSignal(TEST_INPUT):Connect(check)
end
watchCamera()

return Device
