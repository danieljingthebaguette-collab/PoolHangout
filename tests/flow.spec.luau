--!strict
-- The turn, timeout and ability flow: the pure calls Server/Match makes, in its order, through whole sequences of
-- turns. `startTurn`, `shot` and `timeOut` below mirror Match's startTurn, shoot (after the rules' outcome) and timeOut;
-- change them together.
local Config = require("../src/Shared/Config")
local Items = require("../src/Shared/Items")
local Leaving = require("../src/Shared/Rules/Leaving")
local TableFlow = require("../src/Shared/Rules/TableFlow")

type Game = {
	turnSeat: number,
	isBreak: boolean,
	ballInHand: boolean,
	items: Items.State,
	-- Match's seat states and its wait for a taker (Shared/Rules/Leaving.luau)
	states: { [number]: Leaving.State },
	waiting: boolean,
	pendingFresh: boolean,
	pendingSameShot: boolean,
}

local function roll(): number
	return 0 -- always the first item, though these tests give items by name
end

-- Every ball on the table, spread out, for picking targets
local BALLS = {}
for id = 0, 15 do
	table.insert(BALLS, { id = id, x = -6 + id * 0.7, y = (id % 3 - 1) * 2, vx = 0, vy = 0 })
end

-- Match.startTurn: with nobody to play the seat it waits; otherwise a new player's visit earns TurnPoints and moves on
-- the items' lifetimes, and every new shot resets "used". A shot carried on by someone else (`sameShot`) isn't new.
local function startTurn(game: Game, fresh: boolean, sameShot: boolean?)
	if not Leaving.shooterSeat(game.turnSeat, game.states, #game.items.bars) then
		game.waiting = true
		game.pendingFresh = game.pendingFresh or fresh
		game.pendingSameShot = (game.pendingSameShot or sameShot == true) and not game.pendingFresh
		return
	end
	fresh = fresh or (game.waiting and game.pendingFresh)
	sameShot = not fresh and (sameShot == true or (game.waiting and game.pendingSameShot))
	game.waiting, game.pendingFresh, game.pendingSameShot = false, false, false
	if fresh then
		Items.add(game.items, game.turnSeat, Config.Items.TurnPoints, roll)
	end
	if not sameShot then
		Items.newShot(game.items, game.turnSeat, fresh)
	end
end

local function newGame(seats: number): Game
	local states = {}
	for seat = 1, seats do
		states[seat] = "in"
	end
	local game: Game = {
		turnSeat = 1,
		isBreak = true,
		ballInHand = false,
		items = Items.new(seats),
		states = states,
		waiting = false,
		pendingFresh = false,
		pendingSameShot = false,
	}
	startTurn(game, true)
	return game
end

-- Match.vacate: a seat's player stops playing it; on its turn the shot carries on with whoever plays it now, or waits
local function vacate(game: Game, seat: number, state: Leaving.State)
	game.states[seat] = state
	if Leaving.shooterSeat(game.turnSeat, game.states, #game.items.bars) ~= game.turnSeat or seat == game.turnSeat then
		startTurn(game, false, true)
	end
end

-- Match.expire and Match.takeSeat: the wait ends with the seat gone, or someone in it; a waiting turn starts then
local function seatChanges(game: Game, seat: number, state: Leaving.State)
	game.states[seat] = state
	if game.waiting then
		startTurn(game, false)
	end
end

-- Match.shoot after the outcome: points for `pots` scoring pots, then the turn stays or passes
local function shot(game: Game, keepsTurn: boolean, foul: boolean, pots: number)
	Items.afterPots(game.items, game.turnSeat, pots, roll)
	local shotSeat = game.turnSeat
	game.turnSeat = TableFlow.nextTurn(game.turnSeat, #game.items.bars, keepsTurn, false)
	game.ballInHand = foul
	game.isBreak = false
	local fresh = game.turnSeat ~= shotSeat
	if fresh then
		Items.turnEnded(game.items, shotSeat)
	end
	startTurn(game, fresh)
end

-- Match.timeOut: a foul that passes the turn; on the break the next player breaks, with no ball in hand
local function timeOut(game: Game)
	Items.turnEnded(game.items, game.turnSeat)
	game.turnSeat, game.ballInHand = TableFlow.afterTimeout(game.turnSeat, #game.items.bars, game.isBreak)
	startTurn(game, true)
end

local function use(game: Game, slot: number, target: any): (string?, string?)
	local item, _, why = Items.use(game.items, game.turnSeat, slot, target, BALLS :: any, Config.Table, roll, nil)
	return item, why
end

return function(test, check)
	test("2v2 turns go A1, B1, A2, B2 and back, and a legal pot keeps the same seat", function()
		local game = newGame(4)
		local seen = { game.turnSeat }
		for _, keeps in { false, false, true, false, false } do
			shot(game, keeps, false, if keeps then 1 else 0)
			table.insert(seen, game.turnSeat)
		end
		check.equal(table.concat(seen, ","), "1,2,3,3,4,1")
	end)

	test("a foul passes the turn with ball in hand", function()
		local game = newGame(2)
		shot(game, false, true, 0)
		check.equal(game.turnSeat, 2)
		check.equal(game.ballInHand, true)
		shot(game, false, false, 0)
		check.equal(game.ballInHand, false, "a plain miss gives none")
	end)

	test("a timeout on the break hands the break on without ball in hand; later one gives ball in hand", function()
		local game = newGame(2)
		timeOut(game)
		check.equal(game.turnSeat, 2)
		check.equal(game.ballInHand, false, "no ball in hand on the break")
		check.equal(game.isBreak, true, "the next player breaks")
		shot(game, true, false, 0) -- the break keeps the turn
		timeOut(game)
		check.equal(game.turnSeat, 1)
		check.equal(game.ballInHand, true)
	end)

	test("the bar earns 3 for each new turn only, 4 for each own pot and 2 for the opponent who shoots next", function()
		local items = Config.Items
		local game = newGame(4)
		local bars = game.items.bars
		check.equal(bars[1].points, items.TurnPoints, "the break is the breaker's first turn")
		shot(game, true, false, 1)
		check.equal(bars[1].points, items.TurnPoints + items.OwnBallPoints, "a kept turn earns no turn points")
		check.equal(bars[2].points, items.OpponentBallPoints, "to B1, who shoots next")
		check.equal(bars[4].points, 0, "not to B2")
		shot(game, false, false, 0)
		check.equal(bars[2].points, items.OpponentBallPoints + items.TurnPoints)
		timeOut(game)
		check.equal(bars[3].points, items.TurnPoints, "a timeout still starts the next player's turn")
	end)

	test("Power Shot lasts the turn, Blast Ball one shot, and only one item goes per shot", function()
		local game = newGame(2)
		Items.give(game.items, 1, "powerShot")
		Items.give(game.items, 1, "blastBall")
		check.equal(use(game, 1), "powerShot")
		check.equal(Items.maxPower(game.items, 1), Config.Items.PowerShotMax)
		check.equal(use(game, 2), nil, "a second item on the same shot is refused")
		shot(game, true, false, 1)
		check.equal(Items.maxPower(game.items, 1), Config.Items.PowerShotMax, "still on for the kept turn")
		check.equal(use(game, 2), "blastBall", "a new shot takes another item")
		check.equal(Items.effects(game.items).blast, true)
		shot(game, true, false, 1)
		check.equal(Items.effects(game.items).blast, false, "Blast Ball is gone after its shot")
		shot(game, false, false, 0)
		check.equal(Items.maxPower(game.items, 1), 1, "Power Shot ends as the turn passes")
	end)

	test("Freeze lasts until the end of the other side's next turn, and a timeout ends that turn too", function()
		local game = newGame(2)
		Items.give(game.items, 1, "freeze")
		check.equal(use(game, 1, 3), "freeze")
		check.equal(Items.effects(game.items).frozen[1], 3)
		shot(game, false, false, 0)
		check.equal(Items.effects(game.items).frozen[1], 3, "still frozen through B's turn")
		timeOut(game)
		check.equal(#Items.effects(game.items).frozen, 0, "melts as B's turn ends")
	end)

	test("A's freeze holds through A's own shots this turn, then ends after B's next turn", function()
		local game = newGame(2)
		Items.give(game.items, 1, "freeze")
		use(game, 1, 5)
		shot(game, true, false, 1)
		check.equal(Items.effects(game.items).frozen[1], 5, "A's own next shot this turn")
		shot(game, false, false, 0)
		shot(game, false, false, 0)
		check.equal(#Items.effects(game.items).frozen, 0, "gone once B's turn is over")
	end)

	test("a shooter who leaves mid-shot hands the same shot on: their Blast Ball stays, and no second item", function()
		local game = newGame(4) -- A1 breaks
		shot(game, false, false, 0) -- B1
		shot(game, false, false, 0) -- A2's turn
		Items.give(game.items, 3, "blastBall")
		Items.give(game.items, 3, "powerShot")
		check.equal(use(game, 1), "blastBall")
		vacate(game, 3, "left") -- A2 presses Leave: A1 carries on A2's shot
		check.equal(Items.effects(game.items).blast, true, "the spent Blast Ball is still on this shot")
		check.equal(use(game, 2), nil, "one item per shot, whoever carries it on")
	end)

	test("a shot that waits for a taker keeps its item use; the taker's next shot is new", function()
		local game = newGame(2)
		shot(game, false, false, 0) -- B's turn
		Items.give(game.items, 2, "blastBall")
		Items.give(game.items, 2, "powerShot")
		check.equal(use(game, 1), "blastBall")
		vacate(game, 2, "open") -- B leaves the server on their turn: the game waits
		check.equal(game.waiting, true)
		seatChanges(game, 2, "in") -- someone takes the seat
		check.equal(game.waiting, false)
		check.equal(Items.effects(game.items).blast, true, "the taker's shot is the one Blast Ball was used on")
		check.equal(use(game, 2), nil, "and it already has its item")
		shot(game, true, false, 1)
		check.equal(use(game, 2), "powerShot", "a new shot takes another")
	end)

	test("a turn that waits for a taker starts the other side's effects only once someone plays it", function()
		local game = newGame(2)
		Items.give(game.items, 1, "freeze")
		use(game, 1, 6)
		game.states[2] = "open" -- B left the server during A's turn
		shot(game, false, false, 0) -- the turn passes to B's empty seat: the game waits
		check.equal(game.waiting, true)
		check.equal(Items.effects(game.items).frozen[1], 6, "frozen during the wait")
		seatChanges(game, 2, "in") -- someone takes B's seat: B's turn starts, fresh
		check.equal(game.items.bars[2].points, Config.Items.TurnPoints, "the taker's turn earns its turn points")
		shot(game, false, false, 0)
		check.equal(#Items.effects(game.items).frozen, 0, "melts as the taker's turn ends")
	end)

	test("2v2: a seat whose wait ends is played by the teammate, and effects end after that turn as usual", function()
		local game = newGame(4)
		Items.give(game.items, 1, "pocketBlock")
		check.equal(use(game, 1, 2), "pocketBlock")
		game.states[2] = "open" -- B1 left the server
		shot(game, false, false, 0) -- B1's seat: the game waits
		check.equal(game.waiting, true)
		check.equal(Items.effects(game.items).blocked[1], 2)
		seatChanges(game, 2, "gone") -- nobody took it: B2 plays for B1
		check.equal(game.waiting, false)
		shot(game, false, false, 0)
		check.equal(#Items.effects(game.items).blocked, 0, "the lid lifts after B's turn, played by B2")
	end)

	test("a seat's items and bar stay with the seat when someone takes it over", function()
		local game = newGame(2)
		Items.give(game.items, 2, "freeze")
		game.items.bars[2].points = 7
		game.states[2] = "open"
		seatChanges(game, 2, "in")
		check.equal(game.items.bars[2].slots[1], "freeze")
		check.equal(game.items.bars[2].points, 7)
	end)
end
