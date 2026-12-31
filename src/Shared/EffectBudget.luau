--!strict
-- How much of the game's effects a screen gets (Client/EffectLevel), in plain Luau so Lune can test it
-- (tests/effectbudget.spec). From Roblox's graphics level, whether it's a phone, the Reduced motion camera setting and
-- the session-only "reduce flashing" switch, it gives one level, "full", "reduced" or "minimal", and the caps every
-- effect reads: particles per burst, effects at once, trail segments, light accents, screen flashes, how often
-- anything may flash, and camera emphasis (shake, punch-ins). Numbers are Config.Effects'.
--
-- The photosensitive rule: nothing ever flashes more than Config.Effects.MaxFlashRate (3) times a second, at any level,
-- and with reduced flashing or Reduced motion there are no full-screen flashes at all and at most
-- Config.Effects.ReducedFlashRate a second.
--
-- Also a small pool for instances an effect makes over and over (particles, parts): `EffectBudget.pool`; and the
-- screen's two shared counts, so every effect module keeps to one cap rather than one each: `EffectBudget.slots`
-- (effects playing at once) and `EffectBudget.flashes` (the flashes of the last second).

local Config = require("./Config")

export type Level = "full" | "reduced" | "minimal"

export type Input = {
	quality: number, -- Roblox's graphics level, 1 to 10, or 0 for automatic
	phone: boolean,
	reducedMotion: boolean,
	reducedFlashes: boolean?,
}

export type Caps = {
	level: Level,
	particles: number, -- the most particles one burst emits
	effects: number, -- the most effects playing at once on this screen
	trailSegments: number, -- the most segments (or attachments) a trail is drawn with
	lights: boolean, -- light accents: PointLights, glows, Neon flicker
	screenFlashes: boolean, -- full-screen or large flashes
	flashRate: number, -- the most flashes (any brightness change on or off) a second, anywhere on the screen
	camera: boolean, -- camera emphasis: shake, punch-ins, rolls
}

local EffectBudget = {}

local ORDER: { Level } = { "full", "reduced", "minimal" }

-- The level for a graphics level alone, before a phone's step down
local function byQuality(quality: number): number
	local bands = Config.Effects.QualityBands
	if quality <= 0 then
		return 1 -- Automatic: Roblox thins its own particles as it drops quality
	elseif quality <= bands.Minimal then
		return 3
	elseif quality <= bands.Reduced then
		return 2
	end
	return 1
end

function EffectBudget.level(input: Input): Level
	local quality = if type(input.quality) == "number" and input.quality == input.quality then input.quality else 0
	local index = byQuality(math.clamp(math.floor(quality), 0, 10))
	if input.phone then
		index += Config.Effects.PhoneStepsDown
	end
	return ORDER[math.clamp(index, 1, #ORDER)]
end

-- Frozen, so every effect can read the same table each frame without a copy, and none can change it for the others
function EffectBudget.caps(input: Input): Caps
	local level: Level = EffectBudget.level(input)
	local set = Config.Effects.Levels[level]
	local calm = input.reducedMotion or input.reducedFlashes == true
	local rate = math.min(set.FlashRate, Config.Effects.MaxFlashRate)
	return table.freeze({
		level = level :: Level,
		particles = set.Particles,
		effects = set.Effects,
		trailSegments = set.TrailSegments,
		lights = set.Lights,
		screenFlashes = set.ScreenFlashes and not calm,
		flashRate = if calm then math.min(rate, Config.Effects.ReducedFlashRate) else rate,
		camera = set.Camera and not input.reducedMotion,
	})
end

-- Effects playing at once: `take(cap)` gives a slot, or false when `cap` are already out; `give()` hands one back
export type Slots = { take: (cap: number) -> boolean, give: () -> (), live: () -> number }
function EffectBudget.slots(): Slots
	local live = 0
	return {
		take = function(cap: number): boolean
			if live >= cap then
				return false
			end
			live += 1
			return true
		end,
		give = function()
			live = math.max(0, live - 1)
		end,
		live = function(): number
			return live
		end,
	}
end

-- The photosensitive count: `allow(now, rate)` says whether one more flash may start at `now` (seconds) with `rate`
-- a second allowed, counting every flash any module started in the second before, and records it when it may
export type Flashes = { allow: (now: number, rate: number) -> boolean }
function EffectBudget.flashes(): Flashes
	local times: { number } = {}
	return {
		allow = function(now: number, rate: number): boolean
			local kept = 0
			for _, at in times do
				if now - at < 1 then
					kept += 1
					times[kept] = at
				end
			end
			for i = #times, kept + 1, -1 do
				times[i] = nil
			end
			if kept >= math.floor(math.min(rate, Config.Effects.MaxFlashRate)) then
				return false
			end
			times[kept + 1] = now
			return true
		end,
	}
end

-- A pool of reusable things. `make` builds one, `reset` readies a released one for reuse (hide it, unparent it),
-- `destroy` gets rid of one. At most `limit()` are out at once (acquire gives nil past it), and at most `keep` wait
-- for reuse: one released past that is destroyed. `clear` destroys every waiting one; the ones still out are the
-- caller's to release.
export type Pool<T> = {
	acquire: () -> T?,
	release: (item: T) -> (),
	clear: () -> (),
	out: () -> number,
	waiting: () -> number,
}

function EffectBudget.pool<T>(
	make: () -> T,
	reset: (T) -> (),
	destroy: (T) -> (),
	keep: number,
	limit: () -> number
): Pool<T>
	local idle: { T } = {}
	local live: { [T]: boolean } = {}
	local count = 0
	local pool: Pool<T>
	pool = {
		acquire = function(): T?
			if count >= limit() then
				return nil
			end
			local item = table.remove(idle) or make()
			live[item] = true
			count += 1
			return item
		end,
		release = function(item: T)
			if not live[item] then
				return -- not ours, or released already
			end
			live[item] = nil
			count -= 1
			if #idle < keep then
				reset(item)
				table.insert(idle, item)
			else
				destroy(item)
			end
		end,
		clear = function()
			for _, item in idle do
				destroy(item)
			end
			table.clear(idle)
		end,
		out = function(): number
			return count
		end,
		waiting = function(): number
			return #idle
		end,
	}
	return pool
end

return EffectBudget
