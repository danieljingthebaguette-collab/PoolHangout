--!strict
-- The holds a reveal puts on the screens behind it (Client/Progress, Client/CosmeticStore): while any is on, a new
-- state waits, so the shop, the collection and the "Next up" goals can't give a result away early. Each hold has its
-- own token, so ending one reveal's hold never ends another's (P18, 2026-12-31: a box opening's release used to end an
-- ability reveal's hold). Pure, so Lune tests it (tests/progress.spec.luau).

local Holds = {}

export type Token = {}
export type Holds = { tokens: { [Token]: boolean } }

function Holds.new(): Holds
	return { tokens = {} }
end

-- Puts a new hold on and returns its token
function Holds.hold(holds: Holds): Token
	local token: Token = {}
	holds.tokens[token] = true
	return token
end

-- Takes the hold `token` off (a token already off, or nil, changes nothing). Returns whether nothing is held now.
function Holds.release(holds: Holds, token: Token?): boolean
	if token then
		holds.tokens[token] = nil
	end
	return not Holds.held(holds)
end

-- Whether any hold is on
function Holds.held(holds: Holds): boolean
	return next(holds.tokens) ~= nil
end

return Holds
