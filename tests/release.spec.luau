--!strict
-- The release profile (docs/RELEASE.md): everything that could reach a public server and shouldn't, listed by name.
--     lune run tests/run release            development: the flags may be on, but each one is known and gated
--     lune run tests/run release RELEASE    release: fails, naming every blocker, until the launch flags are flipped
-- RELEASE=1 in the environment does the same, for the whole suite.
local process = require("@lune/process")
local Config = require("../src/Shared/Config")

type Finding = { flag: string, why: string }
type Profile = { blockers: { Finding }, studioOnly: { Finding }, decisions: { Finding } }

local RELEASE = table.find(process.args, "RELEASE") ~= nil or process.env.RELEASE == "1"

-- Every key of Config.Debug, and how it's kept from public players: "live" through PhysicsTestAccess.canTest, which
-- PhysicsTestLive opens to the place's owner; "studio" behind RunService:IsStudio(); "data" is only numbers. A new key
-- fails the test below until it's added here with its gate.
local DEBUG: { [string]: "live" | "studio" | "data" } = {
	PhysicsTestLive = "live",
	PhysicsTest = "live",
	Coach = "live",
	TestCoins = "live",
	SoloTables = "studio",
	LightClients = "studio",
	TutorialCourse = "studio",
	PersistRepeatsInStudio = "studio",
	LogShots = "studio",
	TestStore = "studio",
	GroupLookupRetrySeconds = "data",
	TestSliders = "data",
}

local function profile(config: any): Profile
	local debugFlags = config.Debug
	local found: Profile = { blockers = {}, studioOnly = {}, decisions = {} }
	local function add(list: { Finding }, flag: string, why: string)
		table.insert(list, { flag = flag, why = why })
	end
	-- The owner's tools work in a published server only while both of these are on (PhysicsTestAccess.canTest)
	if debugFlags.PhysicsTest and debugFlags.PhysicsTestLive then
		add(found.blockers, "Debug.PhysicsTestLive", "the owner's test panel, live sliders and Give buttons work in public servers")
		if debugFlags.Coach then
			add(found.blockers, "Debug.Coach", "Coach plays outside the tutorial, for the owner (off with PhysicsTestLive)")
		end
		if debugFlags.TestCoins > 0 then
			add(found.blockers, "Debug.TestCoins", "the owner can ask for test Coins, on a session that is not saving (off with PhysicsTestLive)")
		end
		if config.Abilities.DevOnly and #config.Abilities.Dev > 0 then
			add(found.blockers, "Abilities.Dev", "the owner can use development abilities (off with PhysicsTestLive)")
		end
	end
	if not config.Abilities.DevOnly then
		add(found.blockers, "Abilities.DevOnly", "development abilities work for every player")
	end
	for _, id in config.Abilities.Dev do
		if table.find(config.Items.List, id) then
			add(found.blockers, "Items.List", `the item bar gives the development ability {id}`)
		end
	end
	-- Test leftovers. They do nothing outside Studio, but a release build shouldn't carry them
	if debugFlags.LightClients then
		add(found.blockers, "Debug.LightClients", "left on after a multi-client test")
	end
	if debugFlags.TutorialCourse ~= nil then
		add(found.blockers, "Debug.TutorialCourse", "left set after a tutorial test")
	end
	-- This one must stay ON: off, a Studio playtest reads and writes real players' records
	if not debugFlags.TestStore then
		add(found.blockers, "Debug.TestStore", "off: Studio playtests would touch real records")
	else
		add(found.studioOnly, "Debug.TestStore", "Studio saves in memory; keep it on")
	end
	for _, flag in { "PersistRepeatsInStudio", "SoloTables", "LogShots" } do
		if debugFlags[flag] then
			add(found.studioOnly, "Debug." .. flag, "does nothing outside Studio")
		end
	end
	-- Not leaks: launch choices that are Daniel's (docs/RELEASE_BLOCKERS.md)
	if config.Tutorial.TestersOnly then
		add(found.decisions, "Tutorial.TestersOnly", "on: no new player gets the tutorial")
	end
	if not config.Progress.Coins.PersistRepeats then
		add(found.decisions, "Progress.Coins.PersistRepeats", "off: changing servers resets the repeat rule")
	end
	if not (config.Progress.Coins.PersistForfeits or config.Progress.Coins.PersistRepeats) then
		add(found.decisions, "Progress.Coins.PersistForfeits", "off: changing servers resets the forfeit cap")
	end
	if not config.Data.Analytics then
		add(found.decisions, "Data.Analytics", "off: nothing shows where new players stop")
	end
	return found
end

local function names(list: { Finding }): string
	local out = {}
	for _, finding in list do
		table.insert(out, `\n      {finding.flag}: {finding.why}`)
	end
	return table.concat(out)
end

local function has(list: { Finding }, flag: string): boolean
	for _, finding in list do
		if finding.flag == flag then
			return true
		end
	end
	return false
end

-- A deep copy of Config with changes, so nothing here edits the shared one
local function with(change: (any) -> ()): any
	local function copy(value: any): any
		if type(value) ~= "table" then
			return value
		end
		local out = {}
		for key, each in value do
			out[key] = copy(each)
		end
		return out
	end
	local config = copy(Config)
	change(config)
	return config
end

-- Every script in src/, by path, its comments blanked out; nil where files can't be read (tools/StudioTests.sh)
local function sources(): { [string]: { string } }?
	local ok, fs: any = pcall(function()
		return require("@lune/fs") :: any
	end)
	if not ok then
		return nil
	end
	local out = {}
	local function collect(dir: string)
		for _, name in fs.readDir(dir) do
			local path = dir .. "/" .. name
			if fs.isDir(path) then
				collect(path)
			elseif name:sub(-5) == ".luau" then
				local lines = {}
				for line in (fs.readFile(path):gsub("\r", "") .. "\n"):gmatch("(.-)\n") do
					table.insert(lines, (line:gsub("%-%-.*$", "")))
				end
				out[path] = lines
			end
		end
	end
	collect("src")
	return out
end

-- Whether `gate` is on line `at` or within the 4 lines before it
local function gated(lines: { string }, at: number, gate: string): boolean
	for i = math.max(1, at - 4), at do
		if lines[i]:find(gate, 1, true) then
			return true
		end
	end
	return false
end

return function(test, check)
	test("every Config.Debug flag is classified", function()
		for key in Config.Debug :: any do
			check.truthy(DEBUG[key], `Config.Debug.{key} isn't in this spec's DEBUG list: add it with its gate`)
		end
	end)

	test("the profile names each thing that would reach a public server", function()
		local flags = {
			["Debug.PhysicsTestLive"] = function() end,
			["Debug.Coach"] = function() end,
			["Debug.TestCoins"] = function() end,
			["Abilities.Dev"] = function() end,
			["Abilities.DevOnly"] = function(c: any)
				c.Abilities.DevOnly = false
			end,
			["Items.List"] = function(c: any)
				table.insert(c.Items.List, "vortex")
			end,
			["Debug.LightClients"] = function(c: any)
				c.Debug.LightClients = true
			end,
			["Debug.TutorialCourse"] = function(c: any)
				c.Debug.TutorialCourse = "abilities"
			end,
			["Debug.TestStore"] = function(c: any)
				c.Debug.TestStore = false
			end,
		}
		for flag, change in flags do
			local config = with(function(c)
				c.Debug.PhysicsTestLive = true
				change(c)
			end)
			check.truthy(has(profile(config).blockers, flag), `{flag} wasn't reported`)
		end
	end)

	test("turning PhysicsTestLive off clears every blocker", function()
		local found = profile(with(function(c)
			c.Debug.PhysicsTestLive = false
		end))
		check.equal(#found.blockers, 0, "still blocking:" .. names(found.blockers))
	end)

	test("Studio-only flags are only read behind IsStudio, and testers' ones behind canTest", function()
		local files = sources()
		if not files then
			return
		end
		local reads: { [string]: number } = {}
		for path, lines in files do
			for i, line in lines do
				for flag in line:gmatch("Config%.Debug%.(%w+)") do
					reads[flag] = (reads[flag] or 0) + 1
					if DEBUG[flag] == "studio" then
						check.truthy(gated(lines, i, "IsStudio()"), `{path}:{i} reads {flag} with no IsStudio() check`)
					elseif flag == "TestCoins" then
						check.truthy(gated(lines, i, "canTest("), `{path}:{i} reads TestCoins with no canTest check`)
					end
				end
				check.truthy(not line:find("Config.Debug[", 1, true), `{path}:{i} reads a Debug flag by a computed name`)
				if line:find('"LightTest"', 1, true) then
					check.truthy(gated(lines, i, "IsStudio()"), `{path}:{i} reads LightTest with no IsStudio() check`)
				end
			end
		end
		for flag, kind in DEBUG do
			if kind ~= "data" then
				check.truthy(reads[flag], `nothing in src/ reads Config.Debug.{flag}: the scan or this list is out of date`)
			end
		end
	end)

	test("outside Studio, canTest is closed while PhysicsTestLive is off, and Coach waits for it", function()
		local files = sources()
		if not files then
			return
		end
		local access = table.concat(files["src/Shared/PhysicsTestAccess.luau"], "\n")
		local live = access:find("if not Config%.Debug%.PhysicsTestLive then%s+return false")
		local owner = access:find("game.CreatorType", 1, true)
		check.truthy(live and owner and live < owner, "canTest must refuse before it looks at who owns the place")
		-- Only TableService seats Coach at a normal table, and only for a tester
		for path, lines in files do
			for i, line in lines do
				if line:find("spawnCoach(", 1, true) and not line:find("function", 1, true) then
					check.truthy(
						path:find("TutorialService", 1, true) or gated(lines, i, "canTest("),
						`{path}:{i} spawns Coach with no canTest check`
					)
				end
			end
		end
	end)

	if RELEASE then
		test("RELEASE: nothing development-only reaches a public server", function()
			local found = profile(Config)
			print("release profile, Daniel's choices still open:" .. names(found.decisions))
			print("release profile, on in Studio only:" .. names(found.studioOnly))
			check.equal(#found.blockers, 0, "not ready to release:" .. names(found.blockers) .. "\n   ")
		end)
	end
end
