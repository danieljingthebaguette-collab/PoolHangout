--!strict
-- A box's chances as one line per rarity (U31): "Common 60%: Maple, Walnut, Pastel", in the rarities' order. When a
-- rarity's items don't share its chance equally, each name keeps its own: "Rare 15%: Neon Set 10%, Sparks 5%". Pure
-- Luau, so Lune tests it; the Shop draws the lines (Client/CosmeticShop).

local OddsLines = {}

export type Entry = { name: string, rarity: string, chance: number }

local ORDER = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }

-- A share as a percentage: whole numbers plain, anything else to one decimal
function OddsLines.percent(share: number): string
	local tenths = math.floor(share * 1000 + 0.5)
	return if tenths % 10 == 0 then `{tenths // 10}%` else string.format("%.1f%%", tenths / 10)
end

function OddsLines.lines(entries: { Entry }): { string }
	local byRarity: { [string]: { Entry } } = {}
	local extra: { string } = {}
	for _, entry in entries do
		if not byRarity[entry.rarity] then
			byRarity[entry.rarity] = {}
			if not table.find(ORDER, entry.rarity) then
				table.insert(extra, entry.rarity)
			end
		end
		table.insert(byRarity[entry.rarity], entry)
	end
	local order = table.clone(ORDER)
	table.move(extra, 1, #extra, #order + 1, order)
	local out: { string } = {}
	for _, rarity in order do
		local group = byRarity[rarity]
		if group then
			local total, equal = 0, true
			for _, entry in group do
				total += entry.chance
				equal = equal and math.abs(entry.chance - group[1].chance) < 1e-9
			end
			local names: { string } = {}
			for _, entry in group do
				table.insert(names, if equal then entry.name else `{entry.name} {OddsLines.percent(entry.chance)}`)
			end
			table.insert(out, `{rarity} {OddsLines.percent(total)}: {table.concat(names, ", ")}`)
		end
	end
	return out
end

return OddsLines
