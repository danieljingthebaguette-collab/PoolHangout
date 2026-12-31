--!strict
-- The top-down view's camera: fixed straight above the table, framed so the whole table fits between the HUD around it,
-- with its length across the screen and the long side farthest from you at the top: from your seat, or if you have
-- none, from where you stand as the view opens. It stays that way while the view is on, so it never swirls as your
-- character moves. Close in on your turn, and a little farther out when it isn't, so you can tell at a glance. Every
-- change eases over Config.Camera.EaseSeconds: into the view, between close and far, and back out to your normal camera
-- behind your character, which then takes over again. ShotController decides when.
--
-- While a shot runs on this table (TableView.isBusy: from the cue's strike until the server's result), the shot camera
-- (Config.Camera.Shot) can take over inside the view: "cinematic" eases down low beside the table, behind the shot (it
-- faces the way the cue ball first rolls) and follows the moving balls (Shared/ShotCamera.luau), "reduced" eases to one
-- fixed angled view of the whole table from your side, and "classic" stays above. Once it faces the shot it never
-- turns, only pans and zooms smoothly; it keeps in front of the environment (and inside the lodge's walls while the lodge
-- is the room), holds a moment on the result, then eases back
-- above. Display only.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Geometry = require(ReplicatedStorage.Shared.Physics.Geometry)
local ShotCamera = require(ReplicatedStorage.Shared.ShotCamera)
local TableLayout = require(ReplicatedStorage.Shared.TableLayout)
local TableSpace = require(ReplicatedStorage.Shared.TableSpace)
local Theme = require(ReplicatedStorage.Shared.Theme)
local AimIndicator = require(script.Parent.AimIndicator)
local Device = require(script.Parent.Device)
local Hints = require(script.Parent.Hints)
local PhoneHud = require(script.Parent.PhoneHud)
local PowerMeter = require(script.Parent.PowerMeter)
local PremiumLook = require(script.Parent.PremiumLook)
local ItemSlots = require(script.Parent.ItemSlots)
local ShotPose = require(script.Parent.ShotPose)
local TableView = require(script.Parent.TableView)
local TopBar = require(script.Parent.TopBar)
local UiScale = require(script.Parent.UiScale)

local function isMode(value: unknown): boolean
	return value == "classic" or value == "cinematic" or value == "reduced"
end

-- This player's shot camera setting (Settings: the settings page, or a tester's K; saved)
local chosenMode: string = Config.Settings.ShotCamera

-- The shot camera's mode for this screen
local function shotMode(): string
	return if isMode(chosenMode) then chosenMode else Config.Settings.ShotCamera
end

local TopDownView = {}

-- The lodge's walls (TableLayout.room), which the shot camera stays inside while the lodge is the place's room: worked
-- out once. On the rooftop there are no walls; the shot camera pulls in front of the environment instead (shotFraming)
local roomBounds: TableLayout.Room? = nil

-- Camera ownership (2026-12-12). Each table has its own view, and only the one that opened last may move the camera
-- or hand it back to Roblox: a view still easing out when another opens stops at once, and never puts the camera
-- type back under the new one (found reading the code: both used to write the camera each frame until the old ease
-- ended, and the old one's end handed the camera to Roblox's for a frame).
local owner: number? = nil

-- The environment the cameras keep in front of: the lodge's room or the rooftop's deck and its furniture. Characters,
-- tables and the city drawn on this screen are never in it.
local environmentParams = RaycastParams.new()
environmentParams.FilterType = Enum.RaycastFilterType.Include
local function environment(): { Instance }
	local found: { Instance } = {}
	for _, name in { "Lodge", "Rooftop" } do
		local item = workspace:FindFirstChild(name)
		if item then
			table.insert(found, item)
		end
	end
	return found
end
-- Where a camera at `to`, looking at `from`, has to stop to stay in front of the environment: like Roblox's own
-- camera pulling in past a wall, with `room` studs to spare
local function clearOf(from: Vector3, to: Vector3, room: number): Vector3
	local list = environment()
	if #list == 0 then
		return to
	end
	environmentParams.FilterDescendantsInstances = list
	local hit = workspace:Raycast(from, to - from, environmentParams)
	if not hit then
		return to
	end
	local along = (to - from).Unit
	return from + along * math.max(hit.Distance - room, 0.2)
end

-- Shift Lock (2026-12-12). With it on, Roblox's camera module locks the mouse to the screen's centre and turns the
-- character to face the camera. While a table view holds the camera (Scriptable), Roblox's camera module has no
-- camera controller running, so nothing turns the character; but the mouse could still be left locked, which stops
-- the cursor aiming. So while the view holds the camera, this screen keeps the mouse free every frame. The player's
-- Shift Lock itself is never switched (a LocalScript can't change Player.DevEnableMouseLock: found 2026-12-12), so
-- leaving the view hands Roblox's camera back with Shift Lock on or off just as the player left it, and Shift pressed
-- during the view simply takes effect afterwards.
local function freeMouse()
	if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end

-- Eases: smootherstep, which starts and stops with no jolt in speed or acceleration
local function smoother(t: number): number
	return t * t * t * (t * (t * 6 - 15) + 10)
end

-- The pockets' middles in table space, which the shot camera leans toward when a ball is about to drop
local pocketSpots: { ShotCamera.Pocket } = {}
for _, pocket in Geometry.build(Config.Table).pockets do
	table.insert(pocketSpots, { x = pocket.x, y = pocket.y })
end

-- For the test panel: the shot camera's mode in use now
function TopDownView.shotMode(): string
	return shotMode()
end

-- The settings page's Shot camera choice
function TopDownView.setShotMode(mode: string)
	chosenMode = mode
end

-- Views made so far, so each binds its camera update under its own name: a view made as another goes never unbinds the
-- new one's
local views = 0

export type View = {
	-- Eases into the view, close in or (with `far`) farther out, turned for `seat` (in turn order) if this player has one
	enter: (far: boolean, seat: number?) -> (),
	-- Eases back to the normal camera, or at once with `instant`
	leave: (instant: boolean?) -> (),
	-- Eases between close in and farther out while the view is on
	setFar: (far: boolean) -> (),
	isOn: () -> boolean,
	-- Whether it's turned round for this player, with the felt's +Z long side at the top
	isTurned: () -> boolean,
	-- Turns the normal camera to face the table from behind a seat's marker
	faceTable: (seat: number) -> (),
}

-- The normal camera to come back to: its type, which way it looks, how far it sits from your character, and its field
-- of view
-- `from` is where the character's head was as the view opened, to tell whether they've moved since (leave)
type Normal = { cameraType: Enum.CameraType, look: Vector3, distance: number, fieldOfView: number, from: Vector3 }

-- The "Camera glide" setting: on, every change of view eases over Config.Camera.EaseSeconds; off, it cuts
local glide = true

-- The lodge's roof, beams and lanterns (Workspace.Lodge.Overhead, tools/BuildArena.luau) sit below the top-down
-- camera, so they hide on this screen while any table's view is on, until its ease back out ends. Their lights still
-- shine, but a hidden roof casts no shade (found 2026-12-10): the sun and the open sky's ambient flooded in and washed
-- the felt and the floor out. So while it's hidden, this screen's Lighting stands in for the roof's shade
-- (Theme.RoofShade): no sun, and the sky's ambient the same as the room's, so the room looks lit as it does with
-- the roof on. Lighting changes made on a client stay on that screen.
local overheadViews: { [number]: boolean? } = {}
local overheadAdded: RBXScriptConnection? = nil
-- The place's sun and sky ambient while the shade stands in, to put back
local daylight: { brightness: number, outdoorAmbient: Color3 }? = nil
local function hideOverheadPart(item: Instance)
	if item:IsA("BasePart") then
		item.LocalTransparencyModifier = if next(overheadViews) then 1 else 0
	end
end
local function setRoofShade(on: boolean)
	if on and not daylight then
		daylight = { brightness = Lighting.Brightness, outdoorAmbient = Lighting.OutdoorAmbient }
		Lighting.Brightness = Theme.RoofShade.SunBrightness
		Lighting.OutdoorAmbient = Lighting.Ambient
	elseif not on and daylight then
		Lighting.Brightness = daylight.brightness
		Lighting.OutdoorAmbient = daylight.outdoorAmbient
		daylight = nil
	end
end
local function setOverheadHidden(view: number, hidden: boolean)
	overheadViews[view] = if hidden then true else nil
	-- Only with the lodge's roof there to stand in for, so an empty test place keeps its daylight
	local hasRoof = workspace:FindFirstChild("Lodge") ~= nil
		and (workspace :: any).Lodge:FindFirstChild("Overhead") ~= nil
	setRoofShade(hasRoof and next(overheadViews) ~= nil)
	-- The premium environment's canopy and table lights (Client/PremiumLook) hang over the tables the same way; they
	-- shade nothing, so the light stays as it is
	local premium = PremiumLook.overhead()
	if premium then
		for _, item in premium:GetDescendants() do
			hideOverheadPart(item)
		end
	end
	local lodge = workspace:FindFirstChild("Lodge")
	local overhead = lodge and lodge:FindFirstChild("Overhead")
	if not overhead then
		return
	end
	for _, item in overhead:GetDescendants() do
		hideOverheadPart(item)
	end
	-- Parts that stream in while it's hidden hide too
	if next(overheadViews) and not overheadAdded then
		overheadAdded = overhead.DescendantAdded:Connect(hideOverheadPart)
	elseif not next(overheadViews) and overheadAdded then
		overheadAdded:Disconnect()
		overheadAdded = nil
	end
end

function TopDownView.setGlide(on: boolean)
	glide = on
end

function TopDownView.new(tableModel: Model, felt: BasePart): View
	views += 1
	local viewId = views
	-- Moves the camera each frame just after Roblox's camera, before anything that places itself from the camera
	-- (the aim indicator, the balls' ink edges), so they all use this frame's camera
	local bindName = `TopDownViewCamera{views}`
	-- Set while the view is on, and while it eases back out to it
	local saved: Normal? = nil
	local leaving: Normal? = nil
	local far = false
	-- Turned round, with the felt's +Z long side at the top, for a viewer on its −Z side (side A's seats)
	local flipped = false
	-- An ease under way: where it started, where it's headed (worked out each frame, since the character or the screen
	-- can move meanwhile), how far through, and what to do when it ends
	local easing: {
		from: CFrame,
		fromFov: number,
		target: () -> (CFrame, number),
		t: number,
		seconds: number,
		done: (() -> ())?,
		-- Keep aiming at the felt the whole way (into and out of the shot camera)
		orbit: boolean,
	}? =
		nil
	local bound = false
	-- The shot camera while a shot runs here and the view is on: its mode, what it follows, whether it frames the whole
	-- table (the break, or "reduced"), and the frame it shows now, eased towards the action
	local shot: {
		mode: string,
		tracker: ShotCamera.Tracker,
		wide: boolean,
		frame: ShotCamera.Frame,
		distance: number,
		-- Seconds since it started
		elapsed: number,
		-- Which way it faces across the felt: in the world (flat) and in table space. It starts from your side and turns
		-- to face the shot as the cue ball first moves (`aimed`), from where the cue ball started (`startX/Y`)
		heading: Vector3,
		headingX: number,
		headingY: number,
		aimed: boolean,
		startX: number,
		startY: number,
		-- Seconds since the balls stopped, while it holds on the result
		stopped: number,
		-- The shot it's showing (TableView.currentShot)
		id: number?,
	}? =
		nil

	-- Screen space, in pixels, the view keeps clear around the table for the HUD: the meter (and on phones the Lock
	-- button) on the left, the sunk-ball tray on the right, the top bar's cards and their item strips above, and the
	-- gear and the control hints below
	-- Read fresh each time, in screen pixels: the phone layout changes the top bar and the hints, Device.isTouch() can
	-- change with the input in use, and a notch's safe-area insets come on top at the sides
	local function reserves(viewport: Vector2): (number, number, number, number)
		local s = UiScale.get()
		local safe = Device.safeArea()
		local insetLeft = math.max(safe.Min.X, 0)
		local insetRight = if safe.Max.X > 0 then math.max(viewport.X - safe.Max.X, 0) else 0
		local phone = PhoneHud.get()
		if phone then
			-- A phone keeps one column each side, the meter and spin on the left, the squares and touch buttons on the
			-- right; sideColumn already has the UI scale in it
			return phone.sideColumn + insetLeft,
				phone.sideColumn + insetRight,
				(TopBar.height() + Theme.Ui.Padding) * s,
				math.max(Hints.bottomBand() * s, ItemSlots.reserve(viewport.Y))
		end
		local left = Theme.Ui.MeterReserve + (if Device.isTouch() then Theme.Ui.LockButtonWidth + Theme.Ui.Padding else 0)
		-- A tablet's home bar at the bottom (0 on a PC)
		local insetBottom = if safe.Max.Y > 0 then math.max(viewport.Y - safe.Max.Y, 0) else 0
		return left * s + insetLeft,
			Theme.Ui.TrayReserve * s + insetRight,
			(TopBar.height() + Theme.Ui.Padding) * s,
			math.max(Hints.bottomBand() * s, ItemSlots.reserve(viewport.Y)) + insetBottom
	end

	-- The top-down camera, close in or farther out
	local function framing(): (CFrame, number)
		local camera = workspace.CurrentCamera
		local viewport = camera.ViewportSize
		-- The bottom keeps clear for the control hints and your ability squares and bar, which scale with the screen
		local padLeft, padRight, padTop, padBottom = reserves(viewport)
		local freeWidth = 1 - (padLeft + padRight) / viewport.X
		local freeHeight = 1 - (padTop + padBottom) / viewport.Y
		local tanHalfHeight = math.tan(math.rad(Config.Camera.TopDownFieldOfView / 2))
		local tanHalfWidth = tanHalfHeight * viewport.X / viewport.Y
		-- High enough that the whole table fits between the reserves, with its length across the screen
		local margin = Config.Camera.TopDownMargin
		local height = math.max(
			(Config.Table.Length / 2 + margin) / (tanHalfWidth * freeWidth),
			(Config.Table.Width / 2 + margin) / (tanHalfHeight * freeHeight)
		) * (if far then Config.Camera.WatchingHeight else 1)
		-- Slide the view so the table sits in the middle of the space the reserves leave. The screen's up is the
		-- felt's LookVector.
		local shiftX = (padLeft - padRight) / viewport.X * height * tanHalfWidth
		local shiftY = (padTop - padBottom) / viewport.Y * height * tanHalfHeight
		-- The screen's right and up: along the felt's length, and its far long side
		local right, up = felt.CFrame.RightVector, felt.CFrame.LookVector
		if flipped then
			right, up = -right, -up
		end
		return CFrame.fromMatrix(
			felt.Position + felt.CFrame.UpVector * height - right * shiftX + up * shiftY,
			right,
			up
		),
			Config.Camera.TopDownFieldOfView
	end

	-- Where the normal camera sits now: behind your character the way it looked before the view
	local function focus(): Vector3
		local character = Players.LocalPlayer.Character
		local head = character and character:FindFirstChild("Head")
		return if head and head:IsA("BasePart") then head.Position else workspace.CurrentCamera.Focus.Position
	end
	local function normal(state: Normal): (CFrame, number)
		local at = focus()
		-- Never straight up or down: Roblox's camera can't take a look that's exactly vertical
		local look = state.look
		if math.abs(look.Y) > Config.Camera.MaxNormalPitch then
			local flat = Vector3.new(look.X, 0, look.Z)
			flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
			local y = math.sign(look.Y) * Config.Camera.MaxNormalPitch
			look = flat * math.sqrt(1 - y * y) + Vector3.new(0, y, 0)
		end
		-- In front of the floor, walls and furniture, like Roblox's camera keeps itself: looking up from beside a table
		-- used to ease the camera under the floor before Roblox's took over and popped it back (2026-12-12)
		local position = clearOf(at, at - look * state.distance, Config.Camera.NormalClearance)
		return CFrame.lookAt(position, at), state.fieldOfView
	end

	-- The balls as this screen draws them, in table space, for the shot camera
	local function drawnBalls(): { ShotCamera.Ball }
		local balls: { ShotCamera.Ball } = {}
		local folder = tableModel:FindFirstChild("Balls")
		if folder then
			for _, part in folder:GetChildren() do
				local id = tonumber(string.match(part.Name, "^Ball(%d+)$"))
				if id and part:IsA("BasePart") then
					local x, y = TableSpace.toTable(felt, part.Position)
					table.insert(balls, { id = id, x = x, y = y, shown = part.Transparency < 1 })
				end
			end
		end
		return balls
	end

	-- A fresh rack: every object ball showing and packed into the triangle, so the shot about to roll is a break
	local function isRack(balls: { ShotCamera.Ball }): boolean
		local minX, maxX, minY, maxY, count = math.huge, -math.huge, math.huge, -math.huge, 0
		for _, ball in balls do
			if ball.id ~= 0 and ball.shown then
				count += 1
				minX, maxX = math.min(minX, ball.x), math.max(maxX, ball.x)
				minY, maxY = math.min(minY, ball.y), math.max(maxY, ball.y)
			end
		end
		-- Five rows of balls each way, with a little room
		local span = Config.Table.BallRadius * 2 * 5.5
		return count == 15 and maxX - minX < span and maxY - minY < span
	end

	-- The shot camera's view of its frame: from your side of the table (the top-down view's bottom edge), looking down
	-- across it at a fixed heading, so it never swirls
	-- The share of the screen the HUD leaves free across and up (the same reserves as the top-down view), and how far
	-- the free area's middle sits from the screen's, as a share of the screen across and up
	local function hudSpace(): (number, number, number, number)
		local viewport = workspace.CurrentCamera.ViewportSize
		local padLeft, padRight, padTop, padBottom = reserves(viewport)
		return 1 - (padLeft + padRight) / viewport.X,
			1 - (padTop + padBottom) / viewport.Y,
			(padLeft - padRight) / viewport.X,
			(padTop - padBottom) / viewport.Y
	end

	local function shotFraming(): (CFrame, number)
		local state = shot :: any
		local settings = Config.Camera.Shot
		local pitch = math.rad(if state.mode == "reduced" then settings.ReducedPitch else settings.Pitch)
		local middle = TableSpace.toWorld(felt, state.frame.x, state.frame.y, 0).Position
		local look = state.heading * math.cos(pitch) - Vector3.yAxis * math.sin(pitch)
		local distance = state.distance
		local position = middle - look * distance
		-- Inside the lodge's walls, while the lodge is the room: if it would pass one, come in along the same line of
		-- sight until it doesn't. The open rooftop has no walls.
		if workspace:FindFirstChild("Lodge") then
			local room: TableLayout.Room = roomBounds or TableLayout.room()
			roomBounds = room
			local wall = settings.WallMargin
			for _ = 1, 24 do
				local inside = position.X > room.minX + wall
					and position.X < room.maxX - wall
					and position.Z > room.minZ + wall
					and position.Z < room.maxZ - wall
				if inside or distance <= settings.MinDistance * 0.5 then
					break
				end
				distance *= 0.92
				position = middle - look * distance
			end
		end
		-- In front of anything in the environment between the action and the camera (a planter, the bar's canopy),
		-- along the same line of sight, never nearer than half the closest framing
		local clear = clearOf(middle, position, settings.WallMargin)
		if (clear - middle).Magnitude < (position - middle).Magnitude then
			position = middle - look * math.max((clear - middle).Magnitude, settings.MinDistance * 0.5)
		end
		-- Never down among the rails: at least MinHeight above the felt
		local lowest = felt.Position.Y + felt.Size.Y / 2 + settings.MinHeight
		if position.Y < lowest then
			position = Vector3.new(position.X, lowest, position.Z)
		end
		local view = CFrame.lookAt(position, middle)
		-- Slide sideways and up so the action sits in the middle of the space the HUD leaves, not under it
		local viewport = workspace.CurrentCamera.ViewportSize
		local tanHalfHeight = math.tan(math.rad(settings.FieldOfView / 2))
		local tanHalfWidth = tanHalfHeight * viewport.X / viewport.Y
		local _, _, offX, offY = hudSpace()
		local depth = (middle - position).Magnitude
		local shift = -view.RightVector * (offX * depth * tanHalfWidth) + view.UpVector * (offY * depth * tanHalfHeight)
		return view + shift, settings.FieldOfView
	end

	-- Whatever the view shows now: the shot camera while a shot runs, else straight above
	local function viewFraming(): (CFrame, number)
		if shot then
			return shotFraming()
		end
		return framing()
	end

	local function shotDistance(
		frame: ShotCamera.Frame,
		mode: string,
		headingX: number,
		headingY: number,
		wide: boolean
	): number
		local settings = Config.Camera.Shot
		local viewport = workspace.CurrentCamera.ViewportSize
		local tanHalfHeight = math.tan(math.rad(settings.FieldOfView / 2))
		local pitch = math.rad(if mode == "reduced" then settings.ReducedPitch else settings.Pitch)
		-- Fit the frame in the space the HUD leaves free, along the way the camera faces
		local freeWidth, freeHeight = hudSpace()
		return ShotCamera.distance(
			frame,
			pitch,
			tanHalfHeight * viewport.X / viewport.Y * freeWidth,
			tanHalfHeight * freeHeight,
			settings.MinDistance,
			if wide then math.huge else settings.MaxDistance,
			headingX,
			headingY
		)
	end

	local easeTo: (target: () -> (CFrame, number), seconds: number?, done: (() -> ())?, orbit: boolean?) -> ()

	-- Starts, follows and ends the shot camera with this table's shots, while the view is on
	local function updateShot(dt: number)
		local busy = TableView.isBusy(tableModel)
		local settings = Config.Camera.Shot
		local halfX, halfY = Config.Table.Length / 2, Config.Table.Width / 2
		local state = shot
		if not state then
			local mode = shotMode()
			if not (busy and saved and mode ~= "classic") then
				return
			end
			local balls = drawnBalls()
			local tracker = ShotCamera.newTracker()
			ShotCamera.observe(tracker, balls, 0, settings)
			local wide = mode == "reduced" or (settings.BreakWide and isRack(balls))
			local frame = ShotCamera.target(tracker, settings, halfX, halfY, wide)
			-- From your side: the felt's LookVector is table space's −y, the top-down view's up. "reduced" keeps it (one
			-- fixed view); "cinematic" faces the shot from the very first frame, the way the cue ball starts rolling, so
			-- the swing down never changes direction halfway (it used to turn once the cue ball had moved)
			local sideY = if flipped then 1 else -1
			local id, dirX, dirY = TableView.currentShot(tableModel)
			local facesShot = mode == "cinematic" and (dirX ~= 0 or dirY ~= 0)
			local headingX, headingY = if facesShot then dirX else 0, if facesShot then dirY else sideY
			local heading = if flipped then -felt.CFrame.LookVector else felt.CFrame.LookVector
			if facesShot then
				heading = (felt.CFrame:VectorToWorldSpace(Vector3.new(dirX, 0, dirY)) * Vector3.new(1, 0, 1)).Unit
			end
			local cue = tracker.balls[0]
			shot = {
				mode = mode,
				tracker = tracker,
				wide = wide,
				frame = frame,
				distance = shotDistance(frame, mode, headingX, headingY, wide),
				elapsed = 0,
				heading = heading,
				headingX = headingX,
				headingY = headingY,
				aimed = mode == "reduced" or facesShot,
				startX = if cue then cue.x else 0,
				startY = if cue then cue.y else 0,
				stopped = 0,
				id = id,
			}
			-- The shot plays slower while the camera swings down, so the eye keeps the cue ball (presentation only)
			if mode == "cinematic" then
				TableView.slowMotion(tableModel)
			end
			easeTo(viewFraming, settings.EnterSeconds, nil, true)
			return
		end
		-- Another shot started while this one was still showing (it held on the result): start again for the new one
		local id = TableView.currentShot(tableModel)
		if busy and id ~= nil and id ~= state.id then
			shot = nil
			return
		end
		state.elapsed += dt
		-- Once the balls stop, hold on the result a moment, then back up; never before the view has arrived and held a
		-- moment, so a short shot doesn't bob. The hold counts from when the drawn balls stop (the tracker, last frame),
		-- not from the server's result, which comes ResolveBufferSeconds plus the ping later: counting from the result
		-- kept the next turn's aim hidden about 1.05 s after the balls stopped (measured 2026-12-26). It still never
		-- swings up before the result, so the next turn's controls never show for a shot that isn't over.
		local stillShown = not ShotCamera.active(state.tracker) and state.elapsed > settings.EnterSeconds
		state.stopped = if busy and not stillShown then 0 else state.stopped + dt
		if
			not busy
			and state.stopped >= settings.EndHoldSeconds
			and state.elapsed >= settings.EnterSeconds + settings.MinHoldSeconds
		then
			-- The shot's over: back up above the table
			shot = nil
			easeTo(framing, settings.ReturnSeconds, nil, true)
			return
		end
		ShotCamera.observe(state.tracker, drawnBalls(), dt, settings)
		if state.mode == "reduced" then
			return
		end
		-- Face the shot: the way the cue ball first rolls, once it has moved a little. Turning happens inside the ease
		-- down, which works the view out afresh every frame, so it never swings round afterwards.
		if not state.aimed then
			local cue = state.tracker.balls[0]
			if cue then
				local dx, dy = cue.x - state.startX, cue.y - state.startY
				local moved = math.sqrt(dx * dx + dy * dy)
				if moved > 0.02 then
					state.aimed = true
					state.headingX, state.headingY = dx / moved, dy / moved
					local world = felt.CFrame:VectorToWorldSpace(Vector3.new(state.headingX, 0, state.headingY))
					state.heading = (world * Vector3.new(1, 0, 1)).Unit
				end
			end
		end
		local want = ShotCamera.target(state.tracker, settings, halfX, halfY, state.wide, pocketSpots)
		local frame = state.frame
		frame.x = ShotCamera.approach(frame.x, want.x, dt, settings.PanSeconds, settings.MaxPanSpeed)
		frame.y = ShotCamera.approach(frame.y, want.y, dt, settings.PanSeconds, settings.MaxPanSpeed)
		frame.halfX = ShotCamera.approach(frame.halfX, want.halfX, dt, settings.ZoomSeconds, settings.MaxZoomSpeed)
		frame.halfY = ShotCamera.approach(frame.halfY, want.halfY, dt, settings.ZoomSeconds, settings.MaxZoomSpeed)
		state.distance = ShotCamera.approach(
			state.distance,
			shotDistance(frame, state.mode, state.headingX, state.headingY, state.wide),
			dt,
			settings.ZoomSeconds,
			settings.MaxZoomSpeed
		)
	end

	-- Characters between the shot camera and the action, faded on this screen only (ShotPose draws them): how faded
	-- each is now, easing in and out
	local fades: { [Model]: number } = {}
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include

	-- The characters in the world but this screen's own (hidden in the view anyway): players' and Coach's
	local function others(): { Instance }
		local found: { Instance } = {}
		local mine = Players.LocalPlayer.Character
		for _, child in workspace:GetChildren() do
			if child ~= mine and child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
				table.insert(found, child)
			end
		end
		return found
	end

	local function updateFades(dt: number)
		local settings = Config.Camera.Shot
		-- How see-through each character should be now: anyone at this table hidden whole, like the top-down view does,
		-- and anyone else between the camera and the action faded
		local blocking: { [Model]: number } = {}
		local state = shot
		if state and saved then
			local candidates = others()
			local reachX = Config.Table.Length / 2 + settings.NearTableHide
			local reachY = Config.Table.Width / 2 + settings.NearTableHide
			for _, model in candidates do
				local root = (model :: Model).PrimaryPart
				if root then
					local x, y = TableSpace.toTable(felt, root.Position)
					if math.abs(x) < reachX and math.abs(y) < reachY then
						blocking[model :: Model] = 1
					end
				end
			end
			if #candidates > 0 then
				rayParams.FilterDescendantsInstances = candidates
				local origin = workspace.CurrentCamera.CFrame.Position
				local radius = Config.Table.BallRadius
				-- The frame's middle and every ball still on the table, moving or not: a hat over a ball at rest hides
				-- part of the table too (seen with real avatars, 2026-12-03)
				local targets = { TableSpace.toWorld(felt, state.frame.x, state.frame.y, 0).Position }
				for _, track in state.tracker.balls do
					if track.shown then
						table.insert(targets, TableSpace.toWorld(felt, track.x, track.y, radius).Position)
					end
				end
				for _, target in targets do
					local hit = workspace:Raycast(origin, target - origin, rayParams)
					local model = hit and hit.Instance
					while model and model.Parent ~= workspace do
						model = model.Parent
					end
					if model and model:IsA("Model") then
						blocking[model] = math.max(blocking[model] or 0, settings.ObstructionFade)
					end
				end
			end
		end
		local change = dt / settings.ObstructionFadeSeconds
		for model, most in blocking do
			fades[model] = math.min((fades[model] or 0) + change, most)
		end
		for model, amount in fades do
			if not blocking[model] then
				local left = amount - change
				if left > 0 then
					fades[model] = left
				else
					fades[model] = nil
				end
			end
		end
		ShotPose.setObstructing(fades)
	end

	-- Where a camera's line of sight meets the felt's top, or a point well ahead if it looks above it
	local function onFelt(view: CFrame): Vector3
		local look = view.LookVector
		if look.Y > -1e-3 then
			return view.Position + look * 20
		end
		local feltTop = felt.Position.Y + felt.Size.Y / 2
		return view.Position + look * ((feltTop - view.Position.Y) / look.Y)
	end

	-- Holds back the cue (on this screen only), the aim indicator and the control hints, or lets them show again
	local controlsHeld = false
	local function holdControls(on: boolean)
		if on == controlsHeld then
			return
		end
		controlsHeld = on
		AimIndicator.setPaused(on)
		Hints.setPaused(on)
		PowerMeter.setPaused(on)
		local cue = tableModel:FindFirstChild("Cue")
		if cue then
			for _, item in cue:GetDescendants() do
				if item:IsA("BasePart") then
					item.LocalTransparencyModifier = if on then 1 else 0
				end
			end
		end
	end

	local function update(dt: number)
		local camera = workspace.CurrentCamera
		if owner ~= viewId and not saved then
			-- Another table's view opened while this one eased out: it has the camera now, so stop here without touching
			-- the camera, and let the roof come back
			if easing then
				easing = nil
				leaving = nil
				setOverheadHidden(viewId, false)
			end
			if bound then
				RunService:UnbindFromRenderStep(bindName)
				bound = false
			end
			return
		end
		if saved then
			updateShot(dt)
			updateFades(dt)
		end
		local ease = easing
		if ease then
			ease.t = if glide then math.min(ease.t + dt / ease.seconds, 1) else 1
			local smooth = smoother(ease.t)
			local to, toFov = ease.target()
			if ease.orbit then
				-- Into or out of the shot camera: aim at the felt the whole way, from the point the old view looks at to
				-- the point the new one does, so the table never leaves the screen while the camera swings down or up
				local fromLook, toLook = onFelt(ease.from), onFelt(to)
				local position, look = ease.from.Position:Lerp(to.Position, smooth), fromLook:Lerp(toLook, smooth)
				-- The table turns on screen only as the camera tilts, in step with it, finishing once the tilt is TurnShare
				-- of the way: one move, never a flat spin seen from straight above and then a tilt
				local function pitchOf(from: Vector3, at: Vector3): number
					local direction = at - from
					return if direction.Magnitude > 1e-6 then math.asin(math.clamp(-direction.Unit.Y, -1, 1)) else 0
				end
				local fromPitch, toPitch = pitchOf(ease.from.Position, fromLook), pitchOf(to.Position, toLook)
				local tilt = if math.abs(toPitch - fromPitch) > 1e-4
					then math.clamp((pitchOf(position, look) - fromPitch) / (toPitch - fromPitch), 0, 1)
					else smooth
				local turn = math.min(tilt / Config.Camera.Shot.TurnShare, 1)
				local up = ease.from.UpVector:Lerp(to.UpVector, turn * turn * (3 - 2 * turn))
				camera.CFrame = CFrame.lookAt(position, look, if up.Magnitude > 1e-3 then up.Unit else to.UpVector)
			else
				camera.CFrame = ease.from:Lerp(to, smooth)
			end
			camera.FieldOfView = ease.fromFov + (toFov - ease.fromFov) * smooth
			if ease.t >= 1 then
				easing = nil
				if ease.done then
					ease.done()
				end
			end
		elseif saved then
			-- Stay framed, even when the window changes size, or follow the shot
			camera.CFrame, camera.FieldOfView = viewFraming()
		end
		-- The view looks straight down, which Roblox's own camera can't handle, so it keeps the camera Scriptable
		-- even if something else switched it back
		if (easing or saved) and camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Scriptable
		end
		-- And the mouse stays free to aim, even with Shift Lock on
		if easing or saved then
			freeMouse()
		end
		-- While the shot camera shows the table from low down, and until the swing back up is nearly overhead, the next
		-- turn's cue, aim line and hints wait: they're only readable from above
		local pitch = math.deg(math.asin(math.clamp(-camera.CFrame.LookVector.Y, -1, 1)))
		local swinging = easing ~= nil and easing.orbit and pitch < Config.Camera.Shot.ControlsPitch
		holdControls(saved ~= nil and (shot ~= nil or swinging))
		if not (easing or saved) and bound then
			RunService:UnbindFromRenderStep(bindName)
			bound = false
		end
	end

	function easeTo(target: () -> (CFrame, number), seconds: number?, done: (() -> ())?, orbit: boolean?)
		local camera = workspace.CurrentCamera
		easing = {
			from = camera.CFrame,
			fromFov = camera.FieldOfView,
			target = target,
			t = 0,
			seconds = seconds or Config.Camera.EaseSeconds,
			done = done,
			orbit = orbit == true,
		}
		if not bound then
			RunService:BindToRenderStep(bindName, Enum.RenderPriority.Camera.Value + 1, update)
			bound = true
		end
	end

	local function setFar(newFar: boolean)
		if saved and far ~= newFar then
			far = newFar
			-- During a shot the shot camera keeps the view; the new height shows once it eases back up
			if not shot then
				easeTo(framing)
			end
		end
	end

	local function enter(newFar: boolean, seat: number?)
		if saved then
			setFar(newFar)
			return
		end
		far = newFar
		-- Side A's seats are on the felt's −Z side; with no seat, the side this player stands on
		if seat then
			flipped = seat % 2 == 1
		else
			flipped = felt.CFrame:PointToObjectSpace(focus()).Z < 0
		end
		local camera = workspace.CurrentCamera
		if leaving then
			-- Back in before the ease out finished: the normal camera to come back to is the same
			saved, leaving = leaving, nil
		else
			local offset = camera.CFrame.Position - focus()
			saved = {
				-- The normal camera is never Scriptable: if another table's view still holds the camera as this one opens,
				-- coming back must hand it to Roblox's camera, not leave it frozen where the view left it
				cameraType = if camera.CameraType == Enum.CameraType.Scriptable
					then Enum.CameraType.Custom
					else camera.CameraType,
				look = camera.CFrame.LookVector,
				distance = offset.Magnitude,
				fieldOfView = camera.FieldOfView,
				from = focus(),
			}
		end
		owner = viewId
		freeMouse()
		camera.CameraType = Enum.CameraType.Scriptable
		setOverheadHidden(viewId, true)
		easeTo(framing)
	end

	local function leave(instant: boolean?)
		local state = saved
		if not state then
			return
		end
		saved = nil
		-- Moved since the view opened (a shooter steps round the table): the direction kept would look from the new
		-- spot as it did from the old one, often away from the table, hiding its "Join table" prompt, which Roblox only
		-- shows on screen. Face the table from here instead, at the same pitch.
		local at = focus()
		local flat = (felt.Position - at) * Vector3.new(1, 0, 1)
		if (at - state.from).Magnitude > Config.Camera.RefaceMoved and flat.Magnitude > 1e-3 then
			local y = state.look.Y
			state.look = flat.Unit * math.sqrt(math.max(0, 1 - y * y)) + Vector3.new(0, y, 0)
		end
		-- Leaving ends any shot camera: the ease goes straight from wherever the camera is to your normal camera, and
		-- nobody stays faded
		shot = nil
		holdControls(false)
		table.clear(fades)
		ShotPose.setObstructing(fades)
		local camera = workspace.CurrentCamera
		local function finish()
			leaving = nil
			setOverheadHidden(viewId, false)
			-- Only the view holding the camera hands it back to Roblox's, with Shift Lock as it was
			if owner == viewId then
				owner = nil
				camera.CameraType = state.cameraType
			end
		end
		if instant then
			easing = nil
			camera.CFrame, camera.FieldOfView = normal(state)
			finish()
			return
		end
		leaving = state
		easeTo(function(): (CFrame, number)
			return normal(state)
		end, nil, finish)
	end

	-- As a game starts the server moves each player to their seat (A1, B1, A2, B2 in turn order), and this turns their
	-- normal camera to face the table from behind it. Roblox's camera keeps only the direction and stays on the
	-- character. In the top-down view, it's the camera that leaving the view brings back.
	local function faceTable(seat: number)
		local folder = tableModel:FindFirstChild("Seats")
		local marker = folder and folder:FindFirstChild(`{if seat % 2 == 1 then "A" else "B"}{math.ceil(seat / 2)}`)
		if not (marker and marker:IsA("BasePart")) then
			return
		end
		local flat = ((felt.Position - marker.Position) * Vector3.new(1, 0, 1)).Unit
		local pitch = math.rad(Config.Camera.SeatPitch)
		local look = flat * math.cos(pitch) - Vector3.yAxis * math.sin(pitch)
		local state = saved or leaving
		if state then
			state.look = look
		else
			workspace.CurrentCamera.CFrame = CFrame.lookAt(marker.Position, marker.Position + look)
		end
	end

	return {
		enter = enter,
		leave = leave,
		setFar = setFar,
		isOn = function(): boolean
			return saved ~= nil
		end,
		isTurned = function(): boolean
			return flipped
		end,
		faceTable = faceTable,
	}
end

return TopDownView
