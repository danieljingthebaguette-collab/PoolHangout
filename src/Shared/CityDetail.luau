--!strict
-- Which of the city's buildings get the most detail (Client/Facade's hero facades): the ones that fill the most screen,
-- in the opening's flight (IntroPath.coverage) or from the deck, where players stand. Pure, so Lune can check the
-- choice (tests/citydetail.spec.luau), and the same on every screen.
--
-- Three tiers of detail (Config.City.Hero): heroes get recessed windows between piers and spandrels, storefronts,
-- roof plant and parapets; the rest of the near ring keeps its bands, fins and crowns; the mid, far and horizon rings
-- stay simple boxes the haze softens.

local CityLayout = require("./CityLayout")
local Config = require("./Config")
local IntroPath = require("./IntroPath")

local CityDetail = {}

local heroes: { [number]: boolean }? = nil

-- How much of the screen's height a building fills seen from the deck's centre at eye height, whichever way you look
function CityDetail.deckShare(b: CityLayout.Building): number
	local cx, cz = CityLayout.centre()
	local eye = Config.Lodge.FloorTop + 5
	local dx, dy, dz = b.x - cx, CityLayout.streetY() + b.height / 2 - eye, b.z - cz
	local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
	local radius = 0.5 * math.sqrt(b.width * b.width + b.depth * b.depth + b.height * b.height)
	return 2 * math.asin(math.min(radius / distance, 1)) / math.rad(Config.City.Hero.FieldOfView)
end

-- The hero buildings, by their index in CityLayout.buildings(): any but the horizon ring's that fills at least
-- FlightShare of the screen in the flight or DeckShare from the deck, and lies wholly inside the merged square (so
-- it's drawn at every graphics level)
function CityDetail.heroes(): { [number]: boolean }
	if heroes then
		return heroes
	end
	local hero = Config.City.Hero
	local flight = IntroPath.coverage(hero.Samples, hero.FieldOfView, hero.Aspect)
	local cx, cz = CityLayout.centre()
	local reach = Config.City.MergeReach
	local chosen: { [number]: boolean } = {}
	for i, b in CityLayout.buildings() do
		if b.tier == "horizon" then
			continue
		end
		local outer = math.max(math.abs(b.x - cx) + b.width / 2, math.abs(b.z - cz) + b.depth / 2)
		if outer > reach then
			continue
		end
		if (flight[i] or 0) >= hero.FlightShare or CityDetail.deckShare(b) >= hero.DeckShare then
			chosen[i] = true
		end
	end
	heroes = chosen
	return chosen
end

return CityDetail
