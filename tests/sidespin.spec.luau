--!strict
-- Side spin (english) and combined spin, stages C and D (GAME_SPEC: Spin). Side spin acts only where the ball meets a
-- cushion, a frozen ball or a lid: right english comes off to the right. It never curves the path on the cloth and
-- never changes a ball-to-ball hit, so pockets and collision order are untouched.
local Config = require("../src/Shared/Config")
local Simulate = require("../src/Shared/Physics/Simulate")
local TableFlow = require("../src/Shared/Rules/TableFlow")

local params = { Table = Config.Table, Physics = Config.Physics }

local function ball(id: number, x: number, y: number): Simulate.Ball
	return { id = id, x = x, y = y, vx = 0, vy = 0 }
end

local function shot(dirX: number, dirY: number, power: number, top: number?, side: number?): Simulate.Shot
	local l = math.sqrt(dirX * dirX + dirY * dirY)
	return { dirX = dirX / l, dirY = dirY / l, power = power, spinTop = top, spinSide = side }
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

-- Straight along +x into the end cushion from the table's middle, nothing in the way. Table space is mirrored on
-- screen (from above, +x is right and +y is down), so facing +x the player's right on screen is +y.
local function intoCushion(side: number?, from: number?, power: number?): Simulate.Ball
	return find(run({ ball(0, from or 4, 0) }, shot(1, 0, power or 0.35, nil, side)), 0)
end

return function(test, check)
	test("no side spin set and a side spin of 0 run exactly the same, with no spin state", function()
		local a = run({ ball(0, -3, 0.5), ball(1, 0, 0) }, shot(1, -0.1, 0.7, nil, nil))
		local b = run({ ball(0, -3, 0.5), ball(1, 0, 0) }, shot(1, -0.1, 0.7, nil, 0))
		check.equal(a.spinning, false)
		check.equal(b.spinning, false)
		for i, x in a.balls do
			check.equal(b.balls[i].x, x.x)
			check.equal(b.balls[i].y, x.y)
		end
	end)

	test("off a cushion, right english comes off to the right, left to the left, none straight back", function()
		local none, right, left = intoCushion(nil), intoCushion(0.5), intoCushion(-0.5)
		check.equal(none.y, 0, "no english comes straight back")
		check.truthy(right.y > 0.3, ("right english: y %.3f (the player's right is +y)"):format(right.y))
		check.truthy(left.y < -0.3, ("left english: y %.3f"):format(left.y))
		check.near(left.y, -right.y, 1e-9, "left and right are mirror images")
		check.near(left.x, right.x, 1e-9)
	end)

	test("a mirrored shot with the opposite english gives a mirrored result", function()
		for _, side in { 0.5, -0.3, 0.12 } do
			local a = run({ ball(0, -2, 1), ball(1, 3, -1.5), ball(2, 1, 2) }, shot(1, 0.35, 0.8, nil, side))
			local b = run({ ball(0, -2, -1), ball(1, 3, 1.5), ball(2, 1, -2) }, shot(1, -0.35, 0.8, nil, -side))
			for i, x in a.balls do
				check.near(b.balls[i].x, x.x, 1e-9, ("side %g ball %d x"):format(side, x.id))
				check.near(b.balls[i].y, -x.y, 1e-9, ("side %g ball %d y"):format(side, x.id))
				check.equal(b.balls[i].pocket, x.pocket, ("side %g ball %d pocket"):format(side, x.id))
			end
		end
	end)

	-- Side spin fades at a steady rate, like real english, so a tiny offset can fade out before the cushion and do
	-- nothing: the effect still shrinks to nothing with the offset, never jumps, and never turns the wrong way.
	test("continuity: shrinking english changes the rebound less and less, down to nothing, with no jump", function()
		for _, from in { 4, 7 } do
			for _, sign in { 1, -1 } do
				local last = math.huge
				for _, size in { 0.5, 0.3, 0.1, 0.03, 0.01, 1e-3, 1e-4, 1e-6, 1e-8, 0 } do
					local y = intoCushion(sign * size, from).y
					local label = ("from %g side %g"):format(from, sign * size)
					check.truthy(y * sign >= 0, label .. (": came off the wrong way (y %g)"):format(y))
					check.truthy(math.abs(y) <= last, label .. ": change grew")
					check.truthy(math.abs(y) <= 10 * size, label .. (": change %g too large for its size"):format(y))
					last = math.abs(y)
				end
				check.truthy(math.abs(intoCushion(sign * 0.1, from).y) > 0, "a real offset turns the ball")
			end
		end
	end)

	test("english never curves the path on the cloth: a shot that reaches no cushion is exactly unchanged", function()
		local plain = intoCushion(nil, -6, 0.0)
		local spun = intoCushion(0.5, -6, 0.0)
		check.truthy(plain.x < 7, "the soft shot stops before the cushion")
		check.equal(spun.x, plain.x)
		check.equal(spun.y, plain.y)
	end)

	test("english never changes a ball-to-ball hit: the object ball goes exactly where it would without it", function()
		-- A cut into a corner pocket, cue ball not touching a cushion first
		local function objectAfter(side: number?): Simulate.Ball
			return find(run({ ball(0, -2, 0.4), ball(1, 2, 1.2) }, shot(4, 0.8 - 0.22, 0.6, nil, side)), 1)
		end
		local plain, right, left = objectAfter(nil), objectAfter(0.5), objectAfter(-0.5)
		check.equal(right.x, plain.x)
		check.equal(right.y, plain.y)
		check.equal(right.pocket, plain.pocket)
		check.equal(left.pocket, plain.pocket)
	end)

	test("english fades steadily on the cloth, to exactly nothing, and the shot then runs without spin", function()
		local sim = Simulate.start({ ball(0, -6, 0) }, shot(1, 0, 0.6, nil, 0.4), params)
		local start = find(sim, 0).sz :: number
		check.truthy(start < 0, "right english as the player sees it is clockwise in table space")
		Simulate.step(sim, 10)
		local a = find(sim, 0).sz :: number
		Simulate.step(sim, 10)
		local b = find(sim, 0).sz :: number
		check.truthy(math.abs(a) < math.abs(start) and math.abs(b) < math.abs(a), "it fades")
		check.near(start - a, a - b, 1e-9, "at a steady rate")
		while not sim.done and find(sim, 0).sz ~= nil do
			Simulate.step(sim, 1)
		end
		check.equal(find(sim, 0).sz, nil, "gone, exactly")
		check.equal(sim.spinning, false, "the rest of the shot is a plain one")
	end)

	test("frozen balls and lids are cushions for english", function()
		-- Straight into a frozen ball: right english comes off to the right
		local function offFrozen(side: number?): Simulate.Ball
			return find(run({ ball(0, -3, 0), ball(1, 0, 0) }, shot(1, 0, 0.35, nil, side), { frozen = { 1 } }), 0)
		end
		check.equal(offFrozen(nil).y, 0, "no english: straight back")
		check.truthy(offFrozen(0.5).y > 0.05, ("right english off a frozen ball: y %.3f"):format(offFrozen(0.5).y))
		check.truthy(offFrozen(-0.5).y < -0.05, "left english the other way")
		-- Straight into a blocked side pocket's lid along +y (facing +y, screen-down, the player's right on screen is -x)
		local Geometry = require("../src/Shared/Physics/Geometry")
		local layout = Geometry.build(Config.Table)
		local sideId, sideY
		for id, p in layout.pockets do
			if math.abs(p.x) < 1e-6 and p.y > 0 then
				sideId, sideY = id, p.y
			end
		end
		assert(sideId and sideY, "a side pocket")
		local function offLid(side: number?): Simulate.Ball
			local sim = run({ ball(0, 0, sideY - 2) }, shot(0, 1, 0.3, nil, side), { blocked = { sideId } })
			return find(sim, 0)
		end
		check.equal(offLid(nil).pocket, nil, "the lid stops the ball dropping")
		check.near(offLid(nil).x, 0, 1e-9, "no english: straight back")
		check.truthy(offLid(0.5).x < -0.05, ("right english off a lid: x %.3f"):format(offLid(0.5).x))
		check.near(offLid(-0.5).x, -offLid(0.5).x, 1e-9, "left english mirrors it")
	end)

	test("combined spin: both offsets act together, each in its own way", function()
		-- Follow plus right english into the end cushion: comes off to the right; the follow changes how hard
		local right = intoCushion(0.5)
		local followRight = find(run({ ball(0, 4, 0) }, shot(1, 0, 0.35, 0.3, 0.3)), 0)
		local drawLeft = find(run({ ball(0, 4, 0) }, shot(1, 0, 0.35, -0.3, -0.3)), 0)
		check.truthy(followRight.y > 0 and right.y > 0, "right english still comes off to the right with follow")
		check.truthy(drawLeft.y < 0, "left english still comes off to the left with draw")
		-- Mirrored combined shots mirror
		local a = find(run({ ball(0, 1, 1) }, shot(1, 0.4, 0.6, 0.3, 0.35)), 0)
		local b = find(run({ ball(0, 1, -1) }, shot(1, -0.4, 0.6, 0.3, -0.35)), 0)
		check.near(b.x, a.x, 1e-9)
		check.near(b.y, -a.y, 1e-9)
	end)

	test("combined spin with a full hit: follow or draw still happens, and the english waits for a cushion", function()
		local UX, UY = 2 / math.sqrt(5), 1 / math.sqrt(5)
		local function cue(top: number, side: number?): Simulate.Ball
			return find(run({ ball(0, 2 - 3 * UX, 1 - 3 * UY), ball(1, 2, 1) }, shot(UX, UY, 0.6, top, side)), 0)
		end
		local function along(b: Simulate.Ball): number
			return (b.x - 2) * UX + (b.y - 1) * UY
		end
		check.truthy(along(cue(0.4, 0.25)) > along(cue(0, nil)) + 0.3, "follow with english still follows")
		check.truthy(along(cue(-0.4, -0.25)) < along(cue(0, nil)) - 0.3, "draw with english still draws")
	end)

	test("the contact point's limit is a circle: both offsets together must fit", function()
		local max = Config.Spin.MaxOffset
		check.truthy(TableFlow.readSpin(0.35, 0.35, max) ~= nil, "0.35, 0.35 is inside (0.495)")
		check.equal(TableFlow.readSpin(0.4, 0.4, max), nil, "0.4, 0.4 is outside (0.566)")
		check.equal(TableFlow.readSpin(0, max * 1.01, max), nil, "too far right")
		check.equal(TableFlow.readSpin(-max * 1.01, 0, max), nil, "too far down")
		local top, side = TableFlow.readSpin(-0.3, 0.4, max)
		check.equal(top, -0.3)
		check.equal(side, 0.4)
	end)

	test("spin of every kind is gone when the shot ends, and the same shot always ends the same way", function()
		local a = run({ ball(0, -3, 0.2), ball(1, 0, 0), ball(2, 3, -2) }, shot(1, 0.05, 0.9, -0.3, 0.35))
		local b = run({ ball(0, -3, 0.2), ball(1, 0, 0), ball(2, 3, -2) }, shot(1, 0.05, 0.9, -0.3, 0.35))
		for i, x in a.balls do
			check.equal(x.sx, nil)
			check.equal(x.sz, nil)
			check.equal(b.balls[i].x, x.x)
			check.equal(b.balls[i].y, x.y)
		end
	end)
end
