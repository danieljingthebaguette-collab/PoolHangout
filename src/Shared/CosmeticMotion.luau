--!strict
-- The maths of the animated cosmetics (Client/CosmeticLooks, Client/CosmeticPreview), in plain Luau so Lune can test it
-- (tests/cosmeticmotion.spec). Display only: nothing here is read by a shot, the physics or the rules.
--
-- Times are in seconds and `u` runs along a cue's shaft or a trail, 0 at one end and 1 at the other. Every brightness
-- change repeats no faster than the screen's flash limit (`safePeriod`), so nothing strobes.

local CosmeticMotion = {}

-- Where `x` falls in a loop of `count` colors: the two to blend and how far between them. Any real x, either sign.
function CosmeticMotion.cyclic(count: number, x: number): (number, number, number)
	if count <= 1 then
		return 1, 1, 0
	end
	local at = (x % 1) * count
	local i = math.floor(at)
	if i >= count then -- x % 1 a rounding error short of 1
		i = 0
	end
	return i + 1, (i + 1) % count + 1, at - i
end

-- Colors flowing along: at `u`, `bands` loops of the colors fill the length, moving one loop every `period` seconds
function CosmeticMotion.flow(
	count: number,
	bands: number,
	period: number,
	t: number,
	u: number
): (number, number, number)
	local moved = if period > 0 then t / period else 0
	return CosmeticMotion.cyclic(count, u * bands - moved)
end

-- A smooth swell between low and high, one round every `period` seconds, starting at low; `phase` shifts it by that
-- share of a round
function CosmeticMotion.pulse(t: number, period: number, low: number, high: number, phase: number?): number
	if period <= 0 then
		return low
	end
	local share = t / period + (phase or 0)
	return low + (high - low) * (0.5 - 0.5 * math.cos(2 * math.pi * share))
end

-- 1 at `center`, falling smoothly to 0 `width` away
function CosmeticMotion.bump(u: number, center: number, width: number): number
	if width <= 0 then
		return 0
	end
	local d = math.abs(u - center) / width
	if d >= 1 then
		return 0
	end
	return 0.5 + 0.5 * math.cos(math.pi * d)
end

-- A glint sweeping the length: for the first `sweep` share of each `period` it travels from just before the start to
-- just past the end, then rests out of sight. Where it is, or nil while it rests.
function CosmeticMotion.glintAt(t: number, period: number, sweep: number, width: number): number?
	if period <= 0 or sweep <= 0 then
		return nil
	end
	local share = (t / period) % 1
	if share >= sweep then
		return nil
	end
	return -width + (1 + 2 * width) * share / sweep
end

export type Heat = {
	style: string, -- "coals", "shimmer" or "glint"
	period: number,
	width: number, -- of a coal, the shimmer's band or the glint, as a share of the length
	spots: number?, -- coals
	sweep: number?, -- glint: the share of the period it moves
	low: number?, -- coals and shimmer: the heat at rest
}

-- How hot (0 to 1) the look is at `u`, time `t`: 0 shows the base color, 1 the bright one
function CosmeticMotion.heat(look: Heat, t: number, u: number): number
	if look.style == "coals" then
		local spots = math.max(1, math.floor(look.spots or 5))
		local low = look.low or 0
		local hot = 0
		for k = 0, spots - 1 do
			local center = (k + 0.5) / spots
			-- Each coal breathes on its own beat, so they never pulse together
			local beat = CosmeticMotion.pulse(t, look.period, 0.25, 1, k * 0.37)
			hot = math.max(hot, CosmeticMotion.bump(u, center, look.width) * beat)
		end
		return low + (1 - low) * hot
	elseif look.style == "shimmer" then
		-- A soft cold band drifting up and down the length
		local center = CosmeticMotion.pulse(t, look.period, 0, 1)
		local low = look.low or 0
		return low + (1 - low) * CosmeticMotion.bump(u, center, look.width)
	elseif look.style == "glint" then
		local at = CosmeticMotion.glintAt(t, look.period, look.sweep or 0.5, look.width)
		return if at then CosmeticMotion.bump(u, at, look.width) else 0
	end
	return 0
end

-- `count` points spread evenly from 0 to 1, at least 2
function CosmeticMotion.samples(count: number): { number }
	local n = math.max(2, math.floor(count))
	local list = table.create(n)
	for k = 0, n - 1 do
		list[k + 1] = k / (n - 1)
	end
	return list
end

-- A period no faster than `flashRate` rounds a second (EffectLevel's caps), so a pulse or glint can't strobe
function CosmeticMotion.safePeriod(period: number, flashRate: number): number
	if flashRate <= 0 then
		return math.huge
	end
	return math.max(period, 1 / flashRate)
end

-- A small deterministic wobble in [-1, 1], changing `rate` times a second: the electric trail's crackle. Positions
-- only, never brightness.
function CosmeticMotion.jitter(t: number, rate: number, seed: number): number
	local step = math.floor(t * rate)
	local x = math.sin(step * 12.9898 + seed * 78.233) * 43758.5453
	return (x - math.floor(x)) * 2 - 1
end

-- How many of `count` pieces a burst gets at this screen's level: `particles` of `full`, at least 1 while count > 0
function CosmeticMotion.share(count: number, particles: number, full: number): number
	if count <= 0 then
		return 0
	end
	return math.max(1, math.floor(count * math.clamp(particles / math.max(full, 1), 0, 1) + 0.5))
end

return CosmeticMotion
