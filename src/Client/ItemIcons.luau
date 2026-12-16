--!strict
-- Each item's icon, drawn in code from rounded and turned frames, so it needs no image. Every size is a share of the
-- square it fills, so one drawing works from the top bar's small slots up to the big item name. Drawn for the dark
-- slots; colors in Theme.ItemIcons.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)

local ItemIcons = {}

local NAME = "ItemIcon"

-- One shape, centered at (x, y) and `w` by `h`, all shares of the icon's square, turned `rotation` degrees clockwise.
-- `round` makes a circle or a pill. Shapes draw in the order they're made, so an edge goes first and its fill over it.
local function shape(
	root: Frame,
	color: Color3,
	x: number,
	y: number,
	w: number,
	h: number,
	rotation: number,
	round: boolean
)
	local part = Instance.new("Frame")
	part.AnchorPoint = Vector2.new(0.5, 0.5)
	part.Position = UDim2.fromScale(x, y)
	part.Size = UDim2.fromScale(w, h)
	part.Rotation = rotation
	part.BackgroundColor3 = color
	part.BorderSizePixel = 0
	part.ZIndex = root.ZIndex
	if round then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = part
	end
	part.Parent = root
end

-- A drop with its point `tilt` degrees clockwise from straight up: a circle `d` across centered at (x, y), and a diamond
-- whose bottom corner sits at the circle's center, so its sides leave the circle as tangents. `grow` widens it all
-- round, for an edge drawn under it.
local function drop(root: Frame, color: Color3, x: number, y: number, d: number, tilt: number, grow: number)
	shape(root, color, x, y, d + 2 * grow, d + 2 * grow, 0, true)
	local turn, reach, side = math.rad(tilt), d * math.sqrt(2) / 4, d / 2 + 2 * grow
	shape(root, color, x + reach * math.sin(turn), y - reach * math.cos(turn), side, side, 45 + tilt, false)
end

local DRAWINGS: { [string]: (Frame) -> () } = {
	-- An orange flame with a gold heart and a cream core, and a lick of flame each side
	powerShot = function(root: Frame)
		local c = Theme.ItemIcons
		drop(root, c.Flame, 0.3, 0.66, 0.26, -30, 0)
		drop(root, c.Flame, 0.7, 0.66, 0.26, 30, 0)
		drop(root, c.Flame, 0.5, 0.56, 0.6, 0, 0)
		drop(root, c.FlameHeart, 0.5, 0.67, 0.34, 0, 0)
		shape(root, c.FlameCore, 0.5, 0.73, 0.14, 0.14, 0, true)
	end,
	-- An eight-point gold burst, an orange one turned inside it, and a cream core: two squares turned 45° make each
	blastBall = function(root: Frame)
		local c = Theme.ItemIcons
		for _, turn in { 0, 45 } do
			shape(root, c.Burst, 0.5, 0.5, 0.62, 0.62, turn, false)
		end
		for _, turn in { 22.5, 67.5 } do
			shape(root, c.BurstInner, 0.5, 0.5, 0.4, 0.4, turn, false)
		end
		shape(root, c.BurstCore, 0.5, 0.5, 0.2, 0.2, 0, true)
	end,
	-- A six-armed icy snowflake, a V of twigs on each arm, with a cream heart
	freeze = function(root: Frame)
		local c = Theme.ItemIcons
		for k = 0, 2 do
			shape(root, c.Ice, 0.5, 0.5, 0.84, 0.11, 30 + 60 * k, true)
		end
		for k = 0, 5 do
			local arm = math.rad(60 * k)
			local baseX, baseY = 0.5 + 0.24 * math.sin(arm), 0.5 - 0.24 * math.cos(arm)
			for _, side in { -45, 45 } do
				local twig = 60 * k + side
				local turn = math.rad(twig)
				shape(
					root,
					c.Ice,
					baseX + 0.085 * math.sin(turn),
					baseY - 0.085 * math.cos(turn),
					0.17,
					0.085,
					twig - 90,
					true
				)
			end
		end
		shape(root, c.IceCore, 0.5, 0.5, 0.16, 0.16, 0, true)
	end,
	-- A glossy dark drop over a wide puddle, apart so the two never read as one lump, both edged in cream, with a cream
	-- highlight on each
	oilSlick = function(root: Frame)
		local c = Theme.ItemIcons
		local e = c.Edge
		shape(root, c.OilEdge, 0.5, 0.8, 0.88 + 2 * e, 0.22 + 2 * e, 0, true)
		drop(root, c.OilEdge, 0.5, 0.42, 0.46, 0, e)
		shape(root, c.Oil, 0.5, 0.8, 0.88, 0.22, 0, true)
		drop(root, c.Oil, 0.5, 0.42, 0.46, 0, 0)
		shape(root, c.OilShine, 0.4, 0.42, 0.08, 0.17, 25, true)
		shape(root, c.OilShine, 0.34, 0.77, 0.24, 0.06, 0, true)
	end,
	-- A black pocket in a painted-wood rim, under a gold lid with a knob, both edged in ink, so it reads as a lid on a
	-- pocket and not a sign
	pocketBlock = function(root: Frame)
		local c = Theme.ItemIcons
		local e = c.Edge
		shape(root, c.PocketRim, 0.5, 0.6, 0.78, 0.78, 0, true)
		shape(root, c.PocketHole, 0.5, 0.62, 0.54, 0.54, 0, true)
		shape(root, c.LidEdge, 0.5, 0.34, 0.16 + 2 * e, 0.16 + 2 * e, 0, true)
		shape(root, c.Lid, 0.5, 0.34, 0.16, 0.16, 0, true)
		shape(root, c.LidEdge, 0.5, 0.5, 0.92 + 2 * e, 0.24 + 2 * e, -8, true)
		shape(root, c.Lid, 0.5, 0.5, 0.92, 0.24, -8, true)
	end,
	-- The storyboard's 9: first drawings, for the collection and the shop until the art pass
	-- A plank wall with a crack through it, since it breaks after two hits
	barriers = function(root: Frame)
		local c = Theme.ItemIcons
		shape(root, c.Wall, 0.5, 0.5, 0.84, 0.3, -12, false)
		shape(root, c.WallCrack, 0.48, 0.5, 0.05, 0.3, 20, false)
	end,
	-- A cream pad with a gold coil standing out of it
	springPad = function(root: Frame)
		local c = Theme.ItemIcons
		shape(root, c.Pad, 0.5, 0.8, 0.8, 0.14, 0, true)
		for k = 0, 3 do
			shape(root, c.Spring, 0.5, 0.66 - 0.13 * k, 0.5, 0.08, if k % 2 == 0 then 12 else -12, true)
		end
	end,
	-- Two flames side by side: twice the power
	shot200 = function(root: Frame)
		local c = Theme.ItemIcons
		drop(root, c.Double, 0.32, 0.6, 0.38, -8, 0)
		drop(root, c.Double, 0.68, 0.6, 0.38, 8, 0)
		shape(root, c.FlameCore, 0.32, 0.66, 0.12, 0.12, 0, true)
		shape(root, c.FlameCore, 0.68, 0.66, 0.12, 0.12, 0, true)
	end,
	-- Rings closing on a dark core, each a little turned
	vortex = function(root: Frame)
		local c = Theme.ItemIcons
		for k = 0, 2 do
			local d = 0.84 - 0.24 * k
			shape(root, c.Swirl, 0.5 + 0.03 * k, 0.5, d, d * 0.8, 15 * k, true)
			shape(root, c.SwirlCore, 0.5 + 0.03 * k, 0.5, d - 0.1, d * 0.8 - 0.1, 15 * k, true)
		end
		shape(root, c.Swirl, 0.56, 0.5, 0.1, 0.1, 0, true)
	end,
	-- A flat icy patch with a cream glint
	freezeSpace = function(root: Frame)
		local c = Theme.ItemIcons
		shape(root, c.IcePatch, 0.5, 0.58, 0.86, 0.5, 0, true)
		shape(root, c.IceCore, 0.36, 0.5, 0.22, 0.06, -10, true)
		shape(root, c.IceCore, 0.62, 0.66, 0.12, 0.05, -10, true)
	end,
	-- A shield with a cream band across it
	parry = function(root: Frame)
		local c = Theme.ItemIcons
		shape(root, c.Shield, 0.5, 0.42, 0.62, 0.5, 0, false)
		shape(root, c.Shield, 0.5, 0.66, 0.44, 0.44, 45, false)
		shape(root, c.ShieldBand, 0.5, 0.44, 0.62, 0.1, 0, false)
	end,
	-- A ball with a gold marker line across it, where it would split
	ratio = function(root: Frame)
		local c = Theme.ItemIcons
		shape(root, c.Split, 0.5, 0.5, 0.7, 0.7, 0, true)
		shape(root, c.SplitMark, 0.56, 0.5, 0.06, 0.86, 0, false)
	end,
	-- A dark ball with a cream glint and a gold spark on its fuse
	bombBall = function(root: Frame)
		local c = Theme.ItemIcons
		shape(root, c.BombShine, 0.46, 0.58, 0.66 + 2 * c.Edge, 0.66 + 2 * c.Edge, 0, true)
		shape(root, c.Bomb, 0.46, 0.58, 0.66, 0.66, 0, true)
		shape(root, c.BombShine, 0.36, 0.48, 0.1, 0.16, 30, true)
		shape(root, c.Wall, 0.72, 0.26, 0.2, 0.06, -45, true)
		shape(root, c.BombFuse, 0.8, 0.18, 0.14, 0.14, 45, false)
	end,
	-- A cream cue ball inside a violet ring
	infiniteSpin = function(root: Frame)
		local c = Theme.ItemIcons
		shape(root, c.Orbit, 0.5, 0.5, 0.86, 0.86, 0, true)
		shape(root, c.SwirlCore, 0.5, 0.5, 0.7, 0.7, 0, true)
		shape(root, c.OrbitBall, 0.5, 0.5, 0.42, 0.42, 0, true)
		shape(root, c.Orbit, 0.84, 0.3, 0.14, 0.14, 0, true)
	end,
}

-- Fills `parent`, a square of any size, with `item`'s icon, replacing any icon drawn there before. An item it doesn't
-- know, like "", leaves it empty. Drawing the icon that's already there does nothing, so it's cheap to call again.
function ItemIcons.draw(item: string, parent: GuiObject)
	local old = parent:FindFirstChild(NAME)
	if old and old:GetAttribute("Item") == item then
		return
	elseif old then
		old:Destroy()
	end
	local drawing = DRAWINGS[item]
	if not drawing then
		return
	end
	local root = Instance.new("Frame")
	root.Name = NAME
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.ZIndex = parent.ZIndex
	root:SetAttribute("Item", item)
	drawing(root)
	root.Parent = parent
end

return ItemIcons
