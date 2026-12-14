--!strict
-- The city's life, on this screen only and never touching the game: cars driving the streets far below (turning at
-- intersections along their lanes, never jumping), a few cars parked at the kerbs, flocks of birds circling well
-- clear of the deck, a plane crossing the far sky, and the towers' red beacons blinking. Every part is anchored and
-- moved with BulkMoveTo, a pool made once; cars past Config.City.NearRadius move only every few frames.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)

local CityLife = {}

local function part(parent: Instance, size: Vector3, color: Color3, material: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = material or Enum.Material.SmoothPlastic
	p.Color = color
	p.Size = size
	p.Parent = parent
	return p
end

-- A car's parts and where each sits from the car's own frame
type Piece = { part: BasePart, offset: CFrame }
type Leg = { from: Vector3, to: Vector3, length: number }
type Car = {
	pieces: { Piece },
	speed: number,
	-- The street it's on: from node `from` to node `to`
	from: number,
	to: number,
	leg: Leg,
	travelled: number,
	-- The street leg after the connector it's on, if it's turning
	turning: boolean,
	yaw: number,
	near: boolean,
	pending: number, -- seconds not yet moved, for cars updated every few frames
}

-- A car at real size (an R6 character is 5 studs tall): a body on four wheels with bumpers, a glass cabin under a
-- roof, and a pair of head and tail lights, lit only while it drives. Now and then a van or a bus: a tall body with
-- a band of windows down each side. The car's front is -z
local function makeCar(parent: Instance, rng: Random, parked: boolean, snow: Color3?): { Piece }
	local city = Theme.City
	local look = city.Car
	local colors = city.Cars
	local long = rng:NextNumber() < 0.15 -- a van or a bus now and then
	local length = if long then 22 else 13
	local width = if long then 7 else 6
	local clear = look.Clearance
	local bodyHeight = if long then 5.4 else 1.9
	local color = colors[rng:NextInteger(1, #colors)]
	local pieces: { Piece } = {}
	local function add(size: Vector3, offset: CFrame, tint: Color3, material: Enum.Material?): BasePart
		local p = part(parent, size, tint, material)
		table.insert(pieces, { part = p, offset = offset })
		return p
	end
	add(Vector3.new(width, bodyHeight, length), CFrame.new(0, clear + bodyHeight / 2, 0), color)
	local top = clear + bodyHeight
	if long then
		-- A band of windows down both sides and across the front, a little proud of the body
		add(
			Vector3.new(width + 0.1, look.BandHeight, length - 3),
			CFrame.new(0, top - look.BandHeight / 2 - 0.6, 0.6),
			city.CarGlass,
			Enum.Material.Glass
		)
	else
		local cabin = length * 0.46
		add(
			Vector3.new(width - 0.5, look.CabinHeight, cabin),
			CFrame.new(0, top + look.CabinHeight / 2, length * 0.06),
			city.CarGlass,
			Enum.Material.Glass
		)
		add(
			Vector3.new(width - 0.4, look.RoofThickness, cabin - 1),
			CFrame.new(0, top + look.CabinHeight + look.RoofThickness / 2, length * 0.06),
			color
		)
		top += look.CabinHeight + look.RoofThickness
	end
	-- Four wheels, each a cylinder across the car
	local wheel = if long then look.Wheel * 1.2 else look.Wheel
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local w = add(
				Vector3.new(look.WheelWidth, wheel, wheel),
				CFrame.new(x * (width / 2 - look.WheelWidth / 2 + 0.05), wheel / 2, z * length * 0.32),
				look.Tyre
			)
			;(w :: Part).Shape = Enum.PartType.Cylinder
		end
	end
	-- Bumpers front and back
	for _, z in { -1, 1 } do
		add(Vector3.new(width + 0.1, 0.6, 0.4), CFrame.new(0, clear + 0.4, z * (length / 2 + 0.15)), look.Trim)
	end
	-- Head and tail lights at the corners: lit while driving, dark when parked
	for _, x in { -1, 1 } do
		local at = x * (width / 2 - width * 0.14)
		add(
			Vector3.new(width * 0.18, 0.5, 0.2),
			CFrame.new(at, clear + bodyHeight * (if long then 0.25 else 0.6), -length / 2 - 0.1),
			if parked then look.HeadlightOff else city.Headlight,
			if parked then Enum.Material.SmoothPlastic else Enum.Material.Neon
		)
		add(
			Vector3.new(width * 0.18, 0.5, 0.2),
			CFrame.new(at, clear + bodyHeight * (if long then 0.25 else 0.6), length / 2 + 0.1),
			if parked then look.TailLightOff else city.TailLight,
			if parked then Enum.Material.SmoothPlastic else Enum.Material.Neon
		)
	end
	-- Snow on a parked car's roof and bonnet, in the Christmas season
	if parked and snow then
		local roofLength = if long then length - 1 else length * 0.46 - 1.4
		add(
			Vector3.new(width - 1.2, 0.35, roofLength),
			CFrame.new(0, top + 0.17, if long then 0 else length * 0.06),
			snow
		)
		if not long then
			add(Vector3.new(width - 1.4, 0.25, length * 0.2), CFrame.new(0, clear + bodyHeight + 0.12, -length * 0.36), snow)
		end
	end
	return pieces
end

local started = false
local running: RBXScriptConnection? = nil
-- Starts the traffic, birds and plane. `snow`: a color for snow on the parked cars (the Christmas season). Safe to
-- call more than once; CityLife.stop() takes it all away so a new season can start it again
function CityLife.start(snow: Color3?)
	if started or not workspace:FindFirstChild("Rooftop") then
		return
	end
	started = true
	local old = workspace:FindFirstChild("CityLife")
	if old then
		old:Destroy()
	end
	local cityConfig = Config.City
	local folder = Instance.new("Folder")
	folder.Name = "CityLife"
	folder.Parent = workspace
	-- Each screen's own traffic: it only has to look alive, so it doesn't need to match other screens
	local rng = Random.new()
	local roads = CityLayout.roads()
	local street = CityLayout.streetY()
	local cx, cz = CityLayout.centre()
	local half = cityConfig.StreetWidth / 2
	local lane = cityConfig.LaneOffset

	local function nodeAt(n: number): Vector3
		local node = roads.nodes[n]
		return Vector3.new(node.x, street, node.z)
	end
	-- The lane along a street from node a to node b: in from a's crossing, out to b's, on the right-hand side
	local function streetLeg(a: number, b: number): Leg
		local pa, pb = nodeAt(a), nodeAt(b)
		local dir = (pb - pa).Unit
		local right = Vector3.new(-dir.Z, 0, dir.X)
		local from = pa + dir * half + right * lane
		local to = pb - dir * half + right * lane
		return { from = from, to = to, length = (to - from).Magnitude }
	end
	local function nextNode(from: number, at: number): number
		local options = {}
		for _, n in roads.links[at] do
			if n ~= from then
				table.insert(options, n)
			end
		end
		if #options == 0 then
			return from
		end
		return options[rng:NextInteger(1, #options)]
	end

	-- Moving cars, each starting somewhere along a random street
	local cars: { Car } = {}
	if #roads.nodes > 1 then
		for _ = 1, cityConfig.Cars do
			local from = rng:NextInteger(1, #roads.nodes)
			local links = roads.links[from]
			if #links == 0 then
				continue
			end
			local to = links[rng:NextInteger(1, #links)]
			local leg = streetLeg(from, to)
			table.insert(cars, {
				pieces = makeCar(folder, rng, false),
				speed = rng:NextNumber(cityConfig.CarSpeedMin, cityConfig.CarSpeedMax),
				from = from,
				to = to,
				leg = leg,
				travelled = rng:NextNumber(0, leg.length),
				turning = false,
				yaw = 0,
				near = true,
				pending = 0,
			})
		end
	end

	-- Parked cars along the near streets' kerbs: placed once
	local parkedParts: { BasePart } = {}
	local parkedFrames: { CFrame } = {}
	local nearSegments = {}
	for _, s in roads.segments do
		local mx, mz = (s.x1 + s.x2) / 2, (s.z1 + s.z2) / 2
		if math.sqrt((mx - cx) ^ 2 + (mz - cz) ^ 2) < cityConfig.NearRadius then
			table.insert(nearSegments, s)
		end
	end
	for _ = 1, if #nearSegments > 0 then cityConfig.ParkedCars else 0 do
		local s = nearSegments[rng:NextInteger(1, #nearSegments)]
		local a, b = Vector3.new(s.x1, street, s.z1), Vector3.new(s.x2, street, s.z2)
		local dir = (b - a).Unit
		local right = Vector3.new(-dir.Z, 0, dir.X)
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local along = rng:NextNumber(0.2, 0.8)
		local at = a:Lerp(b, along) + right * side * (half - 4)
		local frame = CFrame.lookAt(at, at + dir)
		for _, piece in makeCar(folder, rng, true, snow) do
			table.insert(parkedParts, piece.part)
			table.insert(parkedFrames, frame * piece.offset)
		end
	end
	if #parkedParts > 0 then
		workspace:BulkMoveTo(parkedParts, parkedFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	-- Birds: flocks circling the tower on wide, slowly wobbling loops, always well past the deck's edge
	local deck = CityLayout.deck()
	local deckReach = math.sqrt(((deck.maxX - deck.minX) / 2) ^ 2 + ((deck.maxZ - deck.minZ) / 2) ^ 2)
	type Bird = { body: BasePart, left: BasePart, right: BasePart, offset: Vector3, phase: number }
	type Flock = { radius: number, height: number, angle: number, speed: number, wobble: number, birds: { Bird } }
	local flocks: { Flock } = {}
	local birdScale = 2
	for f = 1, cityConfig.BirdFlocks do
		local radius = deckReach + rng:NextNumber(cityConfig.BirdMinDistance, cityConfig.BirdMaxDistance)
		local flock: Flock = {
			radius = radius,
			height = Config.Lodge.FloorTop + rng:NextNumber(-40, 80),
			angle = rng:NextNumber(0, math.pi * 2),
			speed = (cityConfig.BirdSpeed / radius) * (if f % 2 == 0 then -1 else 1),
			wobble = rng:NextNumber(0, math.pi * 2),
			birds = {},
		}
		for k = 1, cityConfig.BirdsPerFlock do
			-- A loose V: each bird a step back and to one side of the one before, with a little scatter
			local row = math.ceil((k - 1) / 2)
			local side = if k % 2 == 0 then 1 else -1
			local offset = Vector3.new(side * row * 4 + rng:NextNumber(-1, 1), rng:NextNumber(-1.5, 1.5), row * 5)
			table.insert(flock.birds, {
				body = part(folder, Vector3.new(0.5, 0.4, 1.5) * birdScale, Theme.City.Bird),
				left = part(folder, Vector3.new(1.3, 0.1, 0.8) * birdScale, Theme.City.Bird),
				right = part(folder, Vector3.new(1.3, 0.1, 0.8) * birdScale, Theme.City.Bird),
				offset = offset,
				phase = rng:NextNumber(0, math.pi * 2),
			})
		end
		table.insert(flocks, flock)
	end

	-- A plane crossing the far sky on a long straight line, out past the haze before it turns for the next pass
	local plane = {
		body = part(folder, Vector3.new(5, 5, 60), Theme.City.Plane),
		wing = part(folder, Vector3.new(56, 1, 10), Theme.City.Plane),
		tail = part(folder, Vector3.new(1, 10, 8), Theme.City.Plane),
		light = part(folder, Vector3.new(1.5, 1.5, 1.5), Theme.City.Beacon, Enum.Material.Neon),
		travelled = 0,
		heading = rng:NextNumber(0, math.pi * 2),
	}
	local planeSpan = cityConfig.HorizonRadius * 2

	-- The towers' beacons, found once the city has loaded
	local beacons: { BasePart } = {}
	local cityFolder = workspace:FindFirstChild("City")
	local function findBeacons()
		local loaded = workspace:FindFirstChild("City")
		if loaded then
			for _, item in loaded:GetDescendants() do
				if item.Name == "Beacon" and item:IsA("BasePart") then
					table.insert(beacons, item)
				end
			end
		end
	end
	if cityFolder and cityFolder:GetAttribute("Ready") then
		findBeacons()
	elseif cityFolder then
		cityFolder:GetAttributeChangedSignal("Ready"):Once(findBeacons)
	end

	local moveParts: { BasePart } = {}
	local moveFrames: { CFrame } = {}
	local clock = 0
	local frame = 0
	local nearRadius = cityConfig.NearRadius

	local function advance(car: Car, distance: number)
		car.travelled += distance
		while car.travelled >= car.leg.length do
			car.travelled -= car.leg.length
			if car.turning then
				-- Through the crossing: onto the next street
				car.turning = false
				car.leg = streetLeg(car.from, car.to)
			else
				-- At the end of a street: a short connector across the crossing to the next street's lane
				local nextTo = nextNode(car.from, car.to)
				local outLeg = streetLeg(car.to, nextTo)
				local exit = car.leg.to
				car.from, car.to = car.to, nextTo
				car.turning = true
				car.leg = { from = exit, to = outLeg.from, length = math.max((outLeg.from - exit).Magnitude, 0.01) }
			end
		end
	end

	local function carFrame(car: Car): CFrame
		local leg = car.leg
		local t = car.travelled / leg.length
		local at = leg.from:Lerp(leg.to, t)
		local dir = leg.to - leg.from
		if dir.Magnitude < 1e-3 then
			dir = Vector3.new(0, 0, -1)
		end
		return CFrame.lookAt(at, at + dir)
	end

	running = RunService.Heartbeat:Connect(function(dt: number)
		clock += dt
		frame += 1
		table.clear(moveParts)
		table.clear(moveFrames)
		for _, car in cars do
			car.pending += dt
			local position = car.leg.from
			car.near = math.sqrt((position.X - cx) ^ 2 + (position.Z - cz) ^ 2) < nearRadius
			if car.near or frame % cityConfig.CarFarUpdateEvery == 0 then
				advance(car, car.speed * car.pending)
				car.pending = 0
				local base = carFrame(car)
				for _, piece in car.pieces do
					table.insert(moveParts, piece.part)
					table.insert(moveFrames, base * piece.offset)
				end
			end
		end
		for _, flock in flocks do
			flock.angle += flock.speed * dt
			local wobble = math.sin(clock * 0.21 + flock.wobble)
			local radius = flock.radius * (1 + 0.12 * wobble)
			local centre = Vector3.new(
				cx + math.cos(flock.angle) * radius,
				flock.height + 10 * math.sin(clock * 0.33 + flock.wobble),
				cz + math.sin(flock.angle) * radius
			)
			-- Facing along the loop
			local sign = if flock.speed >= 0 then 1 else -1
			local forward = Vector3.new(-math.sin(flock.angle) * sign, 0, math.cos(flock.angle) * sign)
			local leader = CFrame.lookAt(centre, centre + forward)
			for _, bird in flock.birds do
				local body = leader * CFrame.new(bird.offset * birdScale)
				local flap = math.rad(Theme.City.WingAngle)
					* math.sin(clock * Theme.City.WingFlapsPerSecond * math.pi * 2 + bird.phase)
				local span = bird.left.Size.X / 2
				table.insert(moveParts, bird.body)
				table.insert(moveFrames, body)
				table.insert(moveParts, bird.left)
				table.insert(moveFrames, body * CFrame.Angles(0, 0, flap) * CFrame.new(-span, 0, 0))
				table.insert(moveParts, bird.right)
				table.insert(moveFrames, body * CFrame.Angles(0, 0, -flap) * CFrame.new(span, 0, 0))
			end
		end
		-- The plane
		plane.travelled += cityConfig.PlaneSpeed * dt
		if plane.travelled > planeSpan then
			plane.travelled = 0
			plane.heading = rng:NextNumber(0, math.pi * 2)
		end
		local across = Vector3.new(math.cos(plane.heading), 0, math.sin(plane.heading))
		local side = Vector3.new(-across.Z, 0, across.X)
		local planeAt = Vector3.new(cx, Config.Lodge.FloorTop + cityConfig.PlaneHeight, cz)
			+ side * cityConfig.PlaneDistance
			+ across * (plane.travelled - planeSpan / 2)
		local planeFrame = CFrame.lookAt(planeAt, planeAt + across)
		table.insert(moveParts, plane.body)
		table.insert(moveFrames, planeFrame)
		table.insert(moveParts, plane.wing)
		table.insert(moveFrames, planeFrame * CFrame.new(0, 0, 2))
		table.insert(moveParts, plane.tail)
		table.insert(moveFrames, planeFrame * CFrame.new(0, 6, 26))
		table.insert(moveParts, plane.light)
		table.insert(moveFrames, planeFrame * CFrame.new(0, -3, 0))
		workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)

		local on = (clock % Theme.City.BeaconBlinkSeconds) < Theme.City.BeaconBlinkSeconds * 0.5
		local transparency = if on then 0 else 0.85
		if beacons[1] and beacons[1].Transparency ~= transparency then
			for _, beacon in beacons do
				beacon.Transparency = transparency
			end
			plane.light.Transparency = transparency
		end
	end)
end

-- Takes the traffic, birds and plane away
function CityLife.stop()
	if running then
		running:Disconnect()
		running = nil
	end
	started = false
	local folder = workspace:FindFirstChild("CityLife")
	if folder then
		folder:Destroy()
	end
end

return CityLife
