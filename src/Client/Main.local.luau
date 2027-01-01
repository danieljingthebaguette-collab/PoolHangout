--!strict
-- Starts the client's controllers. The shot controls and HUD follow one table at a time (ActiveTable): the one this
-- player is playing at, else the one they've joined, else the nearest.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local PhysicsTestAccess = require(ReplicatedStorage.Shared.PhysicsTestAccess)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ActiveTable = require(script.Parent.ActiveTable)
local Intro = require(script.Parent.Intro)
local Progress = require(script.Parent.Progress)
local CosmeticLooks = require(script.Parent.CosmeticLooks)
local CosmeticStore = require(script.Parent.CosmeticStore)
local Season = require(script.Parent.Season)
local FeetRings = require(script.Parent.FeetRings)
local Hud = require(script.Parent.Hud)
local ItemEffects = require(script.Parent.ItemEffects)
local PhysicsTestPanel = require(script.Parent.PhysicsTestPanel)
local ShotController = require(script.Parent.ShotController)
local ShotPose = require(script.Parent.ShotPose)
local TableView = require(script.Parent.TableView)
local GameEvents = require(script.Parent.GameEvents)
local Audio = require(script.Parent.Audio)

-- Light clients for multi-client tests (Config.Debug.LightClients), in Studio only: no opening and no city
local light = RunService:IsStudio() and (Config.Debug.LightClients or workspace:GetAttribute("LightTest") == true)
if light then
	Config.Intro.Enabled = false
end

-- The opening first, so its loading screen covers everything from the first frame (Client/Intro)
Intro.start()
-- Says in Output whether every script of this build is here, and shows testers the build's id (Shared/BuildCheck).
-- Its own thread, so it never holds up or stops the game.
task.spawn(function()
	local check = ReplicatedStorage.Shared:FindFirstChild("BuildCheck")
	if check and check:IsA("ModuleScript") then
		pcall(function()
			(require(check) :: any).run()
		end)
	else
		warn("[Build] Shared/BuildCheck is missing: this place may hold a stale copy of the scripts")
	end
end)
TableView.start()
GameEvents.start()
ShotPose.start()
ItemEffects.start()
FeetRings.start()
ActiveTable.start()
Audio.start()
-- Coins and the ability collection, before the HUD builds the panels that show them
Progress.start()
CosmeticStore.start()
CosmeticLooks.start()
local canTest = PhysicsTestAccess.canTest(Players.LocalPlayer)
if canTest then
	PhysicsTestPanel.start()
end

-- The physics test mode only runs on Table1
local function testsHere(tableModel: Model): boolean
	return canTest and tableModel.Name == "Table1"
end

local tableModel = ActiveTable.get()
-- What shows only in the top-down view
local function onView(inView: boolean)
	Hud.showTable(inView)
	ShotPose.setTopDown(inView)
	-- No emotes in the top-down view, so one never fights the shot pose (found by M27)
	CosmeticLooks.setTopDown(inView)
	if canTest then
		PhysicsTestPanel.show(inView and testsHere(tableModel))
	end
	TableView.showShadows(inView)
	Season.setTableView(inView)
end
local controls = ShotController.start(tableModel, testsHere(tableModel), onView)
Hud.start(tableModel)

local function follow(newTable: Model)
	tableModel = newTable
	controls.destroy()
	controls = ShotController.start(newTable, testsHere(newTable), onView)
	Hud.setTable(newTable)
	-- The new table's turn, if a game is on there
	Remotes.ClientReady:FireServer()
end
ActiveTable.onChanged(follow)
-- Starting can wait (Hud waits up to 5 s for a touch screen's size): a table followed meanwhile is caught up here
-- (code review 2026-12-30)
if ActiveTable.get() ~= tableModel then
	follow(ActiveTable.get())
end

-- Everything listens now, so the server can tell this screen about games already on
Remotes.ClientReady:FireServer()

-- The tower under the rooftop, the city round it and the season they wear (Client/Season), drawn on this screen
-- only, after everything above is running
task.spawn(function()
	if not light and workspace:WaitForChild("Rooftop", 30) then
		Season.start()
	end
end)
