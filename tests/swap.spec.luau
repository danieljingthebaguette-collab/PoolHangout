--!strict
-- Swapping slow builds (Client/Swap): only the newest stays up, whichever order they finish in
local Swap = require("../src/Client/Swap")

return function(test, check)
	-- A swap whose builds wait to be finished by hand, and what's up now, in order
	local function stage()
		local swap = Swap.new()
		local up: { string } = {}
		local function start(name: string): () -> ()
			local waiting = coroutine.create(function()
				swap(function()
					coroutine.yield()
					table.insert(up, name)
					return function()
						local at = table.find(up, name)
						assert(at, `{name} taken down twice`)
						table.remove(up, at)
					end
				end)
			end)
			assert(coroutine.resume(waiting))
			return function()
				assert(coroutine.resume(waiting))
			end
		end
		return up, start
	end

	test("swap: a new build takes down the one before", function()
		local up, start = stage()
		start("A")()
		check.equal(table.concat(up, " "), "A")
		local finish = start("B")
		check.equal(table.concat(up, " "), "")
		finish()
		check.equal(table.concat(up, " "), "B")
	end)

	test("swap: A, B and back to A while the first A still waits leaves one, in any order they finish", function()
		for _, order in { { 1, 2, 3 }, { 1, 3, 2 }, { 2, 1, 3 }, { 2, 3, 1 }, { 3, 1, 2 }, { 3, 2, 1 } } do
			local up, start = stage()
			local finish = { start("A, first"), start("B"), start("A, again") }
			for _, which in order do
				finish[which]()
			end
			check.equal(table.concat(up, " "), "A, again")
			-- And that one still goes with the next switch
			start("C")()
			check.equal(table.concat(up, " "), "C")
		end
	end)
end
