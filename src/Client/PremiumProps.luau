--!strict
-- The premium environment's props (Client/PremiumLook, Theme.Premium.Props; 2026-12-27, waiting on Daniel's OK):
-- rounded foliage in place of the deck's faceted leaf blocks, a bark trunk with branches, a planter's coping and soil,
-- a garland of small needle tufts in place of evergreen blocks, and snow resting on the foliage at Christmas. Built on
-- this screen only, from parts: no meshes or textures to upload. Every part is anchored and takes no collisions, rays
-- or touches. Positions come from a seed, so every screen and every run builds the same shapes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)

local PremiumProps = {}

local props = Theme.Premium.Props

-- A number in [0, 1) from a seed and a salt: the same on every screen and every run
local function roll(seed: number, salt: number): number
	local x = math.sin(seed * 12.9898 + salt * 78.233) * 43758.5453
	return x - math.floor(x)
end
PremiumProps.roll = roll

function PremiumProps.part(
	parent: Instance,
	name: string,
	cframe: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = material or Enum.Material.SmoothPlastic
	p.Color = color
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cframe
	p.Parent = parent
	return p
end

-- A seed from a point, so a part's replacement is the same wherever it's built
function PremiumProps.seedAt(at: Vector3): number
	return math.floor(math.abs(at.X * 7.31 + at.Z * 13.17 + at.Y * 3.7) * 10) % 100000 + 1
end

-- A cylinder from one point to another
local function rod(parent: Instance, name: string, from: Vector3, to: Vector3, diameter: number, color: Color3,
	material: Enum.Material): Part
	local length = (to - from).Magnitude
	local frame = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.rad(90), 0)
	return PremiumProps.part(parent, name, frame, Vector3.new(length, diameter, diameter), color, material,
		Enum.PartType.Cylinder)
end
PremiumProps.rod = rod

-- Foliage -------------------------------------------------------------------------------------------------------------

-- Rounded foliage filling the box a faceted leaf block took (its centre and size): a dark core and a shell of small
-- balls spread evenly over it (a Fibonacci spiral, top first), lighter on the sunlit top, so the outline breaks up into
-- clusters of leaves. Returns the balls, the upper ones first, for snow
function PremiumProps.foliage(parent: Instance, centre: Vector3, size: Vector3, seed: number, light: boolean): { Part }
	local leaf = props.Leaf
	local made: { Part } = {}
	local wide = math.min(size.X, size.Z)
	local tall = size.Y
	local count = math.clamp(math.floor(wide * leaf.PerStud), leaf.MinBalls, leaf.MaxBalls)
	local tones = if light then leaf.Light else leaf.Dark
	local core = PremiumProps.part(parent, "Leaves", CFrame.new(centre), Vector3.one * math.min(wide, tall) * leaf.Core,
		leaf.Dark[1], leaf.Material, Enum.PartType.Ball)
	core.CastShadow = true
	local turn = roll(seed, 1) * math.pi * 2
	for n = 1, count do
		-- From the top (1) down to under the middle (Bottom)
		local y = 1 - (n - 0.5) / count * (1 - leaf.Bottom)
		local ring = math.sqrt(math.max(0, 1 - y * y))
		local around = turn + n * 2.39996
		local jitter = 1 + (roll(seed, n) - 0.5) * leaf.Jitter
		local at = centre
			+ Vector3.new(
				math.cos(around) * ring * wide / 2 * leaf.Shell * jitter,
				y * tall / 2 * leaf.Shell,
				math.sin(around) * ring * wide / 2 * leaf.Shell * jitter
			)
		local diameter = wide * (leaf.Small + (leaf.Large - leaf.Small) * roll(seed, n + 120))
		local tone = if y > leaf.Sunlit then tones[2 + n % (#tones - 1)] else tones[1 + n % 2]
		local ball = PremiumProps.part(parent, "Leaves", CFrame.new(at), Vector3.one * diameter, tone, leaf.Material,
			Enum.PartType.Ball)
		ball.CastShadow = true
		table.insert(made, ball)
	end
	table.insert(made, core)
	return made
end

-- A few branches from the trunk's upper part out to the canopy's clumps
function PremiumProps.branches(parent: Instance, trunkTop: Vector3, clumps: { Vector3 }, seed: number)
	local bark = props.Bark
	for n, at in clumps do
		local from = trunkTop - Vector3.new(0, bark.BranchDrop * (0.6 + 0.4 * roll(seed, n)), 0)
		local to = from:Lerp(at, bark.BranchReach)
		rod(parent, "Branch", from, to, bark.Branch, bark.Color, bark.Material)
	end
end

-- Snow resting on the uppermost balls of some foliage: a flattened cap on each, sunk into it
function PremiumProps.snowOn(parent: Instance, balls: { Part }, color: Color3)
	local snow = props.Snow
	for n = 1, math.min(#balls, snow.Caps) do
		local ball = balls[n]
		local r = ball.Size.X / 2
		local cap = PremiumProps.part(
			parent,
			"Snow",
			CFrame.new(ball.Position + Vector3.new(0, r * snow.Lift, 0)),
			Vector3.new(r * snow.Height, r * 2 * snow.Width, r * 2 * snow.Width),
			color,
			snow.Material,
			Enum.PartType.Cylinder
		)
		cap.CFrame = cap.CFrame * CFrame.Angles(0, 0, math.rad(90))
	end
end

-- The garland ----------------------------------------------------------------------------------------------------------

-- A garland from `from` to `to`, sagging `sag` studs in the middle: a thin rope dressed with small needle tufts and
-- an ornament every `every` studs. Returns the points along it, for hanging lights
function PremiumProps.garland(parent: Instance, from: Vector3, to: Vector3, sag: number, every: number, seed: number,
	ornaments: { Color3 }): { Vector3 }
	local look = props.Garland
	local length = (to - from).Magnitude
	local points: { Vector3 } = {}
	local function at(t: number): Vector3
		return from:Lerp(to, t) - Vector3.new(0, sag * 4 * t * (1 - t), 0)
	end
	-- The rope, in a few straight pieces along the sag
	local pieces = math.max(2, math.floor(length / look.RopeStep))
	for n = 0, pieces - 1 do
		rod(parent, "Garland", at(n / pieces), at((n + 1) / pieces), look.Rope, look.Colors[1], look.Material)
	end
	local count = math.max(2, math.floor(length / look.Step))
	local nextBall = every / 2
	for n = 0, count do
		local t = n / count
		local point = at(t)
		table.insert(points, point)
		-- Two tufts at each step, either side of the rope, a little off it
		for side = -1, 1, 2 do
			local jitter = Vector3.new(
				(roll(seed, n * 3 + side) - 0.5) * look.Jitter,
				(roll(seed, n * 5 + side) - 0.5) * look.Jitter + side * look.Tuft * 0.18,
				(roll(seed, n * 7 + side) - 0.5) * look.Jitter
			)
			local diameter = look.Tuft * (0.8 + 0.4 * roll(seed, n * 11 + side))
			local turn = CFrame.Angles(
				roll(seed, n * 13 + side) * math.pi,
				roll(seed, n * 17 + side) * math.pi,
				roll(seed, n * 19 + side) * math.pi
			)
			PremiumProps.part(parent, "Garland", CFrame.new(point + jitter) * turn,
				Vector3.new(look.TuftThickness, diameter, diameter), look.Colors[1 + (n + side + 2) % #look.Colors],
				look.Material, Enum.PartType.Cylinder)
		end
		if t * length >= nextBall then
			nextBall += every
			PremiumProps.part(parent, "Ornament", CFrame.new(point - Vector3.new(0, look.Tuft * 0.8, 0)),
				Vector3.one * look.Ornament, look.OrnamentColor or ornaments[1 + n % #ornaments], look.OrnamentMaterial,
				Enum.PartType.Ball)
		end
	end
	return points
end

return PremiumProps
