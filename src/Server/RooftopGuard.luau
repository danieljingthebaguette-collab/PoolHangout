--!strict
-- Keeps every player on the rooftop. The glass railing and the invisible wall in its plane (tools/BuildRooftop.luau)
-- stop anyone walking or jumping off, but if a character ever ends up below the deck or out past its edge (a glitch,
-- a fling), this puts it back on the spawn pad. Checked a few times a second; only with the rooftop in the place.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Config = require(ReplicatedStorage.Shared.Config)

local RooftopGuard = {}

function RooftopGuard.start()
	if not workspace:FindFirstChild("Rooftop") then
		return
	end
	local roof = Config.Rooftop
	local deck = CityLayout.deck()
	local edge = roof.EdgeRecoverDistance
	local lowest = Config.Lodge.FloorTop - roof.FallRecoverDepth
	local function spawnFrame(): CFrame
		local pad = workspace:FindFirstChildOfClass("SpawnLocation")
		if pad then
			return pad.CFrame + Vector3.new(0, pad.Size.Y / 2 + 3, 0)
		end
		local room = require(ReplicatedStorage.Shared.TableLayout).room()
		return CFrame.new(room.spawnX, Config.Lodge.FloorTop + 3, room.spawnZ)
	end
	task.spawn(function()
		while true do
			task.wait(roof.RecoverCheckSeconds)
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if not (character and root and root:IsA("BasePart")) then
					continue
				end
				-- A player in their tutorial room (Server/TutorialService) is far from the deck on purpose
				if player:GetAttribute("InTutorial") then
					continue
				end
				local at = root.Position
				local outside = at.X < deck.minX - edge
					or at.X > deck.maxX + edge
					or at.Z < deck.minZ - edge
					or at.Z > deck.maxZ + edge
				if at.Y < lowest or outside then
					root.AssemblyLinearVelocity = Vector3.zero
					character:PivotTo(spawnFrame())
				end
			end
		end
	end)
end

return RooftopGuard
