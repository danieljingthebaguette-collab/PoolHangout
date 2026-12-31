--!strict
-- Cosmetics as small 3D models for ViewportFrames: the inventory's preview and the box opening's reward use the same
-- ones. A cue is the game's cue template (or its plain cylinder) painted like Client/CosmeticLooks paints it in play; a
-- ball set three balls with its edges; a shot effect a ball with its streak; a victory a gold star with its burst; an
-- emote a little figure in its pose. Placeholders for the art pass (docs/VISUAL_HANDOFF.md). ViewportFrames don't
-- draw particles, trails or lights, so streaks and glows here are plain parts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Cosmetics = require(ReplicatedStorage.Shared.Progress.Cosmetics)

local CosmeticPreview = {}

local looks = Theme.Cosmetics
local colors = Theme.Kit.Colors

local function part(model: Model, shape: Enum.PartType, size: Vector3, color: Color3, at: CFrame): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CFrame = at
	p.Parent = model
	return p
end

local function cue(model: Model, look: { [string]: any })
	local template = ReplicatedStorage:FindFirstChild("CueTemplate")
	if template and template:IsA("Model") then
		local copy = template:Clone()
		local _, size = copy:GetBoundingBox()
		copy:ScaleTo(6 / math.max(size.X, size.Y, size.Z))
		copy:PivotTo(CFrame.Angles(0, 0, math.rad(-35)) * CFrame.Angles(0, math.pi / 2, 0))
		for _, item in copy:GetDescendants() do
			if item:IsA("BasePart") then
				item.Anchored = true
				item.Transparency = 0
				item.Material = Enum.Material.SmoothPlastic
				local role = ({
					WoodColour = "Shaft",
					GripColour = "Grip",
					GripEndColour = "Grip",
					EndColour = "End",
				} :: { [string]: string })[item.Name]
				if role and look[role] then
					item.Color = look[role]
				end
			end
		end
		for _, child in copy:GetChildren() do
			child.Parent = model
		end
		return
	end
	local tilt = CFrame.Angles(0, 0, math.rad(-35))
	local shaft: Color3 = look.Shaft or Theme.Colors.Cue
	part(model, Enum.PartType.Cylinder, Vector3.new(4, 0.22, 0.22), shaft, tilt * CFrame.new(-0.8, 0, 0))
	part(model, Enum.PartType.Cylinder, Vector3.new(1.8, 0.28, 0.28), look.Grip or shaft, tilt * CFrame.new(2, 0, 0))
	part(model, Enum.PartType.Cylinder, Vector3.new(0.12, 0.2, 0.2), colors.Ink, tilt * CFrame.new(-2.86, 0, 0))
end

local function ball(model: Model, id: number, edge: Color3, scale: number, at: Vector3)
	-- The edge: a slightly bigger dark shell behind the ball, so it reads like the ink edge in play. It sits far enough
	-- back that its front stays 0.2 behind the ball's: at 0.08 back it poked out in front and the balls read as black
	-- (2026-12-27)
	local shell = 1.12 + 0.05 * scale
	part(model, Enum.PartType.Ball, Vector3.one * shell, edge, CFrame.new(at + Vector3.new(0, 0, 0.5 - shell / 2 - 0.2)))
	part(model, Enum.PartType.Ball, Vector3.one, Theme.BallColors[id], CFrame.new(at))
	part(model, Enum.PartType.Ball, Vector3.one * 0.42, colors.Cream, CFrame.new(at + Vector3.new(0, 0, 0.36)))
end

local function balls(model: Model, look: { [string]: any })
	local edge: Color3 = look.Edge or Theme.Colors.BallInk
	local scale = look.EdgeScale or 1
	ball(model, 1, edge, scale, Vector3.new(-1.2, 0, 0))
	ball(model, 8, edge, scale, Vector3.new(0, 0.2, 0))
	ball(model, 9, edge, scale, Vector3.new(1.2, 0, 0))
	if look.CueGlow then
		part(model, Enum.PartType.Ball, Vector3.one * 1.25, look.CueGlow, CFrame.new(0, -1.3, -0.1)).Transparency = 0.5
		part(model, Enum.PartType.Ball, Vector3.one, colors.Cream, CFrame.new(0, -1.3, 0))
	end
end

local function effect(model: Model, look: { [string]: any })
	part(model, Enum.PartType.Ball, Vector3.one, colors.Cream, CFrame.new(1.6, 0, 0))
	local list: { Color3 } = look.Colors or {}
	for i, color in list do
		local width = 0.6 * (1 - (i - 1) / math.max(#list, 1) * 0.5)
		local piece = part(
			model,
			Enum.PartType.Block,
			Vector3.new(3.2 / #list, width, 0.1),
			color,
			CFrame.new(1.6 - 0.5 - (i - 0.5) * 3.2 / #list, 0, 0)
		)
		piece.Transparency = (i - 1) / math.max(#list, 1) * 0.6
	end
end

local function star(model: Model, look: { [string]: any })
	for i = 0, 4 do
		local angle = i * math.pi * 2 / 5
		part(
			model,
			Enum.PartType.Block,
			Vector3.new(0.5, 1.6, 0.3),
			colors.Gold,
			CFrame.Angles(0, 0, angle) * CFrame.new(0, 0.7, 0)
		)
	end
	for i, color in (look.Burst or {}) :: { Color3 } do
		local angle = i * 2.1
		part(model, Enum.PartType.Block, Vector3.new(0.3, 0.3, 0.05), color, CFrame.new(math.cos(angle) * 2, math.sin(angle) * 2, 0))
	end
end

local function figure(model: Model, look: { [string]: any })
	local pose = look.Pose or "wave"
	part(model, Enum.PartType.Block, Vector3.new(1.2, 1.2, 1.2), colors.Cream, CFrame.new(0, 1.9, 0))
	part(model, Enum.PartType.Block, Vector3.new(1.6, 1.8, 0.8), Theme.Kit.Colors.Mint, CFrame.new(0, 0.4, 0))
	local right = if pose == "clap" or pose == "think" then 120 elseif pose == "spin" then 90 else 160
	local left = if pose == "clap" then -120 elseif pose == "spin" then -90 else -10
	part(
		model,
		Enum.PartType.Block,
		Vector3.new(0.5, 1.6, 0.5),
		colors.Cream,
		CFrame.new(1.1, 1.1, 0) * CFrame.Angles(0, 0, math.rad(right)) * CFrame.new(0, -0.7, 0)
	)
	part(
		model,
		Enum.PartType.Block,
		Vector3.new(0.5, 1.6, 0.5),
		colors.Cream,
		CFrame.new(-1.1, 1.1, 0) * CFrame.Angles(0, 0, math.rad(left)) * CFrame.new(0, -0.7, 0)
	)
	part(model, Enum.PartType.Block, Vector3.new(0.6, 1.4, 0.6), colors.Ink, CFrame.new(0.4, -1.2, 0))
	part(model, Enum.PartType.Block, Vector3.new(0.6, 1.4, 0.6), colors.Ink, CFrame.new(-0.4, -1.2, 0))
end

-- Cosmetic `id` as a model centred on the origin, about 4 studs across
function CosmeticPreview.model(id: string): Model
	local model = Instance.new("Model")
	model.Name = "Preview"
	local cosmetic = Cosmetics.get(id)
	if cosmetic then
		local kind = cosmetic.kind
		if kind == "cue" then
			cue(model, (looks.Cues :: any)[cosmetic.look] or {})
		elseif kind == "balls" then
			balls(model, (looks.Balls :: any)[cosmetic.look] or {})
		elseif kind == "effect" then
			effect(model, (looks.Effects :: any)[cosmetic.look] or {})
		elseif kind == "victory" then
			star(model, (looks.Victory :: any)[cosmetic.look] or {})
		else
			figure(model, (looks.Emotes :: any)[cosmetic.look] or {})
		end
	end
	return model
end

-- A ViewportFrame showing cosmetic `id`, turning slowly; dragging across it turns it by hand. Returns the frame and a
-- function that stops it.
function CosmeticPreview.view(id: string, parent: Instance, size: UDim2): (ViewportFrame, () -> ())
	local view = Instance.new("ViewportFrame")
	view.Name = "PreviewView"
	view.Size = size
	view.BackgroundColor3 = colors.Dark
	view.BorderSizePixel = 0
	view.Ambient = looks.Opening.Ambient
	view.LightColor = looks.Opening.Light
	view.LightDirection = looks.Opening.LightDirection
	view.Parent = parent
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.Parent = view
	view.CurrentCamera = camera
	local model = CosmeticPreview.model(id)
	model.Parent = view
	-- A ball set faces the camera and never turns: each ball's ink edge is a shell behind it, as the edge always faces
	-- the camera in play, so turning round would show the shells from the side
	local cosmetic = Cosmetics.get(id)
	local turns = not (cosmetic and cosmetic.kind == "balls")
	-- A shot effect sways instead of going round: its streak is a flat strip, which vanished edge-on (2026-12-27)
	local sways = cosmetic ~= nil and cosmetic.kind == "effect"
	local clock = 0
	local angle = 0
	local dragging: Vector2? = nil
	-- The finger turning it, if it's a finger: any other is ignored
	local finger: InputObject? = nil
	local function place()
		camera.CFrame = CFrame.Angles(0, angle, 0) * CFrame.new(0, 0.6, 9) * CFrame.Angles(math.rad(-4), 0, 0)
	end
	place()
	local connections = {
		RunService.RenderStepped:Connect(function(dt: number)
			if not turns then
				return
			end
			if sways then
				clock += dt
				angle = math.sin(clock * 0.8) * 0.5
			elseif not dragging then
				angle += dt * 0.6
			end
			place()
		end),
		view.InputBegan:Connect(function(input: InputObject)
			local touch = input.UserInputType == Enum.UserInputType.Touch
			if input.UserInputType == Enum.UserInputType.MouseButton1 or (touch and not dragging) then
				finger = if touch then input else nil
				dragging = Vector2.new(input.Position.X, input.Position.Y)
			end
		end),
		view.InputChanged:Connect(function(input: InputObject)
			local moves = if finger then input == finger else input.UserInputType == Enum.UserInputType.MouseMovement
			if turns and not sways and dragging and moves then
				local at = Vector2.new(input.Position.X, input.Position.Y)
				angle -= (at.X - dragging.X) * 0.01
				dragging = at
			end
		end),
		view.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input == finger then
				dragging, finger = nil, nil
			end
		end),
	}
	local function stop()
		for _, connection in connections do
			connection:Disconnect()
		end
	end
	view.Destroying:Connect(stop)
	return view, stop
end

return CosmeticPreview
