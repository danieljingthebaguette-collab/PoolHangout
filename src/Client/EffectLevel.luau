--!strict
-- The one place every visual effect asks how much it may do on this screen (Shared/EffectBudget has the rules).
--
-- For effect modules (the UI worker's VFX pass):
--   EffectLevel.get(): "full" | "reduced" | "minimal"
--   EffectLevel.caps(): EffectBudget.Caps, frozen and shared (no copy, so it's cheap to read every frame):
--     particles      the most particles one burst emits: emitter:Emit(math.min(wanted, caps.particles))
--     effects        the most effects playing at once on this screen; a pool's acquire gives nil past it
--     trailSegments  the most segments or attachments a trail is drawn with
--     lights         whether light accents (PointLights, glows, Neon flicker) are on
--     screenFlashes  whether full-screen or large flashes are allowed; false for Reduced motion and reduced flashing
--     flashRate      the most flashes a second anywhere on the screen, never above 3 (the photosensitive rule)
--     camera         whether camera emphasis (shake, punch-ins) is allowed; false with Reduced motion
--   EffectLevel.changed: a signal fired when any cap changes (graphics level, a phone turned round, the camera
--     setting); an effect already playing may finish as it started
--   EffectLevel.begin(seconds): takes one of the screen's caps().effects slots for `seconds`, or false past the cap
--     (skip the effect). One count for the whole screen: every module's effects share it.
--   EffectLevel.flash(): whether a flash may start now under caps().flashRate, counting every module's flashes of
--     the last second; records it when it may. Screen flashes also need caps().screenFlashes.
--   EffectLevel.setReducedFlashes(on): session only, nothing saved, until a saved setting is approved
--   EffectLevel.pool(make, keep?): reusable Instances. acquire() gives one (reused or made), or nil once caps().effects
--     are out; release(item) puts it back (unparented) or destroys it past `keep` (Config.Effects.PoolKeep);
--     clear() destroys every waiting one. Release every one you acquire, when its effect, screen or game ends.
--
-- Reads Roblox's graphics level, Client/Device's phone check and the Reduced motion shot camera from Client/Settings;
-- it never changes or saves a setting.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local EffectBudget = require(ReplicatedStorage.Shared.EffectBudget)
local Device = require(script.Parent.Device)
local Settings = require(script.Parent.Settings)

local UserSettings_ = UserSettings()

local EffectLevel = {}

local changedEvent = Instance.new("BindableEvent")
EffectLevel.changed = changedEvent.Event :: RBXScriptSignal

local reducedFlashes = false

-- Roblox's graphics level, 0 (automatic) when it can't be read
local function quality(): number
	local ok, level = pcall(function()
		return (UserSettings_:GetService("UserGameSettings") :: any).SavedQualityLevel.Value :: number
	end)
	return if ok and type(level) == "number" then level else 0
end

local function input(): EffectBudget.Input
	return {
		quality = quality(),
		phone = Device.isPhone(),
		reducedMotion = Settings.get().shotCamera == "reduced",
		reducedFlashes = reducedFlashes,
	}
end

local current = EffectBudget.caps(input())

local function key(caps: EffectBudget.Caps): string
	return `{caps.level} {caps.particles} {caps.effects} {caps.trailSegments} {caps.lights} {caps.screenFlashes} {caps.flashRate} {caps.camera}`
end

local function refresh()
	local now = EffectBudget.caps(input())
	if key(now) ~= key(current) then
		current = now
		changedEvent:Fire()
	end
end

function EffectLevel.get(): EffectBudget.Level
	return current.level
end

-- Frozen (EffectBudget.caps), so a caller can't change everyone's and nothing is copied
function EffectLevel.caps(): EffectBudget.Caps
	return current
end

local slots = EffectBudget.slots()
function EffectLevel.begin(seconds: number): boolean
	if not slots.take(current.effects) then
		return false
	end
	task.delay(seconds, slots.give)
	return true
end

local flashes = EffectBudget.flashes()
function EffectLevel.flash(): boolean
	return flashes.allow(os.clock(), current.flashRate)
end

-- Session only: nothing is saved (a saved setting waits on approval)
function EffectLevel.setReducedFlashes(on: boolean)
	reducedFlashes = on == true
	refresh()
end

function EffectLevel.reducedFlashes(): boolean
	return reducedFlashes
end

function EffectLevel.pool<T>(make: () -> T, keep: number?): EffectBudget.Pool<T>
	return EffectBudget.pool(
		make,
		function(item: T)
			local instance = item :: any
			if typeof(instance) == "Instance" then
				instance.Parent = nil
			end
		end,
		function(item: T)
			local instance = item :: any
			if typeof(instance) == "Instance" then
				instance:Destroy()
			end
		end,
		keep or Config.Effects.PoolKeep,
		function(): number
			return current.effects
		end
	)
end

-- For the game's whole life, like Device's
Device.changed:Connect(refresh)
Settings.onChanged(refresh)
local ok, gameSettings = pcall(function()
	return UserSettings_:GetService("UserGameSettings")
end)
if ok and gameSettings then
	(gameSettings :: any):GetPropertyChangedSignal("SavedQualityLevel"):Connect(refresh)
end

return EffectLevel
