--!strict
-- Each player's saved record, in one DataStore key: what's in it, its defaults, and turning an older or damaged
-- record into today's. Pure, so Lune can test it; Server/PlayerData does the saving.
--
-- Version 1 holds the settings page. The tutorial (finished or skipped), XP, coins and owned items go at the top level
-- when they're built, each with a version bump and a step in `migrate`, so older records keep working.

local Config = require("./Config")

local SaveData = {}

SaveData.VERSION = 1

export type Settings = {
	music: number,
	sound: number,
	cameraGlide: boolean,
	screenShake: boolean,
	controlHints: boolean,
	uiScale: number,
	showStats: boolean,
	-- What the top-down view shows while the balls roll: "cinematic", "classic" or "reduced" (TopDownView)
	shotCamera: string,
	-- Whether the player chose `shotCamera` themselves (the settings page, or a tester's K). Until they do, they get
	-- Config.Settings.ShotCamera, whatever was saved before, so a default can change without overriding a choice.
	shotCameraChosen: boolean,
}

SaveData.SHOT_CAMERA_MODES = { "cinematic", "classic", "reduced" }

-- At most this many settings fields a newer server added, kept by an older one when it saves (keepUnknown)
local MAX_KEPT_FIELDS = 32

export type Record = { version: number, settings: Settings }

function SaveData.defaultSettings(): Settings
	local s = Config.Settings
	return {
		music = s.Music,
		sound = s.Sound,
		cameraGlide = s.CameraGlide,
		screenShake = s.ScreenShake,
		controlHints = s.ControlHints,
		uiScale = s.UiScale,
		showStats = s.ShowStats,
		shotCamera = s.ShotCamera,
		shotCameraChosen = false,
	}
end

function SaveData.new(): Record
	return { version = SaveData.VERSION, settings = SaveData.defaultSettings() }
end

local function isNumber(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) ~= math.huge
end

-- A volume from 0 to 1, or the default
local function share(value: unknown, default: number): number
	return if isNumber(value) then math.clamp(value :: number, 0, 1) else default
end

local function flag(value: unknown, default: boolean): boolean
	return if type(value) == "boolean" then value else default
end

-- Settings from anywhere, a client or an old record, made valid: every field the right type and in range, a missing
-- or wrong one back to its default, and the UI scale on one of its steps
function SaveData.cleanSettings(raw: unknown): Settings
	local default = SaveData.defaultSettings()
	if type(raw) ~= "table" then
		return default
	end
	local input = raw :: { [string]: unknown }
	local s = Config.Settings
	local scale = default.uiScale
	if isNumber(input.uiScale) then
		local steps =
			math.round((math.clamp(input.uiScale :: number, s.UiScaleMin, s.UiScaleMax) - s.UiScaleMin) / s.UiScaleStep)
		-- In hundredths, so a step lands exactly on 1 rather than 0.9999…
		scale = math.round((s.UiScaleMin + steps * s.UiScaleStep) * 100) / 100
	end
	-- The shot camera keeps its saved mode only if the player chose it; a mode saved without that (the default of the
	-- time, written along with the other settings) gives way to today's default
	local chosen = flag(input.shotCameraChosen, false)
		and type(input.shotCamera) == "string"
		and table.find(SaveData.SHOT_CAMERA_MODES, input.shotCamera :: string) ~= nil
	return {
		music = share(input.music, default.music),
		sound = share(input.sound, default.sound),
		cameraGlide = flag(input.cameraGlide, default.cameraGlide),
		screenShake = flag(input.screenShake, default.screenShake),
		controlHints = flag(input.controlHints, default.controlHints),
		uiScale = scale,
		showStats = flag(input.showStats, default.showStats),
		shotCamera = if chosen then input.shotCamera :: string else default.shotCamera,
		shotCameraChosen = chosen,
	}
end

-- The settings to save: `settings` (this server's, already clean), plus any fields the stored record has that this
-- version doesn't know, from a newer server, so a player who visits an older server during an update doesn't lose
-- them. Only plain values, and at most MAX_KEPT_FIELDS of them. Never used on what a client sends.
function SaveData.keepUnknown(stored: unknown, settings: Settings): Settings
	if type(stored) ~= "table" then
		return settings
	end
	local known = SaveData.defaultSettings() :: any
	local merged = table.clone(settings) :: any
	local kept = 0
	for field, value in stored :: { [any]: any } do
		local plain = type(value) == "string" or type(value) == "boolean" or isNumber(value)
		if type(field) == "string" and known[field] == nil and plain and kept < MAX_KEPT_FIELDS then
			merged[field] = value
			kept += 1
		end
	end
	return merged
end

-- A record as loaded, nothing for a new player, turned into today's version. Fields this version doesn't know are
-- kept, so a newer server's data survives an older one.
function SaveData.migrate(raw: unknown): Record
	if type(raw) ~= "table" then
		return SaveData.new()
	end
	local record = table.clone(raw :: { [string]: any })
	record.settings = SaveData.cleanSettings(record.settings)
	record.version = math.max(if isNumber(record.version) then record.version else 0, SaveData.VERSION)
	return record :: any
end

return SaveData
