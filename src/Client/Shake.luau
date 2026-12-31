--!strict
-- Screen shake on big hits (docs/STYLE.md: Timings): hard ball and rail hits, the break and Blast Ball's burst, for
-- whoever is at that table, unless the Screen shake setting is off or the camera is on Reduced motion. It only turns the
-- picture: each frame it's added after every camera has placed itself and taken off again before the next one does, so
-- it never adds up, and aiming (which reads the camera in between) never sees it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Theme = require(ReplicatedStorage.Shared.Theme)
local ActiveTable = require(script.Parent.ActiveTable)
local Banner = require(script.Parent.Banner)
local EffectLevel = require(script.Parent.EffectLevel)
local EffectMaths = require(script.Parent.EffectMaths)
local FeelBudget = require(script.Parent.FeelBudget)
local GameFeel = require(script.Parent.GameFeel)
local GameEvents = require(script.Parent.GameEvents)
local ItemEffects = require(script.Parent.ItemEffects)
local Settings = require(script.Parent.Settings)

local Shake = {}

local look = Theme.Shake
local ADD, REMOVE = "ShakeAdd", "ShakeRemove"

-- The shake on now: its size and when it started
local pixels, started = 0, 0
local running = false
-- The camera as it was before this frame's shake, and as the shake left it
local clean: CFrame? = nil
local shaken: CFrame? = nil

local function remove()
	local camera = workspace.CurrentCamera
	-- Only if nothing else has moved it since
	if clean and camera and camera.CFrame == shaken then
		camera.CFrame = clean
	end
	clean, shaken = nil, nil
end

local function stop()
	running = false
	RunService:UnbindFromRenderStep(ADD)
	RunService:UnbindFromRenderStep(REMOVE)
	remove()
end

local function add()
	local at = os.clock() - started
	local camera = workspace.CurrentCamera
	if at >= look.Seconds or not camera then
		stop()
		return
	end
	local x, y = EffectMaths.shakeAt(at, pixels, look)
	-- Pixels at 1080p, as an angle of the view: the same share of any screen
	local angle = math.rad(camera.FieldOfView) / 1080
	local before = camera.CFrame
	camera.CFrame = before * CFrame.Angles(y * angle, x * angle, 0)
	clean, shaken = before, camera.CFrame
end

-- Shakes the picture by up to `size` pixels, unless a bigger shake still has more left in it
local function shake(size: number)
	local settings = Settings.get()
	if size <= 0 or not settings.screenShake or settings.shotCamera == "reduced" or not EffectLevel.caps().camera then
		return
	end
	local left = if running then 1 - (os.clock() - started) / look.Seconds else 0
	if pixels * math.max(left, 0) ^ 2 >= size then
		return
	end
	pixels, started = size, os.clock()
	if not running then
		running = true
		RunService:BindToRenderStep(REMOVE, Enum.RenderPriority.First.Value, remove)
		RunService:BindToRenderStep(ADD, Enum.RenderPriority.Last.Value, add)
	end
end

-- Whether this player is watching that table
local function here(tableModel: Model?): boolean
	return tableModel ~= nil and tableModel == ActiveTable.get() and Banner.atTable(tableModel)
end

function Shake.start()
	-- The game-feel moments (Client/GameFeel): this screen's effect caps and its one count of effects and flashes
	-- (EffectLevel), this shake for their accents, the same "is this player at that table" as the shakes here, and how
	-- far a table is from the camera, so far tables play nothing here (REVIEW-U19 #1, #3)
	FeelBudget.setup({
		caps = EffectLevel.caps,
		begin = EffectLevel.begin,
		flash = EffectLevel.flash,
		shake = function(tableModel: Model, size: number)
			if here(tableModel) then
				shake(size)
			end
		end,
		here = here,
		distance = function(tableModel: Model): number?
			local camera = workspace.CurrentCamera
			local felt = tableModel:FindFirstChild("Felt")
			if not (camera and felt and felt:IsA("BasePart")) then
				return nil
			end
			return (camera.CFrame.Position - felt.Position).Magnitude
		end,
		reduced = function(): boolean
			return Settings.get().shotCamera == "reduced"
		end,
	}, Theme.Feel.NearDistance)
	GameFeel.start(Players.LocalPlayer:WaitForChild("PlayerGui"))
	ItemEffects.onBlast(function(tableModel: Model)
		if here(tableModel) then
			shake(look.Blast)
		end
	end)
	for _, kind in { "ballHit", "cushion" } do
		GameEvents.on(kind, function(event)
			if here(event.table) then
				shake(EffectMaths.shakeFor(event.share, look))
			end
		end)
	end
end

return Shake
