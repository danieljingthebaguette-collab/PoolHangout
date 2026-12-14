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
local facades: { [number]: boolean }? = nil
local flightShares: { [number]: number }? = nil

local function flight(): { [number]: number }
	if not flightShares then
		local hero = Config.City.Hero
		flightShares = IntroPath.coverage(hero.Samples, hero.FieldOfView, hero.Aspect)
	end
	return flightShares :: { [number]: number }
end

local function inside(b: CityLayout.Building): boolean
	local cx, cz = CityLayout.centre()
	local outer = math.max(math.abs(b.x - cx) + b.width / 2, math.abs(b.z - cz) + b.depth / 2)
	return b.tier ~= "horizon" and outer <= Config.City.MergeReach
end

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
	local shares = flight()
	local chosen: { [number]: boolean } = {}
	for i, b in CityLayout.buildings() do
		if inside(b) and ((shares[i] or 0) >= hero.FlightShare or CityDetail.deckShare(b) >= hero.DeckShare) then
			chosen[i] = true
		end
	end
	heroes = chosen
	return chosen
end

-- The opening's street corridor, by index in CityLayout.roads().segments: the streets the flight passes low over
-- (within Config.Street.CorridorHeight of the street and CorridorReach of the street's centre line, at any sampled
-- moment). These get the full street kit (Client/Street)
function CityDetail.corridor(): { [number]: boolean }
	local street = Config.Street
	local streetY = CityLayout.streetY()
	local total = IntroPath.duration()
	local samples: { IntroPath.Point } = {}
	for n = 0, street.CorridorSamples do
		local p = IntroPath.at(total * n / street.CorridorSamples)
		if p.y - streetY <= street.CorridorHeight then
			table.insert(samples, p)
		end
	end
	local chosen: { [number]: boolean } = {}
	for i, s in CityLayout.roads().segments do
		local dx, dz = s.x2 - s.x1, s.z2 - s.z1
		local length2 = dx * dx + dz * dz
		for _, p in samples do
			local u = if length2 > 0 then math.clamp(((p.x - s.x1) * dx + (p.z - s.z1) * dz) / length2, 0, 1) else 0
			local qx, qz = s.x1 + dx * u - p.x, s.z1 + dz * u - p.z
			if qx * qx + qz * qz <= street.CorridorReach * street.CorridorReach then
				chosen[i] = true
				break
			end
		end
	end
	return chosen
end

-- The second tier, by index: buildings that aren't heroes but fill at least FacadeShare of the screen in the flight
-- or from the deck, inside the merged square and not in the horizon ring. They get the facade without its small
-- detail (Client/Facade)
function CityDetail.facades(): { [number]: boolean }
	if facades then
		return facades
	end
	local hero = Config.City.Hero
	local shares = flight()
	local top = CityDetail.heroes()
	local chosen: { [number]: boolean } = {}
	for i, b in CityLayout.buildings() do
		if
			not top[i]
			and inside(b)
			and ((shares[i] or 0) >= hero.FacadeShare or CityDetail.deckShare(b) >= hero.FacadeShare)
		then
			chosen[i] = true
		end
	end
	facades = chosen
	return chosen
end

return CityDetail
