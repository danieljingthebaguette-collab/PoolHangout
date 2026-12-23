--!strict
-- Where the lodge's tables stand and the room around them, worked out from Config.Lodge. Pure, so Lune can test it;
-- tools/BuildTable.luau places the tables and tools/BuildArena.luau builds the room from it.
-- Coordinates are world studs on the floor plan: x along the room, z across it, with the central aisle at z = 0.

local Config = require("./Config")

export type Slot = { name: string, mode: "1v1" | "2v2", x: number, z: number, built: boolean }
export type Room = {
	minX: number, -- the room's inside, walls excluded
	maxX: number,
	minZ: number,
	maxZ: number,
	dividerX: number, -- the low wall between the spawn area (x < dividerX) and the tables
	spawnX: number, -- the spawn pad's centre
	spawnZ: number,
}

local TableLayout = {}

-- How far a table, its seats and its shooters reach from its centre, along x and z
function TableLayout.reach(): (number, number)
	local tableParams, stance, lodge = Config.Table, Config.Stance, Config.Lodge
	local halfX = tableParams.Length / 2 + stance.TableEdge + lodge.StanceRoom
	-- The seat markers stand Stance.Clear past the rails and are 3 studs deep (docs/MODELS.md)
	local halfZ = tableParams.Width / 2 + stance.TableEdge + stance.Clear + 1.5
	return halfX, halfZ
end

-- Row r's centre: rows alternate south (−z) and north (+z) of the aisle, moving outward
local function rowZ(row: number): number
	local side = if row % 2 == 1 then -1 else 1
	local step = math.floor((row - 1) / 2)
	return side * (Config.Lodge.PitchZ / 2 + step * Config.Lodge.PitchZ)
end

-- Every spot the grid can hold, in the order they get built: first the two rows by the aisle across the first three
-- columns (Table1–6), then those rows' last columns, then the outer rows, a pair at a time. Config.Lodge.TwoVsTwo lists
-- the 2v2 tables; the rest are 1v1, so Table1 stays the 1v1 the physics test mode uses and Table2 the 2v2.
function TableLayout.slots(): { Slot }
	local lodge = Config.Lodge
	local order: { { number } } = {}
	local function add(column: number, row: number)
		table.insert(order, { column, row })
	end
	for column = 1, math.min(3, lodge.Columns) do
		add(column, 1)
		add(column, 2)
	end
	for column = 4, lodge.Columns do
		add(column, 1)
		add(column, 2)
	end
	for row = 3, lodge.Rows, 2 do
		for column = 1, lodge.Columns do
			add(column, row)
			if row + 1 <= lodge.Rows then
				add(column, row + 1)
			end
		end
	end
	local slots: { Slot } = {}
	for index = 1, math.min(#order, lodge.Capacity) do
		local column, row = order[index][1], order[index][2]
		table.insert(slots, {
			name = `Table{index}`,
			mode = if table.find(lodge.TwoVsTwo, index) then "2v2" else "1v1",
			x = lodge.FirstColumnX + (column - 1) * lodge.PitchX,
			z = rowZ(row),
			built = index <= lodge.Built,
		})
	end
	return slots
end

-- The room for the built tables: the walkway past their reach on every side, and the spawn area at the west end
function TableLayout.room(): Room
	local lodge = Config.Lodge
	local halfX, halfZ = TableLayout.reach()
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, slot in TableLayout.slots() do
		if slot.built then
			minX = math.min(minX, slot.x - halfX)
			maxX = math.max(maxX, slot.x + halfX)
			minZ = math.min(minZ, slot.z - halfZ)
			maxZ = math.max(maxZ, slot.z + halfZ)
		end
	end
	local dividerX = minX - lodge.Walkway
	return {
		minX = dividerX - lodge.SpawnDepth,
		maxX = maxX + lodge.Walkway,
		minZ = minZ - lodge.Walkway,
		maxZ = maxZ + lodge.Walkway,
		dividerX = dividerX,
		spawnX = dividerX - lodge.SpawnDepth / 2,
		spawnZ = 0,
	}
end

return TableLayout
