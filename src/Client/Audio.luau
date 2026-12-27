--!strict
-- The game's sounds outside the balls' own clicks, thuds and drops (those play from Client/TableView's replay): one
-- per GameEvents event, from the manifest in Config.Sounds.Cues, at the sound setting's volume. A cue set to false
-- plays nothing until a sound is picked (docs/AUDIO.md). Display only: it listens and never sends anything.
--
-- Each cue has one Sound, made the first time it plays and reused after, so nothing piles up; a cue never plays twice
-- within its `gap`. Table events (your turn, an ability, a parry, a foul, the result) only play for the table this
-- screen's controls follow, so a busy room isn't a wall of noise. The rooftop's looping ambience follows the music
-- setting, if Config.Sounds.Ambience names a sound.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)
local ActiveTable = require(script.Parent.ActiveTable)
local GameEvents = require(script.Parent.GameEvents)
local Settings = require(script.Parent.Settings)

local Audio = {}

local folder: Folder? = nil
local sounds: { [string]: Sound } = {}
local lastAt: { [string]: number } = {}
local ambience: Sound? = nil

-- Plays cue `name` now, unless it has no sound yet or played less than its gap ago. Returns whether it played.
function Audio.play(name: string): boolean
	local cue = Config.Sounds.Cues[name]
	if type(cue) ~= "table" then
		return false
	end
	local now = os.clock()
	if lastAt[name] and now - lastAt[name] < cue.gap then
		return false
	end
	local id = (Config.Sounds :: any)[cue.clip]
	if type(id) ~= "string" then
		return false
	end
	lastAt[name] = now
	local sound = sounds[name]
	if not sound then
		local made = Instance.new("Sound")
		made.Name = name
		made.SoundId = id
		made.Parent = folder
		sounds[name] = made
		sound = made
	end
	local playing = sound :: Sound
	playing.Volume = cue.volume * Settings.get().sound
	playing.PlaybackSpeed = cue.pitch
	SoundService:PlayLocalSound(playing)
	return true
end

-- Whether a table event is for the table this screen follows
local function here(event: GameEvents.Event): boolean
	return event.table == nil or event.table == ActiveTable.get()
end

local function updateAmbience()
	if ambience then
		ambience.Volume = Config.Sounds.AmbienceVolume * Settings.get().music
	end
end

function Audio.start()
	local made = Instance.new("Folder")
	made.Name = "GameSounds"
	made.Parent = SoundService
	folder = made

	GameEvents.on("turnChange", function(event)
		if event.shooter == Players.LocalPlayer then
			Audio.play("yourTurn")
		end
	end)
	GameEvents.on("abilityActivated", function(event)
		if here(event) then
			Audio.play("abilityActivated")
		end
	end)
	GameEvents.on("abilityDestroyed", function(event)
		if here(event) then
			Audio.play("abilityDestroyed")
		end
	end)
	GameEvents.on("parry", function(event)
		if here(event) then
			Audio.play("parry")
		end
	end)
	-- A scratch already sounds its pocket drop; the cue says the turn went wrong either way
	for _, kind in { "foul", "scratch" } do
		GameEvents.on(kind, function(event)
			if here(event) then
				Audio.play("foul")
			end
		end)
	end
	GameEvents.on("matchResult", function(event)
		if event.won == true then
			Audio.play("victory")
		elseif event.won == false then
			Audio.play("defeat")
		end
	end)
	GameEvents.on("purchase", function()
		Audio.play("purchase")
	end)
	GameEvents.on("equip", function()
		Audio.play("equip")
	end)
	GameEvents.on("refused", function()
		Audio.play("refused")
	end)
	GameEvents.on("levelUp", function()
		Audio.play("levelUp")
	end)
	GameEvents.on("achievement", function()
		Audio.play("achievement")
	end)

	local loop = Config.Sounds.Ambience
	if type(loop) == "string" then
		local sound = Instance.new("Sound")
		sound.Name = "Ambience"
		sound.SoundId = loop
		sound.Looped = true
		sound.Parent = made
		ambience = sound
		updateAmbience()
		sound:Play()
	end
	Settings.onChanged(updateAmbience)
end

return Audio
