--!strict
-- One reveal at a time (Client/RevealSlot): a new one closes the one before (REVIEW-U17-U18 #1).
local RevealSlot = require("../src/Client/RevealSlot")

return function(test, check)
	test("a second reveal closes the first, once", function()
		local slot = RevealSlot.new()
		local closed = 0
		local first: RevealSlot.Token
		first = slot.take(function()
			closed += 1
			-- The first reveal's own close drops its token, as RewardReveal's does
			slot.drop(first)
		end)
		check.truthy(slot.holds(first))
		local second = slot.take(function() end)
		check.equal(closed, 1)
		check.equal(slot.holds(first), false)
		check.truthy(slot.holds(second))
		-- The old one dropping late doesn't free the new one's slot
		slot.drop(first)
		check.truthy(slot.holds(second))
		slot.drop(second)
		check.equal(slot.holds(second), false)
		-- Nothing held: taking closes nothing
		slot.take(function() end)
		check.equal(closed, 1)
	end)
end
