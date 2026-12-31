--!strict
-- The numbers behind the game-feel effects (Client/FeelDraw, Client/GameFeel), with no Roblox services, so Lune tests
-- them (tests/feelmaths.spec.luau): how strong a hit or a strike looks from its speed, how many pieces a burst may
-- use under the screen's caps (Client/EffectLevel), how many effects may play at once, and the flash limit. Display
-- only: nothing here touches a ball.

local FeelMaths = {}

-- How strong a hit at `share` of full-power speed looks, 0 to 1: nothing under `from`, rising to 1 at full power and
-- staying there for the break and Power Shots (which `big` tells apart)
function FeelMaths.intensity(share: number, from: number): number
	if share ~= share or share < from then
		return 0
	end
	if from >= 1 then
		return 1
	end
	return math.min((share - from) / (1 - from), 1)
end

-- Whether a hit or strike is faster than a normal full-power shot: only the break and Power Shots past 100% are
function FeelMaths.big(share: number, margin: number): boolean
	return share > 1 + margin
end

-- How many pieces a burst draws: `least` at no intensity up to `most` at full, never more than the screen's particle
-- cap, never below 0
function FeelMaths.pieces(least: number, most: number, intensity: number, cap: number): number
	local wanted = least + (most - least) * math.clamp(intensity, 0, 1)
	return math.max(0, math.min(math.round(wanted), math.floor(cap)))
end

-- What a cue strike shows: "break" for the first shot of a rack, "power" for a strike past full power (Power Shot),
-- "puff" for any other, or "none" for one too soft to notice
export type Strike = "break" | "power" | "puff" | "none"
function FeelMaths.strike(share: number, isBreak: boolean, softest: number, margin: number): Strike
	if isBreak then
		return "break" :: Strike
	elseif FeelMaths.big(share, margin) then
		return "power" :: Strike
	elseif share >= softest then
		return "puff" :: Strike
	end
	return "none" :: Strike
end

-- A count of effects playing at once, kept under a cap read fresh each time (EffectLevel's `effects`)
export type Slots = { live: number }
function FeelMaths.slots(): Slots
	return { live = 0 }
end
-- Takes a slot, or says no when `cap` are already playing
function FeelMaths.take(slots: Slots, cap: number): boolean
	if slots.live >= cap then
		return false
	end
	slots.live += 1
	return true
end
function FeelMaths.give(slots: Slots)
	slots.live = math.max(0, slots.live - 1)
end

-- The photosensitive rule: whether one more flash may start at `now` (seconds) when `rate` a second are allowed,
-- given the times of the flashes before it (kept to the last second, in place). Records it when allowed.
function FeelMaths.flash(history: { number }, now: number, rate: number): boolean
	local i = 1
	while i <= #history do
		if now - history[i] >= 1 then
			table.remove(history, i)
		else
			i += 1
		end
	end
	if #history >= math.floor(rate) then
		return false
	end
	table.insert(history, now)
	return true
end

-- Whether a table's effects play on this screen: always at the player's own table (`here`), otherwise only within
-- `within` studs of the camera (`distance` nil: unknown, so no)
function FeelMaths.near(here: boolean, distance: number?, within: number): boolean
	return here or (distance ~= nil and distance == distance and distance <= within)
end

-- Ties delayed effect pieces to the state they were scheduled in: each table's generation, bumped when it's cleared
-- (a rack, a reset, the table going). A delay checks `current` against the one it captured.
export type Generations = { [any]: number }
function FeelMaths.generation(gens: Generations, key: any): number
	return gens[key] or 0
end
function FeelMaths.bump(gens: Generations, key: any)
	gens[key] = (gens[key] or 0) + 1
end

-- Whether `text` ends with `tail`
function FeelMaths.endsWith(text: string, tail: string): boolean
	return #tail > 0 and string.sub(text, -#tail) == tail
end

-- A part of a ring of `count` pieces round a point, `index` from 1: the angle it sits at, in radians, starting at
-- `offset`, evenly spread
function FeelMaths.around(index: number, count: number, offset: number): number
	return offset + (index - 1) / math.max(count, 1) * 2 * math.pi
end

-- Where along the rails' loop a point `share` of the way round sits, for a run round a table `length` by `width`
-- (table space, centred, x along the length): starting at the middle of the top long side and going round
function FeelMaths.railPoint(share: number, length: number, width: number): (number, number)
	local half, side = length / 2, width / 2
	local loop = 2 * (length + width)
	local d = (share % 1) * loop
	-- From the top middle (0, -side) rightwards
	if d < half then
		return d, -side
	end
	d -= half
	if d < width then
		return half, -side + d
	end
	d -= width
	if d < length then
		return half - d, side
	end
	d -= length
	if d < width then
		return -half, side - d
	end
	d -= width
	return -half + d, -side
end

return FeelMaths
