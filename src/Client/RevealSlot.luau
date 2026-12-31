--!strict
-- The one reveal that may play at a time (Client/RewardReveal), with no Roblox services, so Lune tests it
-- (tests/revealslot.spec.luau). Taking the slot first closes whichever reveal held it, so an ability roll and a box
-- opened within one round trip never leave the first one's overlay up with no card (REVIEW-U17-U18 #1).

local RevealSlot = {}

export type Token = {}
export type Slot = {
	-- Takes the slot for a new reveal, closing the one that held it first. `close` is the new reveal's own close
	take: (close: () -> ()) -> Token,
	-- Whether this reveal still holds the slot
	holds: (token: Token) -> boolean,
	-- This reveal is done: frees the slot if it still holds it
	drop: (token: Token) -> (),
}

function RevealSlot.new(): Slot
	local held: { token: Token, close: () -> () }? = nil
	local slot: Slot
	slot = {
		take = function(close: () -> ()): Token
			local before = held
			held = nil
			if before then
				before.close()
			end
			local token: Token = {}
			held = { token = token, close = close }
			return token
		end,
		holds = function(token: Token): boolean
			return held ~= nil and held.token == token
		end,
		drop = function(token: Token)
			if held and held.token == token then
				held = nil
			end
		end,
	}
	return slot
end

return RevealSlot
