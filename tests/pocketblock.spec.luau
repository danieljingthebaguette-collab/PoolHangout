--!strict
-- Pocket Block's lid is a rail across a pocket's mouth. On a corner pocket it cuts across the corner at 45°, so it
-- reaches farther onto the felt than the pockets do; the simulation must check balls that far in, or they sink into
-- the lid before it is seen (0.055 studs before this was fixed) and come off it on the wrong line.
local Config = require("../src/Shared/Config")
local Geometry = require("../src/Shared/Physics/Geometry")
local Simulate = require("../src/Shared/Physics/Simulate")

local T, P = Config.Table, Config.Physics
local RADIUS = T.BallRadius
local SPEEDS = { 5.25, 12.5, 25, 37.5, 62.5 } -- the softest shot, mid, full, Power Shot's 150%, the break
local CORNERS, SIDES = { 1, 3, 4, 6 }, { 2, 5 }

local function segDist(px: number, py: number, rail: Geometry.Rail): number
	local ex, ey = rail.bx - rail.ax, rail.by - rail.ay
	local t = math.clamp(((px - rail.ax) * ex + (py - rail.ay) * ey) / (ex * ex + ey * ey), 0, 1)
	local dx, dy = px - (rail.ax + ex * t), py - (rail.ay + ey * t)
	return math.sqrt(dx * dx + dy * dy)
end

type Result = {
	minDist: number, -- closest the ball's center came to the lid
	offset: number?, -- distance from the ideal mirror-reflected line just after the bounce
	firstKind: string?,
	dropped: boolean,
	sim: Simulate.Sim,
}

-- A lone cue ball that touches the lid over `pocket` at `along` studs from the lid's middle, coming in `angle` degrees
-- off the lid's normal, at `speed`. `effects` defaults to the lid alone.
local function lidShot(pocket: number, angle: number, along: number, speed: number, effects: Simulate.Effects?): Result
	local lid = Geometry.lid(T, pocket)
	local lx, ly = lid.bx - lid.ax, lid.by - lid.ay
	local len = math.sqrt(lx * lx + ly * ly)
	lx, ly = lx / len, ly / len
	local nx, ny = -ly, lx
	local mx, my = (lid.ax + lid.bx) / 2, (lid.ay + lid.by) / 2
	if nx * -mx + ny * -my < 0 then
		nx, ny = -nx, -ny -- the normal points onto the table
	end
	local cx, cy = mx + lx * along + nx * RADIUS, my + ly * along + ny * RADIUS -- center at the moment of contact
	local c, s = math.cos(math.rad(angle)), math.sin(math.rad(angle))
	local dx, dy = -(nx * c - ny * s), -(ny * c + nx * s)
	local into = -(dx * nx + dy * ny)
	local ox, oy = dx + 2 * into * nx, dy + 2 * into * ny
	local sim = Simulate.start(
		{ { id = 0, x = cx - dx * 1.2, y = cy - dy * 1.2, vx = 0, vy = 0 } },
		{ dirX = dx, dirY = dy, power = 1, speed = speed },
		nil,
		effects or { blocked = { pocket } }
	)
	local result: Result = { minDist = math.huge, dropped = false, sim = sim }
	while not Simulate.step(sim, 1) do
		local ball = sim.balls[1]
		if not ball.pocket then
			result.minDist = math.min(result.minDist, segDist(ball.x, ball.y, lid))
		end
		if not result.firstKind and #sim.events > 0 then
			result.firstKind = sim.events[1].kind
			result.offset = math.abs((ball.x - cx) * oy - (ball.y - cy) * ox)
		end
	end
	result.dropped = sim.balls[1].pocket ~= nil
	return result
end

local function halfLength(pocket: number): number
	local lid = Geometry.lid(T, pocket)
	return math.sqrt((lid.bx - lid.ax) ^ 2 + (lid.by - lid.ay) ^ 2) / 2
end

return function(test, check)
	local function checkLid(pocket: number, angles: { number })
		local reach = (halfLength(pocket) - RADIUS) * 0.9
		for _, angle in angles do
			for _, speed in SPEEDS do
				for _, along in { -reach, 0, reach } do
					local r = lidShot(pocket, angle, along, speed)
					local at = `pocket {pocket}, {angle}°, {speed} st/s, {along}`
					check.equal(r.firstKind, "rail", at .. ": the lid is hit first")
					check.truthy(r.minDist > RADIUS - 1e-9, `{at}: {RADIUS - r.minDist} studs into the lid`)
					check.truthy((r.offset :: number) < 1e-9, `{at}: rebound {r.offset} off the mirror line`)
					check.truthy(r.sim.balls[1].pocket ~= pocket, at .. ": never drops through the lid")
				end
			end
		end
	end

	test(
		"a ball hitting any blocked corner pocket's lid head-on never enters it and comes off on the mirror line",
		function()
			for _, pocket in CORNERS do
				checkLid(pocket, { 0 })
			end
		end
	)

	test("glancing hits on the corner lids, from both sides, don't enter them either", function()
		for _, pocket in CORNERS do
			checkLid(pocket, { 20, -20, 40, -40, 60, -60 })
		end
	end)

	test("both side pockets' lids, head-on and glancing", function()
		for _, pocket in SIDES do
			checkLid(pocket, { 0, 30, -30, 60, -60 })
		end
	end)

	test("a head-on hit on a corner lid comes straight back, keeping RailBounce of its speed (softest shot)", function()
		for _, pocket in CORNERS do
			local lid = Geometry.lid(T, pocket)
			local nx, ny = -(lid.by - lid.ay), lid.bx - lid.ax
			local len = math.sqrt(nx * nx + ny * ny)
			nx, ny = nx / len, ny / len
			if nx * -lid.ax + ny * -lid.ay < 0 then
				nx, ny = -nx, -ny
			end
			local r = lidShot(pocket, 0, 0, 5.25)
			local event = r.sim.events[1]
			check.equal(event.kind, "rail")
			local into = 5.25 - P.RollingSlowdown * event.time -- speed when it reached the lid
			check.near(event.speed, into, 0.05, `pocket {pocket}: speed into the lid`)
			-- Where it stopped: straight back out along the lid's normal, from the lid's middle
			local ball = r.sim.balls[1]
			check.truthy(not ball.pocket)
			local px, py = ball.x - (lid.ax + lid.bx) / 2, ball.y - (lid.ay + lid.by) / 2
			check.near(px * ny - py * nx, 0, 1e-9, `pocket {pocket}: came back along the normal`)
			-- Rolling out at RailBounce × its speed in, it stops (out²)/(2·slowdown) from the contact point
			local out = into * P.RailBounce
			check.near(
				px * nx + py * ny - RADIUS,
				out * out / (2 * P.RollingSlowdown),
				0.05,
				`pocket {pocket}: distance`
			)
		end
	end)

	test("unblocked pockets are untouched: the same shots drop, and a lid elsewhere changes nothing", function()
		for _, pocket in CORNERS do
			for _, speed in SPEEDS do
				local plain = lidShot(pocket, 0, 0, speed, {})
				check.truthy(plain.dropped, `pocket {pocket} open at {speed}: drops`)
				check.equal(plain.sim.balls[1].pocket, pocket)
				-- A lid on the opposite corner: every ball's path to this pocket is bit-identical
				local other = if pocket == 1 then 6 elseif pocket == 6 then 1 elseif pocket == 3 then 4 else 3
				local elsewhere = lidShot(pocket, 0, 0, speed, { blocked = { other } })
				check.equal(elsewhere.sim.balls[1].pocket, pocket)
				check.equal(elsewhere.sim.balls[1].x, plain.sim.balls[1].x)
				check.equal(elsewhere.sim.balls[1].y, plain.sim.balls[1].y)
				check.equal(elsewhere.sim.steps, plain.sim.steps)
			end
		end
	end)

	test("a side pocket's lid leaves every other shot bit-identical", function()
		for _, angle in { 0, 40 } do
			local plain = lidShot(6, angle, 0, 25, {})
			local sideLid = lidShot(6, angle, 0, 25, { blocked = { 2 } })
			check.equal(sideLid.sim.balls[1].x, plain.sim.balls[1].x)
			check.equal(sideLid.sim.balls[1].y, plain.sim.balls[1].y)
			check.equal(sideLid.sim.balls[1].pocket, plain.sim.balls[1].pocket)
		end
	end)

	test("lid shots are deterministic", function()
		for _, pocket in { 1, 2, 6 } do
			local a = lidShot(pocket, 40, 0.05, 37.5)
			local b = lidShot(pocket, 40, 0.05, 37.5)
			check.equal(a.sim.balls[1].x, b.sim.balls[1].x)
			check.equal(a.sim.balls[1].y, b.sim.balls[1].y)
			check.equal(a.sim.steps, b.sim.steps)
			check.equal(#a.sim.events, #b.sim.events)
		end
	end)
end
