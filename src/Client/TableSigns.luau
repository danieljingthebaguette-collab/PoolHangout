--!strict
-- Each table's mode, readable from across the deck, on this screen only: 1v1 tables in mint and 2v2 in a saturated
-- blue. A plate painted on the deck at each short end of the table, like a court marking (the mode big between each
-- side's figures, one a side for 1v1, two for 2v2), and a sign floating over the table with the mode, a figure per
-- seat and the count ("1/2") over what it's doing ("OPEN", "PLAYING"). While a table can be joined both glow, breathing
-- slowly, and a cream sheen sweeps across them now and then; while its game is on they sit calm and dim. Everything
-- moves on engine tweens, and each table's look changes only when its display-only attributes do (Mode, Status,
-- Joined, Seats, PlayerIds, kept by TableService). The sign hides close up, where the plates, the Join prompt and the
-- Turn card speak for the table; for this table's own players while their game is on; and in the top-down view.
-- Look in Theme.TableSigns.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Ui = require(script.Parent.Ui)

local TableSigns = {}

local look = Theme.TableSigns

type Mode = typeof(look.Modes["1v1"])

-- One thing that glows: its gui (for Brightness), the parts in the mode colour, and its sheen's gradient
type Glow = {
	gui: LayerCollector, -- a SurfaceGui or a BillboardGui: both have Brightness
	colored: { GuiObject },
	strokes: { UIStroke },
	sheen: UIGradient?, -- the sign only: the floor plates are matte
}

type Sign = {
	model: Model,
	index: number,
	anchor: Part,
	plates: { Part },
	glows: { Glow },
	billboard: BillboardGui,
	fade: CanvasGroup, -- the whole sign, faded in as you walk away from its table
	box: Frame,
	block: Frame, -- the mode block
	right: Frame, -- the figures, count and state beside it
	compact: boolean?, -- drawn small: the mode block and the count only
	width: number, -- studs, full size
	pips: Frame,
	count: TextLabel,
	word: TextLabel,
	tweens: { Tween },
	connections: { RBXScriptConnection },
	joinable: boolean?,
	generation: number, -- bumped on every change, so a sweep waiting to start from an older one never does
	mine: boolean,
}

local signs: { [Model]: Sign } = {}
local folder: Folder? = nil
local playerGui: Instance? = nil
local hidden = false
local started = false

local function modeOf(model: Model): Mode
	local mode = tostring(model:GetAttribute("Mode") or "1v1")
	return look.Modes[mode] or look.Modes["1v1"]
end

local function text(value: string, parent: Instance, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = Theme.Font
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = value
	label.Parent = parent
	return label
end

-- A cream band, leaning, that sweeps across `parent` (which clips it) on an endless engine tween
local function sheen(parent: GuiObject): UIGradient
	local band = Instance.new("Frame")
	band.Name = "Sheen"
	band.Size = UDim2.fromScale(1, 1)
	band.BackgroundColor3 = look.Sheen
	band.BorderSizePixel = 0
	band.ZIndex = 10
	band.Parent = parent
	local w = look.SheenWidth
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = look.SheenRotation
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5 - w, 1),
		NumberSequenceKeypoint.new(0.5, look.SheenPeak),
		NumberSequenceKeypoint.new(0.5 + w, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Offset = Vector2.new(-1, 0)
	gradient.Parent = band
	return gradient
end

-- The deck's height under a spot, or the lodge's floor if nothing's found
local function floorAt(position: Vector3, model: Model): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { model }
	local tables = workspace:FindFirstChild("Tables")
	if tables then
		table.insert(exclude, tables)
	end
	if folder then
		table.insert(exclude, folder)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(position, Vector3.new(0, -look.Floor.CastDown, 0), params)
	return if hit then hit.Position.Y else Config.Lodge.FloorTop
end

-- One floor plate at a short end of the table, its text reading from outside the table looking in. `out` is +1 or -1
-- along x.
local function plate(sign: Sign, felt: BasePart, out: number, mode: Mode)
	local floor = look.Floor
	local reach = Config.Table.Length / 2 + Config.Stance.TableEdge + floor.Gap + floor.Depth / 2
	local centre = felt.Position + Vector3.new(out * reach, 0, 0)
	local y = floorAt(centre + Vector3.new(0, 2, 0), sign.model) + floor.Lift
	local part = Instance.new("Part")
	part.Name = `{sign.model.Name}Plate`
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	-- A top face's gui runs across the part's z and up along its x (measured in Studio, 2026-12-25), so the plate is
	-- Depth along x and Width along z, turned half round at one end so both read from outside the table looking in
	part.Size = Vector3.new(floor.Depth, 0.02, floor.Width)
	part.CFrame = CFrame.new(centre.X, y, centre.Z)
		* CFrame.Angles(0, if out > 0 then floor.TurnOut else floor.TurnIn, 0)
	part.Parent = folder

	local gui = Instance.new("SurfaceGui")
	gui.Name = "TablePlate"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = floor.PixelsPerStud
	-- Lit by the scene like paint on the deck (U31): an unlit gui glowed like a screen and outshone the felt
	gui.LightInfluence = floor.LightInfluence
	gui.Brightness = floor.Brightness
	gui.Adornee = part
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	-- Matte, like paint on the deck: one mode-coloured border round a dark plate, never glowing or sweeping
	local px = floor.PixelsPerStud
	-- The mode colour at a painted value, a step darker than the sign's
	local hue, saturation, value = mode.Color:ToHSV()
	local paint = Color3.fromHSV(hue, saturation, value * floor.PaintValue)
	local frame = Instance.new("Frame")
	frame.Name = "Frame"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = paint
	frame.BorderSizePixel = 0
	frame.Parent = gui
	local inner = Instance.new("Frame")
	inner.Name = "Plate"
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.new(1, -2 * floor.Edge * px, 1, -2 * floor.Edge * px)
	inner.BackgroundColor3 = look.Dark
	inner.BackgroundTransparency = floor.PlateTransparency
	inner.BorderSizePixel = 0
	inner.Parent = frame

	-- The mode big in the middle, each side's players as figures toward the plate's ends: one a side for 1v1, two for
	-- 2v2, kept clear of the mode
	local modeText = text(tostring(sign.model:GetAttribute("Mode") or "1v1"), inner, paint)
	modeText.Name = "Mode"
	modeText.AnchorPoint = Vector2.new(0.5, 0.5)
	modeText.Position = UDim2.fromScale(0.5, 0.5)
	modeText.Size = UDim2.fromScale(floor.ModeShare, floor.ModeText)
	local colored: { GuiObject } = { frame, modeText }
	local two = tostring(sign.model:GetAttribute("Mode")) == "2v2"
	local perSide = if two then 2 else 1
	for _, side in { 0, 1 } do
		local group = Instance.new("Frame")
		group.Name = "Side"
		group.AnchorPoint = Vector2.new(side, 0.5)
		group.Position = UDim2.fromScale(if side == 0 then floor.SideInset else 1 - floor.SideInset, 0.5)
		group.Size =
			UDim2.fromScale((1 - floor.ModeShare) / 2 - floor.SideInset, if two then floor.FigureTwo else floor.Figure)
		group.BackgroundTransparency = 1
		group.Parent = inner
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.HorizontalAlignment = if side == 0 then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Right
		list.VerticalAlignment = Enum.VerticalAlignment.Center
		list.Padding = UDim.new(floor.FigureGap, 0)
		list.Parent = group
		for _ = 1, perSide do
			local figure = Instance.new("Frame")
			figure.Name = "Figure"
			figure.SizeConstraint = Enum.SizeConstraint.RelativeYY
			figure.Size = UDim2.fromScale(1, 1)
			figure.BackgroundTransparency = 1
			figure.Parent = group
			for _, shape in Ui.silhouette(figure, paint) do
				table.insert(colored, shape)
			end
		end
	end

	table.insert(sign.plates, part)
	table.insert(sign.glows, { gui = gui :: LayerCollector, colored = colored, strokes = {}, sheen = nil })
end

-- The sign over the table: the mode block at the left, then a square per seat and the count over the state word
local function billboard(sign: Sign, felt: BasePart, mode: Mode)
	local s = look.Sign
	local anchor = Instance.new("Part")
	anchor.Name = `{sign.model.Name}Sign`
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.1, 0.1, 0.1)
	anchor.Position = felt.Position + Vector3.new(0, felt.Size.Y / 2 + s.Height, 0)
	anchor.Parent = folder
	sign.anchor = anchor
	sign.width = mode.SignWidth

	local gui = Instance.new("BillboardGui")
	gui.Name = "TableSign"
	gui.Size = UDim2.fromScale(mode.SignWidth, s.HeightStuds)
	gui.LightInfluence = 0
	gui.Brightness = look.BrightLow
	gui.MaxDistance = s.MaxDistance
	gui.Adornee = anchor
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.Parent = playerGui
	sign.billboard = gui

	-- One group, so the sign fades in as one piece as you walk away from its table
	local fade = Instance.new("CanvasGroup")
	fade.Name = "Fade"
	fade.Size = UDim2.fromScale(1, 1)
	fade.BackgroundTransparency = 1
	fade.Parent = gui
	sign.fade = fade

	local box = Instance.new("Frame")
	box.Name = "Box"
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.new(1, -2 * s.Edge, 1, -2 * s.Edge)
	box.BackgroundColor3 = look.Dark
	box.BorderSizePixel = 0
	box.ClipsDescendants = true
	box.Parent = fade
	sign.box = box
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = s.Edge
	stroke.Color = mode.Color
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = box

	local block = Instance.new("Frame")
	block.Name = "Mode"
	block.BackgroundColor3 = mode.Color
	block.BorderSizePixel = 0
	block.Parent = box
	sign.block = block
	local modeText = text(tostring(sign.model:GetAttribute("Mode") or "1v1"), block, look.Ink)
	modeText.AnchorPoint = Vector2.new(0.5, 0.5)
	modeText.Position = UDim2.fromScale(0.5, 0.5)
	modeText.Size = UDim2.fromScale(0.86, s.ModeText)

	-- The right part: a figure per seat and the count on top, the state word under them
	local right = Instance.new("Frame")
	right.Name = "State"
	right.BackgroundTransparency = 1
	right.Parent = box
	sign.right = right
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, s.PaddingPixels)
	pad.PaddingRight = pad.PaddingLeft
	pad.Parent = right
	local pips = Instance.new("Frame")
	pips.Name = "Seats"
	pips.AnchorPoint = Vector2.new(0, 0.5)
	pips.Position = UDim2.fromScale(0, s.TopRow)
	pips.Size = UDim2.new(s.PipsWidth, -s.CountGap, s.Pip, 0)
	pips.BackgroundTransparency = 1
	pips.Parent = right
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(s.PipGap, 0)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = pips
	sign.pips = pips
	local count = text("", right, look.Cream)
	count.Name = "Count"
	count.TextXAlignment = Enum.TextXAlignment.Right
	sign.count = count
	local word = text("", right, look.Grey)
	word.Name = "Word"
	word.AnchorPoint = Vector2.new(0, 1)
	word.Position = UDim2.fromScale(0, s.WordFoot)
	word.Size = UDim2.fromScale(1, s.WordText)
	word.TextXAlignment = Enum.TextXAlignment.Left
	sign.word = word

	table.insert(
		sign.glows,
		{ gui = gui :: LayerCollector, colored = { block }, strokes = { stroke }, sheen = sheen(box) }
	)
end

-- Full: the mode block, a figure per seat, the count and the state word. Compact, for a sign drawn small far off:
-- only the mode block and a big count, on a narrower sign, since the figures and the word would be specks
local function setCompact(sign: Sign, compact: boolean)
	if sign.compact == compact then
		return
	end
	sign.compact = compact
	local s = look.Sign
	local width = if compact then s.CompactWidth else sign.width
	sign.billboard.Size = UDim2.fromScale(width, s.HeightStuds)
	local share = s.ModeStuds / width
	sign.block.Size = UDim2.fromScale(share, 1)
	sign.right.Position = UDim2.fromScale(share, 0)
	sign.right.Size = UDim2.fromScale(1 - share, 1)
	sign.pips.Visible = not compact
	sign.word.Visible = not compact
	if compact then
		sign.count.AnchorPoint = Vector2.new(0.5, 0.5)
		sign.count.Position = UDim2.fromScale(0.5, 0.5)
		sign.count.Size = UDim2.fromScale(1, s.CompactCountText)
		sign.count.TextXAlignment = Enum.TextXAlignment.Center
	else
		sign.count.AnchorPoint = Vector2.new(1, 0.5)
		sign.count.Position = UDim2.fromScale(1, s.TopRow)
		sign.count.Size = UDim2.fromScale(1 - s.PipsWidth, s.CountText)
		sign.count.TextXAlignment = Enum.TextXAlignment.Right
	end
end

local function stopTweens(sign: Sign)
	for _, tween in sign.tweens do
		tween:Cancel()
	end
	table.clear(sign.tweens)
end

local function play(sign: Sign, item: Instance, info: TweenInfo, goal: { [string]: any })
	local tween = TweenService:Create(item, info, goal)
	table.insert(sign.tweens, tween)
	tween:Play()
end

-- Joinable: glowing, breathing, with the sheen; otherwise calm and dim
local function setJoinable(sign: Sign, joinable: boolean)
	if sign.joinable == joinable then
		return
	end
	sign.joinable = joinable
	sign.generation += 1
	local generation = sign.generation
	stopTweens(sign)
	local pulse = TweenInfo.new(look.PulseSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	local sweep =
		TweenInfo.new(look.SheenSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, look.SheenPause)
	for _, glow in sign.glows do
		for _, item in glow.colored do
			item.BackgroundTransparency = if item:IsA("TextLabel") then 1 elseif joinable then 0 else look.CalmDim
			if item:IsA("TextLabel") then
				item.TextTransparency = if joinable then 0 else look.CalmDim
			end
		end
		for _, stroke in glow.strokes do
			stroke.Transparency = if joinable then 0 else look.CalmDim
		end
		-- Only the sign glows and shines; the floor plates stay matte
		local gradient = glow.sheen
		if not gradient then
			continue
		end
		gradient.Offset = Vector2.new(-1, 0)
		if joinable then
			(glow.gui :: any).Brightness = look.BrightLow
			play(sign, glow.gui, pulse, { Brightness = look.BrightOpen })
			-- Neighbouring tables start their sweeps a little apart
			task.delay(sign.index * look.SheenStagger, function()
				if sign.generation == generation and gradient.Parent then
					play(sign, gradient, sweep, { Offset = Vector2.new(1, 0) })
				end
			end)
		else
			(glow.gui :: any).Brightness = look.BrightCalm
		end
	end
end

local function isMine(model: Model): boolean
	local ids = tostring(model:GetAttribute("PlayerIds") or "")
	local me = tostring(Players.LocalPlayer.UserId)
	for id in string.gmatch(ids, "[^,]+") do
		if id == me then
			return true
		end
	end
	return false
end

-- Repaints a table's sign from its display-only attributes
local function refresh(sign: Sign)
	local model = sign.model
	local mode = modeOf(model)
	local status = tostring(model:GetAttribute("Status") or "open")
	local joined = tonumber(model:GetAttribute("Joined")) or 0
	local seats = tonumber(model:GetAttribute("Seats")) or (if model:GetAttribute("Mode") == "2v2" then 4 else 2)
	sign.count.Text = `{joined}/{seats}`
	local words = look.Words
	sign.word.Text = if status == "open" and joined > 0
		then string.format(words.waiting, math.max(seats - joined, 0))
		else (words :: any)[status] or words.open
	-- A figure per seat
	local squares = sign.pips:GetChildren()
	local have = 0
	for _, child in squares do
		if child:IsA("Frame") then
			have += 1
		end
	end
	for i = have + 1, seats do
		local pip = Instance.new("Frame")
		pip.Name = "Seat"
		pip.LayoutOrder = i
		pip.SizeConstraint = Enum.SizeConstraint.RelativeYY
		pip.Size = UDim2.fromScale(1, 1)
		pip.BackgroundTransparency = 1
		pip.Parent = sign.pips
		for _, shape in Ui.silhouette(pip, mode.Color) do
			local edge = Instance.new("UIStroke")
			edge.Color = look.Cream
			edge.Thickness = look.Sign.PipEdge
			edge.Transparency = look.Sign.PipEdgeTransparency
			edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			edge.Parent = shape
		end
	end
	-- A figure per seat: solid in the mode colour once taken, a faint fill with a cream edge while free
	for _, child in sign.pips:GetChildren() do
		if child:IsA("Frame") then
			child.Visible = child.LayoutOrder <= seats
			local taken = child.LayoutOrder <= joined
			for _, shape in child:GetChildren() do
				if shape:IsA("Frame") then
					shape.BackgroundColor3 = mode.Color
					shape.BackgroundTransparency = if taken then 0 else look.Sign.PipEmpty
					local edge = shape:FindFirstChildOfClass("UIStroke")
					if edge then
						edge.Enabled = not taken
					end
				end
			end
		end
	end
	sign.mine = isMine(model) and status ~= "open"
	setJoinable(sign, status == "open" or status == "seat")
end

-- Shows each sign unless the camera is too close or too far, its own players' game is on, or the top-down view is
-- open; and, nearest first, only where it fits on screen whole and clear of a nearer sign. A sign drawn small turns
-- compact. Runs a few times a second, for 12 signs.
local function check()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local s = look.Sign
	local at = camera.CFrame.Position
	local viewport = camera.ViewportSize
	local scale = viewport.Y / Theme.Kit.DesignHeight -- pixels at 1080p
	local perStud = viewport.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2)) -- pixels per stud at 1 stud away
	local margin = s.EdgeMargin * scale
	type Candidate = { sign: Sign, away: number, depth: number, centre: Vector2 }
	local candidates: { Candidate } = {}
	for _, sign in signs do
		-- No plate shows in the top-down view: they'd sit at its edges under the HUD
		for _, glow in sign.glows do
			if glow.gui:IsA("SurfaceGui") and glow.gui.Enabled == hidden then
				glow.gui.Enabled = not hidden
			end
		end
		local position = sign.anchor.Position
		local away = (Vector3.new(at.X, 0, at.Z) - Vector3.new(position.X, 0, position.Z)).Magnitude
		local point, onScreen = camera:WorldToViewportPoint(position)
		if not hidden and not sign.mine and away > s.HideNear and away < s.HideFar and onScreen and point.Z > 0 then
			table.insert(
				candidates,
				{ sign = sign, away = away, depth = point.Z, centre = Vector2.new(point.X, point.Y) }
			)
		elseif sign.billboard.Enabled then
			sign.billboard.Enabled = false
		end
	end
	table.sort(candidates, function(a: Candidate, b: Candidate): boolean
		return a.away < b.away
	end)
	local taken: { Rect } = {}
	for _, candidate in candidates do
		local sign = candidate.sign
		local pixels = perStud / candidate.depth
		local compact = s.CompactReference * pixels / scale < s.CompactBelow
		setCompact(sign, compact)
		local width = (if compact then s.CompactWidth else sign.width) * pixels
		local height = s.HeightStuds * pixels
		local min = candidate.centre - Vector2.new(width, height) / 2
		local max = candidate.centre + Vector2.new(width, height) / 2
		local fits = min.X >= margin
			and min.Y >= margin
			and max.X <= viewport.X - margin
			and max.Y <= viewport.Y - margin
		if fits then
			for _, other in taken do
				if min.X < other.Max.X and max.X > other.Min.X and min.Y < other.Max.Y and max.Y > other.Min.Y then
					fits = false
					break
				end
			end
		end
		if fits then
			table.insert(taken, Rect.new(min, max))
			-- Fading in over the last few studs as you walk away from its table
			local shown = math.clamp((candidate.away - s.HideNear) / (s.FadeNear - s.HideNear), 0, 1)
			local transparency = 1 - shown
			if math.abs(sign.fade.GroupTransparency - transparency) > 0.01 then
				sign.fade.GroupTransparency = transparency
			end
		end
		if sign.billboard.Enabled ~= fits then
			sign.billboard.Enabled = fits
		end
	end
end

local function remove(model: Model)
	local sign = signs[model]
	if not sign then
		return
	end
	signs[model] = nil
	stopTweens(sign)
	for _, connection in sign.connections do
		connection:Disconnect()
	end
	for _, glow in sign.glows do
		glow.gui:Destroy()
	end
	for _, part in sign.plates do
		part:Destroy()
	end
	sign.anchor:Destroy()
end

local function add(model: Instance)
	if not model:IsA("Model") or signs[model] then
		return
	end
	local felt = model:WaitForChild("Felt", 30)
	if not (felt and felt:IsA("BasePart")) or signs[model] or not model.Parent then
		return
	end
	local number = tonumber(string.match(model.Name, "%d+")) or 0
	local mode = modeOf(model)
	local sign: Sign = {
		model = model,
		index = number,
		anchor = nil :: any,
		plates = {},
		glows = {},
		billboard = nil :: any,
		fade = nil :: any,
		box = nil :: any,
		block = nil :: any,
		right = nil :: any,
		compact = nil,
		width = 0,
		pips = nil :: any,
		count = nil :: any,
		word = nil :: any,
		tweens = {},
		connections = {},
		joinable = nil,
		generation = 0,
		mine = false,
	}
	plate(sign, felt, -1, mode)
	plate(sign, felt, 1, mode)
	billboard(sign, felt, mode)
	setCompact(sign, false)
	signs[model] = sign
	for _, name in { "Status", "Joined", "Seats", "PlayerIds" } do
		table.insert(
			sign.connections,
			model:GetAttributeChangedSignal(name):Connect(function()
				refresh(sign)
				check()
			end)
		)
	end
	refresh(sign)
	check()
end

-- Hides every sign while this player is in the top-down view
function TableSigns.setHidden(inView: boolean)
	hidden = inView
	if started then
		check()
	end
end

function TableSigns.start()
	if started then
		return
	end
	started = true
	playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local made = Instance.new("Folder")
	made.Name = "TableSigns"
	made.Parent = workspace
	folder = made
	task.spawn(function()
		local tables = workspace:WaitForChild("Tables")
		tables.ChildAdded:Connect(function(child: Instance)
			task.spawn(add, child)
		end)
		tables.ChildRemoved:Connect(function(child: Instance)
			if child:IsA("Model") then
				remove(child)
			end
		end)
		for _, child in tables:GetChildren() do
			task.spawn(add, child)
		end
		while true do
			task.wait(look.Sign.CheckSeconds)
			check()
		end
	end)
end

return TableSigns
