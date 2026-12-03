--!strict
-- Cue ball spin, Approach A (GAME_SPEC: Spin): the extra slip from the contact point turns into speed through cloth
-- friction. A shot with no spin must play exactly as before; spin must change things smoothly from zero, never jump.
local Config = require("../src/Shared/Config")
local Geometry = require("../src/Shared/Physics/Geometry")
local Simulate = require("../src/Shared/Physics/Simulate")
local TableFlow = require("../src/Shared/Rules/TableFlow")

local R = Config.Table.BallRadius
local params = { Table = Config.Table, Physics = Config.Physics }
local layout = Geometry.build(Config.Table)

local function ball(id: number, x: number, y: number): Simulate.Ball
	return { id = id, x = x, y = y, vx = 0, vy = 0 }
end

local function shot(dirX: number, dirY: number, power: number, top: number?): Simulate.Shot
	local l = math.sqrt(dirX * dirX + dirY * dirY)
	return { dirX = dirX / l, dirY = dirY / l, power = power, spinTop = top }
end

local function run(balls: { Simulate.Ball }, s: Simulate.Shot, effects: Simulate.Effects?): Simulate.Sim
	return Simulate.run(balls, s, params, effects)
end

local function find(sim: Simulate.Sim, id: number): Simulate.Ball
	for _, b in sim.balls do
		if b.id == id then
			return b
		end
	end
	error("no ball " .. id)
end

-- A straight full hit into corner pocket 6 at (8, 4), so the object ball drops and never comes back to meet the cue
-- ball: object ball at (2, 1), cue ball `distance` studs behind it on the same line
local UX, UY = 2 / math.sqrt(5), 1 / math.sqrt(5)
local OBJECT_X, OBJECT_Y = 2, 1
local function straight(distance: number, power: number, top: number?): Simulate.Sim
	return run(
		{ ball(0, OBJECT_X - distance * UX, OBJECT_Y - distance * UY), ball(1, OBJECT_X, OBJECT_Y) },
		shot(UX, UY, power, top)
	)
end

-- How far along the shot's line the cue ball ended, from where it touched the object ball: 0 is stopping dead,
-- more is following through, less (negative) is drawing back
local function along(sim: Simulate.Sim): number
	local cue = find(sim, 0)
	local cx, cy = OBJECT_X - 2 * R * UX, OBJECT_Y - 2 * R * UY
	return (cue.x - cx) * UX + (cue.y - cy) * UY
end

return function(test, check)
	test("no spin set and a spin of 0 run exactly the same, with no spin state", function()
		local a = straight(4, 0.6, nil)
		local b = straight(4, 0.6, 0)
		check.equal(a.spinning, false)
		check.equal(b.spinning, false)
		for i, x in a.balls do
			check.equal(b.balls[i].x, x.x, "x of ball " .. x.id)
			check.equal(b.balls[i].y, x.y, "y of ball " .. x.id)
		end
		check.equal(a.steps, b.steps)
	end)

	test("with no spin a full hit still stops the cue ball almost dead, and the object ball drops", function()
		local sim = straight(4, 0.6)
		check.truthy(math.abs(along(sim)) < 0.25, "near the contact point: " .. along(sim))
		check.equal(find(sim, 1).pocket, 6, "the object ball went in")
	end)

	test("topspin follows through and backspin draws back after a full hit", function()
		for _, power in { 0.4, 0.7, 1 } do
			local neutral = along(straight(3, power))
			local follow = along(straight(3, power, 0.5))
			local draw = along(straight(3, power, -0.5))
			check.truthy(
				follow > neutral + 0.5,
				("power %.1f: follow %.2f vs neutral %.2f"):format(power, follow, neutral)
			)
			check.truthy(draw < neutral - 0.5, ("power %.1f: draw %.2f vs neutral %.2f"):format(power, draw, neutral))
		end
	end)

	-- The engine's own step: a stopping cue ball's last position moves in steps of up to about 0.0004 studs as its
	-- speed changes (stop snapping and sub-step timing, from before spin existed; see the next test). Anything spin does
	-- smaller than that is lost in it, so continuity is judged against it.
	local ENGINE_STEP = 5e-4

	test(
		"continuity: shrinking offsets from either side change the shot less and less, with no jump at zero",
		function()
			local base = straight(3, 0.6)
			local baseCue = along(base)
			local baseObj = find(base, 1)
			for _, sign in { 1, -1 } do
				for _, size in { 0.1, 0.03, 0.01, 0.003, 0.001, 3e-4, 1e-4, 1e-5, 1e-6, 1e-8 } do
					local sim = straight(3, 0.6, sign * size)
					local dCue = along(sim) - baseCue
					check.equal(find(sim, 1).pocket, baseObj.pocket, "the object ball still drops")
					-- Never more than a fixed multiple of the offset, give or take the engine's own step: no jump
					check.truthy(
						math.abs(dCue) <= 40 * size + ENGINE_STEP,
						("offset %g: change %g too large for its size"):format(sign * size, dCue)
					)
					if size <= 1e-5 then
						-- Below the engine's step: exactly in proportion, and the way the spin goes (on with topspin, back
						-- with backspin)
						check.truthy(
							dCue * sign > 0,
							("offset %g: cue moved the other way (%g)"):format(sign * size, dCue)
						)
						check.truthy(
							math.abs(dCue) <= 0.5 * size,
							("offset %g: change %g not in proportion"):format(sign * size, dCue)
						)
					elseif size >= 0.01 then
						-- Big enough to beat the step: clearly the way the spin goes
						check.truthy(
							dCue * sign > 0,
							("offset %g: cue moved the other way (%g)"):format(sign * size, dCue)
						)
					end
				end
			end
		end
	)

	test("the engine's own step at the same scale, with no spin at all (for comparison)", function()
		-- Nudging the start speed instead of adding spin shows the same tiny step: it was there before spin
		local function cueAt(power: number): number
			return along(straight(3, power))
		end
		local base = cueAt(0.6)
		local step = cueAt(0.6 - 1e-4) - base
		check.truthy(math.abs(step) < ENGINE_STEP, ("the step is %g studs"):format(step))
		check.near(cueAt(0.6 - 1e-6) - base, -2.755e-7, 1e-9, "and far below it, plain proportion")
	end)

	test("draw fades with distance and grows with power", function()
		local function drawBack(distance: number, power: number): number
			return -along(straight(distance, power, -0.5))
		end
		local near, mid, far = drawBack(1.5, 0.6), drawBack(4, 0.6), drawBack(8, 0.6)
		check.truthy(near > mid and mid > far, ("by distance: %.2f, %.2f, %.2f"):format(near, mid, far))
		local soft, hard = drawBack(3, 0.3), drawBack(3, 0.9)
		check.truthy(hard > soft, ("by power: soft %.2f, hard %.2f"):format(soft, hard))
	end)

	test("on a cut, follow ends ahead of and draw behind where the cue ball goes with no spin", function()
		-- Object ball half a ball to the side: about a 30-degree cut
		local function cueAfter(top: number?): Simulate.Ball
			return find(run({ ball(0, -3, 0), ball(1, 0, R) }, shot(1, 0, 0.6, top)), 0)
		end
		local neutral, follow, draw = cueAfter(nil), cueAfter(0.5), cueAfter(-0.5)
		check.truthy(follow.x > neutral.x, ("follow x %.2f vs %.2f"):format(follow.x, neutral.x))
		check.truthy(draw.x < neutral.x, ("draw x %.2f vs %.2f"):format(draw.x, neutral.x))
	end)

	test("a mirrored shot gives a mirrored result", function()
		for _, top in { 0.5, -0.5, 0.2 } do
			local a = run({ ball(0, -3, 0.3), ball(1, 0, 0.6), ball(2, 2, -1) }, shot(1, 0.1, 0.7, top))
			local b = run({ ball(0, -3, -0.3), ball(1, 0, -0.6), ball(2, 2, 1) }, shot(1, -0.1, 0.7, top))
			for i, x in a.balls do
				check.near(b.balls[i].x, x.x, 1e-9, ("top %g ball %d x"):format(top, x.id))
				check.near(b.balls[i].y, -x.y, 1e-9, ("top %g ball %d y"):format(top, x.id))
			end
		end
	end)

	test(
		"cushions: spin left at impact pulls the rebound back toward the cushion; spin used up before it adds speed",
		function()
			-- Straight at the right-hand end cushion. Smaller final x means it came back farther.
			local function back(from: number, top: number?): number
				return find(run({ ball(0, from, 0) }, shot(1, 0, 0.3, top)), 0).x
			end
			-- Close to the cushion, topspin is still on when the ball arrives: coming back, that spin acts against the
			-- rebound (real cushions behave the same way), so it comes back less far
			check.truthy(
				back(7, 0.5) > back(7, nil),
				("close: topspin %.2f, no spin %.2f"):format(back(7, 0.5), back(7, nil))
			)
			-- From far away the cloth has turned the topspin into extra speed before the cushion, so it comes back farther
			check.truthy(
				back(0, 0.5) < back(0, nil),
				("far: topspin %.2f, no spin %.2f"):format(back(0, 0.5), back(0, nil))
			)
		end
	)

	test("the same spin shot always ends the same way", function()
		local a = run({ ball(0, -3, 0.2), ball(1, 0, 0), ball(2, 1, 1) }, shot(1, 0.05, 0.8, -0.4))
		local b = run({ ball(0, -3, 0.2), ball(1, 0, 0), ball(2, 1, 1) }, shot(1, 0.05, 0.8, -0.4))
		for i, x in a.balls do
			check.equal(b.balls[i].x, x.x)
			check.equal(b.balls[i].y, x.y)
		end
	end)

	test("breaks, scratches and items run cleanly with spin, and spin ends with the shot", function()
		local rack = { ball(0, layout.headLineX, 0) }
		for id, spot in layout.rack do
			table.insert(rack, ball(id, spot.x, spot.y))
		end
		local apex = layout.rack[1]
		local brk = run(
			rack,
			{ dirX = 1, dirY = apex.y / (apex.x - layout.headLineX), power = 1, isBreak = true, spinTop = -0.5 }
		)
		check.truthy(brk.done and brk.steps < Config.Physics.TimeCap / Config.Physics.TimeStep, "the break finished")
		for _, b in brk.balls do
			check.truthy(b.x == b.x and b.y == b.y, "no NaN")
			check.equal(b.sx, nil, "no spin left on ball " .. b.id)
		end
		-- A drawn cue ball straight into a corner pocket: it drops, and its spin goes with it
		local corner = layout.pockets[1]
		local scratch = run({ ball(0, corner.x * 0.6, corner.y * 0.6) }, shot(corner.x, corner.y, 0.5, -0.5))
		check.truthy(find(scratch, 0).pocket ~= nil, "the cue ball dropped")
		-- A frozen ball in the way acts as a cushion; spin still behaves
		local frozen = run({ ball(0, -3, 0), ball(1, 0, 0) }, shot(1, 0, 0.6, 0.5), { frozen = { 1 } })
		check.truthy(frozen.done and find(frozen, 1).x == 0, "the frozen ball stayed put")
	end)

	test("the server's spin check: inside the circle only, finite numbers only", function()
		local max = Config.Spin.MaxOffset
		check.equal(select(1, TableFlow.readSpin(nil, nil, max)), 0, "missing is the centre")
		check.equal(select(1, TableFlow.readSpin(max, 0, max)), max, "the edge counts")
		check.equal(select(1, TableFlow.readSpin(max * 0.7071, max * 0.7071, max)) ~= nil, true, "the diagonal edge")
		check.equal(select(1, TableFlow.readSpin(max * 0.75, max * 0.75, max)), nil, "the square's corner is outside")
		check.equal(select(1, TableFlow.readSpin(max * 1.01, 0, max)), nil, "past the edge")
		check.equal(select(1, TableFlow.readSpin(0 / 0, 0, max)), nil, "NaN")
		check.equal(select(1, TableFlow.readSpin(math.huge, 0, max)), nil, "infinity")
		check.equal(select(1, TableFlow.readSpin("0.2", 0, max)), nil, "a string")
		check.equal(select(1, TableFlow.readSpin({}, 0, max)), nil, "a table")
	end)
end
