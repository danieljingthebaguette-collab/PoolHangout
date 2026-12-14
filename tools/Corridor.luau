--!strict
-- Ranks the city's buildings by how much of the screen they fill: in the opening's flight (IntroPath.coverage) and
-- from the deck (its angular size seen from the deck's centre at eye height). Prints the counts above a few shares
-- and the top 25, for choosing Config.City.Hero thresholds. lune run tools/Corridor
local CityLayout = require("../src/Shared/CityLayout")
local Config = require("../src/Shared/Config")
local IntroPath = require("../src/Shared/IntroPath")

local buildings = CityLayout.buildings()
local flight = IntroPath.coverage(400, 70, 16 / 9)
local street = CityLayout.streetY()
local cx, cz = CityLayout.centre()
local eye = Config.Lodge.FloorTop + 5
local rows = {}
for i, b in buildings do
	local dx, dy, dz = b.x - cx, street + b.height / 2 - eye, b.z - cz
	local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
	local radius = 0.5 * math.sqrt(b.width ^ 2 + b.depth ^ 2 + b.height ^ 2)
	local deck = 2 * math.asin(math.min(radius / distance, 1)) / math.rad(70)
	table.insert(rows, { i = i, b = b, flight = flight[i] or 0, deck = deck })
end
for _, cut in { 0.05, 0.1, 0.2, 0.4 } do
	local f, d = 0, 0
	for _, r in rows do
		f += if r.flight >= cut then 1 else 0
		d += if r.deck >= cut then 1 else 0
	end
	print(("share >= %.2f: flight %d, deck %d"):format(cut, f, d))
end
table.sort(rows, function(a, b)
	return a.flight > b.flight
end)
print(("%d buildings; top by flight:"):format(#buildings))
for n = 1, 25 do
	local r = rows[n]
	print(
		("%3d #%d %s %s x%.0f z%.0f h%.0f w%.0f flight %.2f deck %.2f"):format(
			n, r.i, r.b.tier, r.b.style, r.b.x, r.b.z, r.b.height, r.b.width, r.flight, r.deck
		)
	)
end
