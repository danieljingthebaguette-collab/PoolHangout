--!strict
-- The Christmas season's building pieces, made on this screen only (Client/Season): snow resting on a part's top
-- face, evergreens built as stacked pyramids with snow on each tier, Christmas trees with ornaments, lights and a
-- star, presents, wreaths and strings of lights. Every part is anchored and takes no collisions, rays or touches
-- unless asked, so the pool, the characters and the cameras ignore it. Looks from Theme.Winter and Theme.Christmas,
-- amounts from Config.Season.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)

local WinterKit = {}

-- Parts made so far, for the builders' per-frame budgets
WinterKit.count = 0

local MATTE = Enum.Material.SmoothPlastic

function WinterKit.part(
	parent: Instance,
	cframe: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = material or MATTE
	p.Color = color
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cframe
	p.Parent = parent
	WinterKit.count += 1
	return p
end

-- A number in [0, 1) from a seed and a salt: the same on every screen and every run
function WinterKit.roll(seed: number, salt: number): number
	local h = (math.floor(seed) % 2147483647 + salt * 7919) % 2147483647
	for _ = 1, 3 do
		h = (h * 48271) % 2147483647
	end
	return (h % 100003) / 100003
end

-- Snow ------------------------------------------------------------------------------------------------------------------

export type SnowStyle = {
	detail: boolean?, -- a softer two-step edge, and drifts on wide tops
	color: Color3?,
	minWidth: number?, -- narrower tops get none (Config.Season.SnowMinWidth otherwise)
	thickness: number?, -- a fixed depth instead of one from the top's size
}

-- Which of a part's local axes points most nearly up, and which way: nil when none is within about 45° of up, so a
-- wall or an underside never gets snow
local function upAxis(cframe: CFrame): (Vector3?, number)
	local best: Vector3? = nil
	local bestDot = 0.7
	local sign = 1
	for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
		local world = cframe:VectorToWorldSpace(axis)
		if math.abs(world.Y) > bestDot then
			best = axis
			bestDot = math.abs(world.Y)
			sign = if world.Y > 0 then 1 else -1
		end
	end
	return best, sign
end

-- Lays snow on a part's top face: a slab inset from the edges (so no side shares the part's face), deeper on wider
-- tops and varied per part, with (in `detail`) a thinner, wider shade layer under it for a soft stepped edge and
-- drifts heaped toward the downwind side of wide flat tops. Blocks and upright cylinders; tilted blocks too (the snow
-- lies on the tilted face). Returns how many parts it made
function WinterKit.snowOn(p: BasePart, parent: Instance, seed: number, style: SnowStyle?): number
	local season = Config.Season
	local winter = Theme.Winter
	local options: SnowStyle = style or {}
	if not p:IsA("Part") then
		return 0
	end
	local shape = p.Shape
	if shape ~= Enum.PartType.Block and shape ~= Enum.PartType.Cylinder then
		return 0
	end
	local axis, sign = upAxis(p.CFrame)
	if not axis then
		return 0
	end
	-- A cylinder only holds snow on an upright end
	if shape == Enum.PartType.Cylinder and axis ~= Vector3.xAxis then
		return 0
	end
	local size = p.Size
	local along = (size * axis).Magnitude -- the part's size along its up axis
	local across = size - axis * along -- the top face's two sizes, the up axis zeroed
	local a = if axis == Vector3.xAxis then size.Y else size.X
	local b = if axis == Vector3.zAxis then size.Y else size.Z
	local narrow = math.min(a, b)
	if narrow < (options.minWidth or season.SnowMinWidth) then
		return 0
	end
	local r = WinterKit.roll(seed, 1)
	local depth = options.thickness
		or (season.SnowThin + (season.SnowThick - season.SnowThin) * math.clamp((narrow - 1) / 30, 0, 1))
			* (0.7 + 0.6 * r)
	local inset = math.clamp(narrow * 0.06, 0.04, 0.6)
	local color = options.color or winter.Snow
	local made = 0
	-- A slab on the top face, `grow` studs in from the edges, `thick` deep, with its foot `lift` above the face
	local function slab(grow: number, thick: number, lift: number, tint: Color3, offset: Vector3?, scale: Vector3?)
		local sizeAcross = across - (Vector3.one - axis) * grow * 2
		if scale then
			sizeAcross *= scale
		end
		local slabSize = sizeAcross + axis * thick
		local centre = axis * sign * (along / 2 + lift + thick / 2) + (offset or Vector3.zero)
		local snow = WinterKit.part(parent, p.CFrame * CFrame.new(centre), slabSize, tint, MATTE, shape)
		snow.Name = "Snow"
		made += 1
	end
	if options.detail and narrow >= 3 then
		-- The soft edge: a thin shade step just inside the edge, the main layer stepping in again above it
		slab(inset * 0.5, depth * 0.45, 0, winter.SnowShade)
		slab(inset * 1.6, depth * 0.6, depth * 0.45, color)
	else
		slab(inset, depth, 0, color)
	end
	-- Drifts on wide flat tops: low heaps against the downwind edge (the wind blows toward +X and +Z)
	if options.detail and shape == Enum.PartType.Block and a >= season.SnowWideRoof and b >= season.SnowWideRoof then
		local downwind = p.CFrame:VectorToObjectSpace(Vector3.new(1, 0, 0.5).Unit)
		local tangentA = if axis == Vector3.xAxis then Vector3.yAxis else Vector3.xAxis
		local tangentB = if axis == Vector3.zAxis then Vector3.yAxis else Vector3.zAxis
		local towardA = if downwind:Dot(tangentA) >= 0 then 1 else -1
		local drifts = 1 + math.floor(WinterKit.roll(seed, 2) * season.SnowDrifts)
		for n = 1, drifts do
			local wide = a * (0.25 + 0.2 * WinterKit.roll(seed, 10 + n))
			local deep = b * (0.12 + 0.18 * WinterKit.roll(seed, 20 + n))
			local spot = (WinterKit.roll(seed, 30 + n) - 0.5) * (b - deep - inset * 4)
			local heap = depth * (1.4 + WinterKit.roll(seed, 40 + n))
			local offset = tangentA * towardA * (a / 2 - inset * 2 - wide / 2) + tangentB * spot
			local driftSize = tangentA * wide + tangentB * deep + axis * heap
			local centre = axis * sign * (along / 2 + heap / 2) + offset
			local drift = WinterKit.part(parent, p.CFrame * CFrame.new(centre), driftSize, color, MATTE)
			drift.Name = "Snow"
			made += 1
		end
	end
	return made
end

-- Evergreens ------------------------------------------------------------------------------------------------------------

-- Which corner of a CornerWedgePart its peak stands over, in its own x and z (-1 or +1): measured in Studio
local PEAK_X, PEAK_Z = 1, -1

-- A square pyramid from four corner wedges, its base's centre at `base` (turned with it), each wedge a quarter whose
-- peak meets the others' over the middle
function WinterKit.pyramid(parent: Instance, base: CFrame, width: number, height: number, color: Color3): { BasePart }
	local made: { BasePart } = {}
	local q = width / 2
	for _, quarter in { { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } } do
		local sx, sz = quarter[1], quarter[2]
		-- The wedge's peak must point at the pyramid's middle: toward (-sx, -sz) from this quarter's centre. Of the four
		-- quarter turns, take the one that carries the wedge's own peak corner there
		local turn = CFrame.new()
		for k = 0, 3 do
			local t = CFrame.Angles(0, math.rad(90 * k), 0)
			local corner = t:VectorToWorldSpace(Vector3.new(PEAK_X, 0, PEAK_Z))
			if math.abs(corner.X + sx) < 0.01 and math.abs(corner.Z + sz) < 0.01 then
				turn = t
				break
			end
		end
		local wedge = Instance.new("CornerWedgePart")
		wedge.Anchored = true
		wedge.CanCollide = false
		wedge.CanQuery = false
		wedge.CanTouch = false
		wedge.CastShadow = false
		wedge.Material = MATTE
		wedge.Color = color
		wedge.Size = Vector3.new(q, height, q)
		wedge.CFrame = base * CFrame.new(sx * q / 2, height / 2, sz * q / 2) * turn
		wedge.Parent = parent
		WinterKit.count += 1
		table.insert(made, wedge)
	end
	return made
end

export type TreeSpec = {
	x: number,
	z: number,
	bottom: number,
	height: number,
	seed: number,
	lit: boolean,
	decorated: boolean,
	tiers: number?, -- fewer for a simple, distant tree
	width: number?, -- the lowest tier's width (about 0.45 of the height otherwise)
	snow: boolean?, -- snow on the tiers (on by default)
	shadow: boolean?,
}

-- Where on a tier's sloped face a point `up` (0 at its foot, 1 at its tip) and `side` (-1 to 1 across) sits, on face
-- `face` (0 to 3), standing `out` studs off the face
local function onTier(
	base: CFrame,
	width: number,
	height: number,
	face: number,
	up: number,
	side: number,
	out: number
): Vector3
	local half = width / 2 * (1 - up)
	local normal = CFrame.Angles(0, math.rad(90 * face), 0):VectorToWorldSpace(Vector3.new(0, 0, 1))
	local tangent = Vector3.new(normal.Z, 0, -normal.X)
	local local_ = normal * (half + out) + tangent * side * half * 0.8 + Vector3.new(0, up * height, 0)
	return base:PointToWorldSpace(local_)
end

-- An evergreen: a trunk and `tiers` pyramids narrowing upward, each turned 45° from the one under it, with snow
-- resting on the upper part of every tier (a white pyramid sharing its tip, a hair larger). With `decorated`, red,
-- gold and cream ornaments, warm lights and a gold star; with `lit`, warm lights only. Parts go in `parent`; lights
-- and the star in `lights` when given (so they can be merged or twinkle apart). Returns the parts made
function WinterKit.tree(parent: Instance, spec: TreeSpec, lights: Instance?): number
	local winter = Theme.Winter
	local christmas = Theme.Christmas
	local start = WinterKit.count
	local glow = lights or parent
	local tiers = spec.tiers or 4
	local height = spec.height
	local width = spec.width or height * 0.45
	local trunkH = height * 0.12
	local trunk = WinterKit.part(
		parent,
		CFrame.new(spec.x, spec.bottom + trunkH / 2, spec.z),
		Vector3.new(width * 0.12, trunkH, width * 0.12),
		winter.Trunk
	)
	trunk.Name = "Trunk"
	trunk.CastShadow = spec.shadow == true
	local spin = math.rad(WinterKit.roll(spec.seed, 3) * 90)
	local tierH = (height - trunkH) * (if tiers <= 2 then 0.75 else 0.46)
	local step = if tiers > 1 then (height - trunkH - tierH) / (tiers - 1) else 0
	for t = 0, tiers - 1 do
		local share = t / math.max(tiers - 1, 1)
		local w = width * (1 - 0.62 * share) * (0.94 + 0.12 * WinterKit.roll(spec.seed, 50 + t))
		local h = tierH * (1 - 0.25 * share)
		local base = CFrame.new(spec.x, spec.bottom + trunkH + t * step, spec.z)
			* CFrame.Angles(0, spin + (if t % 2 == 1 then math.rad(45) else 0), 0)
		local green = winter.Needles[1 + (t + spec.seed) % #winter.Needles]
		for _, piece in WinterKit.pyramid(parent, base, w, h, green) do
			piece.CastShadow = spec.shadow == true
		end
		-- Snow on the tier's upper part: a white pyramid with the same tip, covering the top share of it
		if spec.snow ~= false then
			local cover = 0.32 + 0.14 * WinterKit.roll(spec.seed, 60 + t)
			local snowBase = base * CFrame.new(0, h * (1 - cover) - 0.02, 0)
			WinterKit.pyramid(parent, snowBase, w * cover * 1.06, h * cover + 0.06, winter.Snow)
		end
		-- Ornaments and lights on this tier's faces, fewer up high
		if spec.decorated or spec.lit then
			local count = math.max(2, math.floor((if spec.decorated then 7 else 4) * (1 - 0.5 * share)))
			for n = 1, count do
				local salt = t * 40 + n
				local face = math.floor(WinterKit.roll(spec.seed, 100 + salt) * 4)
				local up = 0.12 + 0.5 * WinterKit.roll(spec.seed, 200 + salt)
				local side = WinterKit.roll(spec.seed, 300 + salt) * 2 - 1
				if spec.decorated and n % 2 == 0 then
					local size = math.max(0.35, width * 0.05)
					local colors = christmas.Ornaments
					local ball = WinterKit.part(
						parent,
						CFrame.new(onTier(base, w, h, face, up, side, size * 0.25)),
						Vector3.one * size,
						colors[1 + (salt + spec.seed) % #colors],
						MATTE,
						Enum.PartType.Ball
					)
					ball.Name = "Ornament"
				else
					local bulb = WinterKit.part(
						glow,
						CFrame.new(onTier(base, w, h, face, up, side, 0.1)),
						Vector3.one * math.max(0.22, width * 0.025),
						if spec.decorated then christmas.Light else christmas.LightGold,
						Enum.Material.Neon
					)
					bulb.Name = "Bulb"
				end
			end
		end
	end
	-- A gold star: two thin squares turned 45° to each other, standing upright, on the tip
	if spec.decorated then
		local size = math.max(0.9, height * 0.07)
		local tip = Vector3.new(spec.x, spec.bottom + height + size * 0.35, spec.z)
		for _, yaw in { 0, 90 } do
			for _, roll in { 0, 45 } do
				local star = WinterKit.part(
					glow,
					CFrame.new(tip) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(0, 0, math.rad(roll)),
					Vector3.new(size * 0.7, size * 0.7, size * 0.12),
					christmas.Star,
					Enum.Material.Neon
				)
				star.Name = "Star"
			end
		end
	end
	return WinterKit.count - start
end

-- Small festive pieces ---------------------------------------------------------------------------------------------

-- A wrapped present standing on `bottom`: a box with a ribbon each way and a bow
function WinterKit.present(
	parent: Instance,
	x: number,
	bottom: number,
	z: number,
	size: Vector3,
	yaw: number,
	look: { box: Color3, ribbon: Color3 }
)
	local frame = CFrame.new(x, bottom, z) * CFrame.Angles(0, math.rad(yaw), 0)
	WinterKit.part(parent, frame * CFrame.new(0, size.Y / 2, 0), size, look.box).Name = "Present"
	local band = math.min(size.X, size.Z) * 0.16
	WinterKit.part(
		parent,
		frame * CFrame.new(0, size.Y / 2, 0),
		Vector3.new(band, size.Y + 0.04, size.Z + 0.04),
		look.ribbon
	).Name =
		"Ribbon"
	WinterKit.part(
		parent,
		frame * CFrame.new(0, size.Y / 2, 0),
		Vector3.new(size.X + 0.04, size.Y + 0.04, band),
		look.ribbon
	).Name =
		"Ribbon"
	for _, turn in { 35, -35 } do
		WinterKit.part(
			parent,
			frame * CFrame.new(0, size.Y + band * 0.5, 0) * CFrame.Angles(0, 0, math.rad(turn)),
			Vector3.new(band * 2.2, band * 1.1, band * 0.9),
			look.ribbon
		).Name =
			"Bow"
	end
end

-- A wreath facing `facing`, hung at `at`: a ring of evergreen blocks with a few berries and a red bow at its foot
function WinterKit.wreath(parent: Instance, at: Vector3, facing: Vector3, radius: number)
	local christmas = Theme.Christmas
	local frame = CFrame.lookAt(at, at + facing)
	local pieces = 12
	for n = 0, pieces - 1 do
		local angle = n / pieces * math.pi * 2
		local spot = frame
			* CFrame.new(math.cos(angle) * radius, math.sin(angle) * radius, 0)
			* CFrame.Angles(0, 0, angle)
		WinterKit.part(
			parent,
			spot * CFrame.Angles(math.rad(20), 0, 0),
			Vector3.new(radius * 0.7, radius * 0.42, radius * 0.4),
			christmas.Garland
		).Name =
			"Wreath"
		if n % 3 == 1 then
			WinterKit.part(
				parent,
				spot * CFrame.new(0, 0, -radius * 0.22),
				Vector3.one * radius * 0.16,
				christmas.Red,
				MATTE,
				Enum.PartType.Ball
			).Name =
				"Berry"
		end
	end
	for _, turn in { 30, -30 } do
		WinterKit.part(
			parent,
			frame * CFrame.new(0, -radius, -radius * 0.25) * CFrame.Angles(0, 0, math.rad(turn)),
			Vector3.new(radius * 0.55, radius * 0.28, radius * 0.12),
			christmas.Red
		).Name =
			"Bow"
	end
end

-- A garland from `from` to `to`, sagging `sag` studs in the middle: evergreen blocks turned every which way, with an
-- ornament every `every` studs. Returns the points along it, for hanging lights
function WinterKit.garland(
	parent: Instance,
	from: Vector3,
	to: Vector3,
	sag: number,
	every: number,
	seed: number
): { Vector3 }
	local christmas = Theme.Christmas
	local length = (to - from).Magnitude
	local count = math.max(2, math.floor(length / 0.9))
	local points: { Vector3 } = {}
	local nextBall = every / 2
	for n = 0, count do
		local t = n / count
		local at = from:Lerp(to, t) - Vector3.new(0, sag * 4 * t * (1 - t), 0)
		table.insert(points, at)
		local turn = CFrame.Angles(
			math.rad(WinterKit.roll(seed, n) * 90),
			math.rad(WinterKit.roll(seed, n + 500) * 90),
			math.rad(WinterKit.roll(seed, n + 900) * 90)
		)
		WinterKit.part(parent, CFrame.new(at) * turn, Vector3.new(0.75, 0.5, 0.55), christmas.Garland).Name = "Garland"
		if t * length >= nextBall then
			nextBall += every
			local colors = christmas.Ornaments
			WinterKit.part(
				parent,
				CFrame.new(at - Vector3.new(0, 0.45, 0)),
				Vector3.one * 0.42,
				colors[1 + n % #colors],
				MATTE,
				Enum.PartType.Ball
			).Name =
				"Ornament"
		end
	end
	return points
end

return WinterKit
