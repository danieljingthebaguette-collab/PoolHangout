--!strict
-- Starts the server's services.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

-- Says in Output whether every script of this build is here (Shared/BuildCheck): a stale copy synced over the place
-- shows up at once. Its own thread, so it never holds up or stops the game.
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
-- Creates every remote before any client looks for them
require(ReplicatedStorage.Shared.Remotes)

-- Roblox keeps a leaver's Player and each replaced character in memory, with everything connected to them, unless
-- they're destroyed. Workspace.PlayerCharacterDestroyBehavior would do it, but this Studio doesn't have it yet, so
-- this is Roblox's manual way (performance-optimization/improve.md), after every other handler has run.
local function destroyRemovedCharacters(player: Player)
	player.CharacterRemoving:Connect(function(character: Model)
		task.defer(character.Destroy, character)
	end)
end
Players.PlayerAdded:Connect(destroyRemovedCharacters)
-- Anyone who joined before this ran (a Studio playtest's first player can)
for _, player in Players:GetPlayers() do
	destroyRemovedCharacters(player)
end
Players.PlayerRemoving:Connect(function(player: Player)
	task.defer(player.Destroy, player)
end)

-- Loads each player's saved record and keeps it saved
require(script.Parent.PlayerData).start()
-- Makes every table's balls, which the test mode then uses
require(script.Parent.TableService).start()
-- Coins, the ability collection and loadouts, after the tables, whose games it pays for
require(script.Parent.Progression).start()
require(script.Parent.Cosmetics).start()
-- The new-player funnel (off until Daniel agrees: Config.Data.Analytics)
require(script.Parent.Analytics).start()
-- The first-join tutorial: a private room with Coach for a new player, after the opening's Play
require(script.Parent.TutorialService).start()
-- Puts anyone who ends up off the rooftop back on the spawn pad
require(script.Parent.RooftopGuard).start()
if Config.Debug.PhysicsTest and (RunService:IsStudio() or Config.Debug.PhysicsTestLive) then
	require(script.Parent.PhysicsTest).start()
end
