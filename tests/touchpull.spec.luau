--!strict
-- Whether Power Shot's 150% pull fits on the screen in the top-down view (BUILD_PLAN Phase 5), for the worst shot: the
-- cue ball against a long rail, shooting straight across, so the pull runs down (or up) the screen's short side.
-- `lune run tests/run touchpull` checks the claims in docs/MOBILE.md; set PRINT for the numbers.
local Config = require("../src/Shared/Config")

local PRINT = false

-- Client/TopDownView's framing and what it reads: Theme.Ui's reserves, TopBar.height, Hints.bottomBand and
-- ItemSlots.reserve at UI scale 100%. Lune can't load Theme (it has Roblox colors), so these are copied from it.
local METER, LOCK, TRAY, PAD, CARD = 72, 80, 72, 8, 82
local HINTS = 2 * 34 + 8 + 2 * PAD
local SLOTS = 12 + 100 + 18 + 16 -- at 1080 pixels high, scaling with it

-- Pixels: a stud, the whole pull, and the room to spare for it up and down the screen. `unlocked`: the most power.
type Fit = { perStud: number, full: number, up: number, down: number, unlocked: number }

local function measure(width: number, height: number, touch: boolean): Fit
	local left = METER + (if touch then LOCK + PAD else 0)
	local top = PAD + CARD + PAD
	local slots = SLOTS * height / 1080 + PAD
	local bottom = math.max(HINTS, slots)
	local tanHeight = math.tan(math.rad(Config.Camera.TopDownFieldOfView / 2))
	local tanWidth = tanHeight * width / height
	local margin = Config.Camera.TopDownMargin
	local above = math.max(
		(Config.Table.Length / 2 + margin) / (tanWidth * (1 - (left + TRAY) / width)),
		(Config.Table.Width / 2 + margin) / (tanHeight * (1 - (top + bottom) / height))
	)
	local perStud = height / (2 * above * tanHeight)
	-- Studs from the table's middle to the screen's bottom edge: the table is centred between the reserves
	local toBottom = (bottom + (height - top - bottom) / 2) / perStud
	local radius = Config.Table.BallRadius
	local cancel, full = Config.Shot.CancelRadius * radius, Config.Shot.FullPullDistance
	local pull = (cancel + full * Config.Items.PowerShotMax) * perStud
	-- Unlocked, a touch pulls from this far ahead of the cue ball at most
	local grab = math.max(Config.Aim.GrabRadius * radius, Config.Touch.FingerReach / perStud)
	local room = toBottom - (Config.Table.Width / 2 - radius) + grab
	return {
		perStud = perStud,
		full = pull,
		-- Locked: from just under the cards to the bottom edge, and from just above the ability squares to the top edge
		up = height - PAD - CARD - pull,
		down = height - slots - pull,
		unlocked = math.clamp((room - cancel) / full, 0, Config.Items.PowerShotMax),
	}
end

local SCREENS = {
	{ name = "PC 1920 x 1080", width = 1920, height = 1080, touch = false },
	{ name = "Phone 667 x 375 (iPhone SE, 1334 x 750)", width = 667, height = 375, touch = true },
	{ name = "Phone 800 x 360 (2400 x 1080)", width = 800, height = 360, touch = true },
	{ name = "Phone 844 x 390 (iPhone 14)", width = 844, height = 390, touch = true },
	{ name = "Phone 932 x 430 (iPhone Pro Max)", width = 932, height = 430, touch = true },
	{ name = "Tablet 1024 x 768", width = 1024, height = 768, touch = true },
}

return function(test, check)
	for _, screen in SCREENS do
		local fit = measure(screen.width, screen.height, screen.touch)
		if PRINT then
			print(
				string.format(
					"%-42s %5.1f px/stud  150%% = %3.0f px of %d  to spare: up %3.0f px, down %3.0f px  unlocked %3.0f%%",
					screen.name,
					fit.perStud,
					fit.full,
					screen.height,
					fit.up,
					fit.down,
					fit.unlocked * 100
				)
			)
		end
		test(`with the aim locked a 150% pull fits: {screen.name}`, function()
			check.truthy(fit.up > 0, "shooting up the screen")
			check.truthy(fit.down > 0, "shooting down the screen")
		end)
	end
end
