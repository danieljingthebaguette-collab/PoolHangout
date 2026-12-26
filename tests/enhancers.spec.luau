--!strict
-- The storyboard's enhancers (development, docs/ABILITIES.md): 200% Shot (more power for one shot), Bomb Ball (the cue
-- ball bursts on its first hit) and Infinite Spin (side spin doesn't fade on the cloth). Their numbers are provisional
-- (Config.Abilities), so these tests read them rather than repeat them.
local Config = require("../src/Shared/Config")
local Geometry = require("../src/Shared/Physics/Geometry")
local Items = require("../src/Shared/Items")
local Loadout = require("../src/Shared/Progress/Loadout")
local Unlock = require("../src/Shared/Progress/Unlock")
local ProgressAbilities = require("../src/Shared/Progress/Abilities")
local Simulate = require("../src/Shared/Physics/Simulate")
local TableFlow = require("../src/Shared/Rules/TableFlow")

local T, P = Config.Table, Config.Physics
local A = Config.Abilities
local RADIUS = T.BallRadius
local LAST_STEP = P.TimeCap / P.TimeStep

local function roll(): number
	return 0
end

local function speedOf(ball: Simulate.Ball): number
	return math.sqrt(ball.vx * ball.vx + ball.vy * ball.vy)
end

return function(test, check)
	test("200% Shot: power up to DoubleShot.Max for this shot only, for its user only", function()
		local state = Items.new(2)
		Items.give(state, 1, "shot200")
		check.equal(Items.maxPower(state, 1), 1)
		local item, waits = Items.activate(state, 1, 1, roll)
		check.equal(item, "shot200")
		check.equal(waits, false, "nothing to place")
		check.equal(Items.maxPower(state, 1), A.DoubleShot.Max)
		check.equal(Items.maxPower(state, 2), 1, "not the other seat")
		-- The server's check takes it, and nothing past it
		local layout = Geometry.build(T)
		check.truthy(TableFlow.readShot(1, 0, A.DoubleShot.Max, nil, false, layout, Items.maxPower(state, 1)))
		check.equal(
			TableFlow.readShot(1, 0, A.DoubleShot.Max + 0.01, nil, false, layout, Items.maxPower(state, 1)),
			nil
		)
		-- The next shot, even in the same turn, is back to normal
		Items.newShot(state, 1, false)
		check.equal(Items.maxPower(state, 1), 1)
	end)

	test("200% Shot isn't used on the break (DoubleShot.OnBreak off): refused, and kept", function()
		if A.DoubleShot.OnBreak then
			return
		end
		local state = Items.new(2)
		Items.give(state, 1, "shot200")
		local item, _, why = Items.activate(state, 1, 1, roll, true)
		check.equal(item, nil)
		check.equal(why, "Not on the break")
		check.equal(state.bars[1].slots[1], "shot200", "still in its slot")
		-- And if it were on, the break still wouldn't take more than full power
		Items.activate(state, 1, 1, roll, false)
		check.equal(Items.maxPower(state, 1, true), 1)
	end)

	test("200% Shot with Power Shot on: the higher cap wins, and Power Shot's stays for the turn", function()
		local state = Items.new(2)
		Items.give(state, 1, "powerShot")
		Items.use(state, 1, 1, nil, {}, T, {})
		Items.newShot(state, 1, false)
		Items.give(state, 1, "shot200")
		Items.activate(state, 1, 1, roll)
		check.equal(Items.maxPower(state, 1), math.max(A.DoubleShot.Max, Config.Items.PowerShotMax))
		Items.newShot(state, 1, false)
		check.equal(Items.maxPower(state, 1), Config.Items.PowerShotMax)
	end)

	test("200% Shot: a full 200% leaves at Max times full speed, inside what one physics step handles", function()
		local sim = Simulate.start(
			{ { id = 0, x = -6, y = 0, vx = 0, vy = 0 } },
			{ dirX = 1, dirY = 0, power = A.DoubleShot.Max }
		)
		check.near(speedOf(sim.balls[1]), A.DoubleShot.Max * P.FullPowerSpeed, 1e-9)
		check.truthy(speedOf(sim.balls[1]) <= P.FullPowerSpeed * P.BreakPower, "no faster than a break")
	end)

	-- The cue ball heading at ball 1, with ball 2 close behind the cue ball's hit point and ball 3 far away
	local function bombTable(): { Simulate.Ball }
		return {
			{ id = 0, x = -2, y = 0, vx = 0, vy = 0 },
			{ id = 1, x = 0, y = 0, vx = 0, vy = 0 },
			{ id = 2, x = -0.4, y = 0.8, vx = 0, vy = 0 },
			{ id = 3, x = 5, y = 3, vx = 0, vy = 0 },
		}
	end

	test("Bomb Ball pushes balls near the cue ball away from it, once, and nothing far away", function()
		local plain = Simulate.start(bombTable(), { dirX = 1, dirY = 0, power = 0.3 })
		local bombed = Simulate.start(bombTable(), { dirX = 1, dirY = 0, power = 0.3 }, nil, { bomb = true })
		-- Step both to just after the first hit
		while not plain.firstHit do
			Simulate.step(plain, 1)
			Simulate.step(bombed, 1)
		end
		local at = assert(bombed.bomb, "it went off")
		check.equal(plain.bomb, nil)
		local near = bombed.balls[3]
		check.truthy(speedOf(near) > 0, "the near ball moves")
		check.equal(speedOf(plain.balls[3]), 0, "it wouldn't without the bomb")
		-- Away from the cue ball
		check.truthy((near.x - at.x) * near.vx + (near.y - at.y) * near.vy > 0)
		check.equal(speedOf(bombed.balls[4]), 0, "the far ball doesn't")
		check.equal(bombed.balls[2].vx, plain.balls[2].vx, "the hit ball isn't pushed (PushHitBall off)")
		check.truthy(speedOf(near) <= A.BombBall.Push * P.FullPowerSpeed + 1e-9)
	end)

	test("Bomb Ball doesn't move a frozen ball, and does nothing when the cue ball hits nothing", function()
		local sim = Simulate.start(
			bombTable(),
			{ dirX = 1, dirY = 0, power = 0.3 },
			nil,
			{ bomb = true, frozen = { 2 } }
		)
		while not sim.firstHit do
			Simulate.step(sim, 1)
		end
		check.equal(speedOf(sim.balls[3]), 0)
		local miss = Simulate.start(bombTable(), { dirX = 0, dirY = -1, power = 0.3 }, nil, { bomb = true })
		Simulate.step(miss, math.huge)
		check.equal(miss.firstHit, nil)
		check.equal(miss.bomb, nil)
	end)

	test(
		"Infinite Spin: side spin keeps its size on the cloth, and the shot still ends well before the time cap",
		function()
			local function run(hold: boolean)
				local sim = Simulate.start(
					{ { id = 0, x = -6, y = 0.3, vx = 0, vy = 0 } },
					{ dirX = 1, dirY = 0.37, power = 0.8, spinSide = -Config.Spin.MaxOffset },
					nil,
					if hold then { holdSpin = true } else nil
				)
				Simulate.step(sim, 1)
				local start = sim.balls[1].sz
				Simulate.step(sim, 20)
				return sim, start
			end
			local held, start = run(true)
			check.truthy(start ~= nil, "it has side spin")
			local railHit = false
			for _, event in held.events do
				railHit = railHit or event.kind == "rail"
			end
			if not railHit then
				check.equal(held.balls[1].sz, start, "unchanged on the cloth")
			end
			local normal = run(false)
			check.truthy(math.abs(normal.balls[1].sz or 0) < math.abs(start :: number), "it fades without")
			Simulate.step(held, LAST_STEP)
			check.truthy(held.done and held.steps < LAST_STEP, "ends by stopping, not by the time cap")
			check.equal(held.balls[1].sz, nil, "the spin goes once the ball stops")
		end
	)

	test("Infinite Spin never adds speed without limit: every cushion uses half the spin up", function()
		for k = 0, 11 do
			local angle = 0.2 + k * 0.11
			local sim = Simulate.start({ { id = 0, x = -2, y = 0, vx = 0, vy = 0 } }, {
				dirX = math.cos(angle),
				dirY = math.sin(angle),
				power = 1,
				spinSide = if k % 2 == 0 then Config.Spin.MaxOffset else -Config.Spin.MaxOffset,
			}, nil, { holdSpin = true })
			local fastest = speedOf(sim.balls[1])
			local first = fastest
			while not sim.done do
				Simulate.step(sim, 1)
				fastest = math.max(fastest, speedOf(sim.balls[1]))
			end
			-- Ordinary side spin already turns into up to about 5% more speed at a cushion (core spin); held spin may
			-- add a little more, but each cushion halves it, so the total stays small
			check.truthy(fastest <= first * 1.1, `angle {k}: {fastest} from {first}`)
			check.truthy(sim.steps < LAST_STEP, `angle {k} ends`)
		end
	end)

	test("shots without the enhancers run exactly as before (the switches are off)", function()
		local a = Simulate.run(bombTable(), { dirX = 1, dirY = 0.1, power = 0.6, spinSide = 0.2 })
		local b = Simulate.run(bombTable(), { dirX = 1, dirY = 0.1, power = 0.6, spinSide = 0.2 }, nil, {
			bomb = false,
			holdSpin = false,
		})
		for i, ball in a.balls do
			check.equal(ball.x, b.balls[i].x)
			check.equal(ball.y, b.balls[i].y)
		end
	end)

	test("Parry: the other side's next ability is spent and does nothing, and the guard goes with it", function()
		local state = Items.new(2)
		Items.give(state, 1, "parry")
		check.equal(Items.activate(state, 1, 1, roll), "parry")
		check.equal(#state.guards, 1)
		-- Side A's turn ends; side B's turn: their Freeze is stopped
		Items.turnEnded(state, 1)
		Items.newShot(state, 2, true)
		Items.give(state, 2, "freeze")
		local balls = {
			{ id = 3, x = 1, y = 1, vx = 0, vy = 0 },
			{ id = 4, x = 1, y = -1, vx = 0, vy = 0 },
			{ id = 11, x = 2, y = 1, vx = 0, vy = 0 },
			{ id = 12, x = 2, y = -1, vx = 0, vy = 0 },
		}
		local item, _, why = Items.use(state, 2, 1, 3, balls, T, roll, {})
		check.equal(item, nil)
		check.equal(why, Items.PARRIED)
		check.equal(next(state.frozen), nil, "nothing frozen")
		check.equal(state.bars[2].slots[1], false, "spent")
		check.equal(#state.guards, 0, "the guard is spent too")
		-- Their next ability works
		Items.newShot(state, 2, false)
		Items.give(state, 2, "freeze")
		check.equal(Items.use(state, 2, 1, 3, balls, T, roll, {}), "freeze")
	end)

	test(
		"Parry: a refused target doesn't use it up, your own side's abilities pass, and it ends after their turn",
		function()
			local state = Items.new(2)
			Items.give(state, 1, "parry")
			Items.activate(state, 1, 1, roll)
			-- One guard per side
			Items.newShot(state, 1, false)
			Items.give(state, 1, "parry")
			local _, _, up = Items.activate(state, 1, 1, roll)
			check.equal(up, "Your Parry is up already")
			-- Your own abilities aren't stopped
			Items.give(state, 1, "bombBall")
			local slot = if state.bars[1].slots[1] == "bombBall" then 1 else 2
			check.equal(Items.activate(state, 1, slot, roll), "bombBall")
			check.equal(#state.guards, 1)
			Items.turnEnded(state, 1)
			Items.newShot(state, 2, true)
			-- A target that isn't allowed is refused before Parry sees it
			Items.give(state, 2, "freeze")
			local balls = { { id = 8, x = 1, y = 1, vx = 0, vy = 0 } }
			local _, _, bad = Items.use(state, 2, 1, 8, balls, T, roll, {})
			check.equal(bad, "Can't freeze the 8")
			check.equal(#state.guards, 1, "still up")
			-- They use nothing; their turn ends and so does the guard
			Items.turnEnded(state, 2)
			check.equal(#state.guards, 0)
		end
	)

	test(
		"Parry against each storyboard ability: spent, nothing applied, the guard goes, the next shot works",
		function()
			local saved = A.Parry.Blocks
			for _, blocks in { "any", "targeted" } do
				A.Parry.Blocks = blocks
				for _, item in A.Dev do
					if item == "parry" then
						continue
					end
					local state = Items.new(2)
					Items.give(state, 1, "parry")
					check.equal(Items.activate(state, 1, 1, roll), "parry")
					Items.turnEnded(state, 1)
					Items.newShot(state, 2, true)
					Items.give(state, 2, item)
					local got, waits, why = Items.activate(state, 2, 1, roll)
					local targeted = Items.TARGETS[item] ~= nil or item == "bombBall"
					local label = `{blocks}: {item}`
					if blocks == "any" or targeted then
						check.equal(got, nil, label)
						check.equal(why, Items.PARRIED, label)
						check.equal(waits, false, `{label}: nothing to place`)
						check.equal(state.pending, nil, `{label}: no target asked for`)
						check.equal(state.bars[2].slots[1], false, `{label}: spent`)
						check.equal(#state.guards, 0, `{label}: the guard is spent too`)
						local effects = Items.effects(state)
						check.truthy(
							not effects.bomb and not effects.holdSpin and not effects.ratio and state.boost == nil,
							`{label}: no enhancer on`
						)
						check.truthy(
							#state.pads + #state.barriers + #state.vortices + #state.spaces == 0,
							`{label}: nothing placed`
						)
						-- One ability a shot: the parried one was it; the next shot can use another
						Items.give(state, 2, "parry")
						local _, _, again = Items.activate(state, 2, 1, roll)
						check.equal(again, "One ability per shot", label)
						Items.newShot(state, 2, false)
						check.equal(Items.activate(state, 2, 1, roll), "parry", `{label}: the next shot works`)
					else
						-- "targeted" lets an ability that only helps the shooter's own shot through, and the guard stays
						check.equal(got, item, label)
						check.equal(#state.guards, 1, `{label}: guard still up`)
					end
				end
			end
			A.Parry.Blocks = saved
		end
	)

	test(
		"every development item is in the saved collection under the same id, and can't be owned, rolled or equipped",
		function()
			for _, item in A.Dev do
				local ability = ProgressAbilities.get(item)
				check.truthy(ability, `{item} is in the collection`)
				check.equal(ProgressAbilities.isLive(item), false, `{item} isn't live`)
			end
			-- The shop's random unlock never offers one
			for _, entry in Unlock.odds({}) do
				check.equal(table.find(A.Dev, entry.id), nil, `{entry.id} in the roll`)
			end
			for _, item in A.Dev do
				check.equal(Unlock.price(item), nil, `{item} can't be bought`)
			end
			-- A loadout with one in it is refused
			local owned = {}
			for _, item in A.Dev do
				owned[item] = true
			end
			local ok = Loadout.check({ A.Dev[1] }, owned)
			check.equal(ok, nil, "refused")
			check.equal(#Loadout.clean(A.Dev, owned), 0, "cleaned out of a saved loadout")
		end
	)

	test(
		"Ratio: marks the ball nearest the click, never the cue ball or the 8, and checks the marker's value",
		function()
			local R = A.Ratio
			local balls = {
				{ id = 0, x = -4, y = 0 },
				{ id = 3, x = 0, y = 0 },
				{ id = 8, x = 2, y = 1 },
				{ id = 11, x = 2, y = -1, pocket = 2 },
			}
			local mark = Items.markSpot(balls :: any, T, { x = 0.1, y = 0, turn = R.Sweet })
			check.truthy(mark ~= nil and mark.id == 3 and mark.boost == R.Boost, "sweet spot boosts")
			local off = Items.markSpot(balls :: any, T, { x = 0, y = 0, turn = R.Sweet + 2 * R.Window })
			check.truthy(off ~= nil and off.boost == 1, "off the sweet spot, no boost")
			local _, why8 = Items.markSpot(balls :: any, T, { x = 2, y = 1, turn = 0.5 })
			check.equal(why8, "Can't mark the 8")
			local _, whyCue = Items.markSpot(balls :: any, T, { x = -4, y = 0, turn = 0.5 })
			check.equal(whyCue, "Pick a ball other than the cue ball")
			check.equal(
				(Items.markSpot(balls :: any, T, { x = 2, y = -1, turn = 0.5 })),
				nil,
				"a sunk ball can't be marked"
			)
			for _, bad in { 0 / 0, math.huge, -0.1, 1.1, "x" } do
				check.equal((Items.markSpot(balls :: any, T, { x = 0, y = 0, turn = bad })), nil, `turn {bad}`)
			end
			check.equal((Items.markSpot(balls :: any, T, "nope")), nil)
		end
	)

	test(
		"Ratio: the marked ball leaves its first touch by the cue ball Boost times as fast, capped, one shot",
		function()
			local mode = A.Ratio.Mode
			A.Ratio.Mode = "boost"
			local function hit(effects: Simulate.Effects?, speed: number)
				local sim = Simulate.start(
					{ { id = 0, x = -2, y = 0, vx = 0, vy = 0 }, { id = 3, x = 0, y = 0, vx = 0, vy = 0 } },
					{ dirX = 1, dirY = 0, power = 1, speed = speed },
					nil,
					effects
				)
				local best = 0
				for _ = 1, 400 do
					Simulate.step(sim, 1)
					best = math.max(best, speedOf(sim.balls[2]))
				end
				return sim, best
			end
			local _, plain = hit(nil, 6)
			local sim, boosted = hit({ ratio = { id = 3, boost = A.Ratio.Boost } }, 6)
			check.near(boosted / plain, A.Ratio.Boost, 0.01)
			check.truthy(sim.ratio ~= nil and sim.ratio.id == 3, "recorded")
			local _, other = hit({ ratio = { id = 5, boost = A.Ratio.Boost } }, 6)
			check.near(other, plain, 1e-9, "another ball marked: no change")
			local cap = P.FullPowerSpeed * P.BreakPower
			local _, fast = hit({ ratio = { id = 3, boost = 10 } }, P.FullPowerSpeed * 1.4)
			check.truthy(fast <= cap + 1e-6, "never past the break's speed")
			-- Items clears the mark with the shot
			local state = Items.new(2)
			state.mark = { id = 3, ratio = 0.7, boost = 2 }
			check.truthy(Items.effects(state).ratio ~= nil)
			Items.newShot(state, 1, false)
			check.equal(Items.effects(state).ratio, nil)
			A.Ratio.Mode = mode
		end
	)

	test("Ratio variable (prototype): the marker's stop sets the split; outside the range nothing splits", function()
		local mode = A.Ratio.Mode
		A.Ratio.Mode = "variable"
		local half = Simulate.SPLIT_BASE + 3
		local function firstSplit(share: number): (number?, number?)
			local sim = Simulate.start(
				{ { id = 0, x = -3, y = 0, vx = 0, vy = 0 }, { id = 3, x = 0, y = 0, vx = 0, vy = 0 } },
				{ dirX = 1, dirY = 0, power = 1, speed = 8 },
				nil,
				{ ratio = { id = 3, boost = 1, share = share } }
			)
			while not sim.done do
				Simulate.step(sim, 1)
				local ball, temp = nil, nil
				for _, b in sim.balls do
					if b.id == 3 then
						ball = b
					elseif b.id == half then
						temp = b
					end
				end
				if temp and ball then
					return speedOf(ball), speedOf(temp)
				end
			end
			return nil, nil
		end
		for _, share in { A.Ratio.VariableMin, 0.5, 0.7, A.Ratio.VariableMax } do
			local keep, rest = firstSplit(share)
			check.truthy(keep ~= nil and rest ~= nil, `it split at {share}`)
			if keep and rest then
				-- The hit hands the ball nearly all of the cue ball's 8 studs/s; the split shares it out
				check.near(keep / (keep + rest), share, 1e-9, `keeps {share}`)
				check.truthy(keep * keep + rest * rest <= 8 * 8, "no energy added")
			end
		end
		check.equal(select(1, firstSplit(A.Ratio.VariableMin - 0.01)), nil, "below the range: no split")
		check.equal(select(1, firstSplit(A.Ratio.VariableMax + 0.01)), nil, "above the range: no split")
		-- No share sent (an old message): no split, and the split baseline is untouched
		A.Ratio.Mode = "split"
		local keep = firstSplit(0.5)
		check.truthy(keep == nil, "split mode ignores the share; boost 1 is off the sweet spot")
		A.Ratio.Mode = mode
	end)

	test("Ratio split: on the sweet spot the ball splits 70:30 with a temporary half that never scores", function()
		local mode = A.Ratio.Mode
		A.Ratio.Mode = "split"
		local function shotAt(balls: { Simulate.Ball }, boost: number)
			return Simulate.start(balls, { dirX = 1, dirY = 0, power = 1, speed = 8 }, nil, {
				ratio = { id = 3, boost = boost },
			})
		end
		local half = Simulate.SPLIT_BASE + 3
		local function find(sim: Simulate.Sim, id: number): Simulate.Ball?
			for _, ball in sim.balls do
				if ball.id == id then
					return ball
				end
			end
			return nil
		end
		-- On the sweet spot: a half appears, beside the ball, both slower than the ball was and turned apart
		local sim = shotAt(
			{ { id = 0, x = -3, y = 0, vx = 0, vy = 0 }, { id = 3, x = 0, y = 0, vx = 0, vy = 0 } },
			A.Ratio.Boost
		)
		local seen, before = nil, 0
		while not sim.done do
			local ball = find(sim, 3) :: Simulate.Ball
			Simulate.step(sim, 1)
			local h = find(sim, half)
			if h and not seen then
				seen = { half = speedOf(h), ball = speedOf(find(sim, 3) :: Simulate.Ball), vy = h.vy, ballVy = ball.vy }
				before = 8 -- the hit and the split land in the same step, so the cue ball's speed is the bound
				check.truthy(h.temp == true, "temporary")
				local dx, dy = h.x - ball.x, h.y - ball.y
				check.truthy(dx * dx + dy * dy >= 4 * RADIUS * RADIUS * 0.99, "touching, not overlapping")
			end
		end
		check.truthy(seen ~= nil, "it split")
		if seen then
			check.truthy(seen.ball <= before * A.Ratio.Sweet + 1e-6, `the ball keeps Sweet ({seen.ball} of {before})`)
			check.truthy(seen.half <= before * (1 - A.Ratio.Sweet) + 1e-6, `the half takes the rest ({seen.half})`)
			check.truthy(seen.vy * seen.ballVy < 0, "turned apart")
		end
		check.equal(find(sim, half), nil, "gone when the shot ends")
		check.truthy(sim.split ~= nil and sim.split.id == 3, "recorded")
		-- Off the sweet spot: no split
		local off = shotAt({ { id = 0, x = -3, y = 0, vx = 0, vy = 0 }, { id = 3, x = 0, y = 0, vx = 0, vy = 0 } }, 1)
		Simulate.step(off, math.huge)
		check.equal(off.split, nil, "no split off the sweet spot")
		-- No room on either side (balls pressed against both): nothing splits, nothing overlaps
		local boxed = shotAt({
			{ id = 0, x = -3, y = 0, vx = 0, vy = 0 },
			{ id = 3, x = 0, y = 0, vx = 0, vy = 0 },
			{ id = 4, x = 0.02, y = 2.01 * RADIUS, vx = 0, vy = 0 },
			{ id = 5, x = 0.02, y = -2.01 * RADIUS, vx = 0, vy = 0 },
		}, A.Ratio.Boost)
		local appeared = false
		while not boxed.done do
			Simulate.step(boxed, 1)
			appeared = appeared or find(boxed, half) ~= nil
		end
		check.equal(appeared, false, "no room, no split")
		-- The half dropping in a pocket scores nothing: aimed so the half heads for a corner
		local pots = 0
		for k = 0, 150 do
			local y = -T.Width / 2 + 0.3 + k * (T.Width - 0.6) / 150
			local s = Simulate.start({
				{ id = 0, x = T.Length / 2 - 2.5, y = y, vx = 0, vy = 0 },
				{ id = 3, x = T.Length / 2 - 1.5, y = y, vx = 0, vy = 0 },
			}, { dirX = 1, dirY = 0, power = 1, speed = 12 }, nil, { ratio = { id = 3, boost = A.Ratio.Boost } })
			Simulate.step(s, math.huge)
			for _, drop in Simulate.dropped(s) do
				check.truthy(drop.id < Simulate.SPLIT_BASE, "only real balls in the drops")
				check.truthy(drop.pocket ~= nil, "every drop has its pocket")
			end
			for _, event in s.events do
				if event.kind == "pocket" and event.id == half then
					pots += 1
				end
			end
			for _, ball in s.balls do
				check.truthy(not ball.temp, "no temporary ball left")
			end
		end
		check.truthy(pots > 0, `some halves dropped ({pots})`)
		A.Ratio.Mode = mode
	end)

	test("enhancers are development abilities, only on the storyboard flow", function()
		for _, item in { "shot200", "bombBall", "infiniteSpin" } do
			check.truthy(Items.isDev(item), item)
			check.truthy(Items.storyboardFlow(item), item)
			check.truthy(Items.NAMES[item] and Items.LINES[item], item)
			check.equal(table.find(Config.Items.List, item), nil, `{item} isn't in the normal item list`)
		end
	end)
end
