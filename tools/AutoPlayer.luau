--!nocheck
-- Test-only autoplayer for Server & Clients sessions (not synced, never in the game). Run its body in a client's
-- execute_luau: on each of this player's turns at the table it joined it picks a shot with Coach's own picker and
-- sends it through the real RequestShot remote, so the server checks it like any player's. It records what the game
-- tells this screen (GameOver, CoinsEarned, ProgressState) in _G.AutoPlay for later calls to read.
-- Options in _G.AutoPlayOptions: delay (seconds before each shot), stop (true stops shooting).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Remotes = require(Shared.Remotes)
local Config = require(Shared.Config)
local ShotPicker = require(Shared.Rules.ShotPicker)
local PhysicsTestAccess = require(Shared.PhysicsTestAccess)
local TableSpace = require(Shared.TableSpace)

local me = Players.LocalPlayer
if _G.AutoPlay and _G.AutoPlay.connections then
	for _, c in _G.AutoPlay.connections do
		c:Disconnect()
	end
end
local log = { shots = 0, games = {}, coins = {}, states = {}, notes = {}, connections = {} }
_G.AutoPlay = log
_G.AutoPlayOptions = _G.AutoPlayOptions or { delay = 1.2 }
local breakNext: { [Model]: boolean } = {}
local random = Random.new()

local function balls(model: Model)
	local felt = model:FindFirstChild("Felt", true) :: BasePart
	local list = {}
	for _, part in (model:FindFirstChild("Balls") :: Folder):GetChildren() do
		local id = tonumber(part.Name:match("^Ball(%d+)$"))
		if id and part:IsA("BasePart") then
			local x, y = TableSpace.toTable(felt, part.Position)
			table.insert(list, { id = id, x = x, y = y, vx = 0, vy = 0, pocket = if part.Transparency >= 1 then 1 else nil })
		end
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end

table.insert(
	log.connections,
	Remotes.CoinFlip.OnClientEvent:Connect(function(model)
		if model then
			breakNext[model] = true
		end
	end)
)
table.insert(
	log.connections,
	Remotes.TurnStarted.OnClientEvent:Connect(function(model, shooter, ballInHand, seats, onEight, groups)
		if not model or shooter ~= me or _G.AutoPlayOptions.stop then
			return
		end
		local isBreak = breakNext[model] == true
		breakNext[model] = false
		local side = "A"
		for i, seat in seats or {} do
			if seat == me then
				side = if i % 2 == 1 then "A" else "B"
			end
		end
		task.delay(_G.AutoPlayOptions.delay, function()
			local ok, shot = pcall(
				ShotPicker.coach,
				balls(model),
				groups or {},
				side,
				isBreak,
				ballInHand == true,
				Config.Coach,
				PhysicsTestAccess.params(),
				function()
					return random:NextNumber()
				end,
				{}
			)
			if not ok then
				table.insert(log.notes, "picker error: " .. tostring(shot))
				return
			end
			log.shots += 1
			local called = if onEight then shot.calledPocket else nil
			Remotes.RequestShot:FireServer(shot.dirX, shot.dirY, shot.power, shot.cueX, shot.cueY, called, 0, 0)
		end)
	end)
)
table.insert(
	log.connections,
	Remotes.GameOver.OnClientEvent:Connect(function(model, headline, winner)
		table.insert(log.games, { table = model and model.Name, headline = headline, winner = winner, at = os.clock() })
	end)
)
table.insert(
	log.connections,
	Remotes.CoinsEarned.OnClientEvent:Connect(function(coins, why)
		table.insert(log.coins, { coins = coins, why = table.concat(why, ","), at = os.clock() })
	end)
)
table.insert(
	log.connections,
	Remotes.ProgressState.OnClientEvent:Connect(function(view)
		table.insert(log.states, view.coins)
	end)
)
return "autoplayer on for " .. me.Name
