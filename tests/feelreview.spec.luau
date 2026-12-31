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

	-- U22: UI's fixes for REVIEW-U19 in FeelDraw, FeelBudget, GameFeel, ItemEffects and Shake
	local draw = source("src/Client/FeelDraw.luau")
	local budget = source("src/Client/FeelBudget.luau")
	local feel = source("src/Client/GameFeel.luau")
	local items = source("src/Client/ItemEffects.luau")
	local shake = source("src/Client/Shake.luau")

	test("#1: every FeelDraw entry point goes through the near check", function()
		local felt = block(draw, "local function feltOf(", "end")
		check.truthy(string.find(felt, "FeelBudget.near(tableModel)", 1, true))
		local count = 0
		for name in string.gmatch(draw, "\nfunction FeelDraw%.(%a+)%(tableModel") do
			if name ~= "clear" then
				count += 1
				local body = block(draw, `function FeelDraw.{name}(`, "end")
				check.truthy(string.find(body, "feltOf(tableModel)", 1, true), `{name} skips feltOf`)
			end
		end
		check.truthy(count >= 8, `only {count} entry points found`)
		check.truthy(string.find(shake, "Theme.Feel.NearDistance", 1, true))
	end)

	test("#2: screen flashes read screenFlashes", function()
		check.truthy(string.find(block(budget, "function FeelBudget.screenFlash()", "end"), "screenFlashes", 1, true))
		local _, uses = string.gsub(feel, "FeelBudget%.screenFlash%(%)", "")
		check.truthy(uses >= 2, `screenFlash used {uses} times`)
		check.equal(string.find(feel, "FeelBudget.flash()", 1, true), nil, "no screen flash bypasses screenFlashes")
	end)

	test("#3: FeelBudget keeps no counts of its own; Shake hands it EffectLevel's", function()
		check.equal(string.find(budget, "FeelMaths.slots", 1, true), nil)
		check.equal(string.find(budget, "FeelMaths.flash(", 1, true), nil)
		check.truthy(string.find(shake, "begin = EffectLevel.begin", 1, true))
		check.truthy(string.find(shake, "flash = EffectLevel.flash", 1, true))
	end)

	test("#4 and #7: delayed pieces check the table's generation, and the orbit runs on one connection", function()
		check.truthy(string.find(block(draw, "function FeelDraw.clear(", "end"), "FeelMaths.bump", 1, true))
		local _, raw = string.gsub(draw, "task%.delay%(", "")
		-- Only `later` itself and each piece's own Destroy use task.delay
		check.equal(raw, 2, `task.delay used {raw} times`)
		check.equal(string.find(draw, "task.spawn", 1, true), nil, "no thread per orbit piece")
	end)

	test("#5 and #6: tables are forgotten when destroyed, and a catch-up message plays no looks", function()
		check.truthy(string.find(feel, "Destroying:Once", 1, true))
		check.truthy(string.find(items, "Destroying:Once", 1, true))
		local feelBody = block(items, "local function feel(", "end")
		check.truthy(string.find(feelBody, "if baseline then", 1, true))
	end)

	test("#8 and #9: no nil table reaches the result, and the feel screen sits under the HUD", function()
		local watchBody = block(feel, "local function watch(", "end")
		check.truthy(string.find(watchBody, 'typeof(tableModel) ~= "Instance"', 1, true))
		local theme = source("src/Shared/Theme.luau")
		check.truthy(string.find(theme, "\n\t\tDisplayOrder = -1,", 1, true))
	end)
end
