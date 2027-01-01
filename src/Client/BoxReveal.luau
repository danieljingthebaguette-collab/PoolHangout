--!strict
-- Opening a cosmetic box (docs/PROGRESSION.md: Boxes), on the shared Client/RewardReveal. The server has already
-- decided the item and saved it (CosmeticResult "open") before any of this plays; the opening only shows it.
--
-- In a ViewportFrame (Theme.Cosmetics.Opening): the camera eases in while the box (Client/BoxModel) bobs and sways,
-- then the anticipation, identical for every box and every item: a squash and shakes that grow. The lid flies open
-- past its angle and settles, a cream flash bursts, and only then does anything show the item's real rarity: the glow
-- inside the box, a halo behind it and the tier's own effect (a clean pop, a ring burst, beams and sparkles, rays and
-- a second burst with a held showcase). Nothing before the lid differs by rarity, and nothing ever shows a tier other
-- than the real one. The item (Client/CosmeticPreview) rises out, then the result card: the item turning, "NEW!" (or
-- the Coins back for a duplicate), its name, rarity, collection count, line, and Equip and Close. Skip, a click
-- anywhere, or Reduced motion go straight to the card; closing at any point keeps the item (the server gave it
-- first). Every piece is under the reveal's screen and goes when it closes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Boxes = require(ReplicatedStorage.Shared.Progress.Boxes)
local Cosmetics = require(ReplicatedStorage.Shared.Progress.Cosmetics)
local BoxModel = require(script.Parent.BoxModel)
local CosmeticIcons = require(script.Parent.CosmeticIcons)
local CosmeticPreview = require(script.Parent.CosmeticPreview)
local CosmeticStore = require(script.Parent.CosmeticStore)
local EffectLevel = require(script.Parent.EffectLevel)
local MotionMaths = require(script.Parent.MotionMaths)
local PhoneHud = require(script.Parent.PhoneHud)
local RewardReveal = require(script.Parent.RewardReveal)
local UiScale = require(script.Parent.UiScale)

local BoxReveal = {}

local opening = Theme.Cosmetics.Opening
local colors = Theme.Kit.Colors

local gui: ScreenGui? = nil

type Tier = { Hold: number, Sparkles: number, Rings: number, Beams: number, Rays: number, Bursts: number, Halo: number }

-- How many of `kind` the player owns before and after this result, of how many there are: Cosmetics.collection, the
-- count the Profile and the Next up goals use (live items only, defaults owned)
local function collection(cosmetic: Cosmetics.Cosmetic, duplicate: boolean): (number, number, number)
	local state = CosmeticStore.get()
	local owned: { [string]: boolean } = {}
	for _, id in (if state then state.owned else {}) :: { string } do
		owned[id] = true
	end
	local have, total = Cosmetics.collection(cosmetic.kind, owned)
	local counted = cosmetic.live and (cosmetic.source == "default" or owned[cosmetic.id] == true)
	-- The store holds its state until the card shows, so a new item usually isn't counted yet
	local before = if not duplicate and counted then have - 1 else have
	local after = if duplicate or not cosmetic.live then before else before + 1
	return before, after, total
end

-- A 2D piece over the view, centred at `at`, under `stage`
local function piece(stage: Frame, at: UDim2, size: number, color: Color3, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = at
	frame.Size = UDim2.fromOffset(size, size)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	frame.Parent = stage
	return frame
end

local function round(frame: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
end

local function tween(target: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
		:Play()
end

-- Shows the opening for `result` (kind "open")
function BoxReveal.show(result: CosmeticStore.Result)
	local screen = gui
	local box = Boxes.get(result.box)
	if not screen or not box then
		return
	end
	local cosmetic = if result.id then Cosmetics.get(result.id) else nil
	local duplicate = result.duplicate == true
	local buttons: { RewardReveal.Button } = {}
	if cosmetic and not duplicate then
		table.insert(buttons, {
			text = "Equip",
			main = true,
			action = function()
				CosmeticStore.equip(cosmetic.kind, cosmetic.id)
			end,
		})
	end
	table.insert(buttons, { text = "Close", action = function() end })
	local spec: RewardReveal.Card
	if cosmetic then
		local before, after, total = collection(cosmetic, duplicate)
		local label: string = Cosmetics.KIND_NAMES[cosmetic.kind] or cosmetic.kind
		spec = {
			rarity = cosmetic.rarity,
			-- The item itself, turning slowly (a drag turns it by hand); it goes with the card
			picture = function(frame: Frame)
				CosmeticPreview.view(cosmetic.id, frame, UDim2.fromScale(1, 1))
			end,
			status = if duplicate then `Already owned: {result.refund or 0} Coins back` else "NEW!",
			duplicate = duplicate,
			name = cosmetic.name,
			kind = `{string.upper(cosmetic.rarity)} · {Cosmetics.KIND_NAMES[cosmetic.kind]}`,
			line = cosmetic.line,
			footer = if duplicate then "It's in your inventory." else "Added to your inventory.",
			buttons = buttons,
			progress = {
				label = label,
				from = before,
				to = after,
				total = total,
			},
		}
	else
		-- Nothing left in this box to give: it was used up for Coins
		spec = {
			rarity = "Common",
			picture = function(frame: Frame)
				CosmeticIcons.box(box.look, frame)
			end,
			status = `{result.refund or 0} Coins back`,
			duplicate = true,
			name = box.name,
			kind = "You own everything in it",
			line = "The box was swapped for Coins.",
			footer = "",
			buttons = buttons,
		}
	end
	local reveal = RewardReveal.new(screen, spec, CosmeticStore.release)
	-- The tier only ever comes from the item the server gave; a box swapped for Coins plays the plainest
	local rarity = if cosmetic then cosmetic.rarity else "Common"
	local tier: Tier = (opening.Tiers :: any)[rarity] or opening.Tiers.Common
	local stage = reveal.stage
	-- The tier's pieces cut down to fit MaxPieces (the flash is one more): beams, rays, and each burst's sparkles and rings
	local bursts = math.max(1, tier.Bursts)
	local cut = MotionMaths.budget(
		{ tier.Beams, tier.Rays, bursts * tier.Sparkles, bursts * tier.Rings },
		opening.MaxPieces - 1
	)
	local plan = {
		beams = cut[1],
		rays = cut[2],
		sparkles = math.floor(cut[3] / bursts),
		rings = math.floor(cut[4] / bursts),
	}

	-- The stage: the box in its own little world
	local size = opening.ViewSize * UiScale.get()
	if PhoneHud.get() then
		size = math.min(size, screen.AbsoluteSize.Y * Theme.Phone.RevealView)
	end
	local centre = UDim2.fromScale(0.5, 0.45)
	local view = Instance.new("ViewportFrame")
	view.Name = "BoxView"
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Position = centre
	view.Size = UDim2.fromOffset(size, size)
	view.BackgroundTransparency = 1
	view.Ambient = opening.Ambient
	view.LightColor = opening.Light
	view.LightDirection = opening.LightDirection
	view.ZIndex = 3
	view.Parent = stage
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.Parent = view
	view.CurrentCamera = camera
	local world = Instance.new("WorldModel")
	world.Parent = view
	local made = BoxModel.build(box.look, CFrame.new(0, -1.3, 0))
	made.model.Parent = world
	local item: Model? = nil
	if cosmetic then
		local model = CosmeticPreview.model(cosmetic.id)
		model:ScaleTo(0.55)
		model:PivotTo(CFrame.new(0, -0.5, 0))
		-- Inside the closed box from the start, so it goes with the view whenever the reveal closes
		model.Parent = world
		item = model
	end
	local function look(from: Vector3)
		camera.CFrame = CFrame.lookAt(from, Vector3.new(0, 0.2, 0))
	end
	look(opening.CameraStart)
	BoxModel.pose(made, {})

	-- The halo behind the box, in the rarity's colour: soft rings, hidden until the lid opens
	local halo: { { frame: Frame, transparency: number } } = {}
	local haloRings = #opening.HaloRings
	for i = 1, haloRings do
		-- Largest first, so the inner, stronger rings draw over it
		local transparency = opening.HaloRings[haloRings - i + 1]
		local share = opening.HaloSize * (1 - (i - 1) / haloRings * 0.5)
		local ring = piece(stage, centre, size * share, reveal.rarityColor, 1)
		ring.BackgroundTransparency = 1
		round(ring)
		table.insert(halo, { frame = ring, transparency = math.min(1, transparency + tier.Halo) })
	end

	-- Every effect piece made in this opening counts against MaxPieces
	local made2D = 0
	local function room(): boolean
		if made2D >= opening.MaxPieces then
			return false
		end
		made2D += 1
		return true
	end
	local function sparkles(count: number)
		for i = 1, count do
			if not room() then
				return
			end
			local spark =
				piece(stage, centre, opening.SparkleSize, if i % 3 == 0 then colors.Cream else reveal.rarityColor, 4)
			spark.Rotation = 45
			local angle = (i + math.random()) / count * math.pi * 2
			local reach = size * opening.SparkleReach * (0.7 + 0.3 * math.random())
			tween(spark, opening.SparkleSeconds, {
				Position = centre + UDim2.fromOffset(math.cos(angle) * reach, math.sin(angle) * reach - size * 0.1),
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(opening.SparkleSize * 0.4, opening.SparkleSize * 0.4),
				Rotation = 45 + 180,
			})
			task.delay(opening.SparkleSeconds, spark.Destroy, spark)
		end
	end
	local function rings(count: number)
		for i = 1, count do
			if not room() then
				return
			end
			local ring = piece(stage, centre, size * 0.2, reveal.rarityColor, 2)
			ring.BackgroundTransparency = 1
			round(ring)
			local edge = Instance.new("UIStroke")
			edge.Color = reveal.rarityColor
			edge.Thickness = opening.RingWidth
			edge.Parent = ring
			local seconds = opening.RingSeconds * (1 + (i - 1) * 0.3)
			local across = size * opening.RingReach * (1 + (i - 1) * 0.25)
			tween(ring, seconds, { Size = UDim2.fromOffset(across, across) })
			tween(edge, seconds, { Transparency = 1, Thickness = 1 })
			task.delay(seconds, ring.Destroy, ring)
		end
	end
	-- Spokes turning behind the box until the card: thin beams or long soft rays, fading out along their length
	local spokes: { { frame: Frame, from: number } } = {}
	local function spinners(count: number, length: number, width: number, transparency: number)
		for i = 1, count do
			if not room() then
				return
			end
			local holder = piece(stage, centre, 0, reveal.rarityColor, 1)
			holder.BackgroundTransparency = 1
			holder.Rotation = i / count * 360
			local spoke = Instance.new("Frame")
			spoke.AnchorPoint = Vector2.new(0.5, 1)
			spoke.Position = UDim2.fromScale(0.5, 0.5)
			spoke.Size = UDim2.fromOffset(width, 0)
			spoke.BackgroundColor3 = reveal.rarityColor
			spoke.BackgroundTransparency = transparency
			spoke.BorderSizePixel = 0
			spoke.ZIndex = 1
			spoke.Parent = holder
			local fade = Instance.new("UIGradient")
			fade.Rotation = 90
			fade.Transparency = NumberSequence.new(1, 0)
			fade.Parent = spoke
			tween(spoke, opening.HaloSeconds, { Size = UDim2.fromOffset(width, size * length) }, Enum.EasingStyle.Back)
			table.insert(spokes, { frame = holder, from = holder.Rotation })
		end
	end
	local function burst()
		sparkles(plan.sparkles)
		rings(plan.rings)
	end

	-- Runs `step(t)` each frame for `seconds`, t from 0 to 1, while the reveal is live; says whether to go on
	local spinStart = os.clock()
	local function during(seconds: number, step: (t: number) -> ()): boolean
		local start = os.clock()
		while reveal.live() do
			local t = (os.clock() - start) / seconds
			for _, spoke in spokes do
				spoke.frame.Rotation = spoke.from + opening.BeamTurn * (os.clock() - spinStart)
			end
			step(math.min(t, 1))
			if t >= 1 then
				return true
			end
			RunService.RenderStepped:Wait()
		end
		return false
	end
	local function idle(): (number, number)
		local phase = os.clock() / opening.BobSeconds * math.pi * 2
		return opening.BobHeight * (0.5 + 0.5 * math.sin(phase)), math.rad(opening.SwayDegrees) * math.sin(phase * 0.5)
	end

	reveal.run(function()
		-- The camera eases in while the box bobs and sways
		if
			not during(opening.CameraSeconds, function(t: number)
				look(opening.CameraStart:Lerp(opening.CameraEnd, MotionMaths.out(t)))
				local lift, sway = idle()
				BoxModel.pose(made, { lift = lift, sway = sway })
			end)
		then
			return
		end
		local lastLift, lastSway = idle()
		-- The anticipation, the same for every box and every item: down into a squash...
		if
			not during(opening.SquashSeconds, function(t: number)
				local e = MotionMaths.out(t)
				BoxModel.pose(made, {
					lift = lastLift * (1 - e),
					sway = lastSway * (1 - e),
					squash = opening.Squash * e,
				})
			end)
		then
			return
		end
		-- ...then shakes that grow, still squashed
		RewardReveal.sound(Config.Sounds.BallHit, 0.4)
		if
			not during(opening.ShakeSeconds, function(t: number)
				local rock = math.rad(
					MotionMaths.shake(t, opening.ShakeCycles, opening.ShakeFromDegrees, opening.ShakeToDegrees)
				)
				BoxModel.pose(made, { rock = rock, squash = opening.Squash, sway = rock * 0.5 })
			end)
		then
			return
		end
		-- The lid flies open past its angle and settles, the box springing up out of its squash: now, and only now,
		-- the item's real rarity shows
		RewardReveal.sound(Config.Sounds.RailHit, 0.7)
		BoxModel.setGlow(made, reveal.rarityColor)
		-- The cream flash covers most of the view: a screen flash, so only where the effects level allows them and
		-- under the shared photosensitive limit (M25)
		if EffectLevel.caps().screenFlashes and EffectLevel.flash() then
			local flash = piece(stage, centre, size * 0.2, colors.Cream, 5)
			flash.BackgroundTransparency = 0.1
			round(flash)
			tween(flash, opening.FlashSeconds, {
				Size = UDim2.fromOffset(size * opening.FlashSize, size * opening.FlashSize),
				BackgroundTransparency = 1,
			})
			task.delay(opening.FlashSeconds, flash.Destroy, flash)
		end
		for _, ring in halo do
			tween(ring.frame, opening.HaloSeconds, { BackgroundTransparency = ring.transparency })
		end
		spinStart = os.clock()
		-- The beams and rays take one of the screen's effect slots (M25)
		if EffectLevel.begin(opening.RiseSeconds + tier.Hold) then
			spinners(plan.beams, opening.BeamLength, opening.BeamWidth, 0.2)
			spinners(plan.rays, opening.RayLength, opening.RayWidth, 0.45)
		end
		burst()
		if tier.Bursts > 1 then
			task.delay(opening.SecondBurstDelay, function()
				if reveal.live() then
					RewardReveal.sound(Config.Sounds.RailHit, 0.5)
					burst()
				end
			end)
		end
		local open = math.rad(opening.LidOpenDegrees)
		if
			not during(opening.LidSeconds, function(t: number)
				local stretch = -opening.Stretch * MotionMaths.pulse(t)
				local squash = opening.Squash * (1 - MotionMaths.out(t * 2))
				BoxModel.pose(
					made,
					{ open = open * MotionMaths.back(t, opening.LidOvershoot), squash = squash + stretch }
				)
			end)
		then
			return
		end
		BoxModel.pose(made, { open = open })
		-- The item rises out, turning, then is held up for the tier's showcase before the card
		local risen = item
		if not risen then
			reveal.wait(tier.Hold)
			return
		end

		local turn = 0
		-- A ball set faces the camera and never turns (as in its preview): its balls' ink edges are shells behind them,
		-- which turned into dark plates from the side (U29)
		local spins = if cosmetic and cosmetic.kind == "balls" then 0 else 1
		if
			not during(opening.RiseSeconds, function(t: number)
				turn = MotionMaths.out(t) * math.pi * 2 * spins
				risen:PivotTo(
					CFrame.new(0, -0.5 + opening.RiseHeight * MotionMaths.back(t, 1), 0) * CFrame.Angles(0, turn, 0)
				)
			end)
		then
			return
		end
		local top = CFrame.new(0, -0.5 + opening.RiseHeight, 0)
		local held = os.clock()
		during(tier.Hold, function()
			local now = os.clock() - held
			risen:PivotTo(
				top
					* CFrame.new(0, opening.BobHeight * math.sin(now * math.pi * 2 / opening.BobSeconds), 0)
					* CFrame.Angles(0, turn + now * opening.ShowcaseTurn * spins, 0)
			)
		end)
	end)
end

function BoxReveal.build(playerGui: Instance)
	gui = RewardReveal.screen(playerGui, "BoxReveal")
	CosmeticStore.onResult(function(result: CosmeticStore.Result)
		if result.kind == "open" then
			BoxReveal.show(result)
		end
	end)
end

return BoxReveal
