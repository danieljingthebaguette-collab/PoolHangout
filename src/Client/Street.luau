--!strict
-- The street kit along the opening's corridor (Shared/CityDetail.corridor): the streets the flight passes low over get
-- the furniture of a real city block, at real sizes (a lane about 10 studs, a kerb 0.6 tall, an R6 character 5):
--   road:      white lane dashes, stop lines, zebra crossings, the double yellow centre line where the near ring
--              doesn't already draw one, and manhole covers, all standing Config.City.PaintHeight proud
--   kerbside:  street lamps with an arm over the road and a warm lamp head, traffic lights at the crossings,
--              bus shelters with a lit poster, benches, bollards at the corners and street trees
--   Christmas: fairy lights in the bare trees, wreaths on the lamp posts, strings of bulbs across the street and
--              rounded snowbanks along the kerbs
-- Almost all of it is thin, so it lives in "Fine" folders that Client/CityLOD shows only while the camera is close
-- enough to draw it cleanly: the deck, 460 studs up, never sees it blink, and never pays for it. The snowbanks are big
-- and plain, so they merge with the street like the rest of the city. Every part is named "Ledge", so no snow lands on
-- it. Built on each screen, from the same layout, so everyone sees the same street.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityDetail = require(ReplicatedStorage.Shared.CityDetail)
local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)

local Street = {}

export type Kit = {
	part: (
		parent: Instance,
		cframe: CFrame,
		size: Vector3,
		color: Color3,
		material: Enum.Material?,
		shadow: boolean?
	) -> Part,
}

local studsPerPixel = 2 * math.tan(math.rad(Config.City.FeatureFieldOfView / 2)) / Config.City.FeatureScreenHeight

-- A Fine folder for Client/CityLOD round a segment, shown within the reach its thinnest part allows, or `reach`
local function fineFolder(parent: Instance, center: Vector3, half: Vector3, thinnest: number, reach: number?): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Fine"
	folder:SetAttribute("Center", center)
	folder:SetAttribute("Half", half)
	folder:SetAttribute("Reach", reach or thinnest / (Config.City.FinePixels * studsPerPixel))
	folder.Parent = parent
	return folder
end

local function roll(seed: number, salt: number): number
	return CityLayout.roll(seed, 900 + salt)
end

-- Builds the kit's jobs into `holder` (Client/City's Ground holder). `christmas` adds the season's dressing
function Street.build(holder: Instance, kit: Kit, christmas: boolean, jobs: { () -> () })
	local look = Theme.Street
	local cfg = Config.Street
	local cityCfg = Config.City
	local streetY = CityLayout.streetY()
	local paint = cityCfg.PaintHeight
	local half = cityCfg.StreetWidth / 2
	local cx, cz = CityLayout.centre()
	local segments = CityLayout.roads().segments
	for i in CityDetail.corridor() do
		local s = segments[i]
		table.insert(jobs, function()
			local alongX = s.z1 == s.z2
			local mid = Vector3.new((s.x1 + s.x2) / 2, streetY, (s.z1 + s.z2) / 2)
			local length = math.abs(s.x2 - s.x1) + math.abs(s.z2 - s.z1) - cityCfg.StreetWidth
			local dir = if alongX then Vector3.xAxis else Vector3.zAxis
			-- A frame on the segment: x along it, z across it, y up, at the street's centre
			-- Right-handed: x along the street, y up, z to the right of traffic heading along +x (a mirrored frame turns
			-- cylinders inside out)
			local frame = CFrame.fromMatrix(mid, dir, Vector3.yAxis)
			local function at(along: number, side: number, up: number): CFrame
				return frame * CFrame.new(along, up, side)
			end
			local inNear = math.sqrt((mid.X - cx) ^ 2 + (mid.Z - cz) ^ 2) <= cityCfg.NearRadius
			local seed = i * 7919
			local center = mid + Vector3.new(0, 8, 0)
			-- The kit's box: the street, its pavements and its tallest poles
			local extent = if alongX
				then Vector3.new(length / 2 + 12, 10, half + 12)
				else Vector3.new(half + 12, 10, length / 2 + 12)
			local small = fineFolder(holder, center, extent, look.Line)
			local large = fineFolder(holder, center, extent, look.Pole)
			local function put(into: Instance, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?): Part
				local p = kit.part(into, cf, size, color, material)
				p.Name = "Ledge"
				return p
			end
			local function disc(into: Instance, cf: CFrame, diameter: number, thickness: number, color: Color3, material: Enum.Material?)
				-- A flat disc: a cylinder lying with its axis up
				local p = put(into, cf * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(thickness, diameter, diameter), color, material)
				p.Shape = Enum.PartType.Cylinder
			end

			-- Road paint
			local lineY = paint / 2
			if not inNear then
				for _, offset in { -look.Line, look.Line } do
					put(small, at(0, offset, lineY), Vector3.new(length, paint, look.Line), look.CentreLine)
				end
			end
			for _, side in { -1, 1 } do
				for along = -length / 2 + cfg.DashGap, length / 2 - cfg.DashGap, cfg.DashGap + cfg.DashLength do
					put(
						small,
						at(along + cfg.DashLength / 2, side * cfg.LaneEdge, lineY),
						Vector3.new(cfg.DashLength, paint, look.Line),
						look.LaneLine
					)
				end
				-- Stop line across the lanes coming into each crossing, on their own side
				put(
					small,
					at(side * (length / 2 - cfg.StopBack), side * half / 2, lineY),
					Vector3.new(look.StopLine, paint, half - 1),
					look.LaneLine
				)
				if not inNear then
					-- Zebra crossings at both ends
					for k = -half + 2, half - 2, cfg.ZebraPitch do
						put(
							small,
							at(side * (length / 2 - 2.6), k, lineY),
							Vector3.new(5, paint, cfg.ZebraPitch * 0.5),
							look.LaneLine
						)
					end
				end
			end
			-- Manhole covers in the lanes
			for n = 1, cfg.Manholes do
				local along = (roll(seed, n) - 0.5) * (length - 20)
				local side = if roll(seed, 10 + n) < 0.5 then -1 else 1
				disc(small, at(along, side * cityCfg.LaneOffset, lineY), 2.6, paint, look.Manhole, Enum.Material.Metal)
			end

			-- Kerbside, both sides
			local kerb = half + cfg.KerbInset
			for _, side in { -1, 1 } do
				-- Street lamps: a slim pole, an arm over the road and a lamp head lit underneath. Inside the near ring
				-- the ground's own street lights (Client/City) stand here already
				local first = -length / 2 + cfg.LampSpacing / 2 + (if side > 0 then cfg.LampSpacing / 2 else 0)
				for along = first, if inNear then first - 1 else length / 2 - 6, cfg.LampSpacing do
					put(large, at(along, side * kerb, cfg.LampHeight / 2), Vector3.new(look.Pole, cfg.LampHeight, look.Pole), look.Metal, Enum.Material.Metal)
					put(
						large,
						at(along, side * (kerb - cfg.LampArm / 2), cfg.LampHeight - 0.3),
						Vector3.new(look.Pole * 0.7, look.Pole * 0.7, cfg.LampArm),
						look.Metal,
						Enum.Material.Metal
					)
					local head = at(along, side * (kerb - cfg.LampArm), cfg.LampHeight - 0.6)
					put(large, head, Vector3.new(1.4, 0.5, 2.4), look.Metal, Enum.Material.Metal)
					put(small, head * CFrame.new(0, -0.3, 0), Vector3.new(1.1, 0.12, 2), look.LampGlow, Enum.Material.Neon)
					if christmas then
						-- A wreath on the pole, facing the road, with a red bow under it
						local wreath = at(along, side * (kerb - look.Pole / 2 - 0.3), cfg.LampHeight * 0.62)
						local w = put(small, wreath, Vector3.new(0.5, 2.2, 2.2), look.Wreath, Enum.Material.Grass)
						w.Shape = Enum.PartType.Cylinder
						-- A cylinder's axis is its x: turn it to face across the street
						w.CFrame = wreath * CFrame.Angles(0, math.rad(90), 0)
						put(small, wreath * CFrame.new(0, -1.1, 0), Vector3.new(0.6, 0.7, 0.6), look.Bow, Enum.Material.Fabric)
					end
				end
				-- Street trees between the lamps: a trunk and a few bare branches, with fairy lights at Christmas
				for along = -length / 2 + cfg.TreeSpacing / 2, length / 2 - 8, cfg.TreeSpacing do
					local base = at(along, side * (kerb + cfg.TreeBack), 0)
					local height = cfg.TreeHeight * (0.85 + 0.3 * roll(seed, 100 + math.floor(along)))
					put(large, base * CFrame.new(0, 0.35, 0), Vector3.new(2.6, 0.7, 2.6), look.TreeGrate, Enum.Material.Metal)
					put(large, base * CFrame.new(0, height * 0.3, 0), Vector3.new(0.8, height * 0.6, 0.8), look.Bark, Enum.Material.Wood)
					for b = 1, cfg.Branches do
						local yaw = math.rad(360 * b / cfg.Branches + 40 * roll(seed, 200 + b))
						local tilt = math.rad(28 + 18 * roll(seed, 220 + b))
						local reach = height * (0.32 + 0.14 * roll(seed, 240 + b))
						local branch = base
							* CFrame.new(0, height * (0.5 + 0.08 * (b % 3)), 0)
							* CFrame.Angles(0, yaw, 0)
							* CFrame.Angles(-tilt, 0, 0)
						put(large, branch * CFrame.new(0, reach / 2, 0), Vector3.new(0.4, reach, 0.4), look.Bark, Enum.Material.Wood)
						if christmas then
							for k = 1, cfg.BulbsPerBranch do
								local bulb = put(
									small,
									branch * CFrame.new(0, reach * k / (cfg.BulbsPerBranch + 0.5), 0.3),
									Vector3.new(0.4, 0.4, 0.4),
									look.FairyLight,
									Enum.Material.Neon
								)
								bulb.Shape = Enum.PartType.Ball
							end
						end
					end
				end
				-- Benches facing the road
				for n = 1, cfg.Benches do
					local along = (roll(seed, 300 + n + side) - 0.5) * (length - 30)
					local spot = at(along, side * (kerb + 2.4), 0)
					local facing = if side < 0 then CFrame.Angles(0, math.rad(180), 0) else CFrame.identity
					put(small, spot * facing * CFrame.new(0, 1.6, 0), Vector3.new(4.5, 0.35, 1.4), look.Wood, Enum.Material.WoodPlanks)
					put(small, spot * facing * CFrame.new(0, 2.5, 0.65), Vector3.new(4.5, 1.2, 0.3), look.Wood, Enum.Material.WoodPlanks)
					for _, e in { -1.9, 1.9 } do
						put(small, spot * facing * CFrame.new(e, 0.8, 0), Vector3.new(0.35, 1.6, 1.2), look.Metal, Enum.Material.Metal)
					end
				end
				-- A bus shelter on some sides: a roof, a glass back, a lit poster at one end and a bench
				if roll(seed, 400 + side) < cfg.ShelterShare then
					local along = (roll(seed, 410 + side) - 0.5) * (length - 40)
					local spot = at(along, side * (kerb + 3.4), 0)
					local back = side * 1.4
					put(large, spot * CFrame.new(0, 7.3, 0), Vector3.new(9, 0.6, 3.6), look.Metal, Enum.Material.Metal)
					put(large, spot * CFrame.new(0, 3.6, back), Vector3.new(8.4, 6.6, 0.3), look.ShelterGlass, Enum.Material.Glass)
					for _, e in { -4.3, 4.3 } do
						put(large, spot * CFrame.new(e, 3.6, 0), Vector3.new(0.5, 7.2, 3.2), look.Metal, Enum.Material.Metal)
					end
					put(small, spot * CFrame.new(3.4, 3.8, back - side * 0.25), Vector3.new(1.6, 3.4, 0.2), look.Poster, Enum.Material.Neon)
					put(small, spot * CFrame.new(-1, 1.6, back - side * 0.8), Vector3.new(5, 0.35, 1.2), look.Wood, Enum.Material.WoodPlanks)
				end
			end

			-- At each crossing: bollards on the corners and a traffic light on the right-hand kerb, its arm over the lanes
			for _, endSign in { -1, 1 } do
				local along = endSign * (length / 2 - 1.5)
				for _, side in { -1, 1 } do
					for k = 0, 2 do
						put(small, at(along - endSign * k * 2.2, side * (kerb - 0.2), 1.1), Vector3.new(0.6, 2.2, 0.6), look.Bollard, Enum.Material.Metal)
					end
				end
				-- Traffic coming into this crossing drives on the side endSign (right-hand traffic: +z is the right of
				-- travel along +x)
				local side = endSign
				local pole = at(along - endSign * 3, side * kerb, 0)
				put(large, pole * CFrame.new(0, cfg.SignalHeight / 2, 0), Vector3.new(look.Pole, cfg.SignalHeight, look.Pole), look.Metal, Enum.Material.Metal)
				put(
					large,
					pole * CFrame.new(0, cfg.SignalHeight - 0.4, -side * cfg.SignalArm / 2),
					Vector3.new(look.Pole * 0.8, look.Pole * 0.8, cfg.SignalArm),
					look.Metal,
					Enum.Material.Metal
				)
				for _, reach in { cfg.SignalArm * 0.45, cfg.SignalArm * 0.9 } do
					local head = pole * CFrame.new(0, cfg.SignalHeight - 2.4, -side * reach)
					put(large, head, Vector3.new(1.0, 3.2, 1.0), look.SignalHousing, Enum.Material.Metal)
					-- Lights face the oncoming traffic; this axis shows green
					local face = -endSign * 0.55
					for k, color in { look.SignalOff, look.SignalOff, look.SignalGreen } do
						local light = put(
							small,
							head * CFrame.new(face, 1.05 - (k - 1) * 1.05, 0),
							Vector3.new(0.2, 0.75, 0.75),
							color,
							if color == look.SignalGreen then Enum.Material.Neon else Enum.Material.SmoothPlastic
						)
						light.Shape = Enum.PartType.Cylinder
					end
				end
			end

			if christmas then
				-- A string of bulbs across the street at the middle, sagging between the lamp heights
				local span = half * 2 + 4
				for k = 0, cfg.GarlandBulbs do
					local u = k / cfg.GarlandBulbs
					local sag = 4 * cfg.GarlandSag * u * (1 - u)
					local colors = look.GarlandColors
					local bulb = put(
						small,
						at(0, -span / 2 + span * u, cfg.LampHeight - 1 - sag),
						Vector3.new(0.5, 0.5, 0.5),
						colors[1 + k % #colors],
						Enum.Material.Neon
					)
					bulb.Shape = Enum.PartType.Ball
				end
				-- Winter's road surface, shown only close up: worn, wetter wheel tracks in each lane and grey slush along
				-- each kerb
				local surface = fineFolder(holder, center, extent, 0, cfg.SurfaceReach)
				for _, side in { -1, 1 } do
					for _, spread in { -cfg.TrackSpread, cfg.TrackSpread } do
						put(
							surface,
							at(0, side * cityCfg.LaneOffset + spread, paint / 4),
							Vector3.new(length, paint / 2, cfg.TrackWidth),
							look.WheelTrack
						)
					end
					put(
						surface,
						at(0, side * (half - cfg.SlushWidth / 2), paint / 4),
						Vector3.new(length, paint / 2, cfg.SlushWidth),
						look.Slush,
						Enum.Material.Snow
					)
				end
				-- Long, low snowbanks along both kerbs, uneven and broken up, clear of the crossings (inside the near
				-- ring Client/ChristmasCity banks the kerbs already). Each is a short wedge, tall against the kerb and
				-- sloping down to the road
				if not inNear then
					for _, side in { -1, 1 } do
						local along = -length / 2 + 10
						local n = 0
						while along < length / 2 - 12 do
							n += 1
							local piece = cfg.BankMin + (cfg.BankMax - cfg.BankMin) * roll(seed, 500 + n * 2 + side)
							piece = math.min(piece, length / 2 - 10 - along)
							local rise = cfg.BankHeight * (0.6 + 0.8 * roll(seed, 700 + n * 2 + side))
							local bank = Instance.new("WedgePart")
							bank.Name = "Ledge"
							bank.Anchored = true
							bank.CanCollide = false
							bank.CanQuery = false
							bank.CanTouch = false
							bank.CastShadow = false
							bank.Material = Enum.Material.Snow
							bank.Color = look.Snow
							bank.Size = Vector3.new(piece, rise, cfg.BankWidth)
							-- A wedge's tall end is its +Z face, which the street's frame points across at +side
							bank.CFrame = at(along + piece / 2, side * (half - cfg.BankWidth / 2), rise / 2)
								* (if side < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity)
							bank.Parent = holder
							along += piece + cfg.BankGapMin + (cfg.BankGapMax - cfg.BankGapMin) * roll(seed, 600 + n)
						end
					end
				end
			end
		end)
	end
end

return Street
