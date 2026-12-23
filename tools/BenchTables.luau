--!strict
-- How much server physics the busiest frame costs with every built table breaking at once (Config.Lodge.Built), the
-- worst case for the server: each table's Server/Balls steps Config.Shot.ServerStepsPerFrame physics steps a frame.
-- Lune (no native code here; a Studio server runs Simulate natively, about twice as fast).
--   lune run tools/BenchTables
local Config = require("../src/Shared/Config")
local Geometry = require("../src/Shared/Physics/Geometry")
local Simulate = require("../src/Shared/Physics/Simulate")

local layout = Geometry.build(Config.Table)
local tables = Config.Lodge.Built
local perFrame = Config.Shot.ServerStepsPerFrame

local function rack(): { Simulate.Ball }
	local balls = { { id = 0, x = layout.headLineX, y = 0, vx = 0, vy = 0 } }
	for id, spot in layout.rack do
		table.insert(balls, { id = id, x = spot.x, y = spot.y, vx = 0, vy = 0 })
	end
	return balls
end

local sims = {}
for i = 1, tables do
	sims[i] = Simulate.start(rack(), { dirX = 1, dirY = (i - 6) * 0.004, power = 1, isBreak = true })
end
local finished: { [number]: boolean } = {}
local worst, total, frames = 0, 0, 0
local running = true
while running do
	running = false
	local t0 = os.clock()
	for i, sim in sims do
		if not finished[i] then
			if Simulate.step(sim, perFrame) then
				finished[i] = true
			else
				running = true
			end
		end
	end
	local ms = (os.clock() - t0) * 1000
	worst = math.max(worst, ms)
	total += ms
	frames += 1
end
print(
	("%d tables breaking at once, %d steps a frame each: worst frame %.2f ms, mean %.2f ms over %d frames (Lune, not native)"):format(
		tables,
		perFrame,
		worst,
		total / frames,
		frames
	)
)
