--!strict
-- Stands in for Mobile's Client/Device until it's merged (docs/PARALLEL_DEVELOPMENT.md: Shared interfaces), with exactly
-- its interface. It always says "a PC": not touch, not a phone, the whole screen safe, and it never changes. When Device
-- lands, PhoneHud requires that instead and this file goes.

local DeviceStub = {}

local changed = Instance.new("BindableEvent")
DeviceStub.changed = changed.Event

function DeviceStub.isTouch(): boolean
	return false
end

function DeviceStub.isPhone(): boolean
	return false
end

-- The part of the screen clear of notches and the home bar, in the viewport's pixels
function DeviceStub.safeArea(): Rect
	local camera = workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.zero
	return Rect.new(0, 0, size.X, size.Y)
end

return DeviceStub
