--!strict
-- The Christmas season on the rooftop deck, made on this screen only (Client/Season), so the pool, the server and the
-- other screens never see it:
--
-- - snow on the tops of the planters, plants, canopies, pergola, sofas and the glass railing's handrail, and banked
--   along the foot of the railing; never on or over the court, so the tables and the felt stay clear
-- - the big Christmas tree on the west terrace, in view from the spawn, with ornaments, warm lights, a star,
--   presents round a red skirt, and an invisible collider so nobody walks through it
-- - a garland with lights along the west railing and scallops of warm lights along the others; three groups that
--   breathe gently out of step (Theme.Christmas.TwinkleLow, never a flash)
-- - wreaths on the lobby doors, garlands under the lobby canopy and along the bar's counter, lanterns by the spawn
--   and the bar, and the lounges' throw cushions in deep red (put back by `stop`)
--
-- Parts the place streams in later get their snow and color as they arrive.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local GeometryService = game:GetService("GeometryService")

local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local PremiumLook = require(script.Parent.PremiumLook)
local WinterKit = require(script.Parent.WinterKit)

local ChristmasDeck = {}

local FLOOR = Config.Lodge.FloorTop

-- Parts that take snow, and how narrow a top can still hold some
local SNOWY: { [string]: boolean } = {
	Box = true,
	Canopy = true,
	Cap = true,
	PergolaBeam = true,
	Slat = true,
	Handrail = true,
	Back = true,
	ArmL = true,
	ArmR = true,
	Bush = true,
	BushTop = true,
}
local DECK_MIN_WIDTH = 0.3
local LEAVES: { [string]: boolean } = { Bush = true, BushTop = true, Canopy = true }
-- The court with the tables, and a margin round it: nothing seasonal goes over it
local COURT_X, COURT_Z = 42, 25

local folder: Folder? = nil
local connections: { RBXScriptConnection } = {}
local tweens: { Tween } = {}
local cushions: { [BasePart]: Color3 } = {}
local snowed: { [BasePart]: boolean } = {}
local building = 0

local function overCourt(p: BasePart): boolean
	local at, size = p.Position, p.Size
	local reach = math.max(size.X, size.Z) / 2
	return math.abs(at.X) - reach < COURT_X and math.abs(at.Z) - reach < COURT_Z
end

local function seedOf(p: BasePart): number
	local at = p.Position
	return math.floor(math.abs(at.X * 7.31 + at.Z * 13.17 + at.Y * 3.7)) + 1
end

-- Snow and color for one deck part, once
local function dress(p: Instance, into: Instance)
	if not p:IsA("BasePart") then
		return
	end
	if p.Name == "Cushion" and not cushions[p] then
		cushions[p] = p.Color
		p.Color = Theme.Christmas.Cushion
	end
	-- The premium look builds its own foliage (and its snow) in place of the planters' leaf blocks
	local premiumLeaf = PremiumLook.isOn() and LEAVES[p.Name] and p.Parent ~= nil and p.Parent.Name == "Planter"
	if SNOWY[p.Name] and not premiumLeaf and not snowed[p] and not overCourt(p) and p.Transparency < 0.5 then
		snowed[p] = true
		local wide = math.min(p.Size.X, p.Size.Z) >= 3
		WinterKit.snowOn(p, into, seedOf(p), { detail = wide, minWidth = DECK_MIN_WIDTH })
	end
end

-- Snow banked along the foot of the railing, in broken lengths, each sunk a little into the deck so no face shares
-- the deck's plane
local function drifts(into: Instance)
	local deck = CityLayout.deck()
	local runs = {
		{
			from = Vector3.new(deck.minX + 0.9, 0, deck.minZ + 2),
			to = Vector3.new(deck.minX + 0.9, 0, deck.maxZ - 2),
			inward = Vector3.xAxis,
		},
		{
			from = Vector3.new(deck.maxX - 0.9, 0, deck.minZ + 2),
			to = Vector3.new(deck.maxX - 0.9, 0, deck.maxZ - 2),
			inward = -Vector3.xAxis,
		},
		{
			from = Vector3.new(deck.minX + 2, 0, deck.minZ + 0.9),
			to = Vector3.new(deck.maxX - 2, 0, deck.minZ + 0.9),
			inward = Vector3.zAxis,
		},
		{
			from = Vector3.new(deck.minX + 2, 0, deck.maxZ - 0.9),
			to = Vector3.new(deck.maxX - 2, 0, deck.maxZ - 0.9),
			inward = -Vector3.zAxis,
		},
	}
	for r, run in runs do
		local along = (run.to - run.from).Unit
		local length = (run.to - run.from).Magnitude
		local at = 0
		local piece = 0
		while at < length - 2 do
			piece += 1
			local salt = r * 1000 + piece
			local long = math.min(3 + 7 * WinterKit.roll(salt, 1), length - at)
			if WinterKit.roll(salt, 2) > 0.25 then
				local wide = 0.6 + 1.1 * WinterKit.roll(salt, 3)
				local tall = 0.14 + 0.3 * WinterKit.roll(salt, 4)
				local centre = run.from + along * (at + long / 2) + run.inward * (wide / 2 - 0.3)
				local size = along:Abs() * long + run.inward:Abs() * wide + Vector3.yAxis * (tall + 0.05)
				if PremiumLook.isOn() then
					-- A drift of two or three low mounds, each a flattened ellipsoid (a Part with a Sphere SpecialMesh, which
					-- scales unevenly, where a Ball part stays round) half sunk into the deck, cream in the light
					local mounds = 2 + math.floor(WinterKit.roll(salt, 6) * 2)
					for m = 1, mounds do
						local share = (m - 0.5) / mounds
						local mLong = long / mounds * (1.3 + 0.4 * WinterKit.roll(salt, 10 + m))
						local mTall = tall * (0.7 + 0.6 * WinterKit.roll(salt, 20 + m))
						local mWide = wide * (0.75 + 0.4 * WinterKit.roll(salt, 30 + m))
						local spot = run.from + along * (at + long * share) + run.inward * (mWide / 2 - 0.3)
						local mound = WinterKit.part(
							into,
							CFrame.lookAt(Vector3.new(spot.X, FLOOR, spot.Z), Vector3.new(spot.X, FLOOR, spot.Z) + along),
							Vector3.new(mWide, mTall * 2, mLong),
							Theme.Winter.Snow,
							Enum.Material.Snow
						)
						mound.Name = "Snow"
						local mesh = Instance.new("SpecialMesh")
						mesh.MeshType = Enum.MeshType.Sphere
						mesh.Parent = mound
					end
					at += long + 1.5 + 4 * WinterKit.roll(salt, 5)
					continue
				end
				local bank = WinterKit.part(
					into,
					CFrame.new(centre.X, FLOOR + tall / 2 - 0.025, centre.Z),
					size,
					Theme.Winter.Snow
				)
				bank.Name = "Snow"
				-- A lower, wider skirt softens the bank's inner edge
				local skirt = WinterKit.part(
					into,
					CFrame.new(centre.X, FLOOR + tall * 0.3 - 0.025, centre.Z) + run.inward * (wide * 0.3),
					along:Abs() * (long * 0.85) + run.inward:Abs() * wide + Vector3.yAxis * (tall * 0.6 + 0.05),
					Theme.Winter.SnowShade
				)
				skirt.Name = "Snow"
			end
			at += long + 0.5 + 3 * WinterKit.roll(salt, 5)
		end
	end
end

-- The tree on the west terrace
local function tree(into: Instance, lights: { Instance })
	local season = Config.Season
	local christmas = Theme.Christmas
	local x, z = season.TreeX, season.TreeZ
	-- The star faces the spawn, where everyone arrives
	local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
	local facing = Vector3.xAxis
	if spawn then
		local toward = Vector3.new(spawn.Position.X - x, 0, spawn.Position.Z - z)
		if toward.Magnitude > 1 then
			facing = toward.Unit
		end
	end
	WinterKit.fir(into, {
		x = x,
		z = z,
		bottom = FLOOR,
		height = season.TreeHeight,
		radius = season.TreeReach,
		seed = 1225,
		facing = facing,
	}, lights[1])
	-- A warm glow at its foot, over the presents
	local foot = WinterKit.part(into, CFrame.new(x, FLOOR + 2, z), Vector3.one * 0.5, christmas.Star)
	foot.Name = "FootGlow"
	foot.Transparency = 1
	local footLight = Instance.new("PointLight")
	footLight.Color = christmas.Light
	footLight.Brightness = Theme.Winter.Fir.BaseLight.Brightness
	footLight.Range = Theme.Winter.Fir.BaseLight.Range
	footLight.Shadows = false
	footLight.Parent = foot
	-- The star's warm glow, the deck's one extra light
	local star =
		WinterKit.part(into, CFrame.new(x, FLOOR + season.TreeHeight + 0.5, z), Vector3.one * 0.5, christmas.Star)
	star.Name = "StarGlow"
	star.Transparency = 1
	local glow = Instance.new("PointLight")
	glow.Color = christmas.Star
	glow.Brightness = christmas.StarLight.Brightness
	glow.Range = christmas.StarLight.Range
	glow.Shadows = false
	glow.Parent = star
	-- The skirt, sunk a hair into the deck
	local skirt = WinterKit.part(
		into,
		CFrame.new(x, FLOOR + 0.03, z) * CFrame.Angles(0, 0, math.rad(90)),
		Vector3.new(0.1, season.TreeRadiusBase * 2.6, season.TreeRadiusBase * 2.6),
		christmas.Skirt,
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	skirt.Name = "Skirt"
	-- Presents round it
	local looks = christmas.Presents
	for k = 1, 9 do
		local angle = k / 9 * math.pi * 2 + WinterKit.roll(k, 31) * 0.4
		local reach = season.TreeRadiusBase * (0.75 + 0.35 * WinterKit.roll(k, 32))
		local size = Vector3.new(
			1.1 + 1.1 * WinterKit.roll(k, 33),
			0.8 + 1.1 * WinterKit.roll(k, 34),
			1.1 + 1.1 * WinterKit.roll(k, 35)
		)
		WinterKit.present(
			into,
			x + math.cos(angle) * reach,
			FLOOR + 0.08,
			z + math.sin(angle) * reach,
			size,
			k * 41,
			looks[1 + k % #looks]
		)
	end
	-- Nobody walks through it: an invisible collider round the trunk and the lowest branches (this screen's
	-- character is moved by this screen, so a collider made here holds it)
	local collider = Instance.new("Part")
	collider.Name = "TreeCollider"
	collider.Shape = Enum.PartType.Cylinder
	collider.Anchored = true
	collider.CanCollide = true
	collider.CanQuery = false
	collider.CanTouch = false
	collider.Transparency = 1
	collider.Size = Vector3.new(season.TreeHeight * 0.6, season.TreeRadiusBase * 1.6, season.TreeRadiusBase * 1.6)
	collider.CFrame = CFrame.new(x, FLOOR + season.TreeHeight * 0.3, z) * CFrame.Angles(0, 0, math.rad(90))
	collider.Parent = into
end

local function bulb(parent: Instance, at: Vector3, color: Color3)
	-- The premium look's bulbs are smaller, so the bloom round them stays a point of light, not a white ball
	local size = if PremiumLook.isOn() then Theme.Premium.Props.Bulb else 0.26
	WinterKit.part(parent, CFrame.new(at), Vector3.one * size, color, Enum.Material.Neon, Enum.PartType.Ball).Name =
		"Bulb"
end

-- Lights along the railing: a garland with lights on the west, where the sun sets, and scallops of bulbs on the rest
local function railingLights(into: Instance, lights: { Instance })
	local deck = CityLayout.deck()
	local christmas = Theme.Christmas
	local top = FLOOR + 4.35 -- the handrail's middle (tools/BuildRooftop.luau)
	local count = 0
	local west = deck.minX + 0.6
	local segment = 10
	local z = deck.minZ + 1.5
	while z < deck.maxZ - 1.5 do
		local finish = math.min(z + segment, deck.maxZ - 1.5)
		local points = WinterKit.garland(
			into,
			Vector3.new(west + 0.25, top + 0.35, z),
			Vector3.new(west + 0.25, top + 0.35, finish),
			0.5,
			3.5,
			math.floor(z * 10)
		)
		for n = 1, #points, 2 do
			count += 1
			bulb(
				lights[1 + count % 3],
				points[n] + Vector3.new(0.35, -0.1, 0),
				if count % 4 == 0 then christmas.LightGold else christmas.Light
			)
		end
		z = finish
	end
	local function scallops(from: Vector3, to: Vector3, inward: Vector3)
		local length = (to - from).Magnitude
		local along = (to - from).Unit
		local period, depth, spacing = 6, 0.55, christmas.RailBulbSpacing
		local steps = math.floor(length / spacing)
		for n = 0, steps do
			local d = n * spacing
			local phase = (d % period) / period
			local at = from + along * d + inward * 0.3 - Vector3.new(0, depth * 4 * phase * (1 - phase) + 0.25, 0)
			count += 1
			bulb(lights[1 + count % 3], at, if count % 5 == 0 then christmas.LightGold else christmas.Light)
		end
	end
	scallops(
		Vector3.new(deck.minX + 3, top, deck.minZ + 0.6),
		Vector3.new(deck.maxX - 3, top, deck.minZ + 0.6),
		Vector3.zAxis
	)
	scallops(
		Vector3.new(deck.minX + 3, top, deck.maxZ - 0.6),
		Vector3.new(deck.maxX - 3, top, deck.maxZ - 0.6),
		-Vector3.zAxis
	)
	scallops(
		Vector3.new(deck.maxX - 0.6, top, deck.minZ + 3),
		Vector3.new(deck.maxX - 0.6, top, deck.maxZ - 3),
		-Vector3.xAxis
	)
end

-- A lantern standing on the deck: a dark frame round a warm glow
local function lantern(into: Instance, x: number, z: number)
	local christmas = Theme.Christmas
	local frame = christmas.LanternFrame
	WinterKit.part(into, CFrame.new(x, FLOOR + 0.1, z), Vector3.new(1.4, 0.24, 1.4), frame).Name = "Lantern"
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			WinterKit.part(
				into,
				CFrame.new(x + sx * 0.6, FLOOR + 1.25, z + sz * 0.6),
				Vector3.new(0.14, 2.1, 0.14),
				frame
			).Name =
				"Lantern"
		end
	end
	WinterKit.part(into, CFrame.new(x, FLOOR + 2.4, z), Vector3.new(1.5, 0.22, 1.5), frame).Name = "Lantern"
	WinterKit.part(into, CFrame.new(x, FLOOR + 2.7, z), Vector3.new(0.9, 0.4, 0.9), frame).Name = "Lantern"
	WinterKit.part(
		into,
		CFrame.new(x, FLOOR + 1.1, z),
		Vector3.new(0.5, 1.2, 0.5),
		christmas.LightGold,
		Enum.Material.Neon
	).Name =
		"Bulb"
	WinterKit.part(into, CFrame.new(x, FLOOR + 2.94, z), Vector3.new(1.0, 0.08, 1.0), Theme.Winter.Snow).Name = "Snow"
end

-- Merges each lights group into one union so the three breathe as three parts, not hundreds; a group that can't be
-- merged stays parts and doesn't breathe
local function breathe(groups: { Instance }, into: Instance)
	local christmas = Theme.Christmas
	for n, group in groups do
		local parts: { BasePart } = {}
		for _, item in group:GetChildren() do
			if item:IsA("BasePart") then
				table.insert(parts, item)
			end
		end
		if #parts < 2 then
			continue
		end
		local first = table.remove(parts, 1) :: BasePart
		local ok, result = pcall(function()
			return GeometryService:UnionAsync(first, parts, {
				SplitApart = false,
				RenderFidelity = Enum.RenderFidelity.Automatic,
				CollisionFidelity = Enum.CollisionFidelity.Box,
			})
		end)
		local union = if ok and type(result) == "table" then result[1] else nil
		if not (union and union:IsA("PartOperation")) then
			warn("ChristmasDeck: lights group " .. n .. " stays as parts: " .. tostring(result))
			continue
		end
		if folder == nil or into.Parent == nil then
			union:Destroy()
			return
		end
		union.Name = "Lights"
		union.Anchored = true
		union.CanCollide = false
		union.CanQuery = false
		union.CanTouch = false
		union.CastShadow = false
		union.Material = Enum.Material.Neon
		union.UsePartColor = true
		union.Color = christmas.Light
		union.Parent = into
		group:Destroy()
		local low = christmas.Light:Lerp(Color3.new(0, 0, 0), 1 - christmas.TwinkleLow)
		union.Color = if n == 2 then low else christmas.Light
		local tween = TweenService:Create(
			union,
			TweenInfo.new(
				christmas.TwinkleSeconds * (0.85 + 0.15 * n),
				Enum.EasingStyle.Sine,
				Enum.EasingDirection.InOut,
				-1,
				true,
				n * 0.7
			),
			{ Color = if n == 2 then christmas.Light else low }
		)
		tween:Play()
		table.insert(tweens, tween)
	end
end

-- Dresses the deck for Christmas. Safe to call more than once
function ChristmasDeck.start()
	if folder then
		return
	end
	local rooftop: Instance? = workspace:FindFirstChild("Rooftop")
	if not rooftop then
		return
	end
	building += 1
	local mine = building
	local season = workspace:FindFirstChild("Season")
	if not season then
		season = Instance.new("Folder")
		season.Name = "Season"
		season.Parent = workspace
	end
	local made = Instance.new("Folder")
	made.Name = "Deck"
	made.Parent = season
	folder = made
	local snow = Instance.new("Folder")
	snow.Name = "Snow"
	snow.Parent = made
	local decor = Instance.new("Folder")
	decor.Name = "Decorations"
	decor.Parent = made
	local lights: { Instance } = {}
	for n = 1, 3 do
		local group = Instance.new("Folder")
		group.Name = "LightsGroup" .. n
		group.Parent = made
		lights[n] = group
	end

	for _, item in rooftop:GetDescendants() do
		dress(item, snow)
	end
	table.insert(
		connections,
		rooftop.DescendantAdded:Connect(function(item)
			dress(item, snow)
		end)
	)
	drifts(snow)
	tree(decor, lights)
	railingLights(decor, lights)

	-- Wreaths on the lobby doors (they face the deck, +Z), and garlands under the lobby canopy and along the bar
	local christmas = Theme.Christmas
	local function wreathOn(door: Instance)
		if door.Name == "Door" and door:IsA("BasePart") then
			WinterKit.wreath(decor, door.Position + Vector3.new(0, 1.4, door.Size.Z / 2 + 0.3), Vector3.zAxis, 0.95)
		end
	end
	local doors = 0
	for _, item in rooftop:GetDescendants() do
		if item.Name == "Door" and item:IsA("BasePart") then
			doors += 1
			wreathOn(item)
		end
	end
	if doors == 0 then
		-- Not streamed in yet: hang them as the doors arrive
		local hung = 0
		local connection: RBXScriptConnection
		connection = rooftop.DescendantAdded:Connect(function(item: Instance)
			if item.Name == "Door" and item:IsA("BasePart") then
				wreathOn(item)
				hung += 1
				if hung >= 2 then
					connection:Disconnect()
				end
			end
		end)
		table.insert(connections, connection)
	end
	local lobby = WinterKit.garland(
		decor,
		Vector3.new(-76.6, FLOOR + 10.85, -33.35),
		Vector3.new(-49.6, FLOOR + 10.85, -33.35),
		0.9,
		3,
		77
	)
	for n = 2, #lobby, 3 do
		bulb(lights[1 + n % 3], lobby[n] + Vector3.new(0, -0.25, 0.3), christmas.Light)
	end
	local bar = WinterKit.garland(
		decor,
		Vector3.new(69.4, FLOOR + 3.4, -15.4),
		Vector3.new(69.4, FLOOR + 3.4, 15.4),
		0.7,
		3,
		71
	)
	for n = 2, #bar, 3 do
		bulb(
			lights[1 + n % 3],
			bar[n] + Vector3.new(-0.3, -0.2, 0),
			if n % 2 == 0 then christmas.LightRed else christmas.Light
		)
	end
	for _, spot in { { -69, 7.5 }, { -69, -7.5 }, { 67, 19 }, { 67, -19 } } do
		lantern(decor, spot[1], spot[2])
	end

	task.spawn(function()
		if building == mine then
			breathe(lights, decor)
		end
	end)
end

-- Takes every seasonal piece off the deck and puts the cushions' colors back
function ChristmasDeck.stop()
	building += 1
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, tween in tweens do
		tween:Cancel()
	end
	table.clear(tweens)
	for p, color in cushions do
		if p.Parent then
			p.Color = color
		end
	end
	table.clear(cushions)
	table.clear(snowed)
	if folder then
		folder:Destroy()
		folder = nil
	end
end

return ChristmasDeck
