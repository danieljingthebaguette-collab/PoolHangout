--!strict
-- At startup, checks that every script this build should have (Shared/BuildInfo, made by tools/Stamp.sh) is in the
-- place, and prints a loud error naming any that are missing: the sign of a stale copy synced over the place, which
-- happened on 2026-12-12, 12-13 and 12-21 (docs/ACCEPTANCE.md). Testers (PhysicsTestAccess) also see the build's id
-- in a small label, so two computers can tell at a glance whether they run the same build; players never do.
-- Read-only: it changes nothing in the place.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local PhysicsTestAccess = require(script.Parent.PhysicsTestAccess)
local Theme = require(script.Parent.Theme)

local BuildCheck = {}

type Info = { id: string, hash: string, count: number, scripts: { string } }

local function info(): Info?
	local module = script.Parent:FindFirstChild("BuildInfo")
	if not module or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	return if ok and type(result) == "table" then result :: Info else nil
end

-- Where each synced folder is from this side: the server can't see a client's PlayerScripts, the client can't see
-- ServerScriptService, so each checks what it can
local function roots(): { [string]: Instance? }
	if RunService:IsServer() then
		local starter = StarterPlayer:FindFirstChild("StarterPlayerScripts")
		return {
			Server = ServerScriptService:FindFirstChild("Server"),
			Client = starter and starter:FindFirstChild("Client"),
			Shared = ReplicatedStorage:FindFirstChild("Shared"),
		}
	end
	local playerScripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
	return {
		Client = playerScripts and playerScripts:FindFirstChild("Client"),
		Shared = ReplicatedStorage:FindFirstChild("Shared"),
	}
end

-- The scripts this build lists that aren't in the place, as "Client/Intro" paths; "Shared/BuildInfo" when the build
-- has no list at all
function BuildCheck.missing(): { string }
	local build = info()
	if not build then
		return { "Shared/BuildInfo" }
	end
	local found = roots()
	local missing: { string } = {}
	for _, path in build.scripts do
		local parts = string.split(path, "/")
		local root = parts[1]
		if root == "Server" and not RunService:IsServer() then
			continue -- the client can't see ServerScriptService
		end
		local at: Instance? = found[root]
		for i = 2, #parts do
			at = at and at:FindFirstChild(parts[i])
		end
		if not at then
			table.insert(missing, path)
		end
	end
	return missing
end

-- Testers' corner label: the build id, in red with the count when scripts are missing
local function label(text: string, bad: boolean)
	local gui = Instance.new("ScreenGui")
	gui.Name = "BuildLabel"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = Theme.Build.DisplayOrder
	local line = Instance.new("TextLabel")
	line.BackgroundTransparency = 1
	line.AutomaticSize = Enum.AutomaticSize.XY
	-- Bottom-left over the gear, clear of the player's own top-bar card (found in Studio 2026-12-31)
	line.AnchorPoint = Vector2.new(0, 1)
	line.Position = UDim2.new(0, Theme.Build.Inset, 1, -Theme.Build.Bottom)
	line.FontFace = Theme.Font
	line.TextSize = Theme.Build.TextSize
	line.TextColor3 = if bad then Theme.Build.Missing else Theme.Build.Color
	line.TextTransparency = if bad then 0 else Theme.Build.TextTransparency
	line.Text = text
	line.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- Runs the check on this side, printing the result to Output; on a client that may test, it shows the label too
function BuildCheck.run()
	local build = info()
	local missing = BuildCheck.missing()
	local side = if RunService:IsServer() then "server" else "client"
	local id = if build then build.id else "unknown (no BuildInfo)"
	if #missing > 0 then
		warn(
			`[Build] {side} is running an INCOMPLETE or STALE copy of build {id}: {#missing} scripts missing: `
				.. table.concat(missing, ", ", 1, math.min(#missing, 12))
				.. (if #missing > 12 then ", ..." else "")
				.. ". See docs/ACCEPTANCE.md, Script Sync."
		)
	else
		print(`[Build] {side} build {id}, all {if build then build.count else 0} scripts present`)
	end
	if RunService:IsClient() and PhysicsTestAccess.canTest(Players.LocalPlayer) then
		label(if #missing > 0 then `build {id} · {#missing} scripts MISSING` else `build {id}`, #missing > 0)
	end
end

return BuildCheck
