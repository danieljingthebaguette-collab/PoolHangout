--!strict
-- A cosmetic box built from parts (Theme.Cosmetics.Boxes, by the box's `look`): a body with bands round it and a lid
-- on a hinge along its back edge, a working placeholder for the art pass to replace (docs/VISUAL_HANDOFF.md: Boxes).
-- Built for a ViewportFrame: nothing is anchored to the world, nothing collides.
--
-- The model's pivot is the middle of the body's bottom. Its parts: Body, BodyTrim, Lid (with LidTrim and Latch welded
-- in place by moving with it) and a Hinge part along the back top edge that the lid turns round. BoxModel.setLid turns
-- the lid open by an angle; BoxModel.setRock tips the whole box for the shake.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)

local BoxModel = {}

export type Box = {
	model: Model,
	-- The lid's pieces and where each sits relative to the hinge while closed
	lid: { { part: BasePart, offset: CFrame } },
	hinge: CFrame,
	base: CFrame,
	-- The body's pieces and where each sits relative to the model's pivot
	body: { { part: BasePart, offset: CFrame } },
}

local function part(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Builds box look `look` ("cue", "balls", "style") with its bottom middle at `at`
function BoxModel.build(look: string, at: CFrame): Box
	local colors = (Theme.Cosmetics.Boxes :: any)[look] or Theme.Cosmetics.Boxes.style
	local size = Theme.Cosmetics.BoxSize
	local lidHeight = Theme.Cosmetics.BoxLidHeight
	local trim = Theme.Cosmetics.BoxTrim
	local model = Instance.new("Model")
	model.Name = "Box"
	local body = {}
	local function addBody(p: BasePart, offset: CFrame)
		p.CFrame = at * offset
		table.insert(body, { part = p, offset = offset })
	end
	addBody(part("Body", size, colors.Body, model), CFrame.new(0, size.Y / 2, 0))
	-- Bands round the body, a touch proud of it
	addBody(
		part("BodyTrim", Vector3.new(size.X + 0.06, trim, size.Z + 0.06), colors.Trim, model),
		CFrame.new(0, size.Y * 0.55, 0)
	)
	addBody(
		part("BodyTrimSide", Vector3.new(trim, size.Y + 0.04, size.Z + 0.06), colors.Trim, model),
		CFrame.new(0, size.Y / 2, 0)
	)
	model.PrimaryPart = body[1].part
	-- The hinge: along the back top edge of the body
	local hingeOffset = CFrame.new(0, size.Y, -size.Z / 2)
	local lid = {}
	local function addLid(p: BasePart, fromHinge: CFrame)
		p.CFrame = at * hingeOffset * fromHinge
		table.insert(lid, { part = p, offset = fromHinge })
	end
	addLid(
		part("Lid", Vector3.new(size.X + 0.1, lidHeight, size.Z + 0.1), colors.Lid, model),
		CFrame.new(0, lidHeight / 2, size.Z / 2)
	)
	addLid(
		part("LidTrim", Vector3.new(trim, lidHeight + 0.06, size.Z + 0.16), colors.Trim, model),
		CFrame.new(0, lidHeight / 2, size.Z / 2)
	)
	addLid(part("Latch", Vector3.new(0.6, 0.5, 0.12), colors.Trim, model), CFrame.new(0, 0, size.Z + 0.1))
	return { model = model, lid = lid, hinge = hingeOffset, base = at, body = body }
end

-- Puts the whole box at `at` tipped by `rock` radians round its bottom front edge, with the lid open `open` radians
function BoxModel.pose(box: Box, rock: number, open: number)
	local size = Theme.Cosmetics.BoxSize
	-- Tip round the front bottom edge for a rock forward, the back for a rock back
	local edgeZ = if rock >= 0 then size.Z / 2 else -size.Z / 2
	local tipped = box.base * CFrame.new(0, 0, edgeZ) * CFrame.Angles(rock, 0, 0) * CFrame.new(0, 0, -edgeZ)
	for _, piece in box.body do
		piece.part.CFrame = tipped * piece.offset
	end
	-- The lid turns up and back round the hinge
	local hinge = tipped * box.hinge * CFrame.Angles(-open, 0, 0)
	for _, piece in box.lid do
		piece.part.CFrame = hinge * piece.offset
	end
end

return BoxModel
