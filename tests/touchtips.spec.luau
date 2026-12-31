--!strict
-- The tutorial by touch: every tip that names a key or the mouse has touch wording, which names neither and is as short
-- as the PC's
local AbilityTutorial = require("../src/Shared/Rules/AbilityTutorial")
local Tutorial = require("../src/Shared/Rules/Tutorial")

-- How the PC tips name their controls, in lower case. "Walk to" and "pull past 100%" are the same by touch.
local PC_WORDS = { "press %w", "click", "mouse", "wheel", "space" }

local function namesPcControl(tip: string): boolean
	for _, word in PC_WORDS do
		if string.find(string.lower(tip), word) then
			return true
		end
	end
	return false
end

return function(test, check)
	local function checkTip(name: string, tip: string, touchTip: string?, most: number)
		if namesPcControl(tip) then
			check.truthy(touchTip, `{name} has touch wording`)
		end
		if touchTip then
			check.truthy(not namesPcControl(touchTip), `{name}: "{touchTip}" names a key or the mouse`)
			local words = select(2, string.gsub(touchTip, "%S+", ""))
			check.truthy(words <= most, `{name}: {words} words`)
		end
	end

	-- The word limits are tutorial.spec's and abilitytutorial.spec's
	test("the pool course's tips by touch", function()
		for _, step in Tutorial.STEPS do
			checkTip(step.id, step.tip, step.touchTip, 17)
		end
	end)
	test("both ability courses' tips by touch, and the one before joining", function()
		for _, list in { AbilityTutorial.STEPS, AbilityTutorial.BASIC_STEPS } do
			for _, step in list do
				checkTip(step.id, step.tip, step.touchTip, 20)
			end
		end
		checkTip("join", AbilityTutorial.JOIN_TIP, AbilityTutorial.JOIN_TOUCH_TIP, 20)
	end)
end
