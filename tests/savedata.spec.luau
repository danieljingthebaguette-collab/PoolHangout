--!strict
local Config = require("../src/Shared/Config")
local SaveData = require("../src/Shared/SaveData")

return function(test, check)
	test("a new player gets today's version with the default settings", function()
		local record = SaveData.migrate(nil)
		check.equal(record.version, SaveData.VERSION)
		check.equal(record.settings.sound, Config.Settings.Sound)
		check.equal(record.settings.cameraGlide, Config.Settings.CameraGlide)
	end)

	test("settings from a client are kept in range, and anything wrong goes back to its default", function()
		local clean = SaveData.cleanSettings({
			music = 2,
			sound = -1,
			cameraGlide = "yes",
			screenShake = false,
			controlHints = false,
			uiScale = 0.93,
			showStats = true,
		})
		check.equal(clean.music, 1, "music past 1")
		check.equal(clean.sound, 0, "sound under 0")
		check.equal(clean.cameraGlide, Config.Settings.CameraGlide, "not a boolean")
		check.equal(clean.screenShake, false)
		check.equal(clean.controlHints, false)
		check.equal(clean.uiScale, 0.95, "UI scale on its nearest step")
		check.equal(clean.showStats, true)
		check.equal(SaveData.cleanSettings({ uiScale = 1 }).uiScale, 1, "1 stays exactly 1")
		check.equal(SaveData.cleanSettings({ uiScale = 9 }).uiScale, Config.Settings.UiScaleMax, "past the top")
		check.equal(SaveData.cleanSettings({ music = 0 / 0 }).music, Config.Settings.Music, "NaN")
		check.equal(SaveData.cleanSettings("junk").sound, Config.Settings.Sound, "not a table")
	end)

	test("an old or damaged record is brought up to date, keeping fields this version doesn't know", function()
		local record = SaveData.migrate({ settings = { music = 0.2 }, coins = 40 }) :: any
		check.equal(record.version, SaveData.VERSION, "no version counts as older")
		check.equal(record.settings.music, 0.2)
		check.equal(record.settings.sound, Config.Settings.Sound, "missing settings get defaults")
		check.equal(record.coins, 40, "unknown fields are kept")
		check.equal((SaveData.migrate({ version = 99 }) :: any).version, 99, "a newer record keeps its version")
	end)

	test("the shot camera: the default until a player chooses, then their choice; only the three modes", function()
		check.equal(Config.Settings.ShotCamera, "cinematic", "the intended default")
		local fresh = SaveData.migrate(nil)
		check.equal(fresh.settings.shotCamera, "cinematic", "a new player")
		check.equal(fresh.settings.shotCameraChosen, false)
		local old = SaveData.migrate({ version = 1, settings = { music = 0.3, cameraGlide = false } })
		check.equal(old.settings.shotCamera, Config.Settings.ShotCamera, "a record saved before the setting existed")
		check.equal(old.settings.music, 0.3, "the rest is untouched")
		check.equal(old.settings.cameraGlide, false)
		-- Saved while Classic was the default, written along with the other settings but never chosen: today's default
		local inherited = SaveData.migrate({ version = 1, settings = { shotCamera = "classic" } })
		check.equal(inherited.settings.shotCamera, "cinematic", "an inherited Classic gives way to the default")
		check.equal(inherited.settings.shotCameraChosen, false)
		-- Chosen on purpose: kept, every mode, Classic included
		for _, mode in SaveData.SHOT_CAMERA_MODES do
			local s = SaveData.cleanSettings({ shotCamera = mode, shotCameraChosen = true })
			check.equal(s.shotCamera, mode, mode .. " chosen")
			check.equal(s.shotCameraChosen, true)
		end
		local kept = SaveData.migrate({ version = 1, settings = { shotCamera = "classic", shotCameraChosen = true } })
		check.equal(kept.settings.shotCamera, "classic", "a chosen Classic survives loading")
		check.equal(
			SaveData.cleanSettings({ shotCamera = "fly", shotCameraChosen = true }).shotCamera,
			Config.Settings.ShotCamera,
			"unknown mode"
		)
		check.equal(
			SaveData.cleanSettings({ shotCamera = "fly", shotCameraChosen = true }).shotCameraChosen,
			false,
			"an unknown mode isn't a choice"
		)
		check.equal(
			SaveData.cleanSettings({ shotCamera = 3, shotCameraChosen = true }).shotCamera,
			Config.Settings.ShotCamera,
			"not a string"
		)
		check.equal(
			SaveData.cleanSettings({ shotCamera = "reduced", shotCameraChosen = "yes" }).shotCamera,
			"cinematic",
			"the flag must be true"
		)
	end)

	test("saving keeps settings a newer server added, but never what a client sends", function()
		local mine = SaveData.cleanSettings({ music = 0.4, shotCamera = "reduced", shotCameraChosen = true })
		local stored = { music = 0.9, shotCamera = "cinematic", futureToggle = true, futureLevel = 3, futureName = "x" }
		local saved = SaveData.keepUnknown(stored, mine) :: any
		check.equal(saved.music, 0.4, "this server's value wins for a field it knows")
		check.equal(saved.shotCamera, "reduced")
		check.equal(saved.futureToggle, true, "a newer server's field survives")
		check.equal(saved.futureLevel, 3)
		check.equal(saved.futureName, "x")
		local nested = SaveData.keepUnknown({ blob = { 1, 2, 3 }, bad = 0 / 0 }, mine) :: any
		check.equal(nested.blob, nil, "only plain values")
		check.equal(nested.bad, nil, "no NaN")
		local many = {}
		for i = 1, 100 do
			many["f" .. i] = i
		end
		local count = 0
		for field in SaveData.keepUnknown(many, mine) :: any do
			if string.sub(field, 1, 1) == "f" and tonumber(string.sub(field, 2)) then
				count += 1
			end
		end
		check.truthy(count <= 32, "capped")
		check.equal(
			(SaveData.cleanSettings({ futureToggle = true }) :: any).futureToggle,
			nil,
			"a client can't add fields"
		)
		check.equal(SaveData.keepUnknown(nil, mine), mine, "nothing stored")
	end)
end
