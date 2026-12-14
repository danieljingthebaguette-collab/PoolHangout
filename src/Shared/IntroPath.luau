--!strict
-- The opening's flight (Client/Intro): where the camera is and what it looks at, second by second, from
-- Config.Intro.Keys. Pure, so Lune can check the flight keeps clear of every building and the tower
-- (tests/intropath.spec.luau). Points are plain { x, y, z } in world studs.

local CityLayout = require("./CityLayout")
local Config = require("./Config")

local IntroPath = {}

export type Point = { x: number, y: number, z: number }

type Key = { t: number, at: Point, look: Point }

local keys: { Key }? = nil

local function resolve(): { Key }
	if keys then
		return keys
	end
	local street, deck = CityLayout.streetY(), Config.Lodge.FloorTop
	local made: { Key } = {}
	for _, key in Config.Intro.Keys do
		local base = if key.from == "street" then street else deck
		table.insert(made, {
			t = key.t,
			at = { x = key.at[1], y = base + key.at[2], z = key.at[3] },
			look = { x = key.look[1], y = base + key.look[2], z = key.look[3] },
		})
	end
	keys = made
	return made
end

-- Catmull-Rom through p1 and p2 at u (0 to 1), with p0 and p3 as their neighbours
local function catmull(p0: Point, p1: Point, p2: Point, p3: Point, u: number): Point
	local u2, u3 = u * u, u * u * u
	local function axis(a: number, b: number, c: number, d: number): number
		return 0.5 * ((2 * b) + (-a + c) * u + (2 * a - 5 * b + 4 * c - d) * u2 + (-a + 3 * b - 3 * c + d) * u3)
	end
	return {
		x = axis(p0.x, p1.x, p2.x, p3.x),
		y = axis(p0.y, p1.y, p2.y, p3.y),
		z = axis(p0.z, p1.z, p2.z, p3.z),
	}
end

-- The flight's length in seconds
function IntroPath.duration(): number
	local all = resolve()
	return all[#all].t
end

-- Where the camera is and what it looks at `t` seconds in (clamped to the flight). The whole flight eases in at the
-- start and out at the end, so it never jolts
function IntroPath.at(t: number): (Point, Point)
	local all = resolve()
	local total = all[#all].t
	local s = math.clamp(t / total, 0, 1)
	-- Smoothstep on the flight's clock: slow off the street, slow into the reveal
	local eased = s * s * (3 - 2 * s) * total
	local i = 1
	while i < #all - 1 and all[i + 1].t <= eased do
		i += 1
	end
	local a, b = all[i], all[i + 1]
	local before, after = all[math.max(i - 1, 1)], all[math.min(i + 2, #all)]
	local u = if b.t > a.t then math.clamp((eased - a.t) / (b.t - a.t), 0, 1) else 1
	return catmull(before.at, a.at, b.at, after.at, u), catmull(before.look, a.look, b.look, after.look, u)
end

-- How far a point is from a box (0 inside it)
local function boxDistance(
	p: Point,
	minX: number,
	maxX: number,
	minY: number,
	maxY: number,
	minZ: number,
	maxZ: number
): number
	local dx = math.max(minX - p.x, 0, p.x - maxX)
	local dy = math.max(minY - p.y, 0, p.y - maxY)
	local dz = math.max(minZ - p.z, 0, p.z - maxZ)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- The flight's closest approach to any building or the tower, and when it happens
function IntroPath.clearance(samples: number): (number, number)
	local street = CityLayout.streetY()
	local deck = CityLayout.deck()
	local buildings = CityLayout.buildings()
	local total = IntroPath.duration()
	local least, when = math.huge, 0
	for n = 0, samples do
		local t = total * n / samples
		local p = IntroPath.at(t)
		-- The tower, from the street to the deck's top
		local d = boxDistance(p, deck.minX, deck.maxX, street, Config.Lodge.FloorTop, deck.minZ, deck.maxZ)
		for _, b in buildings do
			local near = boxDistance(
				p,
				b.x - b.width / 2,
				b.x + b.width / 2,
				street,
				street + b.height + 3, -- roof kit and a margin
				b.z - b.depth / 2,
				b.z + b.depth / 2
			)
			d = math.min(d, near)
		end
		if d < least then
			least, when = d, t
		end
	end
	return least, when
end

-- How much of the screen each building fills at its biggest during the flight, as a share of the screen's height
-- (0 when it's never in view), keyed by its index in CityLayout.buildings(). A building counts while any of its
-- bounding sphere is inside a cone round the view's centre `fieldOfView` degrees across (the screen's diagonal), and
-- its share is the sphere's angular size over the vertical field of view. Rough on purpose: it ranks buildings for
-- detail (Shared/CityDetail), it doesn't draw anything
function IntroPath.coverage(samples: number, fieldOfView: number, aspect: number): { [number]: number }
	local street = CityLayout.streetY()
	local buildings = CityLayout.buildings()
	local total = IntroPath.duration()
	local vertical = math.rad(fieldOfView)
	local halfDiagonal = math.atan(math.tan(vertical / 2) * math.sqrt(1 + aspect * aspect))
	local shares: { [number]: number } = {}
	for n = 0, samples do
		local p, look = IntroPath.at(total * n / samples)
		local fx, fy, fz = look.x - p.x, look.y - p.y, look.z - p.z
		local fl = math.sqrt(fx * fx + fy * fy + fz * fz)
		fx, fy, fz = fx / fl, fy / fl, fz / fl
		for i, b in buildings do
			local cy = street + b.height / 2
			local dx, dy, dz = b.x - p.x, cy - p.y, b.z - p.z
			local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
			local radius = 0.5 * math.sqrt(b.width * b.width + b.depth * b.depth + b.height * b.height)
			local angular = if distance <= radius then math.pi else 2 * math.asin(radius / distance)
			local off = math.acos(math.clamp((dx * fx + dy * fy + dz * fz) / distance, -1, 1))
			if off - angular / 2 < halfDiagonal then
				local share = math.min(angular / vertical, 1)
				if share > (shares[i] or 0) then
					shares[i] = share
				end
			end
		end
	end
	return shares
end

return IntroPath
