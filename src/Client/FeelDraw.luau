--!strict
-- The game-feel effects on the table (Theme.Feel, numbers in Client/FeelMaths, caps from Client/FeelBudget): the cue
-- strike's puff, Power Shot's shockwave, the break's ring, the legal 8's gold burst, each ability's use along the rails
-- and its look as it's placed, hit and removed. Display only, on this screen: nothing here moves a ball.
--
-- Every piece is an anchored part nothing can touch, under the table's "Feel" folder, gone after its few tenths of a
-- second, and the whole folder goes when the table racks or resets (`clear`). Pieces fly away from the cue ball and
-- start clear of it; the aim line is drawn on the screen over the world, so nothing here can cover it. Each effect
-- takes one of the screen's effect slots (skipped past the cap), each burst at most its particle cap, glow (Neon) only
-- with light accents, rail bands count as flashes, and with Reduced motion pieces only fade where they are.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Geometry = require(ReplicatedStorage.Shared.Physics.Geometry)
local PhysicsTestAccess = require(ReplicatedStorage.Shared.PhysicsTestAccess)
local TableSpace = require(ReplicatedStorage.Shared.TableSpace)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Effects = require(script.Parent.Effects)
local FeelBudget = require(script.Parent.FeelBudget)
local FeelMaths = require(script.Parent.FeelMaths)

local FeelDraw = {}

local look = Theme.Feel
local TINY = Vector3.new(0.001, 0.001, 0.001)
-- Canvas pixels a ball radius for the flat rings, so their lines are sharp from any view
local PIXELS = 50

-- A table's felt, for an effect starting there: nil for a table this screen doesn't play effects for (not the
-- player's own and not near the camera), so far tables never take this screen's slots (REVIEW-U19 #1). Every entry
-- point starts here.
local function feltOf(tableModel: Model?): BasePart?
	if not (tableModel and FeelBudget.near(tableModel)) then
		return nil
	end
	local felt = tableModel:FindFirstChild("Felt")
	return if felt and felt:IsA("BasePart") then felt else nil
end

-- Each table's generation, bumped by `clear`: a delayed piece captures it when it's scheduled and draws nothing if the
-- table racked, reset or went since (REVIEW-U19 #4). Weak keys, so a destroyed table isn't kept.
local generations: FeelMaths.Generations = setmetatable({}, { __mode = "k" }) :: any

-- Runs `fn` after `seconds`, unless the table `felt` belongs to was cleared or went in the meantime
local function later(felt: BasePart, seconds: number, fn: () -> ())
	local tableModel = felt.Parent
	local gen = FeelMaths.generation(generations, tableModel)
	task.delay(seconds, function()
		if felt.Parent == tableModel and FeelMaths.generation(generations, tableModel) == gen then
			fn()
		end
	end)
end

local function radius(): number
	return PhysicsTestAccess.params().Table.BallRadius
end

local function folderOf(felt: BasePart): Instance
	local tableModel = felt.Parent :: Instance
	local folder = tableModel:FindFirstChild("Feel")
	if folder then
		return folder
	end
	local made = Instance.new("Folder")
	made.Name = "Feel"
	made.Parent = tableModel
	return made
end

-- The colour of ability `item` (its icon's, Theme.ItemIcons), or cream
function FeelDraw.colorOf(item: string): Color3
	local entry = look.Items[item]
	local color = entry and (Theme.ItemIcons :: any)[entry.Color]
	return if typeof(color) == "Color3" then color else Theme.Effects.PopColor
end

-- A bare piece that destroys itself after `seconds`, under `parent` (the table's Feel folder unless given)
local function piece(
	felt: BasePart,
	color: Color3,
	size: Vector3,
	cframe: CFrame,
	seconds: number,
	parent: Instance?
): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = if FeelBudget.caps().lights then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Color = color
	part.Size = size
	part.CFrame = cframe
	part.Parent = parent or folderOf(felt)
	task.delay(seconds, part.Destroy, part)
	return part
end

local function tween(target: Instance, seconds: number, goal: { [string]: any }, direction: Enum.EasingDirection?)
	TweenService
		:Create(target, TweenInfo.new(seconds, Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
		:Play()
end

-- A flat ring on the felt at (x, y), `from` to `to` ball radii across, its line `line` ball radii, fading out over
-- `seconds` (with Reduced motion it only fades, at its middle size)
local function ring(
	felt: BasePart,
	x: number,
	y: number,
	height: number,
	color: Color3,
	from: number,
	to: number,
	line: number,
	seconds: number,
	transparency: number?,
	delay: number?
)
	local r = radius()
	local function go()
		local still = FeelBudget.reduced()
		local start = (if still then (from + to) / 2 else from) * r
		local part =
			piece(felt, color, Vector3.new(start, 0.001, start), TableSpace.toWorld(felt, x, y, height * r), seconds)
		local stroke = Effects.ringOn(part, PIXELS / r, line * PIXELS, transparency or 0)
		if not still then
			tween(part, seconds, { Size = Vector3.new(to * r, 0.001, to * r) })
		end
		tween(
			stroke,
			seconds,
			{ Transparency = 1, Thickness = math.max(1, line * PIXELS * 0.2) },
			Enum.EasingDirection.In
		)
	end
	if delay and delay > 0 then
		later(felt, delay, go)
	else
		go()
	end
end

-- `count` pieces flying out from (x, y) between `from` and `from + reach` ball radii, turning, shrinking and fading.
-- `rise` lifts them as they go; `inward` flies them in instead. Nothing flies with Reduced motion.
local function scatter(
	felt: BasePart,
	x: number,
	y: number,
	count: number,
	color: Color3,
	size: number,
	from: number,
	reach: number,
	height: number,
	rise: number,
	seconds: number,
	inward: boolean?,
	parent: Instance?
)
	if FeelBudget.reduced() then
		return
	end
	local r = radius()
	local n = FeelMaths.pieces(count, count, 1, FeelBudget.caps().particles)
	local offset = math.random() * math.pi
	for i = 1, n do
		local angle = FeelMaths.around(i, n, offset)
		local dx, dy = math.cos(angle), math.sin(angle)
		local near, far = from * r, (from + reach * (0.75 + 0.25 * math.random())) * r
		local a, b = if inward then far else near, if inward then near else far
		local turn = CFrame.Angles(0, -angle, 0)
		local start = TableSpace.toWorld(felt, x + dx * a, y + dy * a, height * r) * turn
		local finish = TableSpace.toWorld(felt, x + dx * b, y + dy * b, (height + rise) * r)
			* turn
			* CFrame.Angles(i, i * 2, 0)
		local part = piece(felt, color, Vector3.one * size * r, start, seconds, parent)
		tween(part, seconds, { CFrame = finish })
		tween(part, seconds, { Size = TINY, Transparency = 0.6 }, Enum.EasingDirection.In)
	end
end

local function nearestPocket(x: number, y: number): Geometry.Pocket?
	local best: Geometry.Pocket? = nil
	local nearest = math.huge
	for _, each in Geometry.build(PhysicsTestAccess.params().Table).pockets do
		local distSq = (each.x - x) ^ 2 + (each.y - y) ^ 2
		if distSq < nearest then
			best, nearest = each, distSq
		end
	end
	return best
end

-- Clears every game-feel piece on a table: it racked, reset or went
function FeelDraw.clear(tableModel: Model)
	FeelMaths.bump(generations, tableModel)
	local folder = tableModel:FindFirstChild("Feel")
	if folder then
		folder:Destroy()
	end
end

-- The cue strike on a table (FeelMaths.strike's kind): a puff back along the cue, Power Shot's shockwave, or for the
-- break the same puff (the rack's ring comes with the first hit)
function FeelDraw.strike(tableModel: Model, kind: string, share: number, dirX: number, dirY: number)
	local felt = feltOf(tableModel)
	local balls = tableModel:FindFirstChild("Balls")
	local cue = balls and balls:FindFirstChild("Ball0")
	if kind == "none" or not (felt and cue and cue:IsA("BasePart")) then
		return
	end
	local length = math.sqrt(dirX * dirX + dirY * dirY)
	if length < 1e-6 or not FeelBudget.begin(look.PuffSeconds) then
		return
	end
	local x, y = TableSpace.toTable(felt, cue.Position)
	local r = radius()
	local bx, by = -dirX / length, -dirY / length
	local back = math.atan2(by, bx)
	if not FeelBudget.reduced() then
		local count =
			FeelMaths.pieces(look.PuffPieces[1], look.PuffPieces[2], math.min(share, 1), FeelBudget.caps().particles)
		for i = 1, count do
			local side = if i % 2 == 0 then 1 else -1
			local angle = back + side * math.rad(look.PuffSpread) * math.random()
			local dx, dy = math.cos(angle), math.sin(angle)
			local start =
				TableSpace.toWorld(felt, x + dx * look.PuffFrom * r, y + dy * look.PuffFrom * r, look.PuffHeight * r)
			local far = (look.PuffFrom + look.PuffReach * (0.6 + 0.4 * math.random())) * r
			local finish = TableSpace.toWorld(felt, x + dx * far, y + dy * far, (look.PuffHeight + 0.4) * r)
			local part = piece(felt, look.Puff, Vector3.one * look.PuffSize * r, start, look.PuffSeconds)
			part.Material = Enum.Material.SmoothPlastic
			tween(part, look.PuffSeconds, { CFrame = finish, Size = TINY, Transparency = 0.7 })
		end
	end
	if kind == "power" and FeelBudget.begin(look.WaveSeconds) then
		ring(felt, x, y, look.WaveHeight, look.Wave, look.WaveFrom, look.WaveTo, look.WaveLine, look.WaveSeconds)
	end
end

-- The break's first hit on the rack at (x, y): a wide cream ring and extra sparks out of the rack
function FeelDraw.breakHit(tableModel: Model, x: number, y: number)
	local felt = feltOf(tableModel)
	if not felt or not FeelBudget.begin(look.BreakSeconds) then
		return
	end
	ring(
		felt,
		x,
		y,
		look.WaveHeight,
		look.BreakRing,
		look.BreakFrom,
		look.BreakTo,
		look.BreakLine,
		look.BreakSeconds,
		0.15
	)
	scatter(felt, x, y, look.BreakSparks, Theme.Effects.SparkColors[1], 0.4, 1.5, 4, 1, 0.8, look.BreakSeconds)
end

-- The legal 8 dropping at (x, y): gold rays and a ring out of its pocket, over the plates and the rails
function FeelDraw.goldPocket(tableModel: Model, x: number, y: number)
	local felt = feltOf(tableModel)
	local pocket = nearestPocket(x, y)
	if not (felt and pocket) or not FeelBudget.begin(look.GoldSeconds) then
		return
	end
	local r = radius()
	local mouth = 2 * pocket.radius / r
	ring(felt, pocket.x, pocket.y, look.GoldHeight, look.Gold, mouth, mouth * look.GoldRingTo, 0.5, look.GoldSeconds)
	if FeelBudget.reduced() then
		return
	end
	local count = FeelMaths.pieces(look.GoldRays, look.GoldRays, 1, FeelBudget.caps().particles)
	-- Rays pointing out of the table, away from its middle, so they cross the rails and not the felt
	local out = math.atan2(pocket.y, pocket.x)
	for i = 1, count do
		local angle = out + (i - (count + 1) / 2) / count * math.pi * 0.7
		local dx, dy = math.cos(angle), math.sin(angle)
		local turn = CFrame.Angles(0, math.atan2(-dy, dx), 0)
		local start = TableSpace.toWorld(
			felt,
			pocket.x + dx * mouth * r,
			pocket.y + dy * mouth * r,
			look.GoldHeight * r
		) * turn
		local reach = look.GoldRayLength * r
		local finish = TableSpace.toWorld(
			felt,
			pocket.x + dx * (mouth * r + reach),
			pocket.y + dy * (mouth * r + reach),
			look.GoldHeight * r
		) * turn
		local part = piece(
			felt,
			look.Gold,
			Vector3.new(reach * 0.5, look.GoldRayWidth * r, look.GoldRayWidth * r),
			start,
			look.GoldSeconds
		)
		tween(part, look.GoldSeconds, { CFrame = finish, Size = Vector3.new(reach, 0.01, 0.01), Transparency = 0.5 })
	end
end

-- An ability's use along the rails (Theme.Feel.Items' `Use`): a band on every cushion top, two of them, embers rising,
-- pieces running round once, or bands from both ends. Outside the felt, so nothing covers a ball or the play.
function FeelDraw.rail(tableModel: Model, pattern: string, color: Color3)
	local felt = feltOf(tableModel)
	if not felt then
		return
	end
	local r = radius()
	local length, width = felt.Size.X, felt.Size.Z
	local out = look.RailOut * r
	local h = look.RailHeight * r
	-- The bands brighten the rails, so they're flashes: only at this player's own table, under the screen's limit
	local own = FeelBudget.here(tableModel)
	local function bands(delay: number, only: { number }?)
		later(felt, delay, function()
			if not own or not FeelBudget.flash() then
				return
			end
			-- Long sides at y = ±(width/2 + out), ends at x = ±(length/2 + out)
			local sides = {
				{ x = 0, y = -(width / 2 + out), span = length + 2 * out, along = true },
				{ x = 0, y = width / 2 + out, span = length + 2 * out, along = true },
				{ x = -(length / 2 + out), y = 0, span = width + 2 * out, along = false },
				{ x = length / 2 + out, y = 0, span = width + 2 * out, along = false },
			}
			for i, side in sides do
				if only and not table.find(only, i) then
					continue
				end
				local along = side.along
				local span = side.span
				local size = if along
					then Vector3.new(span, look.RailLine * r, look.RailLine * r)
					else Vector3.new(look.RailLine * r, look.RailLine * r, span)
				local part = piece(felt, color, size, TableSpace.toWorld(felt, side.x, side.y, h), look.RailSeconds)
				part.Transparency = look.RailTransparency
				tween(part, look.RailSeconds, { Transparency = 1 }, Enum.EasingDirection.In)
			end
		end)
	end
	if not FeelBudget.begin(look.RailSeconds + look.TwinGap) then
		return
	end
	if pattern == "flash" then
		bands(0)
	elseif pattern == "twin" then
		bands(0)
		bands(look.TwinGap)
	elseif pattern == "split" then
		-- The two ends first, then the long sides: two halves meeting
		bands(0, { 3, 4 })
		bands(look.TwinGap, { 1, 2 })
	elseif pattern == "embers" then
		bands(0)
		if FeelBudget.reduced() then
			return
		end
		local count = FeelMaths.pieces(look.EmberPieces, look.EmberPieces, 1, FeelBudget.caps().particles)
		for i = 1, count do
			local px, py = FeelMaths.railPoint((i + math.random() * 0.5) / count, length + 2 * out, width + 2 * out)
			local start = TableSpace.toWorld(felt, px, py, h)
			local finish = TableSpace.toWorld(felt, px, py, h + look.EmberRise * r) * CFrame.Angles(i, i, 0)
			local part = piece(felt, color, Vector3.one * look.EmberSize * r, start, look.EmberSeconds)
			tween(part, look.EmberSeconds, { CFrame = finish, Size = TINY })
		end
	elseif pattern == "orbit" then
		if FeelBudget.reduced() then
			bands(0)
			return
		end
		-- Pieces running once round the rails, a little apart, like a comet's tail, all moved by one Heartbeat that
		-- stops when they're gone (REVIEW-U19 #7)
		local count = FeelMaths.pieces(look.OrbitPieces, look.OrbitPieces, 1, FeelBudget.caps().particles)
		local lag = 0.04
		local pieces: { Part } = {}
		for i = 1, count do
			table.insert(
				pieces,
				piece(
					felt,
					color,
					Vector3.one * look.OrbitSize * r * (1 - (i - 1) / (count + 1)),
					TableSpace.toWorld(felt, 0, -(width / 2 + out), h),
					look.OrbitSeconds + (i - 1) * lag + 0.05
				)
			)
		end
		local start = os.clock()
		local beat: RBXScriptConnection
		beat = RunService.Heartbeat:Connect(function()
			local any = false
			for i, part in pieces do
				local t = (os.clock() - start - (i - 1) * lag) / look.OrbitSeconds
				if not part.Parent or t >= 1 then
					if part.Parent then
						part:Destroy()
					end
					continue
				end
				any = true
				if t >= 0 then
					local px, py = FeelMaths.railPoint(t, length + 2 * out, width + 2 * out)
					part.CFrame = TableSpace.toWorld(felt, px, py, h)
				end
			end
			if not any then
				beat:Disconnect()
			end
		end)
	end
end

-- Where a placed ability or a frozen ball sits, in table space, for its looks
-- `size` is how far across it is, in ball radii (a ball's 2 when not given)
export type Spot = { item: string, x: number, y: number, size: number? }

-- An ability placed (or a ball frozen): its own look round the spot. `parent` is the placed effect itself, so this
-- goes with it if it's taken away first.
function FeelDraw.placed(tableModel: Model, spot: Spot, parent: Instance?)
	local entry = look.Items[spot.item]
	local felt = feltOf(tableModel)
	if not (entry and entry.Place and felt) or not FeelBudget.begin(look.CrystalSeconds) then
		return
	end
	local color = FeelDraw.colorOf(spot.item)
	local x, y = spot.x, spot.y
	local size = spot.size or 2
	local kind = entry.Place
	if kind == "crystals" then
		ring(felt, x, y, 0.1, color, size * 1.4, size * 2.4, 0.3, look.CrystalSeconds)
		scatter(
			felt,
			x,
			y,
			look.CrystalPieces,
			look.Crystal,
			look.CrystalSize,
			size / 2 + look.CrystalFrom - 1,
			look.CrystalReach,
			0.6,
			0.6,
			look.CrystalSeconds,
			false,
			parent
		)
	elseif kind == "ripple" then
		for i = 1, look.RippleRings do
			ring(
				felt,
				x,
				y,
				look.RippleHeight,
				look.Ripple,
				size * 0.5,
				size * 1.15,
				look.RippleLine,
				look.RippleSeconds,
				look.RippleTransparency,
				(i - 1) * look.RippleGap
			)
		end
	elseif kind == "slam" then
		local r = radius()
		local pocket = nearestPocket(x, y)
		if not pocket then
			return
		end
		local across = 2 * pocket.radius
		local height = Theme.ItemEffects.LidHeight * r
		if FeelBudget.reduced() then
			ring(
				felt,
				pocket.x,
				pocket.y,
				Theme.ItemEffects.LidHeight,
				color,
				across / r,
				across / r * 1.6,
				0.3,
				look.DustSeconds
			)
			return
		end
		local lidPiece = piece(
			felt,
			color,
			Vector3.new(across, Theme.ItemEffects.LidThickness * r, across),
			TableSpace.toWorld(felt, pocket.x, pocket.y, height + look.SlamDrop * r),
			look.SlamSeconds
		)
		lidPiece.Transparency = 0.3
		tween(
			lidPiece,
			look.SlamSeconds,
			{ CFrame = TableSpace.toWorld(felt, pocket.x, pocket.y, height) },
			Enum.EasingDirection.In
		)
		later(felt, look.SlamSeconds, function()
			ring(
				felt,
				pocket.x,
				pocket.y,
				Theme.ItemEffects.LidHeight,
				look.Dust,
				across / r,
				across / r * 2,
				0.3,
				look.DustSeconds
			)
			scatter(
				felt,
				pocket.x,
				pocket.y,
				look.DustPieces,
				look.Dust,
				look.DustSize,
				across / r * 0.6,
				1.5,
				Theme.ItemEffects.LidHeight,
				0.3,
				look.DustSeconds
			)
			if FeelBudget.here(tableModel) then
				FeelBudget.shake(tableModel, look.SlamShake)
			end
		end)
	elseif kind == "sparkle" then
		scatter(felt, x, y, look.DustPieces, color, look.DustSize, 0.5, 2, 1.2, 1.2, look.DustSeconds, false, parent)
	elseif kind == "dust" then
		scatter(
			felt,
			x,
			y,
			look.DustPieces,
			look.Dust,
			look.DustSize,
			0.5,
			1.6,
			0.3,
			0.4,
			look.DustSeconds,
			false,
			parent
		)
	elseif kind == "swirl" then
		ring(felt, x, y, 0.05, color, size * 1.2, size * 0.4, 0.25, look.SwirlSeconds)
		scatter(
			felt,
			x,
			y,
			look.SwirlPieces,
			color,
			look.SwirlSize,
			0.4,
			size / 2,
			0.2,
			0,
			look.SwirlSeconds,
			true,
			parent
		)
	end
end

-- An ability's time ran out or it was used up (not a table reset, which just clears): its own way of going
function FeelDraw.removed(tableModel: Model, spot: Spot)
	local entry = look.Items[spot.item]
	local felt = feltOf(tableModel)
	if not (entry and entry.Gone and felt) or not FeelBudget.begin(look.CrystalSeconds) then
		return
	end
	local color = FeelDraw.colorOf(spot.item)
	local x, y, size = spot.x, spot.y, spot.size or 2
	local kind = entry.Gone
	if kind == "shatter" then
		scatter(
			felt,
			x,
			y,
			look.CrystalPieces,
			look.Crystal,
			look.CrystalSize * 0.8,
			size / 2 + look.CrystalFrom - 1,
			look.CrystalReach * 1.2,
			0.4,
			1,
			look.CrystalSeconds
		)
	elseif kind == "evaporate" then
		ring(
			felt,
			x,
			y,
			look.RippleHeight,
			look.Ripple,
			size * 1.1,
			size * 0.2,
			look.RippleLine,
			look.RippleSeconds,
			look.RippleTransparency
		)
	elseif kind == "lift" then
		local pocket = nearestPocket(x, y)
		if pocket then
			ring(
				felt,
				pocket.x,
				pocket.y,
				Theme.ItemEffects.LidHeight,
				color,
				2 * pocket.radius / radius(),
				4 * pocket.radius / radius(),
				0.3,
				look.DustSeconds
			)
		end
	elseif kind == "unwind" then
		ring(felt, x, y, 0.05, color, size * 0.4, size * 1.3, 0.25, look.SwirlSeconds)
		scatter(felt, x, y, look.SwirlPieces, color, look.SwirlSize, 0.4, size / 2, 0.2, 0.3, look.SwirlSeconds)
	elseif kind == "dust" then
		scatter(felt, x, y, look.DustPieces, look.Dust, look.DustSize, 0.5, 1.6, 0.3, 0.4, look.DustSeconds)
	end
end

-- A ball hit a pad or a barrier at `at` (world): a ring off it in the ability's colour
function FeelDraw.impact(tableModel: Model, item: string, at: Vector3)
	local felt = feltOf(tableModel)
	if not felt or not FeelBudget.begin(look.ImpactSeconds) then
		return
	end
	local x, y = TableSpace.toTable(felt, at)
	ring(felt, x, y, 0.15, FeelDraw.colorOf(item), 1.5, look.ImpactTo, look.ImpactLine, look.ImpactSeconds)
end

-- Blast Ball went off at (x, y): a thinner cream shockwave just behind Effects.burst's ring
function FeelDraw.blastEcho(tableModel: Model, x: number, y: number, reach: number)
	local felt = feltOf(tableModel)
	if not felt or not FeelBudget.begin(Theme.Effects.BurstSeconds + look.BlastEchoDelay) then
		return
	end
	ring(
		felt,
		x,
		y,
		Theme.Effects.BurstHeight + 0.02,
		look.BlastEcho,
		2,
		2 * reach * 1.1,
		0.25,
		Theme.Effects.BurstSeconds,
		0.2,
		look.BlastEchoDelay
	)
end

return FeelDraw
