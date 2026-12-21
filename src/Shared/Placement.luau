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

-- A Barrier on the felt (development): its centre line from (ax, ay) to (bx, by), centred on (x, y) and turned to
-- step `turn` of Config.Abilities.Barrier.Turns. `valid` false, with `why`, when it can't go there.
export type BarrierSpot = {
	ax: number,
	ay: number,
	bx: number,
	by: number,
	x: number,
	y: number,
	turn: number,
	valid: boolean,
	why: string?,
}
-- A round area (Vortex, Freeze Space) centred on (x, y)
export type AreaSpot = { x: number, y: number, valid: boolean, why: string? }

local function finite(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

-- The distance from (px, py) to the segment (ax, ay)–(bx, by)
local function toSegment(px: number, py: number, ax: number, ay: number, bx: number, by: number): number
	local ex, ey = bx - ax, by - ay
	local lengthSq = ex * ex + ey * ey
	local along = if lengthSq > 0 then math.clamp(((px - ax) * ex + (py - ay) * ey) / lengthSq, 0, 1) else 0
	local dx, dy = px - (ax + ex * along), py - (ay + ey * along)
	return math.sqrt(dx * dx + dy * dy)
end

-- The direction of turn step `turn`: Turns equal steps round a half turn, from along the table's length
function Placement.barrierDirection(turn: number): (number, number)
	local angle = turn * math.pi / Config.Abilities.Barrier.Turns
	return math.cos(angle), math.sin(angle)
end

-- A barrier centred on (x, y) at turn step `turn`. It must lie wholly on the felt, keep PocketClearance from every
-- pocket's mouth and Clearance from every ball still on the table (so no ball starts inside it), and not touch a
-- barrier already there. `balls` are { x, y, pocket? }; `barriers` are the ones on the table.
function Placement.barrier(
	tableParams: Geometry.TableParams,
	x: unknown,
	y: unknown,
	turn: unknown,
	balls: { { x: number, y: number, pocket: number? } },
	barriers: { { ax: number, ay: number, bx: number, by: number } }?
): BarrierSpot?
	local config = Config.Abilities.Barrier
	if not (finite(x) and finite(y)) then
		return nil
	end
	local step = if finite(turn) then math.floor(turn :: number) % config.Turns else 0
	local cx, cy = x :: number, y :: number
	local radius = tableParams.BallRadius
	local half = config.Thickness * radius / 2
	local dx, dy = Placement.barrierDirection(step)
	local reach = config.Length * radius / 2
	local spot: BarrierSpot = {
		ax = cx - dx * reach,
		ay = cy - dy * reach,
		bx = cx + dx * reach,
		by = cy + dy * reach,
		x = cx,
		y = cy,
		turn = step,
		valid = true,
	}
	local halfLength, halfWidth = tableParams.Length / 2, tableParams.Width / 2
	for _, point in { { spot.ax, spot.ay }, { spot.bx, spot.by } } do
		if math.abs(point[1]) + half > halfLength or math.abs(point[2]) + half > halfWidth then
			spot.valid, spot.why = false, "Keep it on the table"
			return spot
		end
	end
	for _, pocket in Geometry.build(tableParams).pockets do
		local reachOut = pocket.radius + config.PocketClearance * radius + half
		if toSegment(pocket.x, pocket.y, spot.ax, spot.ay, spot.bx, spot.by) < reachOut then
			spot.valid, spot.why = false, "Too close to a pocket"
			return spot
		end
	end
	for _, ball in balls do
		if
			not ball.pocket
			and toSegment(ball.x, ball.y, spot.ax, spot.ay, spot.bx, spot.by)
				< radius + half + config.Clearance * radius
		then
			spot.valid, spot.why = false, "It can't go on a ball"
			return spot
		end
	end
	for _, other in (barriers or {}) :: { { ax: number, ay: number, bx: number, by: number } } do
		-- Two straight segments come closest at an end of one of them, unless they cross
		local gap = math.min(
			toSegment(spot.ax, spot.ay, other.ax, other.ay, other.bx, other.by),
			toSegment(spot.bx, spot.by, other.ax, other.ay, other.bx, other.by),
			toSegment(other.ax, other.ay, spot.ax, spot.ay, spot.bx, spot.by),
			toSegment(other.bx, other.by, spot.ax, spot.ay, spot.bx, spot.by)
		)
		local function side(px: number, py: number, ax: number, ay: number, bx: number, by: number): number
			return (bx - ax) * (py - ay) - (by - ay) * (px - ax)
		end
		local crosses = side(spot.ax, spot.ay, other.ax, other.ay, other.bx, other.by)
					* side(spot.bx, spot.by, other.ax, other.ay, other.bx, other.by)
				< 0
			and side(other.ax, other.ay, spot.ax, spot.ay, spot.bx, spot.by)
					* side(other.bx, other.by, spot.ax, spot.ay, spot.bx, spot.by)
				< 0
		if crosses or gap < 2 * half then
			spot.valid, spot.why = false, "There's a barrier there already"
			return spot
		end
	end
	return spot
end

-- What ball in hand shows while the cue ball is held against a barrier
Placement.IN_BARRIER = "Can't put the cue ball in a barrier"

-- Whether a ball centred on (x, y) would be clear of every barrier, so ball in hand can't put the cue ball inside one
function Placement.clearOfBarriers(
	tableParams: Geometry.TableParams,
	x: number,
	y: number,
	barriers: { { ax: number, ay: number, bx: number, by: number } }
): boolean
	local reach = tableParams.BallRadius * (1 + Config.Abilities.Barrier.Thickness / 2)
	for _, barrier in barriers do
		if toSegment(x, y, barrier.ax, barrier.ay, barrier.bx, barrier.by) < reach then
			return false
		end
	end
	return true
end

-- A round area `radiusInRadii` ball radii across the middle, centred on (x, y): its centre must be on the felt, and
-- its edge `pocketClearance` ball radii from every pocket's mouth when that's more than 0
function Placement.area(
	tableParams: Geometry.TableParams,
	x: unknown,
	y: unknown,
	radiusInRadii: number,
	pocketClearance: number
): AreaSpot?
	if not (finite(x) and finite(y)) then
		return nil
	end
	local cx, cy = x :: number, y :: number
	local spot: AreaSpot = { x = cx, y = cy, valid = true }
	if math.abs(cx) > tableParams.Length / 2 or math.abs(cy) > tableParams.Width / 2 then
		spot.valid, spot.why = false, "Keep it on the table"
	elseif pocketClearance > 0 then
		local radius = tableParams.BallRadius
		for _, pocket in Geometry.build(tableParams).pockets do
			local dx, dy = cx - pocket.x, cy - pocket.y
			local reach = (radiusInRadii + pocketClearance) * radius + pocket.radius
			if dx * dx + dy * dy < reach * reach then
				spot.valid, spot.why = false, "Too close to a pocket"
				break
			end
		end
	end
	return spot
end

return Placement
