--!strict
-- What Client/Device decides from what Roblox reports, in plain Luau so Lune can test it.

local TouchDevice = {}

-- Whether the game is played by touch. `preferred` is UserInputService.PreferredInput's name: "Touch" only while no
-- mouse, keyboard or gamepad is in use, so a laptop with a touch screen stays on the mouse. A tablet with only a
-- keyboard or gamepad reports that instead, but with no mouse it still has to aim by touch.
function TouchDevice.isTouch(preferred: string, touchEnabled: boolean, mouseEnabled: boolean): boolean
	return preferred == "Touch" or (touchEnabled and not mouseEnabled)
end

-- Studio's layout and screenshot aid (Client/Device, docs/MOBILE.md "TestInput"): Workspace's `TestInput` attribute
-- read as touch (true), desktop (false) or nothing set (nil: detect as normal). Anything but the two words is nil.
-- Device only asks this inside Studio; a live server never reads the attribute.
function TouchDevice.testInput(value: any): boolean?
	if value == "Touch" then
		return true
	elseif value == "Desktop" then
		return false
	end
	return nil
end

-- Whether it's a phone: played by touch, on a screen whose shorter side is under `phoneShortSide` pixels, whichever
-- way it's held. A screen still 1 pixel wide hasn't been measured yet, so it isn't one.
function TouchDevice.isPhone(isTouch: boolean, width: number, height: number, phoneShortSide: number): boolean
	local short = math.min(width, height)
	return isTouch and short > 1 and short < phoneShortSide
end

return TouchDevice
