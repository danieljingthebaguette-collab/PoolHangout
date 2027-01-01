--!strict
-- Code-drawn icons for cosmetics, made from each one's look in Theme.Cosmetics, so a new look gets a matching icon
-- with no image upload. Placeholders for the art pass (docs/VISUAL_HANDOFF.md): a cue's shaft, grip and tip, a ball
-- set's three balls with its edges, a shot effect's streak, a victory's star with its burst, an emote's little figure.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Cosmetics = require(ReplicatedStorage.Shared.Progress.Cosmetics)

local CosmeticIcons = {}

local looks = Theme.Cosmetics
local colors = Theme.Kit.Colors

local function box(parent: Instance, position: UDim2, size: UDim2, color: Color3, round: boolean?): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	if round then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
	end
	return frame
end

local function cue(frame: Frame, look: { [string]: any })
	local shaft: Color3 = look.Shaft or Theme.Colors.Cue
	local grip: Color3 = look.Grip
		or Color3.new(Theme.Colors.Cue.R * 0.55, Theme.Colors.Cue.G * 0.55, Theme.Colors.Cue.B * 0.55)
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	-- Thick enough to read on a tile, with an ink edge so a pale cue (Maple) isn't lost on a light tile (U36)
	holder.Size = UDim2.fromScale(1.1, 0.19)
	holder.Rotation = -40
	holder.BackgroundTransparency = 1
	holder.Name = "Cue"
	holder.Parent = frame
	local shaftBox = box(holder, UDim2.fromScale(0.45, 0.5), UDim2.fromScale(0.6, 0.7), shaft, true)
	shaftBox.Name = "Shaft"
	local gripBox = box(holder, UDim2.fromScale(0.82, 0.5), UDim2.fromScale(0.3, 1), grip, true)
	for _, piece in { shaftBox, gripBox } do
		local ink = Instance.new("UIStroke")
		ink.Color = Theme.Colors.BallInk
		ink.Thickness = 1.5
		ink.Parent = piece
	end
	box(holder, UDim2.fromScale(0.13, 0.5), UDim2.fromScale(0.05, 0.6), look.End or colors.Cream)
	box(holder, UDim2.fromScale(0.1, 0.5), UDim2.fromScale(0.03, 0.6), colors.Ink)
	if look.Glow then
		-- A glowing cue's shaft edge is its glow instead of ink (one stroke a frame)
		local stroke = shaftBox:FindFirstChildWhichIsA("UIStroke") :: UIStroke
		stroke.Color = look.Glow
		stroke.Thickness = 2
	end
end

local function balls(frame: Frame, look: { [string]: any })
	local edge: Color3 = Theme.Colors.BallInk
	local thickness = 2 * (look.EdgeScale or 1)
	-- Three different colours (U36: the 1 and the 9 are both yellow)
	local spots = { { 0.3, 0.62, 1 }, { 0.7, 0.62, 3 }, { 0.5, 0.3, 8 } }
	for _, spot in spots do
		local ball =
			box(frame, UDim2.fromScale(spot[1], spot[2]), UDim2.fromScale(0.4, 0.4), Theme.BallColors[spot[3]], true)
		local stroke = Instance.new("UIStroke")
		stroke.Color = edge
		stroke.Thickness = thickness
		stroke.Parent = ball
		-- The set's colour as a thin ring just inside the ink edge (U37)
		if look.Ring then
			local ring = box(ball, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), look.Ring, true)
			ring.Name = "SetRing"
			ring.BackgroundTransparency = 1
			local line = Instance.new("UIStroke")
			line.Color = look.Ring
			line.Thickness = thickness * Theme.Cosmetics.SetRingShare
			line.BorderStrokePosition = Enum.BorderStrokePosition.Inner
			line.Parent = ring
		end
		local number = box(ball, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.45, 0.45), colors.Cream, true)
		number.BackgroundTransparency = 0.05
	end
	if look.CueGlow then
		local cueBall = box(frame, UDim2.fromScale(0.82, 0.22), UDim2.fromScale(0.22, 0.22), colors.Cream, true)
		local stroke = Instance.new("UIStroke")
		stroke.Color = look.CueGlow
		stroke.Thickness = 3
		stroke.Parent = cueBall
	end
end

local function effect(frame: Frame, look: { [string]: any }, trail: { [string]: any }?)
	local list: { Color3 } = look.Colors or { colors.Grey }
	-- Big enough to read on a shop tile (U27): a fat streak across most of the frame, into a round ball that keeps
	-- its shape in a wide frame
	local streak = box(frame, UDim2.fromScale(0.4, 0.5), UDim2.fromScale(0.74, 0.34), colors.Cream, true)
	local keys = {}
	for i, color in list do
		table.insert(keys, ColorSequenceKeypoint.new(if #list == 1 then 0 else (i - 1) / (#list - 1), color))
	end
	if #keys == 1 then
		table.insert(keys, ColorSequenceKeypoint.new(1, list[1]))
	end
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(keys)
	gradient.Transparency = NumberSequence.new(0.9, 0)
	gradient.Parent = streak
	if not look.Colors then
		streak.BackgroundTransparency = 0.7
	end
	local ball = box(frame, UDim2.fromScale(0.8, 0.5), UDim2.fromScale(0.42, 0.42), colors.Cream, true)
	local round = Instance.new("UIAspectRatioConstraint")
	round.DominantAxis = Enum.DominantAxis.Height
	round.Parent = ball
	-- Its particles over the streak, in their own shape (U33): angled dashes for Sparks, round dots for Stardust
	local particles = trail and trail.Particles
	local shape = particles and particles.Shape
	if shape == "streak" or shape == "speck" then
		local marks = Theme.CosmeticMotion.IconMarks
		for k = 1, marks do
			local x = 0.12 + 0.52 * (k - 1) / (marks - 1)
			local y = if k % 2 == 0 then 0.24 else 0.76
			local color = particles.Colors[(k - 1) % #particles.Colors + 1]
			if shape == "streak" then
				local dash = box(frame, UDim2.fromScale(x, y), UDim2.fromScale(0.16, 0.06), color)
				dash.Rotation = if k % 2 == 0 then -25 else 25
			else
				local dot = box(frame, UDim2.fromScale(x, y), UDim2.fromScale(0.09, 0.09), color, true)
				local keep = Instance.new("UIAspectRatioConstraint")
				keep.DominantAxis = Enum.DominantAxis.Height
				keep.Parent = dot
			end
		end
	end
end

local function star(frame: Frame, look: { [string]: any })
	local mark = Instance.new("TextLabel")
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = UDim2.fromScale(0.5, 0.55)
	mark.Size = UDim2.fromScale(0.8, 0.8)
	mark.BackgroundTransparency = 1
	mark.Text = "★"
	mark.TextScaled = true
	mark.TextColor3 = colors.Gold
	mark.FontFace = Theme.Font
	mark.Parent = frame
	for i, color in (look.Burst or {}) :: { Color3 } do
		local angle = i * 2.1
		box(
			frame,
			UDim2.fromScale(0.5 + math.cos(angle) * 0.42, 0.5 + math.sin(angle) * 0.42),
			UDim2.fromScale(0.1, 0.1),
			color
		)
	end
end

local function figure(frame: Frame, look: { [string]: any })
	local pose = look.Pose or "wave"
	box(frame, UDim2.fromScale(0.5, 0.25), UDim2.fromScale(0.26, 0.26), colors.Cream, true)
	box(frame, UDim2.fromScale(0.5, 0.6), UDim2.fromScale(0.26, 0.36), colors.Cream)
	local right = box(frame, UDim2.fromScale(0.72, 0.47), UDim2.fromScale(0.1, 0.34), colors.Cream)
	local left = box(frame, UDim2.fromScale(0.28, 0.55), UDim2.fromScale(0.1, 0.3), colors.Cream)
	if pose == "wave" then
		right.Rotation = 150
	elseif pose == "clap" then
		right.Rotation, left.Rotation = 120, -120
	elseif pose == "think" then
		right.Rotation = 140
	elseif pose == "spin" then
		right.Rotation, left.Rotation = 90, -90
	end
end

-- The colours an animated cosmetic moves through (Theme.CosmeticMotion, by id), or nil for a still one
local function motionColors(id: string, kind: string): { Color3 }?
	local motion = Theme.CosmeticMotion
	local entry: any = nil
	if kind == "cue" then
		entry = (motion.Cues :: any)[id]
	elseif kind == "effect" then
		entry = (motion.Trails :: any)[id]
	elseif kind == "victory" then
		entry = (motion.Victories :: any)[id]
	end
	if type(entry) ~= "table" then
		return nil
	end
	if type(entry.Colors) == "table" and #entry.Colors >= 2 then
		return entry.Colors
	elseif entry.Base and entry.Hot then
		return { entry.Base, entry.Hot }
	elseif entry.Particles and type(entry.Particles.Colors) == "table" and #entry.Particles.Colors >= 2 then
		return entry.Particles.Colors
	elseif entry.Flow then
		return { Theme.BallColors[3], Theme.BallColors[6], Theme.BallColors[2] }
	end
	-- A victory with no colours of its own: its halo or light against gold
	return { entry.Halo or entry.Light or colors.Gold, colors.Cream }
end

local function sequence(list: { Color3 }): ColorSequence
	local keys = {}
	for i, color in list do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#list - 1), color))
	end
	return ColorSequence.new(keys)
end

-- An animated cosmetic's icon hints at it, still (the grid never moves): a soft diagonal wash of its colours behind
-- the icon, and on a cue its shaft painted in them
local function hintMotion(frame: Frame, kind: string, list: { Color3 })
	local wash = Instance.new("Frame")
	wash.Name = "Moving"
	wash.AnchorPoint = Vector2.new(0.5, 0.5)
	wash.Position = UDim2.fromScale(0.5, 0.5)
	wash.Size = UDim2.fromScale(0.96, 0.96)
	wash.BackgroundColor3 = Color3.new(1, 1, 1)
	wash.BackgroundTransparency = 0
	wash.BorderSizePixel = 0
	wash.ZIndex = 0
	wash.Parent = frame
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.18, 0)
	corner.Parent = wash
	local gradient = Instance.new("UIGradient")
	gradient.Color = sequence(list)
	gradient.Rotation = 45
	gradient.Transparency = NumberSequence.new(0.55, 0.8)
	gradient.Parent = wash
	if kind == "cue" then
		local holder = frame:FindFirstChild("Cue")
		local shaft = holder and holder:FindFirstChild("Shaft")
		if shaft and shaft:IsA("Frame") then
			-- White under the gradient, so its colours show as they are
			shaft.BackgroundColor3 = Color3.new(1, 1, 1)
			local paint = Instance.new("UIGradient")
			paint.Color = sequence(list)
			paint.Parent = shaft
		end
	end
end

-- Draws cosmetic `id`'s icon inside `frame` (square). Unknown ids draw nothing.
function CosmeticIcons.draw(id: string, frame: Frame)
	local cosmetic = Cosmetics.get(id)
	if not cosmetic then
		return
	end
	local kind = cosmetic.kind
	if kind == "cue" then
		cue(frame, (looks.Cues :: any)[cosmetic.look] or {})
	elseif kind == "balls" then
		balls(frame, (looks.Balls :: any)[cosmetic.look] or {})
	elseif kind == "effect" then
		effect(frame, (looks.Effects :: any)[cosmetic.look] or {}, (Theme.CosmeticMotion.Trails :: any)[cosmetic.look])
	elseif kind == "victory" then
		star(frame, (looks.Victory :: any)[cosmetic.look] or {})
	elseif kind == "emote" then
		figure(frame, (looks.Emotes :: any)[cosmetic.look] or {})
	end
	local moving = motionColors(id, kind)
	if moving then
		hintMotion(frame, kind, moving)
	end
end

-- Draws box `look`'s icon: a little closed box in its colors
function CosmeticIcons.box(look: string, frame: Frame)
	local box3 = (looks.Boxes :: any)[look] or looks.Boxes.style
	box(frame, UDim2.fromScale(0.5, 0.62), UDim2.fromScale(0.8, 0.5), box3.Body)
	box(frame, UDim2.fromScale(0.5, 0.33), UDim2.fromScale(0.88, 0.16), box3.Lid)
	box(frame, UDim2.fromScale(0.5, 0.55), UDim2.fromScale(0.12, 0.72), box3.Trim)
end

return CosmeticIcons
