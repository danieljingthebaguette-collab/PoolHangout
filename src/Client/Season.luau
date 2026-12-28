--!strict
-- Which season the rooftop and the city wear on this screen: "Christmas" (Config.Season.Theme, the default) or
-- "Standard", the plain city. The place itself never changes: every seasonal piece is made here, on this screen,
-- and taken away again by a switch. Christmas brings winter light (Theme.Winter), falling snow (Client/Snowfall),
-- the dressed deck (Client/ChristmasDeck), the snowy, lit city (Client/ChristmasCity's layers) and snow on the parked
-- cars. Standard builds the city exactly as before.
--
-- The server can switch every screen at once by setting Workspace's "Season" attribute; there's no switch by date.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local ChristmasCity = require(script.Parent.ChristmasCity)
local ChristmasDeck = require(script.Parent.ChristmasDeck)
local City = require(script.Parent.City)
local CityLife = require(script.Parent.CityLife)
local PremiumLook = require(script.Parent.PremiumLook)
local Snowfall = require(script.Parent.Snowfall)

local Season = {}

local SEASONS = { Christmas = true, Standard = true }
local LIGHTING_KEYS = {
	"ClockTime",
	"GeographicLatitude",
	"Brightness",
	"Ambient",
	"OutdoorAmbient",
	"ColorShift_Top",
	"EnvironmentDiffuseScale",
	"EnvironmentSpecularScale",
	"ExposureCompensation",
	"ShadowSoftness",
}

local current: string? = nil
local started = false
-- What the winter light replaced, to put back on a switch to Standard: each object's properties by name
local saved: { { target: Instance, values: { [string]: any } } } = {}

local function remember(target: Instance?, values: { [string]: any })
	if not target then
		return
	end
	local before = {}
	for key, value in values do
		local ok, problem = pcall(function()
			before[key] = (target :: any)[key];
			(target :: any)[key] = value
		end)
		if not ok then
			warn("Season: " .. target.Name .. "." .. key .. " not set: " .. tostring(problem))
		end
	end
	table.insert(saved, { target = target, values = before })
end

local function winterLight()
	local winter = Theme.Winter
	local lighting = {}
	for _, key in LIGHTING_KEYS do
		lighting[key] = (winter :: any)[key]
	end
	remember(Lighting, lighting)
	remember(Lighting:FindFirstChildOfClass("Atmosphere"), winter.Atmosphere)
	remember(Lighting:FindFirstChildOfClass("BloomEffect"), winter.Bloom)
	remember(Lighting:FindFirstChildOfClass("SunRaysEffect"), winter.SunRays)
	remember(Lighting:FindFirstChildOfClass("ColorCorrectionEffect"), winter.Grade)
	remember(workspace.Terrain:FindFirstChildOfClass("Clouds"), winter.Clouds)
	remember(
		Lighting:FindFirstChildOfClass("Sky"),
		{ SunAngularSize = winter.SunAngularSize, StarCount = winter.StarCount }
	)
	remember(workspace, { GlobalWind = winter.Wind })
	-- The winter-sunset skybox and the thinner haze it allows, once its images are uploaded
	local skybox = winter.Skybox
	if skybox then
		remember(Lighting:FindFirstChildOfClass("Sky"), skybox)
		remember(Lighting:FindFirstChildOfClass("Atmosphere"), winter.SkyAtmosphere)
	end
end

-- The premium environment's light over the season's (Client/PremiumLook), remembered like the season's own
local function premiumLight(name: string)
	local over = PremiumLook.light(name)
	if not over then
		return
	end
	local targets: { [string]: Instance? } = {
		Lighting = Lighting,
		Atmosphere = Lighting:FindFirstChildOfClass("Atmosphere"),
		Bloom = Lighting:FindFirstChildOfClass("BloomEffect"),
		Grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect"),
		Clouds = workspace.Terrain:FindFirstChildOfClass("Clouds"),
		Sky = Lighting:FindFirstChildOfClass("Sky"),
	}
	for key, values in over do
		remember(targets[key], values)
	end
end

local function light(name: string)
	if name == "Christmas" then
		winterLight()
	end
	premiumLight(name)
end

local function restoreLight()
	for n = #saved, 1, -1 do
		local entry = saved[n]
		if entry.target.Parent or entry.target == workspace then
			for key, value in entry.values do
				(entry.target :: any)[key] = value
			end
		end
	end
	table.clear(saved)
end

-- The season this screen should wear
function Season.wanted(): string
	local chosen = workspace:GetAttribute("Season")
	if type(chosen) == "string" and SEASONS[chosen] then
		return chosen
	end
	return if SEASONS[Config.Season.Theme] then Config.Season.Theme else "Standard"
end

-- The season on this screen now
function Season.current(): string?
	return current
end

local function apply(name: string)
	current = name
	light(name)
	PremiumLook.setSeason(name)
	if name == "Christmas" then
		Snowfall.start()
		ChristmasDeck.start()
		City.start({
			palette = Theme.Winter.City,
			litWindowChance = Config.Season.LitWindowChance,
			layers = ChristmasCity.layers(),
			christmas = true,
		})
		CityLife.start(Theme.Winter.Snow)
	else
		City.start()
		CityLife.start()
	end
end

local function clear()
	PremiumLook.setSeason(nil)
	Snowfall.stop()
	ChristmasDeck.stop()
	CityLife.stop()
	City.stop()
	restoreLight()
	current = nil
end

-- Changes this screen's season: everything seasonal is taken away and the city built again in the new one
function Season.switch(name: string)
	if not SEASONS[name] or name == current then
		return
	end
	clear()
	apply(name)
end

-- Starts the season Workspace or Config asks for, once the rooftop is in the place, and follows the server's switch
function Season.start()
	if started or not workspace:FindFirstChild("Rooftop") then
		return
	end
	started = true
	-- No moon in either season, whatever the place's Sky holds (its default moon rose opposite the sunset)
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		sky.MoonAngularSize = Theme.Sunset.MoonAngularSize
	end
	-- The premium environment first, so the season's dressing (snow on the furniture's tops) sits on its parts; its
	-- switch lays the light over this season's again
	PremiumLook.start(function()
		local name = current
		if name then
			-- Built again whole, so the season's pieces (the garlands, the snow) take the look on or off too
			clear()
			apply(name)
		end
	end)
	apply(Season.wanted())
	workspace:GetAttributeChangedSignal("Season"):Connect(function()
		Season.switch(Season.wanted())
	end)
end

-- The table's view is on or off: the near snow stops while it's on
function Season.setTableView(on: boolean)
	if current == "Christmas" then
		Snowfall.setTableView(on)
	end
end

return Season
