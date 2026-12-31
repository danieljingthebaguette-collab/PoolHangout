--!strict
-- What the table's effects (Client/Effects, Client/ItemEffects, Client/FeelDraw) may do on this screen, without
-- requiring Client/EffectLevel: that needs Settings, which needs TableView, which needs ItemEffects, so they can't.
-- Shake.start hands it (`setup`) EffectLevel's caps and its screen-wide effect slots and flash count, Shake's shake,
-- and whether this player watches a table or is near one. Until then it allows a modest amount, no flashes and no
-- camera emphasis, and nothing counts as near.

local FeelMaths = require(script.Parent.FeelMaths)

local FeelBudget = {}

export type Caps = {
	particles: number,
	effects: number,
	lights: boolean,
	screenFlashes: boolean,
	flashRate: number,
	camera: boolean,
}

export type Hooks = {
	caps: () -> Caps,
	-- EffectLevel.begin and EffectLevel.flash: one count of effects at once and flashes a second for the whole screen
	begin: (seconds: number) -> boolean,
	flash: () -> boolean,
	shake: (tableModel: Model, pixels: number) -> (),
	-- At that table and watching it (screen effects, shakes and flashes)
	here: (tableModel: Model) -> boolean,
	-- How far that table's felt is from the camera, in studs (nil if it can't tell)
	distance: (tableModel: Model) -> number?,
	reduced: () -> boolean,
}

local BEFORE: Caps =
	{ particles = 20, effects = 8, lights = false, screenFlashes = false, flashRate = 1, camera = false }
local hooks: Hooks = {
	caps = function(): Caps
		return BEFORE
	end,
	begin = function(_seconds: number): boolean
		return true
	end,
	flash = function(): boolean
		return false
	end,
	shake = function(_tableModel: Model, _pixels: number) end,
	here = function(_tableModel: Model): boolean
		return false
	end,
	distance = function(_tableModel: Model): number?
		return nil
	end,
	reduced = function(): boolean
		return false
	end,
}
local nearDistance = math.huge

-- `near` is how close (studs) a table must be to the camera for its effects to play on this screen
function FeelBudget.setup(given: Hooks, near: number)
	hooks = given
	nearDistance = near
end

-- The caps now, read fresh as an effect starts (EffectLevel's frozen table: read it, never change it)
function FeelBudget.caps(): Caps
	return hooks.caps()
end

-- Whether this player is at that table and watching it (screen effects, shakes and flashes only show there)
function FeelBudget.here(tableModel: Model): boolean
	return hooks.here(tableModel)
end

-- Whether that table's effects play on this screen at all: this player's table, or one near the camera. Far tables
-- never take this screen's effect slots (REVIEW-U19 #1)
function FeelBudget.near(tableModel: Model?): boolean
	if not tableModel then
		return false
	end
	return FeelMaths.near(hooks.here(tableModel), hooks.distance(tableModel), nearDistance)
end

-- Whether the Reduced motion camera setting is on: effects keep to fades, nothing flies or moves the camera
function FeelBudget.reduced(): boolean
	return hooks.reduced()
end

-- A screen shake of `pixels` (Shake: only with camera emphasis allowed, the setting on, and at that table)
function FeelBudget.shake(tableModel: Model, pixels: number)
	if hooks.caps().camera then
		hooks.shake(tableModel, pixels)
	end
end

-- An effect starting: takes one of the screen's effect slots for `seconds` (false past the cap, so it's skipped)
function FeelBudget.begin(seconds: number): boolean
	return hooks.begin(seconds)
end

-- Whether a flash (anything brightening and going again) may start now, under the screen's photosensitive limit
function FeelBudget.flash(): boolean
	return hooks.flash()
end

-- A screen flash (the foul's edge pulse, the end glow): only where screen flashes are allowed, and under the limit
-- (REVIEW-U19 #2)
function FeelBudget.screenFlash(): boolean
	return hooks.caps().screenFlashes and hooks.flash()
end

return FeelBudget
