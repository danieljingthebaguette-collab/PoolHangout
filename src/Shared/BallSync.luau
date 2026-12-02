--!strict
-- Which of the server's ball messages a screen still applies. Every ShotStarted and every placement (a shot's result,
-- a rack) carries the table's next sequence number, from Server/Balls.luau. A screen applies a message only if its
-- number is newer than the last one it applied at that table, so a late or out-of-date message, or a replay that's
-- still running, can't overwrite a newer rack. Pure, so Lune can test it; Client/TableView.luau uses it.

local BallSync = {}

-- Whether a message numbered `serial` is newer than the last one this screen applied at that table (`applied`, nil
-- before the first). A number that isn't a whole, finite, positive number is never applied.
function BallSync.newer(applied: number?, serial: unknown): boolean
	if type(serial) ~= "number" or serial ~= serial or serial < 1 or serial == math.huge or serial % 1 ~= 0 then
		return false
	end
	return applied == nil or serial > applied
end

-- Whether a shot this screen started itself, which the server never started, may put the balls back where they were
-- when it began: only if nothing newer from the server has been applied since (`appliedAtStart`, `appliedNow`)
function BallSync.mayRestorePrediction(appliedAtStart: number?, appliedNow: number?): boolean
	return appliedAtStart == appliedNow
end

return BallSync
