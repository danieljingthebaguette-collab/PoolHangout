--!strict
-- One thing at a time that takes a while to build (the sunk-ball tray, which waits for its table's balls), with no
-- Roblox services, so Lune tests it (tests/swap.spec.luau). Each new build takes down the one before, and one that
-- finishes after a newer build has started is taken down at once, so two never stay up together.

local Swap = {}

export type Build = () -> () -> () -- builds it, waiting if it must, and returns what takes it down

-- Returns the function that swaps in a new build. It returns once that build is done, so call it in its own thread.
function Swap.new(): (build: Build) -> ()
	local newest = 0
	local remove: (() -> ())? = nil
	return function(build: Build)
		newest += 1
		local mine = newest
		local old = remove
		remove = nil
		if old then
			old()
		end
		local made = build()
		if mine == newest then
			remove = made
		else
			made()
		end
	end
end

return Swap
