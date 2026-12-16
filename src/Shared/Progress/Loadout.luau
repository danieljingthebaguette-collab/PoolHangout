--!strict
-- The abilities a player brings into a game (docs/PROGRESSION.md): up to Config.Progress.Loadout.Slots of the ones
-- they own. Pure, so Lune tests it. The server checks every loadout a client sends with `check`, and cleans a saved
-- one with `clean`, since an ability can stop being live or owned between sessions.

local Config = require("../Config")
local Abilities = require("./Abilities")

local Loadout = {}

export type Owned = { [string]: boolean }

-- A loadout from a client: a list of ability ids, every one owned and live, no repeats, between Min and Slots long.
-- Returns the list, or nil and why it was turned down.
function Loadout.check(raw: unknown, owned: Owned): ({ string }?, string?)
	if type(raw) ~= "table" then
		return nil, "Not a loadout"
	end
	local input = raw :: { [any]: any }
	local count = 0
	for _ in input do
		count += 1
	end
	if count ~= #input then
		return nil, "Not a loadout"
	end
	local slots = Config.Progress.Loadout
	if count > slots.Slots then
		return nil, `Up to {slots.Slots} abilities`
	end
	if count < slots.Min then
		return nil, "Equip at least one ability"
	end
	local seen: { [string]: boolean } = {}
	local list = {}
	for _, id in input do
		local ability = Abilities.get(id)
		if not ability then
			return nil, "Unknown ability"
		elseif not ability.live then
			return nil, `{ability.name} isn't playable yet`
		elseif not owned[ability.id] then
			return nil, `You don't own {ability.name}`
		elseif seen[ability.id] then
			return nil, `{ability.name} is already equipped`
		end
		seen[ability.id] = true
		table.insert(list, ability.id)
	end
	return list, nil
end

-- A saved loadout made valid: unknown, unowned, non-live and repeated entries dropped, cut to the slots, and topped
-- up from the owned live abilities in catalog order if it ends up shorter than Min
function Loadout.clean(raw: unknown, owned: Owned): { string }
	local list: { string } = {}
	local seen: { [string]: boolean } = {}
	local slots = Config.Progress.Loadout
	if type(raw) == "table" then
		for _, id in raw :: { any } do
			if #list >= slots.Slots then
				break
			end
			local ability = Abilities.get(id)
			if ability and ability.live and owned[ability.id] and not seen[ability.id] then
				seen[ability.id] = true
				table.insert(list, ability.id)
			end
		end
	end
	if #list < slots.Min then
		for _, ability in Abilities.LIST do
			if #list >= slots.Slots then
				break
			end
			if ability.live and owned[ability.id] and not seen[ability.id] then
				seen[ability.id] = true
				table.insert(list, ability.id)
			end
		end
	end
	return list
end

-- A new player's loadout: their starters, as many as fit
function Loadout.starter(owned: Owned): { string }
	return Loadout.clean(nil, owned)
end

return Loadout
