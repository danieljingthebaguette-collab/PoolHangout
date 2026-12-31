--!strict
-- What the table's effects (Client/Effects, Client/ItemEffects, Client/FeelDraw) may do on this screen, without
-- requiring Client/EffectLevel: that needs Settings, which needs TableView, which needs ItemEffects, so they can't.
-- GameFeel.start hands it EffectLevel's caps, Shake's shake, and the check for whether this player watches a table.
-- Until then it allows a modest amount and no camera emphasis. Also the screen's effect slots and flash history.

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

local capsOf: () -> Caps = function()
	return { particles = 20, effects = 8, lights = false, screenFlashes = false, flashRate = 1, camera = false }
end
local shakeWith: (tableModel: Model, pixels: number) -> () = function(_tableModel: Model, _pixels: number) end
local watching: (tableModel: Model) -> boolean = function(_tableModel: Model)
	return false
end
local reduced: () -> boolean = function()
	return false
end

function FeelBudget.setup(
	caps: () -> Caps,
	shake: (tableModel: Model, pixels: number) -> (),
	here: (tableModel: Model) -> boolean,
	reducedMotion: () -> boolean
)
	capsOf, shakeWith, watching, reduced = caps, shake, here, reducedMotion
end

-- The caps now, read fresh as an effect starts
function FeelBudget.caps(): Caps
	return capsOf()
end

-- Whether this player is at that table and watching it (screen effects and shakes only show there)
function FeelBudget.here(tableModel: Model): boolean
	return watching(tableModel)
end

-- Whether the Reduced motion camera setting is on: effects keep to fades, nothing flies or moves the camera
function FeelBudget.reduced(): boolean
	return reduced()
end

-- A screen shake of `pixels` (Shake: only with camera emphasis allowed, the setting on, and at that table)
function FeelBudget.shake(tableModel: Model, pixels: number)
	if capsOf().camera then
		shakeWith(tableModel, pixels)
	end
end

-- Effects playing at once on this screen: `begin` takes a slot (false past the cap, so the effect is skipped) and
-- `finish` gives it back after `seconds`
local slots = FeelMaths.slots()
function FeelBudget.begin(seconds: number): boolean
	if not FeelMaths.take(slots, capsOf().effects) then
		return false
	end
	task.delay(seconds, FeelMaths.give, slots)
	return true
end

-- Whether a flash (anything brightening and going again) may start now, under the photosensitive limit
local flashes: { number } = {}
function FeelBudget.flash(): boolean
	return FeelMaths.flash(flashes, os.clock(), capsOf().flashRate)
end

return FeelBudget
