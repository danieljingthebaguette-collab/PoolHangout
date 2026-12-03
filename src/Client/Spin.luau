--!strict
-- Where this player's cue will strike the cue ball (GAME_SPEC: Spin): `top` above the centre (+, follow) or below
-- (−, draw) and `side` right (+) or left (−), in ball radii, always inside Config.Spin.MaxOffset of the centre (a
-- circle). The spin selector sets it, ShotController sends it with the shot and puts it back to the centre once the
-- server accepts a shot. The server checks it again (TableFlow.readSpin).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Spin = {}

local top, side = 0, 0
local listeners: { [number]: (number, number) -> () } = {}
local nextId = 0

function Spin.get(): (number, number)
	return top, side
end

-- Sets the contact point, pulled back onto the circle's edge if it's outside
function Spin.set(newTop: number, newSide: number)
	if newTop ~= newTop or newSide ~= newSide then
		return
	end
	local max = Config.Spin.MaxOffset
	local r = math.sqrt(newTop * newTop + newSide * newSide)
	if r > max then
		newTop, newSide = newTop * max / r, newSide * max / r
	end
	if newTop == top and newSide == side then
		return
	end
	top, side = newTop, newSide
	for _, listener in listeners do
		task.spawn(listener, top, side)
	end
end

function Spin.reset()
	Spin.set(0, 0)
end

-- Calls `listener` with the new point whenever it changes. Returns a function that stops it.
function Spin.onChanged(listener: (number, number) -> ()): () -> ()
	nextId += 1
	local id = nextId
	listeners[id] = listener
	return function()
		listeners[id] = nil
	end
end

return Spin
