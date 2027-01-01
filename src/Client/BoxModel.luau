--!strict
-- A cosmetic box built from parts (Theme.Cosmetics.Boxes, by the box's `look`), for the opening's ViewportFrame
-- (Client/BoxReveal): a darker plinth, the body with brass-like corner posts and a band, a lid on a hinge along the
-- back top edge with a rim, a strap and a latch, and a neon glow inside that shows as the lid lifts. Its colours are the
-- box's own, never the item's: the item's rarity colour goes on the inner glow only once the lid opens
-- (`setGlow`). Nothing is anchored to the world, collides or casts a shadow.
--
-- The model's pivot is the middle of the body's bottom. `pose` places it every frame: tipped (rock), turned (sway),
-- lifted (bob), squashed (wider and lower, about its bottom) and with the lid open by an angle.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)

local BoxModel = {}

type Piece = { part: BasePart, offset: CFrame, size: Vector3 }

export type Box = {
	model: Model,
	-- The lid's pieces and where each sits relative to the hinge while closed
	lid: { Piece },
	hinge: CFrame,
	base: CFrame,
	-- The body's pieces and where each sits relative to the model's pivot
	body: { Piece },
	-- The neon inside, shown through the opening lid
	glow: BasePart,
}

export type Pose = {
	rock: number?, -- radians, tipping round the bottom front (forward) or back edge
	sway: number?, -- radians turned round the vertical
	lift: number?, -- studs up
	squash: number?, -- share: 0.1 is 10% lower and 5% wider
	open: number?, -- radians the lid has turned up and back
}

local function part(
	name: string,
	size: Vector3,
	color: Color3,
	parent: Instance,
	neon: boolean?,
	class: string?
): BasePart
	local p = Instance.new((class or "Part") :: any) :: BasePart
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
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
	local shape = Theme.Cosmetics.BoxShape
	local size = Theme.Cosmetics.BoxSize
	local lidHeight = Theme.Cosmetics.BoxLidHeight
	local trim = Theme.Cosmetics.BoxTrim
	local model = Instance.new("Model")
	model.Name = "Box"
	local body: { Piece } = {}
	local function addBody(p: BasePart, offset: CFrame)
		p.CFrame = at * offset
		table.insert(body, { part = p, offset = offset, size = p.Size })
	end
	local w, h, d = size.X, size.Y, size.Z
	addBody(part("Body", size, colors.Body, model), CFrame.new(0, h / 2, 0))
	model.PrimaryPart = body[1].part
	-- A soft shadow on the ground, a flat dark disc that stays where the box stands (it isn't in `body`, so a bob or a
	-- rock never moves it)
	local shadow = part(
		"Shadow",
		Vector3.new(0.02, w * shape.ShadowSize, w * shape.ShadowSize),
		shape.ShadowColor,
		model,
		false,
		"Part"
	);
	(shadow :: Part).Shape = Enum.PartType.Cylinder
	shadow.Transparency = shape.ShadowTransparency
	shadow.CFrame = at * CFrame.new(0, 0.02, 0) * CFrame.Angles(0, 0, math.pi / 2)
	-- A warm pool of light round it, so a dark shadow shows on the reveal's dark screen (U29)
	local floor = part("Floor", Vector3.new(0.02, w * shape.FloorSize, w * shape.FloorSize), shape.FloorColor, model);
	(floor :: Part).Shape = Enum.PartType.Cylinder
	floor.Transparency = shape.FloorTransparency
	floor.CFrame = at * CFrame.new(0, 0.005, 0) * CFrame.Angles(0, 0, math.pi / 2)
	-- A darker plinth under it, a little wider
	local plinth = shape.Plinth
	addBody(
		part("Plinth", Vector3.new(w + 2 * plinth.Out, plinth.Height, d + 2 * plinth.Out), colors.Base, model),
		CFrame.new(0, plinth.Height / 2, 0)
	)
	-- A band round the middle, a touch proud of it
	addBody(
		part("Band", Vector3.new(w + shape.Proud, trim, d + shape.Proud), colors.Trim, model),
		CFrame.new(0, h * shape.BandAt, 0)
	)
	-- Corner posts on the four upright edges
	local post = shape.Post
	for _, corner in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		addBody(
			part("Post", Vector3.new(post, h + shape.Proud, post), colors.Trim, model),
			CFrame.new(
				corner[1] * (w / 2 - post / 2 + shape.Proud / 2),
				h / 2,
				corner[2] * (d / 2 - post / 2 + shape.Proud / 2)
			)
		)
	end
	-- The glow inside: a neon slab just under the rim, seen only once the lid lifts
	local glow = part("Glow", Vector3.new(w - 2 * post, shape.GlowHeight, d - 2 * post), colors.Glow, model, true)
	addBody(glow, CFrame.new(0, h - shape.GlowHeight / 2 + 0.01, 0))

	-- The hinge: along the back top edge of the body
	local hingeOffset = CFrame.new(0, h, -d / 2)
	local lid: { Piece } = {}
	local function addLid(p: BasePart, fromHinge: CFrame)
		p.CFrame = at * hingeOffset * fromHinge
		table.insert(lid, { part = p, offset = fromHinge, size = p.Size })
	end
	local lidW, lidD = w + shape.LidOut, d + shape.LidOut
	addLid(part("Lid", Vector3.new(lidW, lidHeight, lidD), colors.Lid, model), CFrame.new(0, lidHeight / 2, d / 2))
	-- The bevel on top: a raised crown with a slope down to the lid's front and back edges. A WedgePart's slope
	-- faces -Z and up, tall at +Z: the back one as it is, the front one turned round.
	local bevel = shape.Bevel
	addLid(
		part("LidCrown", Vector3.new(lidW, bevel, lidD - 2 * bevel), colors.Lid, model),
		CFrame.new(0, lidHeight + bevel / 2, d / 2)
	)
	addLid(
		part("LidSlopeBack", Vector3.new(lidW, bevel, bevel), colors.Lid, model, false, "WedgePart"),
		CFrame.new(0, lidHeight + bevel / 2, d / 2 - lidD / 2 + bevel / 2)
	)
	addLid(
		part("LidSlopeFront", Vector3.new(lidW, bevel, bevel), colors.Lid, model, false, "WedgePart"),
		CFrame.new(0, lidHeight + bevel / 2, d / 2 + lidD / 2 - bevel / 2) * CFrame.Angles(0, math.pi, 0)
	)
	-- Trim lines along the crown's top front and back edges, so the bevel reads at a small size
	for _, side in { -1, 1 } do
		addLid(
			part("CrownTrim", Vector3.new(lidW, shape.CrownTrim, shape.CrownTrim), colors.Trim, model),
			CFrame.new(0, lidHeight + bevel, d / 2 + side * (lidD / 2 - bevel))
		)
	end
	-- The strap carries on over the crown
	addLid(
		part(
			"StrapCrown",
			Vector3.new(shape.Strap, bevel + shape.Proud, lidD - 2 * bevel + shape.Proud),
			colors.Trim,
			model
		),
		CFrame.new(0, lidHeight + bevel / 2, d / 2)
	)
	-- The rim round the lid's bottom edge, as four strips: a solid slab showed its whole underside as a flat plate
	-- once the lid opened back (U29), and then a strap over its top front to back
	local rimW, rimD, band = lidW + shape.Proud, lidD + shape.Proud, shape.Proud + shape.Post / 2
	for _, side in { -1, 1 } do
		addLid(
			part("LidRim", Vector3.new(rimW, trim, band), colors.Trim, model),
			CFrame.new(0, trim / 2, d / 2 + side * (rimD - band) / 2)
		)
		addLid(
			part("LidRim", Vector3.new(band, trim, rimD - 2 * band), colors.Trim, model),
			CFrame.new(side * (rimW - band) / 2, trim / 2, d / 2)
		)
	end
	-- The lid's inside, a shadowed panel just under it inside the rim: open, it reads as the lid's dark hollow, not a
	-- flat board in the box's colour behind the item (U32)
	local inside = part(
		"LidInside",
		Vector3.new(rimW - 2 * band, shape.InsideThickness, rimD - 2 * band),
		colors.Base:Lerp(Color3.new(0, 0, 0), shape.InsideDarken),
		model
	)
	addLid(inside, CFrame.new(0, -shape.InsideThickness / 2 - 0.005, d / 2))
	addLid(
		part("Strap", Vector3.new(shape.Strap, lidHeight + shape.Proud, lidD + shape.Proud), colors.Trim, model),
		CFrame.new(0, lidHeight / 2, d / 2)
	)
	-- The latch hanging over the front, with a plate behind it
	addLid(
		part("LatchPlate", shape.LatchPlate, colors.Base, model),
		CFrame.new(0, -shape.LatchPlate.Y / 2 + trim, d + shape.LidOut / 2 + shape.LatchPlate.Z / 2)
	)
	addLid(
		part("Latch", shape.Latch, colors.Trim, model),
		CFrame.new(0, -shape.Latch.Y / 2 + trim, d + shape.LidOut / 2 + shape.LatchPlate.Z + shape.Latch.Z / 2)
	)
	return { model = model, lid = lid, hinge = hingeOffset, base = at, body = body, glow = glow }
end

-- Colours the inside glow: the box's own colour until the lid opens, then the item's rarity colour
function BoxModel.setGlow(box: Box, color: Color3)
	box.glow.Color = color
end

-- Places the whole box in `pose` (each field optional, 0 when missing)
function BoxModel.pose(box: Box, pose: Pose)
	local size = Theme.Cosmetics.BoxSize
	local rock = pose.rock or 0
	local squash = pose.squash or 0
	-- Squashed about its bottom middle: lower and wider, keeping roughly its volume
	local scale = Vector3.new(1 + squash / 2, 1 - squash, 1 + squash / 2)
	local function squashed(offset: CFrame): CFrame
		local p = offset.Position
		return CFrame.new(p.X * scale.X, p.Y * scale.Y, p.Z * scale.Z) * offset.Rotation
	end
	-- Tip round the front bottom edge for a rock forward, the back for a rock back
	local edgeZ = (if rock >= 0 then size.Z / 2 else -size.Z / 2) * scale.Z
	local placed = box.base
		* CFrame.new(0, pose.lift or 0, 0)
		* CFrame.Angles(0, pose.sway or 0, 0)
		* CFrame.new(0, 0, edgeZ)
		* CFrame.Angles(rock, 0, 0)
		* CFrame.new(0, 0, -edgeZ)
	for _, piece in box.body do
		piece.part.Size = piece.size * scale
		piece.part.CFrame = placed * squashed(piece.offset)
	end
	-- The lid turns up and back round the hinge
	local hinge = placed * squashed(box.hinge) * CFrame.Angles(-(pose.open or 0), 0, 0)
	for _, piece in box.lid do
		piece.part.Size = piece.size * scale
		piece.part.CFrame = hinge * squashed(piece.offset)
	end
end

return BoxModel
