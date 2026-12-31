--!strict
-- The aim indicator, like 8 Ball Duels: a line from the cue ball to a circle where it first touches something, a dot at
-- the circle's center, a white line where the cue ball goes after a hit and a yellow line where the hit ball goes. Also
-- the faint ring round the cue ball while it follows the mouse with ball in hand, the gold ring round the pocket
-- called for the 8, and with Blast Ball on, a ring round the ball the cue ball will hit, as far as the blast reaches. Only this screen sees them. They're drawn on the screen over the fixed top-down view: 3D line
-- adornments came out broken up and hidden behind balls, and a hollow cylinder shows nothing from straight above.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Geometry = require(ReplicatedStorage.Shared.Physics.Geometry)
local PhysicsTestAccess = require(ReplicatedStorage.Shared.PhysicsTestAccess)
local Preview = require(ReplicatedStorage.Shared.Physics.Preview)
local Simulate = require(ReplicatedStorage.Shared.Physics.Simulate)
local TableSpace = require(ReplicatedStorage.Shared.TableSpace)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Ui = require(script.Parent.Ui)

local CIRCLE = UDim.new(0.5, 0)
-- The lines, circle and dot draw above the rings (the called pocket, Blast Ball's reach, an item's target), so
-- the aim line is never covered. (The oil patch and the frozen balls are on the table itself, under every screen.)
local ABOVE = 2

local AimIndicator = {}

export type Indicator = {
	hide: () -> (),
	-- See-through while aiming or about to cancel, solid while the aim is locked
	fade: (faint: boolean) -> (),
	-- Draws the indicator for an aim from the cue ball at (x, y), over the balls this screen shows, with the items on
	-- the table: frozen balls and lids stop it, and Blast Ball shows its reach. Returns the pocket the 8's yellow line
	-- points at when the aim is on the 8.
	draw: (cueX: number, cueY: number, aim: number, balls: { Preview.Ball }, effects: Simulate.Effects?) -> number?,
	showPocketRing: (pocket: number) -> (),
	showPlaceRing: (cueX: number, cueY: number) -> (),
	-- While an item waits for its target: a ring of `across` ball radii round (x, y), in the item's color, showing
	-- what a click would pick
	showPickRing: (x: number, y: number, across: number, color: Color3) -> (),
	destroy: () -> (),
}

-- Every indicator's screen, and whether the shot camera is holding them all back (TopDownView): the next turn's aim
-- line only comes in once the view is back above
local screens: { [ScreenGui]: boolean } = {}
local paused = false
-- On your own turn, whether a ball is a legal first ball for you (Hud sets it from EightBall.legalFirstBall); nil
-- otherwise, so a watcher's screen and the physics test mode never warn
local firstBallRule: ((id: number) -> boolean)? = nil

function AimIndicator.setPaused(on: boolean)
	paused = on
	for gui in screens do
		gui.Enabled = not on
	end
end

-- While it's your turn: the rule the aim line warns with when the cue ball would first hit a ball that isn't legal.
-- Only the first contact the indicator already predicts counts; a first contact with a rail, a lid or nothing leaves
-- the line as it is. Nil turns the warning off.
function AimIndicator.setFirstBallRule(rule: ((id: number) -> boolean)?)
	firstBallRule = rule
end

-- Builds the indicator's screen, hidden. `ballParts` are the table's balls by id.
function AimIndicator.new(playerGui: Instance, felt: BasePart, ballParts: { [number]: BasePart }): Indicator
	local radius = Config.Table.BallRadius
	local indicatorGui = Instance.new("ScreenGui")
	indicatorGui.Name = "AimIndicator"
	indicatorGui.ResetOnSpawn = false
	indicatorGui.IgnoreGuiInset = true -- so the camera's viewport points place it directly
	-- Every part gets a thin dark edge, so the lines read over white and yellow balls. The edges stay solid while the
	-- cream fades (fade), so the line keeps its shape.
	local function outline(item: GuiObject, thickness: number): UIStroke
		local stroke = Instance.new("UIStroke")
		stroke.Color = Theme.Colors.AimOutline
		stroke.Thickness = thickness
		stroke.Parent = item
		return stroke
	end
	local function indicatorLine(color: Color3): Frame
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BackgroundColor3 = color
		line.BorderSizePixel = 0
		line.ZIndex = ABOVE
		line.Visible = false
		line.Parent = indicatorGui
		outline(line, Theme.Ui.AimOutline)
		return line
	end
	-- The line to the circle, the cue ball's line after the hit, and the hit ball's yellow line
	local pathLine = indicatorLine(Theme.Colors.AimLine)
	local cueLine = indicatorLine(Theme.Colors.AimLine)
	local targetLine = indicatorLine(Theme.Colors.TargetLine)
	-- The circle's dark edge: a thicker dark ring just inside the white one and drawn under it, so a dark line shows
	-- on both sides of the white
	local ghostEdge = Instance.new("Frame")
	ghostEdge.AnchorPoint = Vector2.new(0.5, 0.5)
	ghostEdge.BackgroundTransparency = 1
	ghostEdge.Visible = false
	ghostEdge.ZIndex = ABOVE
	ghostEdge.Parent = indicatorGui
	Ui.roundCorners(ghostEdge, CIRCLE)
	outline(ghostEdge, Theme.Ui.AimLineThickness + 2 * Theme.Ui.AimOutline)
	-- A ball-sized ring where the cue ball will be when it first touches something
	local ghost = Instance.new("Frame")
	ghost.AnchorPoint = Vector2.new(0.5, 0.5)
	ghost.BackgroundTransparency = 1
	ghost.Visible = false
	ghost.ZIndex = ABOVE
	ghost.Parent = indicatorGui
	Ui.roundCorners(ghost, CIRCLE)
	local ghostOutline = Instance.new("UIStroke")
	ghostOutline.Color = Theme.Colors.AimLine
	ghostOutline.Thickness = Theme.Ui.AimLineThickness
	ghostOutline.Parent = ghost
	-- A small dot at the circle's center, where the line ends and the cue ball's line starts
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Size = UDim2.fromOffset(Theme.Ui.AimDotSize, Theme.Ui.AimDotSize)
	dot.BackgroundColor3 = Theme.Colors.AimLine
	dot.BorderSizePixel = 0
	dot.Visible = false
	dot.ZIndex = ABOVE
	dot.Parent = indicatorGui
	Ui.roundCorners(dot, CIRCLE)
	outline(dot, Theme.Ui.AimOutline)
	-- A faint ring around the cue ball while it follows the mouse with ball in hand
	local placeRing = Instance.new("Frame")
	placeRing.AnchorPoint = Vector2.new(0.5, 0.5)
	placeRing.BackgroundTransparency = 1
	placeRing.Visible = false
	placeRing.Parent = indicatorGui
	Ui.roundCorners(placeRing, CIRCLE)
	local placeRingStroke = Instance.new("UIStroke")
	placeRingStroke.Color = Theme.Colors.AimLine
	placeRingStroke.Thickness = Theme.Ui.AimLineThickness
	placeRingStroke.Transparency = Theme.Ui.PlaceRingTransparency
	placeRingStroke.Parent = placeRing
	-- Four ticks on a ring, so each ring's job shows without its color: pointing out round a cue ball being placed (it
	-- moves), pointing in on an item's target (it's aimed at)
	local function ticks(ring: Frame, inward: boolean): { Frame }
		local list = {}
		for i = 0, 3 do
			local angle = i * math.pi / 2
			local x, y = math.round(math.cos(angle)), math.round(math.sin(angle))
			local tick = Instance.new("Frame")
			-- Starting on the ring's line and running out from it, or in
			local side = if inward then 1 else -1
			tick.AnchorPoint = Vector2.new(0.5 + side * x / 2, 0.5 + side * y / 2)
			tick.Position = UDim2.fromScale(0.5 + x / 2, 0.5 + y / 2)
			local long, wide = Theme.Ui.RingTick, Theme.Ui.RingTickWidth
			tick.Size = if x ~= 0 then UDim2.fromOffset(long, wide) else UDim2.fromOffset(wide, long)
			tick.BorderSizePixel = 0
			tick.Parent = ring
			table.insert(list, tick)
		end
		return list
	end
	for _, tick in ticks(placeRing, false) do
		tick.BackgroundColor3 = Theme.Colors.AimLine
	end
	-- A gold ring round the pocket called for the 8
	local pocketRing = Instance.new("Frame")
	pocketRing.AnchorPoint = Vector2.new(0.5, 0.5)
	pocketRing.BackgroundTransparency = 1
	pocketRing.Visible = false
	pocketRing.Parent = indicatorGui
	Ui.roundCorners(pocketRing, CIRCLE)
	local pocketRingStroke = Instance.new("UIStroke")
	pocketRingStroke.Color = Theme.Colors.CalledPocket
	pocketRingStroke.Thickness = Theme.Ui.PocketRingThickness
	pocketRingStroke.Parent = pocketRing
	-- With Blast Ball on, the blast's reach round the ball the cue ball will hit
	local blastRing = Instance.new("Frame")
	blastRing.AnchorPoint = Vector2.new(0.5, 0.5)
	blastRing.BackgroundTransparency = 1
	blastRing.Visible = false
	blastRing.Parent = indicatorGui
	Ui.roundCorners(blastRing, CIRCLE)
	local blastRingStroke = Instance.new("UIStroke")
	blastRingStroke.Color = Theme.Colors.BlastRing
	blastRingStroke.Thickness = Theme.Ui.BlastRingThickness
	blastRingStroke.Parent = blastRing
	-- What a click would pick while an item waits for its target
	local pickRing = Instance.new("Frame")
	pickRing.AnchorPoint = Vector2.new(0.5, 0.5)
	pickRing.BackgroundTransparency = 1
	pickRing.Visible = false
	pickRing.Parent = indicatorGui
	Ui.roundCorners(pickRing, CIRCLE)
	local pickRingStroke = Instance.new("UIStroke")
	pickRingStroke.Thickness = Theme.Ui.PickRingThickness
	pickRingStroke.Parent = pickRing
	local pickTicks = ticks(pickRing, true)
	-- "Wrong ball" in words beside the circle, so the warning doesn't rest on color alone
	local wrongTag = Instance.new("TextLabel")
	wrongTag.AnchorPoint = Vector2.new(0.5, 0.5)
	wrongTag.AutomaticSize = Enum.AutomaticSize.X
	wrongTag.Size = UDim2.fromOffset(0, Theme.Ui.WrongTagHeight)
	wrongTag.BackgroundColor3 = Theme.Kit.Colors.Dark
	wrongTag.BorderSizePixel = 0
	wrongTag.FontFace = Theme.Font
	wrongTag.TextSize = Theme.Ui.WrongTagTextSize
	wrongTag.TextColor3 = Theme.Colors.AimWrong
	wrongTag.Text = "Wrong ball"
	wrongTag.Visible = false
	wrongTag.ZIndex = ABOVE
	wrongTag.Parent = indicatorGui
	local tagPadding = Instance.new("UIPadding")
	tagPadding.PaddingLeft = UDim.new(0, Theme.Ui.WrongTagPadding)
	tagPadding.PaddingRight = UDim.new(0, Theme.Ui.WrongTagPadding)
	tagPadding.Parent = wrongTag
	indicatorGui.Enabled = not paused
	screens[indicatorGui] = true
	indicatorGui.Parent = playerGui

	-- Where a table-space point at ball-center height is on the screen
	local function toScreen(x: number, y: number): Vector2
		local point = workspace.CurrentCamera:WorldToViewportPoint(TableSpace.toWorld(felt, x, y, radius).Position)
		return Vector2.new(point.X, point.Y)
	end

	-- How far the line has eased toward the warning red, 0 to 1, and when it was last drawn
	local wrong, lastDraw = 0, 0

	local function hide()
		wrongTag.Visible = false
		wrong = 0
		placeRing.Visible = false
		pocketRing.Visible = false
		blastRing.Visible = false
		pickRing.Visible = false
		pathLine.Visible, cueLine.Visible, targetLine.Visible = false, false, false
		ghost.Visible, ghostEdge.Visible, dot.Visible = false, false, false
	end

	local function fade(faint: boolean)
		local transparency = if faint then Theme.Ui.AimFaintTransparency else 0
		for _, part in { pathLine, cueLine, targetLine, dot } do
			part.BackgroundTransparency = transparency
		end
		ghostOutline.Transparency = transparency
		-- The ink edges stay solid in both states, so the line keeps its shape and only its cream fill fades
	end

	local function showLine(line: Frame, fromX: number, fromY: number, toX: number, toY: number, thickness: number?)
		local from, to = toScreen(fromX, fromY), toScreen(toX, toY)
		local middle, along = (from + to) / 2, to - from
		line.Position = UDim2.fromOffset(middle.X, middle.Y)
		line.Size = UDim2.fromOffset(along.Magnitude, thickness or Theme.Ui.AimLineThickness)
		line.Rotation = math.deg(math.atan2(along.Y, along.X))
		line.Visible = true
	end

	local function draw(
		cueX: number,
		cueY: number,
		aim: number,
		balls: { Preview.Ball },
		effects: Simulate.Effects?
	): number?
		-- The hit uses the table and physics the shot will use, sliders and all
		local params = PhysicsTestAccess.params()
		local layout = Geometry.cached(params.Table)
		local contact =
			Preview.firstContact(balls, math.cos(aim), math.sin(aim), params.Table, layout, params.Physics, effects)
		-- On your turn, a first ball that isn't legal turns the line, circle and dot red, easing so it doesn't flicker
		-- as the aim sweeps across balls. Guidance only: the shot still goes, and the server still decides the foul.
		local warn = firstBallRule ~= nil and contact.ball ~= nil and not firstBallRule(contact.ball)
		local now = os.clock()
		local step = (now - lastDraw) / Theme.Ui.AimWrongSeconds
		lastDraw = now
		local target = if warn then 1 else 0
		wrong = if step > 1 then target else wrong + math.clamp(target - wrong, -step, step)
		local color = Theme.Colors.AimLine:Lerp(Theme.Colors.AimWrong, wrong)
		pathLine.BackgroundColor3, dot.BackgroundColor3, ghostOutline.Color = color, color, color
		wrongTag.Visible = false
		if Config.Aim.ShowAimLine then
			-- The line runs to the circle's center, which the dot marks
			local thickness = if warn then Theme.Ui.AimWrongThickness else Theme.Ui.AimLineThickness
			showLine(pathLine, cueX, cueY, contact.x, contact.y, thickness)
			local middle = toScreen(contact.x, contact.y)
			local diameter = 2 * (toScreen(contact.x + radius, contact.y) - middle).Magnitude
			ghost.Position = UDim2.fromOffset(middle.X, middle.Y)
			ghost.Size = UDim2.fromOffset(diameter, diameter)
			ghost.Visible = true
			local edgeDiameter = diameter - 2 * Theme.Ui.AimOutline
			ghostEdge.Position = ghost.Position
			ghostEdge.Size = UDim2.fromOffset(edgeDiameter, edgeDiameter)
			ghostEdge.Visible = true
			dot.Position = ghost.Position
			dot.Visible = true
			if warn then
				-- Beside the circle, square to the aim line on the side toward the screen's top, so it's never over the
				-- cue ball, the cue or the line, which all run along the aim
				local along = middle - toScreen(cueX, cueY)
				local across = if along.Magnitude > 0 then Vector2.new(along.Y, -along.X).Unit else Vector2.new(0, -1)
				if across.Y > 0 then
					across = -across
				end
				wrongTag.Visible = true
				local size = wrongTag.AbsoluteSize
				-- Far enough out that the tag's nearest edge, whichever way it's tilted, clears the circle by the gap
				local reach = diameter / 2
					+ Theme.Ui.WrongTagGap
					+ math.abs(across.X) * size.X / 2
					+ math.abs(across.Y) * size.Y / 2
				local at = middle + across * reach
				wrongTag.Position = UDim2.fromOffset(at.X, at.Y)
			end
		end
		local hit = contact.hit
		if not (contact.ball and hit) then
			return nil
		end
		local hitX, hitY = TableSpace.toTable(felt, ballParts[contact.ball].Position)
		if effects and effects.blast then
			local middle = toScreen(hitX, hitY)
			local diameter = 2 * (toScreen(hitX + Config.Items.BlastReach * radius, hitY) - middle).Magnitude
			blastRing.Position = UDim2.fromOffset(middle.X, middle.Y)
			blastRing.Size = UDim2.fromOffset(diameter, diameter)
			blastRing.Visible = true
		end
		local aimed = if contact.ball == 8
			then Preview.aimedPocket(layout, hitX, hitY, contact.pushX :: number, contact.pushY :: number)
			else nil
		-- Each line is its longest times the share of the speed its ball gets, but never shorter than the minimum
		local function length(share: number, longest: number): number
			return math.max(Config.Aim.LineMinLength, share * longest) * radius
		end
		if Config.Aim.ShowCueLine then
			local afterLength = length(hit.cueShare, Config.Aim.CueLineLength)
			showLine(
				cueLine,
				contact.x,
				contact.y,
				contact.x + hit.cueX * afterLength,
				contact.y + hit.cueY * afterLength
			)
		end
		if Config.Aim.ShowTargetLine then
			local ballLength = length(hit.ballShare, Config.Aim.TargetLineLength)
			showLine(
				targetLine,
				hitX,
				hitY,
				hitX + (contact.pushX :: number) * ballLength,
				hitY + (contact.pushY :: number) * ballLength
			)
		end
		return aimed
	end

	local function showPocketRing(index: number)
		local pocket = Geometry.cached(PhysicsTestAccess.params().Table).pockets[index]
		local middle = toScreen(pocket.x, pocket.y)
		local diameter = 2 * (toScreen(pocket.x + Config.Aim.PocketPickRadius * radius, pocket.y) - middle).Magnitude
		pocketRing.Position = UDim2.fromOffset(middle.X, middle.Y)
		pocketRing.Size = UDim2.fromOffset(diameter, diameter)
		pocketRing.Visible = true
	end

	local function showPlaceRing(cueX: number, cueY: number)
		local middle = toScreen(cueX, cueY)
		local diameter = 2 * (toScreen(cueX + Config.Aim.PlaceRingRadius * radius, cueY) - middle).Magnitude
		placeRing.Position = UDim2.fromOffset(middle.X, middle.Y)
		placeRing.Size = UDim2.fromOffset(diameter, diameter)
		placeRing.Visible = true
	end

	local function showPickRing(x: number, y: number, across: number, color: Color3)
		local middle = toScreen(x, y)
		local diameter = 2 * (toScreen(x + across * radius, y) - middle).Magnitude
		pickRing.Position = UDim2.fromOffset(middle.X, middle.Y)
		pickRing.Size = UDim2.fromOffset(diameter, diameter)
		if pickRingStroke.Color ~= color then
			pickRingStroke.Color = color
		end
		for _, tick in pickTicks do
			tick.BackgroundColor3 = color
		end
		pickRing.Visible = true
	end

	return {
		hide = hide,
		fade = fade,
		draw = draw,
		showPocketRing = showPocketRing,
		showPlaceRing = showPlaceRing,
		showPickRing = showPickRing,
		destroy = function()
			screens[indicatorGui] = nil
			indicatorGui:Destroy()
		end,
	}
end

return AimIndicator
