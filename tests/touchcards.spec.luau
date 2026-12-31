--!strict
-- M23: which CanvasGroups the touch guard for springing cards (TouchControls' cardsOnScreen, TouchLayout.covered and
-- .springing) can ever block. It only looks at Active, visible CanvasGroups straight under a ScreenGui, and only while
-- they fade. Every CanvasGroup the client makes is decided here: where it sits, whether it's Active, and so whether the
-- guard sees it. A new one, or one turned Active, fails this until it's added with its reason.
local fs = require("@lune/fs")
local MotionMaths = require("../src/Client/MotionMaths")
local TouchLayout = require("../src/Client/TouchLayout")

local theme = string.gsub(fs.readFile("src/Shared/Theme.luau"), "\r\n", "\n")
local function motion(key: string): number
	local _, from = string.find(theme, "\n\tMotion = {\n", 1, true)
	assert(from, "Theme.Motion not found")
	local value = string.match(string.sub(theme, from), "\n\t\t" .. key .. " = ([%d%.]+),")
	return assert(tonumber(value), `Theme.Motion.{key} not found`)
end

-- file -> each CanvasGroup it makes: `direct` straight under a ScreenGui, `active` whether it's Active, and why
type Decided = { direct: boolean, active: boolean, why: string }
local DECIDED: { [string]: { Decided } } = {
	BigMoment = {
		{ direct = true, active = false, why = "foul and result card, on the banner's screen during a game" },
	},
	EconomyTip = { { direct = false, active = false, why = "the Coins tip, inside its holder" } },
	Intro = { { direct = true, active = false, why = "the opening's subtitle, before any table" } },
	ItemName = { { direct = false, active = false, why = "the ability's name card, inside its holder" } },
	LobbyButtons = { { direct = true, active = false, why = "the lobby row; its buttons take their own taps" } },
	Panel = { { direct = true, active = true, why = "Panel.shell: every panel and the end screen, the guarded card" } },
	PlayPanel = { { direct = false, active = false, why = "a table row's Join, inside the Play panel" } },
	RewardReveal = { { direct = true, active = false, why = "the reward card, over its own full-screen scrim" } },
	TableSigns = { { direct = false, active = false, why = "a table's sign, in a BillboardGui, not a ScreenGui" } },
	Tutorial = { { direct = false, active = true, why = "the tip card, inside its holder: Active for its own clicks" } },
}

return function(test, check)
	test("every CanvasGroup the client makes is decided, with whether the touch guard can see it", function()
		local seen: { [string]: number } = {}
		for _, entry in fs.readDir("src/Client") do
			local name = string.match(entry, "^(.+)%.luau$")
			if name then
				local text = string.gsub(fs.readFile("src/Client/" .. entry), "\r\n", "\n")
				local made = 0
				for variable in string.gmatch(text, 'local (%w+) = Instance%.new%("CanvasGroup"%)') do
					made += 1
					local decided = DECIDED[name] and DECIDED[name][made]
					check.truthy(decided, `{name}: CanvasGroup "{variable}" isn't decided in touchcards.spec`)
					if decided then
						local active = string.find(text, "\n%s*" .. variable .. "%.Active = true") ~= nil
						check.equal(active, decided.active, `{name}.{variable}: Active`)
					end
				end
				if made > 0 then
					seen[name] = made
				end
			end
		end
		for name, list in DECIDED do
			check.equal(seen[name], #list, `{name}: CanvasGroups made`)
		end
	end)

	test("the only Active CanvasGroup straight under a screen is Panel.shell's card", function()
		local guarded = {}
		for name, list in DECIDED do
			for _, decided in list do
				if decided.direct and decided.active then
					table.insert(guarded, name)
				end
			end
		end
		check.equal(#guarded, 1)
		check.equal(guarded[1], "Panel")
	end)

	test("a card is drawn under its full size only while it fades, so a card at rest never blocks the table", function()
		local from, overshoot, fade = motion("OpenFrom"), motion("OpenOvershoot"), motion("OpenFadeShare")
		local closeTo = motion("CloseTo")
		for step = 0, 1000 do
			local t = step / 1000
			-- Motion.open
			local factor = from + (1 - from) * MotionMaths.back(t, overshoot)
			local transparency = 1 - MotionMaths.out(t / fade)
			if factor < 1 - 1e-9 then
				check.truthy(TouchLayout.springing(transparency), `open at {t}: smaller but opaque`)
			end
			-- Motion.close: shrinking only while it fades
			local shut = MotionMaths.out(t)
			if t > 0 and 1 + (closeTo - 1) * shut < 1 then
				check.truthy(TouchLayout.springing(shut), `close at {t}`)
			end
		end
		check.equal(TouchLayout.springing(0), false, "at rest")
	end)

	test("the guard reads only springing, Active, visible cards straight under a screen", function()
		local controls = string.gsub(fs.readFile("src/Client/TouchControls.luau"), "\r\n", "\n")
		local from = string.find(controls, "local function cardsOnScreen()", 1, true)
		assert(from)
		local body = string.sub(controls, from, (string.find(controls, "\n\tend\n", from, true)))
		for _, needle in
			{
				'screen:IsA("ScreenGui")',
				"screen:GetChildren()",
				'child:IsA("CanvasGroup")',
				"child.Active",
				"child.Visible",
				"TouchLayout.springing(child.GroupTransparency)",
			}
		do
			check.truthy(string.find(body, needle, 1, true), needle)
		end
		check.equal(string.find(body, "GetDescendants", 1, true), nil, "direct children only")
	end)
end
