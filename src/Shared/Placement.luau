--!strict
-- Where the storyboard's placement abilities may go on the table (docs/ABILITIES.md), in table space. Pure, so Lune
-- tests it, and the same answer on the server and every screen: the screen previews it under the mouse, the server
-- works it out again from the same mouse point (a client only sends where it pointed) and keeps its own answer.

local Config = require("./Config")
local Geometry = require("./Physics/Geometry")

local Placement = {}

-- A Spring Pad on a cushion: `rail` is an index into the layout's rails (1–6, the six cushions between pockets),
-- `from` and `to` the fractions along it that the pad covers, (x, y) its middle on the cushion's face, (nx, ny) the
-- cushion's normal into the table. `valid` false, with `why` in words for the player, when it can't go there.
export type CushionSpot = {
	rail: number,
	from: number,
	to: number,
	x: number,
	y: number,
	nx: number,
	ny: number,
	valid: boolean,
	why: string?,
}
-- A pad already on the table, as Placement needs it
export type Placed = { rail: number, from: number, to: number }

-- Where a pad sits, to draw it: its middle on the cushion's face (x, y), the normal into the table (nx, ny), the
-- direction along the cushion (ax, ay) and its length in studs
function Placement.frame(
	tableParams: Geometry.TableParams,
	pad: Placed
): { x: number, y: number, nx: number, ny: number, ax: number, ay: number, length: number }?
	local rail = Geometry.build(tableParams).rails[pad.rail]
	if not rail then
		return nil
	end
	local ex, ey = rail.bx - rail.ax, rail.by - rail.ay
	local railLength = math.sqrt(ex * ex + ey * ey)
	local mid = (pad.from + pad.to) / 2
	local nx, ny = 0, 0
	if ey == 0 then
		ny = if rail.ay > 0 then -1 else 1
	else
		nx = if rail.ax > 0 then -1 else 1
	end
	return {
		x = rail.ax + ex * mid,
		y = rail.ay + ey * mid,
		nx = nx,
		ny = ny,
		ax = ex / railLength,
		ay = ey / railLength,
		length = (pad.to - pad.from) * railLength,
	}
end

-- The nearest cushion to (x, y), and the pad centred on the point of it nearest (x, y), the storyboard's "the outline
-- goes to the closest point on the wall relative to your mouse". It must fit whole on that cushion with
-- PocketClearance to spare at both ends (so it never covers a pocket's mouth) and not overlap a pad already there.
-- Nil only for a point that isn't a finite number.
function Placement.cushion(tableParams: Geometry.TableParams, x: number, y: number, placed: { Placed }?): CushionSpot?
	if not (x == x and y == y and math.abs(x) < math.huge and math.abs(y) < math.huge) then
		return nil
	end
	local layout = Geometry.build(tableParams)
	local radius = tableParams.BallRadius
	local config = Config.Abilities.SpringPad
	local best: number?, bestSq, bestAlong = nil, math.huge, 0
	for index, rail in layout.rails do
		local ex, ey = rail.bx - rail.ax, rail.by - rail.ay
		local along = math.clamp(((x - rail.ax) * ex + (y - rail.ay) * ey) / (ex * ex + ey * ey), 0, 1)
		local dx, dy = x - (rail.ax + ex * along), y - (rail.ay + ey * along)
		if dx * dx + dy * dy < bestSq then
			best, bestSq, bestAlong = index, dx * dx + dy * dy, along
		end
	end
	local index = best :: number
	local rail = layout.rails[index]
	local ex, ey = rail.bx - rail.ax, rail.by - rail.ay
	local length = math.sqrt(ex * ex + ey * ey)
	local half = config.Length * radius / 2 / length
	local clearance = config.PocketClearance * radius / length
	local from, to = bestAlong - half, bestAlong + half
	-- The cushion's normal into the table: long cushions lie along y = ±halfWidth, short ones along x = ±halfLength
	local nx, ny = 0, 0
	if ey == 0 then
		ny = if rail.ay > 0 then -1 else 1
	else
		nx = if rail.ax > 0 then -1 else 1
	end
	local spot: CushionSpot = {
		rail = index,
		from = from,
		to = to,
		x = rail.ax + ex * bestAlong,
		y = rail.ay + ey * bestAlong,
		nx = nx,
		ny = ny,
		valid = true,
	}
	if from < clearance or to > 1 - clearance then
		spot.valid, spot.why = false, "Too close to a pocket"
	else
		for _, pad in (placed or {}) :: { Placed } do
			if pad.rail == index and from < pad.to and to > pad.from then
				spot.valid, spot.why = false, "There's a pad there already"
				break
			end
		end
	end
	return spot
end

return Placement
