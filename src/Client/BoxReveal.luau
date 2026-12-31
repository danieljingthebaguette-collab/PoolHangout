--!strict
-- Opening a cosmetic box (docs/PROGRESSION.md: Boxes), on the shared Client/RewardReveal. The server has already
-- decided the item and saved it (CosmeticResult "open") before any of this plays; the opening only shows it.
--
-- In a ViewportFrame: the camera eases in on the box (Client/BoxModel), the box rocks the same way whatever is inside,
-- the lid swings open with sparkles in the item's rarity color, and the item (Client/CosmeticPreview) rises out. Then
-- the result card: the item's name, rarity and line, "NEW!" (or the Coins back for a duplicate), and Equip, which
-- puts it on straight away, and Close. Skip, a click anywhere, or Reduced motion go straight to the card. Timings
-- and sizes are in Theme.Cosmetics.Opening.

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
local PhoneHud = require(script.Parent.PhoneHud)
local RewardReveal = require(script.Parent.RewardReveal)
local UiScale = require(script.Parent.UiScale)

local BoxReveal = {}

local opening = Theme.Cosmetics.Opening
local colors = Theme.Kit.Colors

local gui: ScreenGui? = nil

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Shows the opening for `result` (kind "open")
function BoxReveal.show(result: CosmeticStore.Result)
	local screen = gui
	local box = Boxes.get(result.box)
	if not screen or not box then
		return
	end
	local cosmetic = if result.id then Cosmetics.get(result.id) else nil
	local buttons: { RewardReveal.Button } = {}
	if cosmetic and not result.duplicate then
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
		spec = {
			rarity = cosmetic.rarity,
			picture = function(frame: Frame)
				CosmeticIcons.draw(cosmetic.id, frame)
			end,
			status = if result.duplicate then `Already owned: {result.refund or 0} Coins back` else "NEW!",
			duplicate = result.duplicate == true,
			name = cosmetic.name,
			kind = `{string.upper(cosmetic.rarity)} · {Cosmetics.KIND_NAMES[cosmetic.kind]}`,
			line = cosmetic.line,
			footer = if result.duplicate then "It's in your inventory." else "Added to your inventory.",
			buttons = buttons,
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

	-- The stage: the box in its own little world
	local size = opening.ViewSize * UiScale.get()
	if PhoneHud.get() then
		size = math.min(size, screen.AbsoluteSize.Y * Theme.Phone.RevealView)
	end
	local view = Instance.new("ViewportFrame")
	view.Name = "BoxView"
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Position = UDim2.fromScale(0.5, 0.45)
	view.Size = UDim2.fromOffset(size, size)
	view.BackgroundTransparency = 1
	view.Ambient = opening.Ambient
	view.LightColor = opening.Light
	view.LightDirection = opening.LightDirection
	view.Parent = reveal.stage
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
		item = CosmeticPreview.model(cosmetic.id)
		;(item :: Model):ScaleTo(0.55)
		;(item :: Model):PivotTo(CFrame.new(0, -0.5, 0))
		;(item :: Model).Parent = nil
	end
	local function look(from: Vector3)
		camera.CFrame = CFrame.lookAt(from, Vector3.new(0, 0.2, 0))
	end
	look(opening.CameraStart)
	BoxModel.pose(made, 0, 0)

	-- A soft glow behind the box in the rarity's colour, shown only once the lid opens
	local glow = Instance.new("Frame")
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = view.Position
	glow.Size = UDim2.fromOffset(size * 0.9, size * 0.9)
	glow.BackgroundColor3 = reveal.rarityColor
	glow.BackgroundTransparency = 1
	glow.ZIndex = 0
	glow.Parent = reveal.stage
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = glow
	view.ZIndex = 1

	local function sparkles()
		for i = 1, opening.Sparkles do
			local spark = Instance.new("Frame")
			spark.AnchorPoint = Vector2.new(0.5, 0.5)
			spark.Position = view.Position
			spark.Size = UDim2.fromOffset(opening.SparkleSize, opening.SparkleSize)
			spark.Rotation = 45
			spark.BackgroundColor3 = if i % 3 == 0 then colors.Cream else reveal.rarityColor
			spark.BorderSizePixel = 0
			spark.ZIndex = 2
			spark.Parent = reveal.stage
			local angle = i / opening.Sparkles * math.pi * 2
			local reach = size * 0.55
			TweenService:Create(
				spark,
				TweenInfo.new(opening.SparkleSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{
					Position = view.Position + UDim2.fromOffset(math.cos(angle) * reach, math.sin(angle) * reach - size * 0.1),
					BackgroundTransparency = 1,
					Size = UDim2.fromOffset(opening.SparkleSize * 0.4, opening.SparkleSize * 0.4),
				}
			):Play()
		end
	end

	reveal.run(function()
		-- The camera eases in
		local start = os.clock()
		while reveal.live() and os.clock() - start < opening.CameraSeconds do
			look(opening.CameraStart:Lerp(opening.CameraEnd, smooth((os.clock() - start) / opening.CameraSeconds)))
			RunService.RenderStepped:Wait()
		end
		look(opening.CameraEnd)
		-- The rock: the same for every box and every item
		start = os.clock()
		while reveal.live() and os.clock() - start < opening.RockSeconds do
			local t = (os.clock() - start) / opening.RockSeconds
			BoxModel.pose(made, math.rad(opening.RockDegrees) * math.sin(t * math.pi * 6) * (1 - t), 0)
			RunService.RenderStepped:Wait()
		end
		if not reveal.live() then
			return
		end
		BoxModel.pose(made, 0, 0)
		-- The lid opens: now the result shows, in its rarity's colour
		RewardReveal.sound(Config.Sounds.RailHit, 0.6)
		sparkles()
		TweenService:Create(glow, TweenInfo.new(opening.LidSeconds), { BackgroundTransparency = 0.6 }):Play()
		start = os.clock()
		while reveal.live() and os.clock() - start < opening.LidSeconds do
			local t = smooth((os.clock() - start) / opening.LidSeconds)
			BoxModel.pose(made, 0, math.rad(opening.LidOpenDegrees) * t)
			RunService.RenderStepped:Wait()
		end
		if not reveal.live() then
			return
		end
		BoxModel.pose(made, 0, math.rad(opening.LidOpenDegrees))
		-- The item rises out, turning
		if item then
			item.Parent = world
			start = os.clock()
			while reveal.live() and os.clock() - start < opening.RiseSeconds do
				local t = smooth((os.clock() - start) / opening.RiseSeconds)
				item:PivotTo(CFrame.new(0, -0.5 + opening.RiseHeight * t, 0) * CFrame.Angles(0, t * math.pi * 2, 0))
				RunService.RenderStepped:Wait()
			end
		end
		reveal.wait(0.35)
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
