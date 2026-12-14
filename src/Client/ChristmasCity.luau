--!strict
-- The Christmas season's layers of the city (Config.Season), merged with it by Client/City like its own parts:
--
-- "Snow": snow resting on the top of every part that could hold it, from the tower's ledges to the horizon's roofs
-- (WinterKit.snowOn): wide roofs and the plaza get a soft two-step edge and drifts, near ledges and balconies a thin
-- line, the far city one duller slab each. Walls, glass, lights and the streets' asphalt get none, and snow is
-- banked along the near kerbs, leaving the lanes clear.
--
-- "Christmas": evergreens along the near sidewalks (some lit), a big decorated tree with presents and a ring of lit
-- spruces on the plaza at the tower's foot, Christmas trees on a few neighbours' roofs, lines of lights round some
-- roofs and down some corners, and steam rising from a few roof vents. Placement from Shared/ChristmasLayout and
-- each building's seed, so every screen shows the same city.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChristmasLayout = require(ReplicatedStorage.Shared.ChristmasLayout)
local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local City = require(script.Parent.City)
local WinterKit = require(script.Parent.WinterKit)

local ChristmasCity = {}

local PER_JOB = 24 -- parts looked at per job when laying snow

-- A seed from where a part is, so its snow is the same on every screen
local function seedOf(p: BasePart): number
	local at = p.Position
	return math.floor(math.abs(at.X * 7.31 + at.Z * 13.17 + at.Y * 3.7)) + 1
end

local function sameColor(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.01
end

-- The snow layer
local function snowLayer(): City.Layer
	local winter = Theme.Winter
	local plain = Theme.City
	local street = CityLayout.streetY()
	-- How a city part in `group` takes snow, or nil for none
	local function styleFor(p: BasePart, group: string): WinterKit.SnowStyle?
		if p.Material == Enum.Material.Neon or p.Material == Enum.Material.Glass or p.Transparency > 0.5 then
			return nil
		end
		if p.Name == "Beacon" or p.Name == "Spire" then
			return nil
		end
		local color = p.Color
		if group == "Ground" then
			-- The asphalt and the open ground take none (the ground is already snowy), nor the road paint
			for _, base in { plain.Street, plain.Ground, winter.City.Street, winter.City.Ground } do
				if sameColor(color, base) then
					return nil
				end
			end
			if p.Size.Y < 0.4 then
				return nil
			end
			return { detail = true }
		elseif group == "Tower" then
			return { detail = math.min(p.Size.X, p.Size.Z) > 20 }
		elseif group == "Near" or group == "Mid" then
			-- Roofs and setbacks only: never the facade's ledges (bands, window ribbons, balconies, fins, piers). From
			-- the deck a ledge's snowy top is seen almost edge on, a bright line under a pixel tall that blinks as the
			-- camera moves (measured 2026-12-13: the balconies' snow was the worst flicker on the near towers)
			for _, ledge in { plain.Band, plain.DarkBand, plain.Fin, Theme.Rooftop.Brass } do
				if sameColor(color, ledge) then
					return nil
				end
			end
			if group == "Mid" then
				return {}
			end
			return { detail = math.min(p.Size.X, p.Size.Z) >= 6 }
		elseif group == "Far" or group == "Horizon" then
			return { color = winter.SnowFar }
		end
		return nil
	end
	return {
		name = "Snow",
		build = function(city: { [string]: Folder }, into: Folder): { () -> () }
			local jobs: { () -> () } = {}
			for _, group in { "Tower", "Ground", "Near", "Mid", "Far", "Horizon" } do
				local holder = city[group]
				if not holder then
					continue
				end
				local parts = holder:GetChildren()
				for first = 1, #parts, PER_JOB do
					table.insert(jobs, function()
						for n = first, math.min(first + PER_JOB - 1, #parts) do
							local p = parts[n]
							if p:IsA("BasePart") then
								local style = styleFor(p, group)
								if style then
									WinterKit.snowOn(p, into, seedOf(p), style)
								end
							end
						end
					end)
				end
			end
			-- Snow banked along the near kerbs, in broken lengths, leaving the lanes and the crossings clear. Each
			-- bank tucks a little under the sidewalk's edge, so its inner side never shares the kerb's face
			local cx, cz = CityLayout.centre()
			for k, block in CityLayout.blocks() do
				if math.sqrt((block.x - cx) ^ 2 + (block.z - cz) ^ 2) > Config.City.NearRadius then
					continue
				end
				table.insert(jobs, function()
					local half = block.size / 2
					for side = 0, 3 do
						local normal = CFrame.Angles(0, math.rad(90 * side), 0):VectorToWorldSpace(Vector3.zAxis)
						local tangent = Vector3.new(normal.Z, 0, -normal.X)
						local at = -half + 12
						local piece = 0
						while at < half - 12 do
							piece += 1
							local salt = k * 50 + side * 10 + piece
							local length = 14 + 26 * WinterKit.roll(salt, 1)
							length = math.min(length, half - 12 - at)
							if WinterKit.roll(salt, 2) > 0.2 and length > 3 then
								local width = 1.2 + 1.6 * WinterKit.roll(salt, 3)
								local tall = 0.18 + 0.28 * WinterKit.roll(salt, 4)
								local centre = Vector3.new(block.x, street + tall / 2, block.z)
									+ normal * (half + width / 2 - 0.3)
									+ tangent * (at + length / 2)
								local size = tangent:Abs() * length + normal:Abs() * width + Vector3.yAxis * tall
								WinterKit.part(into, CFrame.new(centre), size, winter.Snow).Name = "Snow"
							end
							at += length + 2 + 6 * WinterKit.roll(salt, 5)
						end
					end
				end)
			end
			return jobs
		end,
	}
end

-- The decorations layer
local function decorationLayer(): City.Layer
	local season = Config.Season
	local christmas = Theme.Christmas
	local street = CityLayout.streetY()
	return {
		name = "Christmas",
		build = function(_city: { [string]: Folder }, into: Folder): { () -> () }
			local jobs: { () -> () } = {}
			local buildings = CityLayout.buildings()
			-- Street trees: simple three-tier evergreens, some lit
			for _, t in ChristmasLayout.streetTrees() do
				table.insert(jobs, function()
					WinterKit.tree(
						into,
						{
							x = t.x,
							z = t.z,
							bottom = t.bottom,
							height = t.height,
							seed = t.seed,
							lit = t.lit,
							decorated = false,
							tiers = 3,
						}
					)
				end)
			end
			-- The plaza: the big tree with presents round it, and the spruces
			for n, t in ChristmasLayout.plazaTrees() do
				table.insert(jobs, function()
					WinterKit.tree(into, {
						x = t.x,
						z = t.z,
						bottom = t.bottom,
						height = t.height,
						seed = t.seed,
						lit = t.lit,
						decorated = t.decorated,
						tiers = if t.decorated then 7 else 4,
						shadow = t.decorated,
					})
					if n == 1 then
						local looks = christmas.Presents
						for k = 1, 10 do
							local angle = k / 10 * math.pi * 2 + WinterKit.roll(k, 7)
							local reach = t.height * 0.25 + 2 + 3 * WinterKit.roll(k, 8)
							local size = Vector3.new(
								2.5 + 3 * WinterKit.roll(k, 9),
								2 + 2.5 * WinterKit.roll(k, 10),
								2.5 + 3 * WinterKit.roll(k, 11)
							)
							WinterKit.present(
								into,
								t.x + math.cos(angle) * reach,
								t.bottom,
								t.z + math.sin(angle) * reach,
								size,
								k * 37,
								looks[1 + k % #looks]
							)
						end
					end
				end)
			end
			-- Rooftop Christmas trees on the nearest low roofs
			for _, t in ChristmasLayout.rooftopTrees(buildings) do
				table.insert(jobs, function()
					WinterKit.tree(
						into,
						{
							x = t.x,
							z = t.z,
							bottom = t.bottom,
							height = t.height,
							seed = t.seed,
							lit = true,
							decorated = true,
							tiers = 5,
						}
					)
				end)
			end
			-- Lights round some roofs, hung just outside the cap's sides, and down some near buildings' corners
			for _, b in buildings do
				if b.tier ~= "near" and b.tier ~= "mid" then
					continue
				end
				if b.style == "deco" or b.style == "round" then
					continue
				end
				local roofLights = CityLayout.roll(b.seed, 401) < season.RoofLightChance
				local cornerLights = b.tier == "near" and CityLayout.roll(b.seed, 402) < season.CornerLightChance
				if not (roofLights or cornerLights) then
					continue
				end
				table.insert(jobs, function()
					local colors = christmas.CityLights
					local color = colors[1 + math.floor(CityLayout.roll(b.seed, 403) * #colors)]
					-- At least a readable width from the deck, so a far roof's line never blinks (Config.City.FeaturePixels)
					local thick = math.max(
						if b.tier == "near" then 0.3 else 0.6,
						City.feature(b.x, b.z, street, street + b.height, b.width / 2, b.depth / 2)
					)
					if roofLights then
						local w, d = ChristmasLayout.top(b)
						local top = street + b.height + 1.2
						local capW, capD = w + 0.8, d + 0.8
						-- A string of bulbs, not a solid line (a solid neon line round a roof read as a selection box):
						-- each bulb and each gap at least the readable width, so none blinks from the deck
						local bulb = thick * season.RoofBulbLength
						local pitch = bulb * 2
						local function run(from: Vector3, along: Vector3, length: number)
							local n = math.max(1, math.floor(length / pitch))
							local step = length / n
							for k = 0, n - 1 do
								WinterKit.part(
									into,
									CFrame.new(from + along * (step * (k + 0.5))),
									along * bulb + (Vector3.one - along) * thick,
									color,
									Enum.Material.Neon
								)
							end
						end
						for _, sign in { -1, 1 } do
							run(
								Vector3.new(b.x - capW / 2, top - 0.3, b.z + sign * (capD / 2 + thick / 2)),
								Vector3.xAxis,
								capW
							)
							run(
								Vector3.new(b.x + sign * (capW / 2 + thick / 2), top - 0.3, b.z - capD / 2),
								Vector3.zAxis,
								capD
							)
						end
					end
					if cornerLights then
						local h = if b.setback then b.setback.height else b.height
						local w, d = b.width, b.depth
						for _, sx in { -1, 1 } do
							for _, sz in { -1, 1 } do
								WinterKit.part(
									into,
									CFrame.new(
										b.x + sx * (w / 2 + 0.45),
										street + 20 + (h - 22) / 2,
										b.z + sz * (d / 2 + 0.45)
									),
									Vector3.new(thick, h - 22, thick),
									color,
									Enum.Material.Neon
								)
							end
						end
					end
				end)
			end
			-- Steam from a few near roofs: an invisible spot over the roof with a slow plume
			local vents = 0
			for _, b in buildings do
				if vents >= season.Vents then
					break
				end
				if
					b.tier ~= "near"
					or b.style == "round"
					or b.style == "deco"
					or CityLayout.roll(b.seed, 404) > 0.5
				then
					continue
				end
				vents += 1
				table.insert(jobs, function()
					local w, d = ChristmasLayout.top(b)
					local spot = WinterKit.part(
						into,
						CFrame.new(b.x - w * 0.25, street + b.height + 4, b.z + d * 0.2),
						Vector3.one,
						christmas.Steam
					)
					spot.Name = "Loose"
					spot.Transparency = 1
					local steam = Instance.new("ParticleEmitter")
					steam.Texture = Theme.Winter.Snowfall.Texture
					steam.Color = ColorSequence.new(christmas.Steam)
					steam.LightInfluence = 0.8
					steam.Rate = 3
					steam.Lifetime = NumberRange.new(6, 9)
					steam.Speed = NumberRange.new(2.5, 4)
					steam.EmissionDirection = Enum.NormalId.Top
					steam.SpreadAngle = Vector2.new(8, 8)
					steam.Acceleration = Theme.Winter.Snowfall.Wind * 0.8
					steam.Size =
						NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 16) })
					steam.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.15, 0.6),
						NumberSequenceKeypoint.new(1, 1),
					})
					steam.Rotation = NumberRange.new(0, 360)
					steam.RotSpeed = NumberRange.new(-10, 10)
					steam.Parent = spot
				end)
			end
			return jobs
		end,
	}
end

-- The layers for City.start's options
function ChristmasCity.layers(): { City.Layer }
	return { snowLayer(), decorationLayer() }
end

return ChristmasCity
