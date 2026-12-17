--!strict
-- A DataStore that lives in memory, for testing saves without touching real player records (docs/PROGRESSION.md:
-- Testing saves). Server/PlayerData uses it in Studio when Config.Debug.TestStore is on, and Lune tests use it with
-- several "servers" sharing one store. It does what PlayerData needs of a DataStore: UpdateAsync, with each value
-- copied in and out as if it went over the network, and failures on demand. Pure Luau, no Roblox services.

local TestStore = {}

export type Store = {
	-- Stored values by key
	data: { [string]: any },
	-- The next this many calls fail, as a DataStore outage would
	failNext: number,
	-- Every call fails while this is on
	down: boolean,
	-- How many calls were made, and how many wrote
	calls: number,
	writes: number,
	UpdateAsync: (self: Store, key: string, transform: (any, any?) -> (any, any?)) -> any,
	GetAsync: (self: Store, key: string) -> any,
}

-- A copy as a DataStore would keep it: tables copied all the way down, nothing shared with the caller
local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[copy(k)] = copy(v)
	end
	return out
end

local function fail(self: Store)
	self.calls += 1
	if self.down then
		error("TestStore: the store is down")
	end
	if self.failNext > 0 then
		self.failNext -= 1
		error("TestStore: this call failed")
	end
end

function TestStore.new(): Store
	local store = {
		data = {},
		failNext = 0,
		down = false,
		calls = 0,
		writes = 0,
	} :: any
	function store.UpdateAsync(self: Store, key: string, transform: (any, any?) -> (any, any?)): any
		fail(self)
		local result = transform(copy(self.data[key]), nil)
		if result == nil then
			return nil
		end
		self.data[key] = copy(result)
		self.writes += 1
		return copy(result)
	end
	function store.GetAsync(self: Store, key: string): any
		fail(self)
		return copy(self.data[key])
	end
	return store :: Store
end

return TestStore
