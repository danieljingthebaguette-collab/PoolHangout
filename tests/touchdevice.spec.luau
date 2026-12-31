--!strict
-- Client/Device's decisions: touch or not, phone or not
local Config = require("../src/Shared/Config")
local TouchDevice = require("../src/Client/TouchDevice")

local SHORT = Config.Touch.PhoneShortSide

return function(test, check)
	test("a PC is neither touch nor a phone, however small its window", function()
		check.equal(TouchDevice.isTouch("KeyboardAndMouse", false, true), false)
		check.equal(TouchDevice.isPhone(false, 667, 375, SHORT), false)
	end)

	test("a laptop with a touch screen stays on the mouse", function()
		check.equal(TouchDevice.isTouch("KeyboardAndMouse", true, true), false)
	end)

	test("a phone or tablet plays by touch", function()
		check.equal(TouchDevice.isTouch("Touch", true, false), true)
	end)

	test("a tablet with a keyboard or gamepad but no mouse still aims by touch", function()
		check.equal(TouchDevice.isTouch("KeyboardAndMouse", true, false), true)
		check.equal(TouchDevice.isTouch("Gamepad", true, false), true)
	end)

	test("a console isn't touch", function()
		check.equal(TouchDevice.isTouch("Gamepad", false, false), false)
	end)

	test("phones by their shorter side, held either way; tablets aren't phones", function()
		check.equal(TouchDevice.isPhone(true, 667, 375, SHORT), true)
		check.equal(TouchDevice.isPhone(true, 375, 667, SHORT), true)
		check.equal(TouchDevice.isPhone(true, 932, 430, SHORT), true)
		check.equal(TouchDevice.isPhone(true, 1024, 768, SHORT), false)
	end)

	test("a screen not measured yet isn't a phone", function()
		check.equal(TouchDevice.isPhone(true, 1, 1, SHORT), false)
		check.equal(TouchDevice.isPhone(true, 0, 0, SHORT), false)
	end)
end
