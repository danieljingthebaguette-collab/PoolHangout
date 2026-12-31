--!strict
-- What Client/Device decides from what Roblox reports, in plain Luau so Lune can test it.

local TouchDevice = {}

-- Whether the game is played by touch. `preferred` is UserInputService.PreferredInput's name: "Touch" only while no
-- mouse, keyboard or gamepad is in use, so a laptop with a touch screen stays on the mouse. A tablet with only a
-- keyboard or gamepad reports that instead, but with no mouse it still has to aim by touch.
function TouchDevice.isTouch(preferred: string, touchEnabled: boolean, mouseEnabled: boolean): boolean
	return preferred == "Touch" or (touchEnabled and not mouseEnabled)
end

-- Whether it's a phone: played by touch, on a screen whose shorter side is under `phoneShortSide` pixels, whichever
-- way it's held. A screen still 1 pixel wide hasn't been measured yet, so it isn't one.
function TouchDevice.isPhone(isTouch: boolean, width: number, height: number, phoneShortSide: number): boolean
	local short = math.min(width, height)
	return isTouch and short > 1 and short < phoneShortSide
end

return TouchDevice
