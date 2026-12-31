--!strict
-- Which table the floor arrows lead to, and where the arrows go, with no Roblox services, so Lune tests it
-- (tests/opentable.spec.luau). FloorArrows draws them.

local OpenTable = {}

export type TableInfo = { number: number, status: string, joined: number, seats: number, x: number, z: number }
export type PathLook = { Start: number, Stop: number, Gap: number, Count: number }
export type Spot = { x: number, z: number, shown: number }

-- The nearest table anyone can join from (x, z), or nil: an open one with a seat left, or if there's none, a game with
-- a free seat. `current` (a table's number) is kept until another is `margin` studs nearer, so standing between two
-- never flips the arrows back and forth; a tie goes to the lower number.
function OpenTable.nearest(tables: { TableInfo }, x: number, z: number, current: number?, margin: number): TableInfo?
	local best: TableInfo? = nil
	local bestAway, bestOpen = math.huge, false
	for _, info in tables do
		local open = info.status == "open" and info.joined < info.seats
		if not open and info.status ~= "seat" then
			continue
		end
		local away = math.sqrt((info.x - x) ^ 2 + (info.z - z) ^ 2)
		if info.number == current then
			away -= margin
		end
		local better
		if open ~= bestOpen then
			better = open
		elseif away ~= bestAway then
			better = away < bestAway
		else
			better = best == nil or info.number < best.number
		end
		if best == nil or better then
			best, bestAway, bestOpen = info, away, open
		end
	end
	return best
end

-- The floor's height under each place the arrows pass, measured once per `cell` studs square and then remembered, so
-- arrows marching over the same floor don't look for it every frame. What's remembered is dropped after `seconds`, and
-- when the player's height changes by more than `level` (another floor). `measure` returns nil where there's none.
export type Floors = { at: (x: number, z: number, height: number, now: number) -> number? }
function OpenTable.floors(
	cell: number,
	seconds: number,
	level: number,
	measure: (x: number, z: number) -> number?
): Floors
	local known: { [string]: number } = {} -- NONE where there's no floor
	local NONE = -math.huge
	local freshUntil, knownHeight = -math.huge, 0
	return {
		at = function(x: number, z: number, height: number, now: number): number?
			if now >= freshUntil or math.abs(height - knownHeight) > level then
				table.clear(known)
				freshUntil = now + seconds
				knownHeight = height
			end
			local key = `{math.floor(x / cell)},{math.floor(z / cell)}`
			local found: number = known[key] or measure(x, z) or NONE
			known[key] = found
			return if found ~= NONE then found else nil
		end,
	}
end

-- Where the arrows are along the straight line from (x, z) to the table at (toX, toZ): up to Count of them, Gap apart
-- from Start studs out, none within Stop of the table's middle. `march`, 0 to 1, slides them all one Gap along, and
-- `shown`, 0 to 1, fades the first in and the last out, so the slide never jumps.
function OpenTable.path(x: number, z: number, toX: number, toZ: number, march: number, look: PathLook): { Spot }
	local dx, dz = toX - x, toZ - z
	local away = math.sqrt(dx * dx + dz * dz)
	local spots: { Spot } = {}
	if away < 1e-6 then
		return spots
	end
	local finish = math.min(look.Start + look.Count * look.Gap, away - look.Stop)
	for i = 0, look.Count - 1 do
		local along = look.Start + (i + march) * look.Gap
		if along < finish then
			local shown = math.min((along - look.Start) / look.Gap, (finish - along) / look.Gap, 1)
			table.insert(spots, { x = x + dx / away * along, z = z + dz / away * along, shown = shown })
		end
	end
	return spots
end

return OpenTable
