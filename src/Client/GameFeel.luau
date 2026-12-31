--!strict
-- The game-feel moments (docs/STYLE.md "Game feel", Theme.Feel), from Client/GameEvents, read only: the cue strike's
-- puff, Power Shot's shockwave past 100%, the break's ring at the rack, the legal 8's gold burst from its pocket, each
-- ability's use along the rails, a parry, a ball off a pad or barrier, a red edge pulse on a foul for the players at that
-- table, and a short celebration on the winner's screen (a calm one for the loser). Table looks are Client/FeelDraw's;
-- the screen's are here, on one ScreenGui under the end screen. Started by Shake.start, which hands Client/FeelBudget
-- EffectLevel's caps and its shake, since ItemEffects and Effects can't require them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local PhysicsTestAccess = require(ReplicatedStorage.Shared.PhysicsTestAccess)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TableSpace = require(ReplicatedStorage.Shared.TableSpace)
local Theme = require(ReplicatedStorage.Shared.Theme)
local FeelBudget = require(script.Parent.FeelBudget)
local FeelDraw = require(script.Parent.FeelDraw)
local FeelMaths = require(script.Parent.FeelMaths)
local GameEvents = require(script.Parent.GameEvents)

local GameFeel = {}

local look = Theme.Feel
-- The legal 8 drop and the server's word that it won, from either order, this close together
local EIGHT_WINDOW = 8

local screen: ScreenGui? = nil

-- Per table: the next strike is the break; the break's first hit is still to come; the 8's last drop and the legal
-- win's time; the last use look per ability, so the two activation messages of one use play it once
local breakNext: { [Model]: boolean? } = {}
local breakHitNext: { [Model]: boolean? } = {}
local eightAt: { [Model]: { x: number, y: number, at: number }? } = {}
local legalAt: { [Model]: number? } = {}
local usedAt: { [Model]: { [string]: number } } = {}

local function forget(tableModel: Model)
	breakHitNext[tableModel] = nil
	eightAt[tableModel] = nil
	legalAt[tableModel] = nil
	usedAt[tableModel] = nil
end

-- The first time a table is seen, everything kept for it goes when it's destroyed (a tutorial or Training room), so
-- nothing keeps a table that's gone (REVIEW-U19 #5). False for a table this module shouldn't track (nil, or gone)
local watched: { [Model]: boolean } = {}
local function watch(tableModel: Model?): boolean
	if typeof(tableModel) ~= "Instance" or not tableModel.Parent then
		return false
	end
	local model = tableModel :: Model
	if not watched[model] then
		watched[model] = true
		model.Destroying:Once(function()
			watched[model] = nil
			forget(model)
			breakNext[model] = nil
		end)
	end
	return true
end

local function shareOf(speed: number): number
	return speed / PhysicsTestAccess.params().Physics.FullPowerSpeed
end

local function tween(target: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
		:Play()
end

-- A frame on the feel screen that goes after `seconds`
local function screenFrame(color: Color3, seconds: number): Frame?
	local gui = screen
	if not gui then
		return nil
	end
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.Parent = gui
	task.delay(seconds, frame.Destroy, frame)
	return frame
end

-- Soft bands at the screen's four edges in `color`, fading inward, from `peak` see-through to gone over `seconds`
local function edgePulse(color: Color3, peak: number, seconds: number)
	-- Top, bottom, left, right: where it sits, its size, and which way the gradient fades
	local edges = {
		{ at = UDim2.fromScale(0, 0), size = UDim2.fromScale(1, look.FoulEdge), turn = 90 },
		{ at = UDim2.fromScale(0, 1 - look.FoulEdge), size = UDim2.fromScale(1, look.FoulEdge), turn = -90 },
		{ at = UDim2.fromScale(0, 0), size = UDim2.fromScale(look.FoulEdge, 1), turn = 0 },
		{ at = UDim2.fromScale(1 - look.FoulEdge, 0), size = UDim2.fromScale(look.FoulEdge, 1), turn = 180 },
	}
	for _, edge in edges do
		local frame = screenFrame(color, seconds)
		if not frame then
			return
		end
		frame.Position = edge.at
		frame.Size = edge.size
		frame.BackgroundTransparency = peak
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = edge.turn
		gradient.Transparency = NumberSequence.new(0, 1)
		gradient.Parent = frame
		tween(frame, seconds, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine)
	end
end

-- A foul at a table this player is at: the red edge pulse, under the flash limit; never a full flash
local function foul(tableModel: Model)
	-- A screen flash: off with Reduced motion, reduced flashing and the minimal level (REVIEW-U19 #2)
	if FeelBudget.here(tableModel) and FeelBudget.screenFlash() then
		edgePulse(look.Foul, look.FoulPeak, look.FoulSeconds)
	end
end

-- The winner's celebration: confetti falling from the top; the loser's: a few slow motes rising. With Reduced motion
-- (or past the effect cap) only a soft glow at the edges
local function celebrate(won: boolean)
	local gui = screen
	if not gui then
		return
	end
	local seconds = if won then look.WinSeconds else look.LoseSeconds
	if FeelBudget.reduced() or not FeelBudget.begin(seconds) then
		-- Only where screen flashes are allowed; otherwise nothing, and the end screen says who won
		if FeelBudget.screenFlash() then
			edgePulse(if won then look.Gold else look.LoseColor, if won then 0.6 else 0.8, look.GlowSeconds)
		end
		return
	end
	local caps = FeelBudget.caps()
	local count = FeelMaths.pieces(0, if won then look.WinPieces else look.LosePieces, 1, caps.particles)
	for i = 1, count do
		local color = if won then look.WinColors[(i - 1) % #look.WinColors + 1] else look.LoseColor
		local life = seconds * (0.7 + 0.3 * math.random())
		local frame = screenFrame(color, life)
		if not frame then
			return
		end
		local size = if won then look.WinSize else look.LoseSize
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Size = UDim2.fromOffset(size, if won then size * 0.55 else size)
		local x = math.random()
		if won then
			frame.Position = UDim2.fromScale(x, -0.03)
			frame.Rotation = math.random(0, 360)
			tween(frame, life, {
				Position = UDim2.fromScale(
					x + (math.random() - 0.5) * 0.08,
					look.WinFall * (0.6 + 0.4 * math.random())
				),
				Rotation = frame.Rotation + math.random(-360, 360),
			})
			TweenService:Create(
				frame,
				TweenInfo.new(life * 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, life * 0.6),
				{ BackgroundTransparency = 1 }
			):Play()
		else
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = frame
			frame.BackgroundTransparency = look.LoseTransparency
			frame.Position = UDim2.fromScale(x, 1.02)
			tween(
				frame,
				life,
				{ Position = UDim2.fromScale(x, 0.75), BackgroundTransparency = 1 },
				Enum.EasingStyle.Sine
			)
		end
	end
end

-- An ability used at a table: its look along the rails, once per use
local function used(tableModel: Model, item: string)
	local entry = look.Items[item]
	if not (entry and entry.Use) then
		return
	end
	local times = usedAt[tableModel] or {}
	usedAt[tableModel] = times
	local now = os.clock()
	if times[item] and now - times[item] < 1 then
		return
	end
	times[item] = now
	FeelDraw.rail(tableModel, entry.Use, FeelDraw.colorOf(item))
end

-- The legal 8, once both its drop and the win are known
local function goldIfLegal(tableModel: Model)
	local eight, legal = eightAt[tableModel], legalAt[tableModel]
	if eight and legal and math.abs(eight.at - legal) <= EIGHT_WINDOW then
		eightAt[tableModel], legalAt[tableModel] = nil, nil
		FeelDraw.goldPocket(tableModel, eight.x, eight.y)
	end
end

function GameFeel.start(playerGui: Instance)
	if screen then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "GameFeel"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = look.DisplayOrder
	gui.Parent = playerGui
	screen = gui

	GameEvents.on("rack", function(event)
		if not watch(event.table) then
			return
		end
		FeelDraw.clear(event.table)
		forget(event.table)
		breakNext[event.table] = true
	end)
	GameEvents.on("cueStrike", function(event)
		local tableModel = event.table
		if not watch(tableModel) then
			return
		end
		local isBreak = breakNext[tableModel] == true
		breakNext[tableModel] = nil
		breakHitNext[tableModel] = if isBreak then true else nil
		local share = shareOf(event.speed)
		local kind = FeelMaths.strike(share, isBreak, look.SoftestStrike, look.BigMargin)
		FeelDraw.strike(tableModel, kind, share, event.dirX, event.dirY)
	end)
	GameEvents.on("ballHit", function(event)
		local tableModel = event.table
		if breakHitNext[tableModel] and event.id == 0 then
			breakHitNext[tableModel] = nil
			local felt = tableModel:FindFirstChild("Felt")
			if felt and felt:IsA("BasePart") then
				local x, y = TableSpace.toTable(felt, event.part.Position)
				FeelDraw.breakHit(tableModel, x, y)
			end
		end
	end)
	GameEvents.on("pocket", function(event)
		if event.id ~= 8 or not watch(event.table) then
			return
		end
		local felt = event.table:FindFirstChild("Felt")
		if felt and felt:IsA("BasePart") then
			local x, y = TableSpace.toTable(felt, event.part.Position)
			eightAt[event.table] = { x = x, y = y, at = os.clock() }
			goldIfLegal(event.table)
		end
	end)
	GameEvents.on("matchResult", function(event)
		if not watch(event.table) then
			return
		end
		local tableModel = event.table :: Model
		-- A legal 8: Match sends EightBall's reason id with GameOver
		if event.reason == "eightPotted" then
			legalAt[tableModel] = os.clock()
			goldIfLegal(tableModel)
		end
		if event.won ~= nil then
			celebrate(event.won == true)
		end
	end)
	GameEvents.on("abilityActivated", function(event)
		if watch(event.table) then
			used(event.table, event.item)
		end
	end)
	-- Anyone else near the table gets the result as a banner, not GameOver (Match): the same legal-8 burst for watchers.
	-- The 8's reason is the message's last words, which a display name (20 characters at most) can't fake
	Remotes.Banner.OnClientEvent:Connect(function(model: Model?, text: string, _seconds: number?, kind: string?)
		if kind ~= nil or type(text) ~= "string" or not watch(model) then
			return
		end
		local tableModel = model :: Model
		if FeelMaths.endsWith(text, look.EightWords) then
			legalAt[tableModel] = os.clock()
			goldIfLegal(tableModel)
		end
	end)
	GameEvents.on("parry", function(event)
		FeelDraw.rail(event.table, "flash", FeelDraw.colorOf("parry"))
		if FeelBudget.here(event.table) then
			FeelBudget.shake(event.table, look.ParryShake)
		end
	end)
	GameEvents.on("abilityImpact", function(event)
		local balls = event.table:FindFirstChild("Balls")
		local ball = balls and balls:FindFirstChild("Ball" .. tostring(event.id))
		if ball and ball:IsA("BasePart") then
			-- GameEvents says "barrier"; the ability is "barriers"
			FeelDraw.impact(event.table, if event.item == "barrier" then "barriers" else event.item, ball.Position)
		end
	end)
	GameEvents.on("foul", function(event)
		foul(event.table)
	end)
	GameEvents.on("scratch", function(event)
		foul(event.table)
	end)
end

return GameFeel
