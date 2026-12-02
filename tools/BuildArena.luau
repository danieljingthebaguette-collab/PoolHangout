--!strict
-- Builds the lodge's room as a blockout into Workspace.Lodge, from Config.Lodge through Shared/TableLayout: a plank
-- floor, walls with an open ceiling, the entrance and spawn area at the west end behind a low divider, and a runner
-- along the central aisle. Moves the SpawnLocation to the spawn spot and the lamps over Table1 and Table2, and removes
-- the old TestFloor once the new floor is in. tools/BuildTable.luau places the tables; run this first, then it.
--
-- Not synced to Studio. Run it in Studio's command bar in edit mode, or have Claude run it through the MCP's
-- execute_luau. Running it again rebuilds the room the same way. Save the place afterwards.
-- Like BuildTable: everything is staged and checked before anything in the place changes, and a failure puts back
-- what it moved. From the command bar the run is one undo step; another tool's open recording is left alone.

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):Clone()) :: any
local TableLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TableLayout")) :: any

local lodge = Config.Lodge
local room = TableLayout.room()
local slots = TableLayout.slots()

-- Painted, matte colors (docs/STYLE.md): the test floor's plank tones, dark plank walls, a warm red runner
local FLOOR_BASE = Color3.fromRGB(84, 54, 34) -- also the seams between planks
local PLANK_TONES = { Color3.fromRGB(150, 104, 68), Color3.fromRGB(162, 114, 76), Color3.fromRGB(172, 124, 82) }
local WALL_COLOR = Color3.fromRGB(92, 60, 40)
local RUNNER_COLOR = Color3.fromRGB(122, 46, 34)
local PLANK_WIDTH, SEAM = 2, 0.08
local MATTE = Enum.Material.SmoothPlastic

local function block(
	name: string,
	x0: number,
	x1: number,
	y0: number,
	y1: number,
	z0: number,
	z1: number,
	color: Color3
)
	local item = Instance.new("Part")
	item.Name = name
	item.Anchored = true
	item.Material = MATTE
	item.Color = color
	item.TopSurface = Enum.SurfaceType.Smooth
	item.BottomSurface = Enum.SurfaceType.Smooth
	item.Size = Vector3.new(math.abs(x1 - x0), y1 - y0, math.abs(z1 - z0))
	item.Position = Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	return item
end

local recording = ChangeHistoryService:TryBeginRecording("Build lodge")
local stage = Instance.new("Folder")
stage.Name = "Lodge"
local counts: { [string]: number } = {}
local function add(item: BasePart, parent: Instance?)
	counts[item.Name] = (counts[item.Name] or 0) + 1
	item.Parent = parent or stage
end

local ok, problem = pcall(function()
	local top, t = lodge.FloorTop, lodge.WallThickness
	local minX, maxX, minZ, maxZ = room.minX, room.maxX, room.minZ, room.maxZ

	-- Floor: one base slab under the walls too, and planks in three close tones in staggered rows along x
	add(block("Floor", minX - t, maxX + t, top - 1, top, minZ - t, maxZ + t, FLOOR_BASE))
	local planks = Instance.new("Folder")
	planks.Name = "Planks"
	planks.Parent = stage
	local seed = 20261130
	local function random(): number
		seed = seed * 16807 % 2147483647
		return seed / 2147483647
	end
	local z = minZ
	while z < maxZ - 1e-6 do
		local z1 = math.min(z + PLANK_WIDTH, maxZ)
		local x = minX - random() * 6
		while x < maxX - 1e-6 do
			local x1 = math.min(x + 4 + math.floor(random() * 11), maxX)
			local x0 = math.max(x, minX)
			if x1 - x0 > SEAM * 2 then
				local tone = PLANK_TONES[1 + math.floor(random() * #PLANK_TONES)]
				add(
					block(
						"Plank",
						x0 + SEAM / 2,
						x1 - SEAM / 2,
						top - 0.005,
						top + 0.045,
						z + SEAM / 2,
						z1 - SEAM / 2,
						tone
					),
					planks
				)
			end
			x = x1
		end
		z = z1
	end

	-- Runner along the central aisle, from the entrance to the far wall
	local half = lodge.AisleWidth / 2
	add(block("Runner", minX, maxX, top + 0.045, top + 0.065, -half, half, RUNNER_COLOR))

	-- Walls, open above. The west wall has the entrance; north, south and east are single parts, so a later wing
	-- replaces one of them
	local wallTop = top + lodge.WallHeight
	local gap = lodge.EntranceWidth / 2
	add(block("WallWest", minX - t, minX, top, wallTop, minZ - t, -gap, WALL_COLOR))
	add(block("WallWest", minX - t, minX, top, wallTop, gap, maxZ + t, WALL_COLOR))
	add(block("WallEast", maxX, maxX + t, top, wallTop, minZ - t, maxZ + t, WALL_COLOR))
	add(block("WallNorth", minX, maxX, top, wallTop, maxZ, maxZ + t, WALL_COLOR))
	add(block("WallSouth", minX, maxX, top, wallTop, minZ - t, minZ, WALL_COLOR))
	-- The low divider between the spawn area and the tables, open on the aisle
	local dividerTop, dx = top + lodge.DividerHeight, room.dividerX
	add(block("Divider", dx - 0.3, dx + 0.3, top, dividerTop, minZ, -gap, WALL_COLOR))
	add(block("Divider", dx - 0.3, dx + 0.3, top, dividerTop, gap, maxZ, WALL_COLOR))

	local expected: { [string]: number } =
		{ Floor = 1, Runner = 1, WallWest = 2, WallEast = 1, WallNorth = 1, WallSouth = 1, Divider = 2 }
	for name, n in expected do
		assert(counts[name] == n, `incomplete lodge stage: {counts[name] or 0} {name}, expected {n}`)
	end
	assert((counts.Plank or 0) > 100, "incomplete lodge stage: too few planks")
end)
if not ok then
	stage:Destroy()
end

-- Install: put in the new room, move the spawn and the lamps, then retire the old room and the TestFloor. Undone if
-- anything fails. The old room and the TestFloor stay in place until the end, then only leave the place (never
-- Destroy), so Studio's undo can bring them back.
local old = workspace:FindFirstChild("Lodge")
local spawn = workspace:FindFirstChild("SpawnLocation") :: BasePart?
local testFloor = workspace:FindFirstChild("TestFloor")
local lamps = workspace:FindFirstChild("Lamps")
local spawnBefore = spawn and spawn.CFrame
local lampsBefore: { [BasePart]: CFrame } = {}
if ok then
	ok, problem = pcall(function()
		stage.Parent = workspace
		if spawn then
			spawn.CFrame = CFrame.new(room.spawnX, lodge.FloorTop + spawn.Size.Y / 2, room.spawnZ)
		end
		-- The lamps hang over Table1 and Table2 again, in their old order (the one that was over the lower x first)
		if lamps then
			local glows: { BasePart } = {}
			for _, glow in lamps:GetChildren() do
				if glow:IsA("BasePart") then
					table.insert(glows, glow)
					lampsBefore[glow] = glow.CFrame
				end
			end
			table.sort(glows, function(a, b)
				return a.Position.X < b.Position.X
			end)
			local feltTop = lodge.FeltCentreY + 0.2
			for i, glow in glows do
				local slot = slots[i]
				if slot then
					glow.CFrame = CFrame.new(slot.x, feltTop + lodge.LampHeight, slot.z)
				end
			end
		end
	end)
	if not ok then
		stage:Destroy()
		if spawn and spawnBefore then
			spawn.CFrame = spawnBefore
		end
		for glow, cframe in lampsBefore do
			glow.CFrame = cframe
		end
	else
		-- They only leave the place, so Studio's undo can put them back (Destroy locks a part's parent, which undo
		-- can't restore)
		if old then
			old.Parent = nil
		end
		if testFloor then
			testFloor.Parent = nil
		end
	end
end

if recording then
	ChangeHistoryService:FinishRecording(
		recording,
		if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel
	)
end
if not ok then
	error(`Lodge build failed; the place is as it was: {problem}`, 0)
end
print(
	string.format(
		"Built the lodge: %.0f × %.0f studs inside, %d planks, spawn at (%.1f, %.1f). Now run tools/BuildTable.luau, then save the place.",
		room.maxX - room.minX,
		room.maxZ - room.minZ,
		counts.Plank or 0,
		room.spawnX,
		room.spawnZ
	)
)
