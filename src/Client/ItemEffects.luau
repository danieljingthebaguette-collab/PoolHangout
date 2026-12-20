--!strict
-- Item effects on the table, on every screen and every table, from the server's ItemsChanged: an icy ring and tint on
-- each frozen ball, a dark glossy patch on the felt for each oil slick, and a gold lid across each blocked pocket's
-- mouth. Placeholder looks until Phase 4 (docs/STYLE.md), in Theme.ItemEffects. Each message lists everything on now:
-- new effects are built once, gone ones destroyed, the rest left as they are.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Geometry = require(ReplicatedStorage.Shared.Physics.Geometry)
local Simulate = require(ReplicatedStorage.Shared.Physics.Simulate)
local PhysicsTestAccess = require(ReplicatedStorage.Shared.PhysicsTestAccess)
local Placement = require(ReplicatedStorage.Shared.Placement)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TableSpace = require(ReplicatedStorage.Shared.TableSpace)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Effects = require(script.Parent.Effects)

-- What ItemsChanged says is on a table: nil when no game is on
export type Shown = {
	blast: boolean?,
	frozen: { number }?,
	blocked: { number }?,
	oil: { { x: number, y: number } }?,
	pads: { Simulate.Pad }?,
	barriers: { Simulate.Barrier }?,
	vortices: { { x: number, y: number } }?,
	spaces: { { x: number, y: number } }?,
}

local ItemEffects = {}

local look = Theme.ItemEffects
-- Canvas pixels a ball radius, so the rings' and the patch's edges are sharp from any view
local PIXELS = 50

-- What each table draws now, by key like "frozen3", "lid2" or "oil2.000,1.000": one instance each, destroyed when it goes
local drawn: { [Model]: { [string]: Instance } } = {}

local function newPart(color: Color3, size: Vector3, cframe: CFrame, parent: Instance): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Size = size
	part.CFrame = cframe
	part.Parent = parent
	return part
end

local function round(frame: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
end

-- An icy ring on the felt round ball `id`, following its part, and an icy tint and outline on the ball. Nil while the
-- part hasn't streamed in; the next message tries again.
local function freeze(tableModel: Model, felt: BasePart, folder: Folder, id: number): Instance?
	local balls = tableModel:FindFirstChild("Balls")
	local ball = balls and balls:FindFirstChild("Ball" .. id)
	if not (ball and ball:IsA("BasePart")) then
		return nil
	end
	local r = ball.Size.X / 2
	local line = look.FrozenThickness * r
	-- The part is the ring's inside, since the stroke draws outside it
	local inside = look.FrozenDiameter * r - 2 * line
	local ring = newPart(look.Frozen, Vector3.new(inside, 0.001, inside), felt.CFrame, folder)
	local stroke = Effects.ringOn(ring, PIXELS / r, look.FrozenThickness * PIXELS, 0)
	local glow = Instance.new("Highlight")
	glow.Adornee = ball
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.FillColor = look.Frozen
	glow.FillTransparency = look.FrozenFill
	glow.OutlineColor = look.Frozen
	glow.Parent = ring
	local function follow()
		local x, y = TableSpace.toTable(felt, ball.Position)
		ring.CFrame = TableSpace.toWorld(felt, x, y, look.FrozenHeight * r)
		stroke.Enabled = ball.Transparency ~= 1
		glow.Enabled = stroke.Enabled
	end
	follow()
	local moved = ball:GetPropertyChangedSignal("CFrame"):Connect(follow)
	local shown = ball:GetPropertyChangedSignal("Transparency"):Connect(follow)
	ring.Destroying:Once(function()
		moved:Disconnect()
		shown:Disconnect()
	end)
	return ring
end

-- A dark, see-through round patch on the felt at (x, y), edged in cream with a soft gloss
local function oil(felt: BasePart, folder: Folder, r: number, x: number, y: number): Instance
	local across = 2 * Config.Items.OilRadius * r
	local patch = newPart(
		look.Oil,
		Vector3.new(across, 0.001, across),
		TableSpace.toWorld(felt, x, y, look.OilHeight * r),
		folder
	)
	patch.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS / r
	-- Inset by the edge, which the stroke draws outside it, so the whole patch is OilRadius across
	local edge = look.OilEdgeThickness * PIXELS
	local puddle = Instance.new("Frame")
	puddle.AnchorPoint = Vector2.new(0.5, 0.5)
	puddle.Position = UDim2.fromScale(0.5, 0.5)
	puddle.Size = UDim2.new(1, -2 * edge, 1, -2 * edge)
	puddle.BackgroundColor3 = look.Oil
	puddle.BackgroundTransparency = look.OilTransparency
	puddle.BorderSizePixel = 0
	round(puddle)
	local stroke = Instance.new("UIStroke")
	stroke.Color = look.OilEdge
	stroke.Thickness = edge
	stroke.Transparency = look.OilEdgeTransparency
	stroke.Parent = puddle
	local shine = Instance.new("Frame")
	shine.AnchorPoint = Vector2.new(0.5, 0.5)
	shine.Position = UDim2.fromScale(0.34, 0.3)
	shine.Size = UDim2.fromScale(0.36, 0.12)
	shine.Rotation = -35
	shine.BackgroundColor3 = look.OilShine
	shine.BackgroundTransparency = look.OilShineTransparency
	shine.BorderSizePixel = 0
	round(shine)
	shine.Parent = puddle
	puddle.Parent = gui
	gui.Parent = patch
	return patch
end

-- A gold slab across pocket `index`'s mouth, from jaw to jaw and back into the pocket, under the cushions' tops so they
-- trim it to the opening, with a thin ink edge on the felt side
local function lid(felt: BasePart, folder: Folder, tableParams: Geometry.TableParams, index: number): Instance
	local jaws = Geometry.lid(tableParams, index)
	local r = tableParams.BallRadius
	local dx, dy = jaws.bx - jaws.ax, jaws.by - jaws.ay
	local width = math.sqrt(dx * dx + dy * dy)
	local midX, midY = (jaws.ax + jaws.bx) / 2, (jaws.ay + jaws.by) / 2
	-- Across the mouth, pointing out of the table into the pocket
	local nx, ny = dy / width, -dx / width
	if nx * midX + ny * midY < 0 then
		nx, ny = -nx, -ny
	end
	local depth = look.LidDepth * width
	local height = look.LidTop * r
	local edge = look.LidEdge * r
	-- Its X axis along the jaws, Z across them. A turn about Y by θ takes the part's X axis to (cos θ, 0, -sin θ).
	local cframe = TableSpace.toWorld(felt, midX + nx * depth / 2, midY + ny * depth / 2, height / 2)
		* CFrame.Angles(0, math.atan2(-dy, dx), 0)
	local slab = newPart(look.Lid, Vector3.new(width, height, depth), cframe, folder)
	-- An edge lower and an edge wider each side, so from above it shows only as a line along the mouth
	newPart(look.LidEdgeColor, Vector3.new(width, height, depth + 2 * edge), cframe * CFrame.new(0, -edge, 0), slab)
	return slab
end

local padLook = Theme.AbilityLooks
-- Each table's Spring Pads in the order the last message listed them, which is the order a shot's events number
-- them (Simulate's `pad`), so a replay's hit finds its pad
local padOrder: { [Model]: { string } } = {}

local function fade(instance: Instance, seconds: number)
	for _, part in instance:GetDescendants() do
		if part:IsA("BasePart") then
			TweenService:Create(part, TweenInfo.new(seconds), { Transparency = 1 }):Play()
		end
	end
	if instance:IsA("BasePart") then
		TweenService:Create(instance, TweenInfo.new(seconds), { Transparency = 1 }):Play()
	end
end

-- Rings that grow and fade from a pad as it's placed
local function placedRings(pad: BasePart, r: number)
	for i = 1, padLook.RingCount do
		task.delay((i - 1) * padLook.RingSeconds / 3, function()
			if not pad.Parent then
				return
			end
			local ring = newPart(
				padLook.Ring,
				Vector3.new(padLook.RingThickness * r, pad.Size.X, pad.Size.X),
				pad.CFrame * CFrame.Angles(0, 0, math.pi / 2),
				pad
			)
			ring.Shape = Enum.PartType.Cylinder
			ring.Transparency = 0.2
			local grow = Vector3.new(ring.Size.X, pad.Size.X + padLook.RingGrow * r, pad.Size.X + padLook.RingGrow * r)
			TweenService:Create(ring, TweenInfo.new(padLook.RingSeconds), { Size = grow, Transparency = 1 }):Play()
			task.delay(padLook.RingSeconds, ring.Destroy, ring)
		end)
	end
end

-- Where a Spring Pad (or its placement preview) `height` tall stands: from PadOutward back over the cushion's top to
-- PadInward into the table past its face, along the pad's stretch of cushion. Its X axis runs along the cushion and
-- its Z axis across it; `toward` is the sign of Z that points into the table.
function ItemEffects.padPose(
	felt: BasePart,
	tableParams: Geometry.TableParams,
	pad: Placement.Placed,
	height: number
): (CFrame?, Vector3, number)
	local frame = Placement.frame(tableParams, pad)
	if not frame then
		return nil, Vector3.zero, 1
	end
	local r = tableParams.BallRadius
	local inward, outward = padLook.PadInward * r, padLook.PadOutward * r
	local shift = (inward - outward) / 2
	local cframe = TableSpace.toWorld(felt, frame.x + frame.nx * shift, frame.y + frame.ny * shift, height / 2)
		* CFrame.Angles(0, math.atan2(-frame.ay, frame.ax), 0)
	local toward = cframe:VectorToObjectSpace(
		TableSpace.toWorld(felt, frame.nx, frame.ny, 0).Position - TableSpace.toWorld(felt, 0, 0, 0).Position
	)
	return cframe, Vector3.new(frame.length, height, inward + outward), if toward.Z > 0 then 1 else -1
end

-- A Spring Pad (development): a gold block over the cushion's face with a cream strike face on its table side, cracked
-- once it has taken a hit. `fresh` when it was just placed, for its rings.
local function springPad(
	felt: BasePart,
	folder: Folder,
	tableParams: Geometry.TableParams,
	pad: Simulate.Pad,
	fresh: boolean
): Instance?
	local r = tableParams.BallRadius
	local cframe, size, sign = ItemEffects.padPose(felt, tableParams, pad, padLook.PadHeight * r)
	if not cframe then
		return nil
	end
	local body = newPart(padLook.Pad, size, cframe, folder)
	body.Name = "SpringPad"
	-- The cream strike face along its table side, a little proud of the gold so it shows from above
	local faceDepth = padLook.PadFaceDepth * r
	newPart(
		padLook.PadFace,
		Vector3.new(size.X, size.Y + 0.02, faceDepth),
		cframe * CFrame.new(0, 0, sign * (size.Z / 2 - faceDepth / 2 + 0.005)),
		body
	).Name =
		"Face"
	body:SetAttribute("Toward", sign)
	-- Cracked after its first hit: dark lines across its top, slanted, standing just proud of it so they show from above
	if pad.hits >= 1 then
		for i = -1, 1 do
			local crack = newPart(
				padLook.Crack,
				Vector3.new(padLook.CrackWidth * r, size.Y + 0.04, size.Z + 0.02),
				cframe * CFrame.new(i * size.X / 4, 0, 0) * CFrame.Angles(0, math.rad(25 * (i + 0.5)), 0),
				body
			)
			crack.Name = "Crack"
		end
	end
	if fresh then
		placedRings(body, r)
	end
	return body
end

-- A replay reached a hit on pad `index` (Simulate's event `pad`): its spring pops out toward the table and settles
-- back, and on the hit that breaks it, chips fly off and it fades. Display only, from TableView.
function ItemEffects.padHit(tableModel: Model, index: number, broke: boolean)
	local key = (padOrder[tableModel] or {})[index]
	local body = key and (drawn[tableModel] or {})[key]
	if not (body and body:IsA("BasePart")) then
		return
	end
	local r = PhysicsTestAccess.params().Table.BallRadius
	local sign = (body:GetAttribute("Toward") :: number?) or 1
	local reach = padLook.SpringReach * r
	local spring =
		newPart(padLook.Spring, Vector3.new(padLook.SpringWidth * r, padLook.SpringWidth * r, 0.01), body.CFrame, body)
	spring.Material = Enum.Material.Metal
	spring.Name = "Spring"
	local out = TweenInfo.new(padLook.SpringOutSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(spring, out, {
		Size = Vector3.new(spring.Size.X, spring.Size.Y, reach),
		CFrame = body.CFrame * CFrame.new(0, 0, sign * (body.Size.Z / 2 + reach / 2)),
	}):Play()
	task.delay(padLook.SpringOutSeconds, function()
		if spring.Parent then
			TweenService:Create(spring, TweenInfo.new(padLook.SpringBackSeconds), {
				Size = Vector3.new(spring.Size.X, spring.Size.Y, 0.01),
				CFrame = body.CFrame,
			}):Play()
			task.delay(padLook.SpringBackSeconds, spring.Destroy, spring)
		end
	end)
	if not broke then
		return
	end
	-- Chips: visual only, never in the physics
	local folder = body.Parent
	for i = 1, padLook.Chips do
		local chip = newPart(padLook.Pad, Vector3.one * padLook.ChipSize * r, body.CFrame, folder :: Instance)
		chip.Name = "Chip"
		local along = (i / padLook.Chips - 0.5) * body.Size.X
		local goal = body.CFrame
			* CFrame.new(along * 1.4, padLook.ChipFlight * r * 0.5, sign * padLook.ChipFlight * r)
			* CFrame.Angles(i, i * 2, 0)
		TweenService:Create(chip, TweenInfo.new(padLook.BreakSeconds), { CFrame = goal, Transparency = 1 }):Play()
		task.delay(padLook.BreakSeconds, chip.Destroy, chip)
	end
	fade(body, padLook.BreakSeconds)
end

-- Where a Barrier (or its preview) `height` tall stands: along its centre line, Barrier.Thickness thick, with its ends
-- reaching half a thickness past the line's ends as the physics' round ends do
function ItemEffects.barrierPose(
	felt: BasePart,
	tableParams: Geometry.TableParams,
	barrier: { ax: number, ay: number, bx: number, by: number },
	height: number
): (CFrame, Vector3)
	local r = tableParams.BallRadius
	local thickness = Config.Abilities.Barrier.Thickness * r
	local dx, dy = barrier.bx - barrier.ax, barrier.by - barrier.ay
	local length = math.sqrt(dx * dx + dy * dy)
	local cframe = TableSpace.toWorld(felt, (barrier.ax + barrier.bx) / 2, (barrier.ay + barrier.by) / 2, height / 2)
		* CFrame.Angles(0, math.atan2(-dy, dx), 0)
	return cframe, Vector3.new(length + thickness, height, thickness)
end

-- A Barrier (development): a cream block with an ink base, cracked once it has taken a hit
local function barrierBlock(
	felt: BasePart,
	folder: Folder,
	tableParams: Geometry.TableParams,
	barrier: Simulate.Barrier
): Instance
	local r = tableParams.BallRadius
	local cframe, size = ItemEffects.barrierPose(felt, tableParams, barrier, padLook.BarrierHeight * r)
	local body = newPart(padLook.Barrier, size, cframe, folder)
	body.Name = "Barrier"
	local edge = 0.04 * r
	newPart(
		padLook.BarrierEdge,
		Vector3.new(size.X + 2 * edge, size.Y * 0.25, size.Z + 2 * edge),
		cframe * CFrame.new(0, -size.Y * 0.375, 0),
		body
	).Name =
		"Base"
	if barrier.hits >= 1 then
		for i = -1, 1 do
			newPart(
				padLook.Crack,
				Vector3.new(padLook.CrackWidth * r, size.Y + 0.04, size.Z + 0.02),
				cframe * CFrame.new(i * size.X / 4, 0, 0) * CFrame.Angles(0, math.rad(25 * (i + 0.5)), 0),
				body
			).Name =
				"Crack"
		end
	end
	return body
end

-- A round area on the felt (development: Vortex, Freeze Space), `reach` ball radii across the middle. A Vortex's swirl
-- turns slowly, display only.
local function areaDisc(
	felt: BasePart,
	folder: Folder,
	r: number,
	x: number,
	y: number,
	reach: number,
	color: Color3,
	transparency: number,
	swirl: boolean
): Instance
	local across = 2 * reach * r
	local patch = newPart(
		color,
		Vector3.new(across, 0.001, across),
		TableSpace.toWorld(felt, x, y, padLook.AreaHeight * r),
		folder
	)
	patch.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS / r
	local edge = padLook.AreaEdgeThickness * PIXELS
	local disc = Instance.new("Frame")
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.new(1, -2 * edge, 1, -2 * edge)
	disc.BackgroundColor3 = color
	disc.BackgroundTransparency = transparency
	disc.BorderSizePixel = 0
	round(disc)
	local stroke = Instance.new("UIStroke")
	stroke.Color = padLook.AreaEdge
	stroke.Thickness = edge
	stroke.Transparency = padLook.AreaEdgeTransparency
	stroke.Parent = disc
	if swirl then
		-- Three curved arms: rings offset from the middle, turning together
		local arms = Instance.new("Frame")
		arms.AnchorPoint = Vector2.new(0.5, 0.5)
		arms.Position = UDim2.fromScale(0.5, 0.5)
		arms.Size = UDim2.fromScale(1, 1)
		arms.BackgroundTransparency = 1
		arms.Parent = disc
		for i = 0, 2 do
			local arm = Instance.new("Frame")
			arm.AnchorPoint = Vector2.new(0.5, 0.5)
			local angle = i * 2 * math.pi / 3
			arm.Position = UDim2.fromScale(0.5 + 0.17 * math.cos(angle), 0.5 + 0.17 * math.sin(angle))
			arm.Size = UDim2.fromScale(0.55, 0.55)
			arm.BackgroundTransparency = 1
			round(arm)
			local line = Instance.new("UIStroke")
			line.Color = padLook.VortexSwirl
			line.Transparency = padLook.VortexSwirlTransparency
			line.Thickness = edge
			line.Parent = arm
			arm.Parent = arms
		end
		TweenService:Create(
			arms,
			TweenInfo.new(padLook.VortexTurnSeconds, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1),
			{ Rotation = 360 }
		):Play()
	end
	disc.Parent = gui
	gui.Parent = patch
	return patch
end

-- Each table's Barriers in the order the last message listed them, as a shot's `wall` events number them
local barrierOrder: { [Model]: { string } } = {}

-- A replay reached a hit on barrier `index` (Simulate's event `wall`): on the hit that breaks it, chips fly off and it
-- fades. Display only, from TableView. (Its crack comes with the next message.)
function ItemEffects.wallHit(tableModel: Model, index: number, broke: boolean)
	local key = (barrierOrder[tableModel] or {})[index]
	local body = key and (drawn[tableModel] or {})[key]
	if not (broke and body and body:IsA("BasePart")) then
		return
	end
	local r = PhysicsTestAccess.params().Table.BallRadius
	local folder = body.Parent
	for i = 1, padLook.Chips do
		local chip = newPart(padLook.Barrier, Vector3.one * padLook.ChipSize * r, body.CFrame, folder :: Instance)
		chip.Name = "Chip"
		local along = (i / padLook.Chips - 0.5) * body.Size.X
		local goal = body.CFrame
			* CFrame.new(
				along * 1.4,
				padLook.ChipFlight * r * 0.5,
				(if i % 2 == 0 then 1 else -1) * padLook.ChipFlight * r
			)
			* CFrame.Angles(i, i * 2, 0)
		TweenService:Create(chip, TweenInfo.new(padLook.BreakSeconds), { CFrame = goal, Transparency = 1 }):Play()
		task.delay(padLook.BreakSeconds, chip.Destroy, chip)
	end
	fade(body, padLook.BreakSeconds)
end

-- Draws a table's item effects from an ItemsChanged message: `shown` nil clears them all
function ItemEffects.show(tableModel: Model, shown: Shown?)
	local now: { [string]: Instance } = drawn[tableModel] or {}
	drawn[tableModel] = now
	local builds: { [string]: () -> Instance? } = {}
	local felt = tableModel:FindFirstChild("Felt")
	if shown and felt and felt:IsA("BasePart") then
		local folder = tableModel:FindFirstChild("ItemEffects") :: Folder?
		if not folder then
			local newFolder = Instance.new("Folder")
			newFolder.Name = "ItemEffects"
			newFolder.Parent = tableModel
			folder = newFolder
		end
		local into = folder :: Folder
		-- The table the shots use, sliders and all, as the server's lids and patches do
		local tableParams = PhysicsTestAccess.params().Table
		for _, id in (shown.frozen or {}) :: { number } do
			builds["frozen" .. id] = function()
				return freeze(tableModel, felt, into, id)
			end
		end
		for _, spot in (shown.oil or {}) :: { { x: number, y: number } } do
			builds[string.format("oil%.3f,%.3f", spot.x, spot.y)] = function()
				return oil(felt, into, tableParams.BallRadius, spot.x, spot.y)
			end
		end
		for _, index in (shown.blocked or {}) :: { number } do
			builds["lid" .. index] = function()
				return lid(felt, into, tableParams, index)
			end
		end
		-- A pad's key carries its hits, so a cracked one is drawn anew; only a new pad gets the placing rings
		local order = {}
		local had: { string } = padOrder[tableModel] or {}
		for i, pad in (shown.pads or {}) :: { Simulate.Pad } do
			local place = string.format("pad%d:%.4f", pad.rail, pad.from)
			local key = place .. ":" .. pad.hits
			order[i] = key
			local fresh = true
			for _, old in had do
				if string.sub(old, 1, #place) == place then
					fresh = false
				end
			end
			builds[key] = function()
				return springPad(felt, into, tableParams, pad, fresh)
			end
		end
		padOrder[tableModel] = order
		local walls = {}
		for i, barrier in (shown.barriers or {}) :: { Simulate.Barrier } do
			local key = string.format(
				"wall%.3f,%.3f,%.3f,%.3f:%d",
				barrier.ax,
				barrier.ay,
				barrier.bx,
				barrier.by,
				barrier.hits
			)
			walls[i] = key
			builds[key] = function()
				return barrierBlock(felt, into, tableParams, barrier)
			end
		end
		barrierOrder[tableModel] = walls
		local abilities = Config.Abilities
		for _, centre in (shown.vortices or {}) :: { { x: number, y: number } } do
			builds[string.format("vortex%.3f,%.3f", centre.x, centre.y)] = function()
				local r = tableParams.BallRadius
				return areaDisc(
					felt,
					into,
					r,
					centre.x,
					centre.y,
					abilities.Vortex.Radius,
					padLook.Vortex,
					padLook.VortexTransparency,
					true
				)
			end
		end
		for _, centre in (shown.spaces or {}) :: { { x: number, y: number } } do
			builds[string.format("space%.3f,%.3f", centre.x, centre.y)] = function()
				local r = tableParams.BallRadius
				return areaDisc(
					felt,
					into,
					r,
					centre.x,
					centre.y,
					abilities.FreezeSpace.Radius,
					padLook.Space,
					padLook.SpaceTransparency,
					false
				)
			end
		end
	else
		padOrder[tableModel] = nil
		barrierOrder[tableModel] = nil
	end
	for key, instance in now do
		if not builds[key] then
			instance:Destroy()
			now[key] = nil
		end
	end
	for key, build in builds do
		if not now[key] then
			-- Nil while a ball hasn't streamed in; the next message tries again
			local instance = build()
			if instance then
				now[key] = instance
			end
		end
	end
end

function ItemEffects.start()
	Remotes.ItemsChanged.OnClientEvent:Connect(function(tableModel: Model?, _bars: any, _pops: any, shown: Shown?)
		if tableModel then
			ItemEffects.show(tableModel, shown)
		end
	end)
end

return ItemEffects
