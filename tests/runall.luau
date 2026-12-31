--!strict
-- Every spec, each file in its own Lune process, JOBS at a time (default 4). Same tests as tests/run, same exit code.
--     lune run tests/runall
local fs = require("@lune/fs")
local process = require("@lune/process")
local task = require("@lune/task")

local paths: { string } = {}
for _, name in fs.readDir("tests") do
	if string.sub(name, -10) == ".spec.luau" then
		table.insert(paths, "tests/" .. name)
	end
end
-- physics times a break, so it runs alone, last; the longest others start first
local FIRST = { "ratiocombos", "games", "combos", "spinenergy", "placements" }
local ALONE = "tests/physics.spec.luau"
local function rank(path: string): number
	return table.find(FIRST, string.match(path, "tests/(.-)%.spec") or "") or 99
end
table.sort(paths, function(a, b)
	return if rank(a) ~= rank(b) then rank(a) < rank(b) else a < b
end)
table.remove(paths, table.find(paths, ALONE) :: number)

local started, passed, failed, files, bad, nextUp = os.clock(), 0, 0, 0, 0, 1
local function one(path: string)
	local result = process.exec("lune", { "run", "tests/run", path })
	local p, f, n = string.match(result.stdout, "(%d+) passed, (%d+) failed %((%d+) file")
	files += 1
	passed, failed = passed + (tonumber(p) or 0), failed + (tonumber(f) or 0)
	-- No summary, or more than its own file, is a failure too, so nothing can go missing quietly
	if not result.ok or n ~= "1" or f ~= "0" then
		bad += 1
		print(`{path}\n{result.stdout}{result.stderr}`)
	end
end
local running = 0
for _ = 1, tonumber(process.env.JOBS) or 4 do
	running += 1
	task.spawn(function()
		while nextUp <= #paths do
			nextUp += 1
			one(paths[nextUp - 1])
		end
		running -= 1
	end)
end
while running > 0 do
	task.wait(0.05)
end
one(ALONE)
print(string.format("%d passed, %d failed (%d files, %.2f s)", passed, failed, files, os.clock() - started))
process.exit(if bad > 0 then 1 else 0)
