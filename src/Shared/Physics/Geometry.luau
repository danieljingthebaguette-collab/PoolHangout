--!strict
-- The table's layout in table space (see ARCHITECTURE.md), worked out from Config.Table or a shot's params.

-- The Config.Table numbers the layout comes from
export type TableParams = {
	Length: number,
	Width: number,
	BallRadius: number,
	CornerPocketMouth: number,
	SidePocketMouth: number,
	RackGap: number,
}
export type Rail = { ax: number, ay: number, bx: number, by: number }
export type Pocket = { x: number, y: number, radius: number }
export type Layout = {
	rails: { Rail },
	pockets: { Pocket },
	rack: { { x: number, y: number } },
	headLineX: number,
}

local Geometry = {}

function Geometry.build(tableParams: TableParams): Layout
	local halfLength, halfWidth = tableParams.Length / 2, tableParams.Width / 2
	-- A corner pocket's mouth is measured across its diagonal opening, like a real table's
	local cornerGap = tableParams.CornerPocketMouth / math.sqrt(2)
	local sideGap = tableParams.SidePocketMouth / 2

	-- Straight cushions with gaps for the pockets. Their ends are the pockets' jaws.
	local rails: { Rail } = {}
	for _, y in { -halfWidth, halfWidth } do
		table.insert(rails, { ax = -halfLength + cornerGap, ay = y, bx = -sideGap, by = y })
		table.insert(rails, { ax = sideGap, ay = y, bx = halfLength - cornerGap, by = y })
	end
	for _, x in { -halfLength, halfLength } do
		table.insert(rails, { ax = x, ay = -halfWidth + cornerGap, bx = x, by = halfWidth - cornerGap })
	end

	-- Pocket ids: 1–3 along the −y side from the head end to the foot end, 4–6 along the +y side.
	-- A ball drops once its center is within a pocket's radius.
	local pockets: { Pocket } = {}
	for _, y in { -halfWidth, halfWidth } do
		table.insert(pockets, { x = -halfLength, y = y, radius = tableParams.CornerPocketMouth / 2 })
		table.insert(pockets, { x = 0, y = y, radius = sideGap })
		table.insert(pockets, { x = halfLength, y = y, radius = tableParams.CornerPocketMouth / 2 })
	end

	-- 15 balls in a triangle, RackGap apart: the first on the foot spot, the rows behind it toward the foot rail
	local spacing = 2 * tableParams.BallRadius + tableParams.RackGap
	local rack: { { x: number, y: number } } = {}
	for row = 0, 4 do
		for i = 0, row do
			table.insert(
				rack,
				{ x = tableParams.Length / 4 + row * math.sqrt(3) / 2 * spacing, y = (i - row / 2) * spacing }
			)
		end
	end

	return { rails = rails, pockets = pockets, rack = rack, headLineX = -tableParams.Length / 4 }
end

-- The same layout as Geometry.build, made once per set of table numbers and reused, for display code that asks every
-- frame (the aim indicator). Frozen all the way down, so nobody can change the shared copy; a new set of numbers (a
-- physics test slider) builds a new one. The physics keeps calling Geometry.build.
local cache: { [string]: Layout } = {}
local function freeze(value: any)
	for _, inner in value do
		if type(inner) == "table" then
			freeze(inner)
		end
	end
	table.freeze(value)
end
function Geometry.cached(tableParams: TableParams): Layout
	local key = table.concat({
		tableParams.Length,
		tableParams.Width,
		tableParams.BallRadius,
		tableParams.CornerPocketMouth,
		tableParams.SidePocketMouth,
		tableParams.RackGap,
	}, " ")
	local layout = cache[key]
	if not layout then
		layout = Geometry.build(tableParams)
		freeze(layout)
		cache[key] = layout
	end
	return layout
end

-- A Barrier from (ax, ay) to (bx, by), `half` thick on each side: the four rails round its outline, in the same
-- order and with the same arithmetic as Simulate.start, so the aim indicator stops exactly where a shot bounces
function Geometry.barrierRails(ax: number, ay: number, bx: number, by: number, half: number): { Rail }
	local dx, dy = bx - ax, by - ay
	local length = math.sqrt(dx * dx + dy * dy)
	if length <= 0 then
		return {}
	end
	local nx, ny = -dy / length * half, dx / length * half
	local corners = { { ax + nx, ay + ny }, { bx + nx, by + ny }, { bx - nx, by - ny }, { ax - nx, ay - ny } }
	local rails: { Rail } = {}
	for i = 1, 4 do
		local a, b = corners[i], corners[i % 4 + 1]
		table.insert(rails, { ax = a[1], ay = a[2], bx = b[1], by = b[2] })
	end
	return rails
end

-- Pocket Block's lid over pocket `index`: a rail from jaw to jaw, across the pocket's mouth
function Geometry.lid(tableParams: TableParams, index: number): Rail
	local halfLength, halfWidth = tableParams.Length / 2, tableParams.Width / 2
	-- Pockets 1–3 run along the −y side from the head end, 4–6 along the +y side
	local sideY = if index <= 3 then -1 else 1
	local along = (index - 1) % 3 - 1 -- −1 head corner, 0 side, 1 foot corner
	if along == 0 then
		local sideGap = tableParams.SidePocketMouth / 2
		return { ax = -sideGap, ay = sideY * halfWidth, bx = sideGap, by = sideY * halfWidth }
	end
	local cornerGap = tableParams.CornerPocketMouth / math.sqrt(2)
	return {
		ax = along * (halfLength - cornerGap),
		ay = sideY * halfWidth,
		bx = along * halfLength,
		by = sideY * (halfWidth - cornerGap),
	}
end

return Geometry
