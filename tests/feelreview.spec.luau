--!strict
-- The M21 review's fixes in Client/EffectLevel and Client/CosmeticLooks (docs/agents/REVIEW-U19.md), checked in their
-- source since both need Roblox to run: no per-frame copies or table searches, one screen-wide effect and flash
-- count, and nothing kept for a table once it's destroyed.
local fs = require("@lune/fs")

local function source(path: string): string
	return (string.gsub(fs.readFile(path), "\r\n", "\n"))
end

-- The body of the function that starts at `from`, up to the next line that is exactly `ending`
local function block(text: string, from: string, ending: string): string
	local first = string.find(text, from, 1, true)
	assert(first, "not found: " .. from)
	local last = string.find(text, "\n" .. ending .. "\n", first, true)
	assert(last, "no end after: " .. from)
	return string.sub(text, first, last)
end

return function(test, check)
	local level = source("src/Client/EffectLevel.luau")
	local looks = source("src/Client/CosmeticLooks.luau")

	test("EffectLevel.caps hands out the frozen caps, never a copy each call", function()
		local caps = block(level, "function EffectLevel.caps()", "end")
		check.equal(string.find(caps, "clone", 1, true), nil, "no table.clone in caps()")
		check.truthy(string.find(caps, "return current", 1, true))
	end)

	test("EffectLevel owns one effects count and one flash count for the screen", function()
		check.truthy(string.find(level, "function EffectLevel.begin(seconds: number): boolean", 1, true))
		check.truthy(string.find(level, "function EffectLevel.flash(): boolean", 1, true))
		check.truthy(string.find(level, "EffectBudget.slots()", 1, true))
		check.truthy(string.find(level, "EffectBudget.flashes()", 1, true))
	end)

	test("the ball glow's step walks its own lights, not every table each frame", function()
		local step = block(looks, 'animate("ballGlow", function', "\t\tend)")
		check.equal(string.find(step, "GetChildren", 1, true), nil)
		check.equal(string.find(step, "FindFirstChild", 1, true), nil)
		check.truthy(string.find(step, "glowLights", 1, true))
	end)

	test("an animated cue far from the camera or hidden allocates nothing a frame", function()
		local step = block(looks, "\tanimate(cue, function(now: number): boolean", "\tend)")
		check.truthy(string.find(step, "motion.CueAnimateDistance", 1, true), "far cues hold their frame")
		check.truthy(string.find(step, "seen[ribbon] ~= hidden", 1, true), "transparency only on change")
	end)

	test("a destroyed table's shooter and trail are forgotten", function()
		local forget = block(looks, "local function forgetOnDestroy(tableModel: Model)", "end")
		check.truthy(string.find(forget, "Destroying", 1, true))
		check.truthy(string.find(forget, "shooters[tableModel] = nil", 1, true))
		check.truthy(string.find(forget, "clearTrail(tableModel)", 1, true))
		-- Every way a table first reaches the module hooks it: watched, a turn, a shot
		local _, hooks = string.gsub(looks, "forgetOnDestroy%(tableModel%)", "")
		check.truthy(hooks >= 3, `forgetOnDestroy called {hooks} times`)
	end)

	test("victory bursts and halos take a screen slot, and the halo glows only with light accents", function()
		local burst = block(looks, "function CosmeticLooks.burst(", "end")
		check.truthy(string.find(burst, "EffectLevel.begin(ends)", 1, true))
		local halo = block(looks, "local function halo(", "end")
		check.truthy(string.find(halo, "EffectLevel.begin(seconds)", 1, true))
		check.truthy(string.find(halo, "if lit then Enum.Material.Neon", 1, true))
	end)
end
