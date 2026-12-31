--!nocheck
-- Two taps in quick succession by touch (docs/MOBILE.md "Double taps"): a finger can tap an ability square, Lock or the
-- table twice before the first answer comes back, so the server must take one. Run on the real Match, Balls and
-- TableService (tests/serverharness's tables), with the remotes a tap sends. Skipped in Studio, where there's no harness.
local fs = require("@lune/fs")
local Config = require("../src/Shared/Config")
local TouchGesture = require("../src/Shared/TouchGesture")

local loaded, Harness = pcall(function()
	return require("./serverharness")
end)

local R = Config.Table.BallRadius
local SETTINGS: TouchGesture.Settings = {
	grab = Config.Aim.GrabRadius * R,
	cueBack = 10,
	placeGrab = Config.Aim.PlaceGrabRadius * R,
	deadZone = Config.Aim.DragDeadZone * R,
	tapSlop = 0.3,
	cancel = Config.Shot.CancelRadius * R,
	full = Config.Shot.FullPullDistance,
	line = 0.4,
	lineTurn = math.rad(Config.Touch.LineAngle),
}

local function context(changes: { [string]: any }?): TouchGesture.Context
	local result: any = {
		aim = 0,
		locked = false,
		cueX = 0,
		cueY = 0,
		canShoot = true,
		canPlace = false,
		holding = false,
		targeting = false,
		maxPower = 1,
	}
	for key, value in changes or {} do
		result[key] = value
	end
	return result
end

-- Every action a run of taps at (x, y) gives, each with a fresh context from `changes`
local function taps(count: number, x: number, y: number, changes: { [string]: any }?): { [string]: number }
	local gesture = TouchGesture.new(SETTINGS)
	local kinds = {}
	for i = 1, count do
		local finger = `tap{i}`
		local all = TouchGesture.down(gesture, finger, x, y, context(changes))
		for _, action in TouchGesture.up(gesture, finger, x + 0.01, y) do
			table.insert(all, action)
		end
		for _, action in all do
			kinds[action.kind] = (kinds[action.kind] or 0) + 1
		end
	end
	return kinds
end

return function(test, check)
	-- The table by touch: taps never shoot, whatever they land on
	test("two quick taps on the cue ball, the cue, the aim line or the felt never shoot", function()
		for _, at in { { 0, 0 }, { -3, 0 }, { 4, 0 }, { 2, 3 } } do
			for _, changes in { {}, { locked = true }, { maxPower = Config.Items.PowerShotMax } } do
				check.equal(taps(2, at[1], at[2], changes).shoot, nil, `at {at[1]}, {at[2]}`)
			end
		end
	end)

	test("two quick taps on the 8's pocket call it twice and shoot nothing", function()
		local kinds = taps(2, 7, 3.5, {
			pocketAt = function(): number?
				return 3
			end,
		})
		check.equal(kinds.call, 2)
		check.equal(kinds.shoot, nil)
	end)

	test("ball in hand: two quick taps put the cue ball down then pick it up, and never shoot", function()
		local gesture = TouchGesture.new(SETTINGS)
		local first = TouchGesture.down(gesture, "a", 0, 0, context({ canPlace = true, holding = true }))
		for _, action in TouchGesture.up(gesture, "a", 0, 0) do
			table.insert(first, action)
		end
		local second = TouchGesture.down(gesture, "b", 0, 0, context({ canPlace = true, holding = false }))
		for _, action in TouchGesture.up(gesture, "b", 0, 0) do
			table.insert(second, action)
		end
		local function has(list, kind)
			for _, action in list do
				if action.kind == kind then
					return true
				end
			end
			return false
		end
		check.truthy(has(first, "putDown"))
		check.truthy(has(second, "pickUp"))
		check.truthy(not has(first, "shoot") and not has(second, "shoot"))
	end)

	test("two quick taps choosing a target pick twice: the server takes the first (below)", function()
		local kinds = taps(2, 1, 1, { targeting = true, canShoot = false })
		check.equal(kinds.pick, 2)
		check.equal(kinds.shoot, nil)
	end)

	-- A tap on the HUD is the game's, never the table's: Roblox marks a touch on a button or an Active element as
	-- processed, and the touch controls drop those. Read from the source, since Lune can't run the client.
	local function source(path: string): string
		return (string.gsub(fs.readFile(path), "\r\n", "\n"))
	end
	test("a touch the HUD took never reaches the table", function()
		local shot = source("src/Client/ShotController.luau")
		check.truthy(string.find(shot, "touch.began(input, gameProcessed)", 1, true), "ShotController passes it on")
		local controls = source("src/Client/TouchControls.luau")
		check.truthy(string.find(controls, "if gameProcessed or not Device.isTouch() then\n\t\t\t\treturn", 1, true))
		-- moved and ended only follow the finger that went down on the table
		local _, count = string.gsub(controls, "if input ~= gesture.finger then\n\t\t\t\treturn", "")
		check.equal(count, 2)
	end)
	test("everything a tap opens or confirms in a game is a button or Active", function()
		for _, each in
			{
				{ "src/Client/ItemSlots.luau", 'local button = Instance.new("TextButton")', "the ability squares" },
				{ "src/Client/Ui.luau", 'Instance.new("TextButton")', "kit buttons: Lock, Cancel, View, Turn" },
				{ "src/Client/SpinSelector.luau", 'local button = Instance.new("TextButton")', "the spin balls" },
				{
					"src/Client/SpinSelector.luau",
					'local hit = Instance.new("TextButton")',
					"the spin ball's touch area",
				},
				{ "src/Client/SpinSelector.luau", "card.Active = true", "the spin card" },
				{ "src/Client/SpinSelector.luau", 'local backdrop = Instance.new("TextButton")', "off the spin card" },
				{ "src/Client/Panel.luau", "card.Active = true", "a panel's card" },
				{ "src/Client/PowerMeter.luau", "track.Active = true", "the meter" },
				{ "src/Client/TopBar.luau", "card.Active = true", "the top bar's cards" },
				{ "src/Client/ShotClock.luau", "frame.Active = true", "the shot clock" },
				{ "src/Client/Tray.luau", "box.Active = true", "the tray" },
			}
		do
			check.truthy(string.find(source(each[1]), each[2], 1, true), each[3])
		end
	end)

	if not loaded then
		return
	end

	-- A 1v1 game between two players, up to the breaker's first turn, in Studio so the test Give works
	local function game()
		local h = Harness.new({ tables = { "1v1" }, studio = true })
		local a, b = h.join(1), h.join(2)
		h.advance(1)
		local t = h.workspace.Tables.Table1
		h.press(a, t)
		h.press(b, t)
		local shooter
		for _ = 1, 200 do
			h.advance(0.1)
			local count, last = h.got("TurnStarted")
			if count > 0 then
				shooter = last[2]
				break
			end
		end
		assert(shooter, "the first turn never came")
		return h, shooter, t
	end
	local function noErrors(h)
		check.equal(#h.errors, 0, table.concat(h.errors, "; "))
	end

	test("an ability square tapped twice at once is used once", function()
		local h, shooter = game()
		h.fire("GiveItem", shooter, "blastBall")
		h.fire("GiveItem", shooter, "freeze")
		h.advance(0.1)
		h.fire("UseItem", shooter, 1)
		h.fire("UseItem", shooter, 1)
		h.advance(0.1)
		check.equal((h.got("ItemUsed")), 1)
		-- The other square straight after: one ability a shot
		h.fire("UseItem", shooter, 2, 5)
		h.advance(0.1)
		check.equal((h.got("ItemUsed")), 1)
		noErrors(h)
	end)

	test("a development ability tapped twice is activated once, and its placement tapped twice lands once", function()
		local h, shooter = game()
		h.fire("GiveItem", shooter, "vortex")
		h.advance(0.1)
		h.fire("ActivateAbility", shooter, 1)
		h.fire("ActivateAbility", shooter, 1)
		h.advance(Config.Abilities.ActivationSeconds + 0.2)
		check.equal((h.got("AbilityActivated")), 1)
		h.fire("PlaceAbility", shooter, { x = 2, y = 1 })
		h.fire("PlaceAbility", shooter, { x = 2, y = 1 })
		h.advance(0.1)
		check.equal((h.got("AbilityPlaced")), 1)
		noErrors(h)
	end)

	test("an enhancer tapped twice is activated once", function()
		local h, shooter = game()
		-- Not the 200% Shot, which the break turns down
		h.fire("GiveItem", shooter, "infiniteSpin")
		h.fire("GiveItem", shooter, "bombBall")
		h.advance(0.1)
		h.fire("ActivateAbility", shooter, 1)
		h.fire("ActivateAbility", shooter, 1)
		h.fire("ActivateAbility", shooter, 2)
		h.advance(Config.Abilities.ActivationSeconds + 0.2)
		check.equal((h.got("AbilityActivated")), 1)
		noErrors(h)
	end)

	test("a release that reaches the server twice fires one shot", function()
		local h, shooter = game()
		h.fire("RequestShot", shooter, 1, 0, 0.6)
		h.fire("RequestShot", shooter, 1, 0, 0.6)
		h.advance(0.1)
		check.equal((h.got("ShotStarted")), 1)
		noErrors(h)
	end)
end
