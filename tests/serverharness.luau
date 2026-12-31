--!nocheck
-- Runs the real src/Server modules (PlayerData, Progression, Cosmetics) in Lune, against fakes: a clock the spec moves
-- by hand, players, remotes that record what was sent, and Server/TestStore for the DataStore. Not a spec itself. Pure
-- Shared modules are the real ones, the same copies the spec requires, so a change to Config shows on both sides.
-- Never touches Roblox or real records.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local TestStore = require("../src/Server/TestStore")

local Harness = {}

local function signal()
	local self = { listeners = {} }
	function self:Connect(fn)
		table.insert(self.listeners, fn)
		return { Disconnect = function() end }
	end
	return self
end

-- options: studio (boolean), latency (seconds each store call takes), store (a TestStore to share between servers),
-- job (this server's JobId), now (os.time at the start), policy (what PolicyService answers)
function Harness.new(options)
	options = options or {}
	local h = {
		time = 0,
		sent = {},
		store = options.store or TestStore.new(),
		latency = options.latency or 0,
		errors = {},
		inGame = {},
		finished = nil,
		finishedListeners = {},
		analytics = {},
		loadoutOf = nil,
	}
	local start = options.now or 1_800_000_000

	-- The clock: threads waiting, woken in order by h.advance
	local queue, order = {}, 0
	local function resume(thread, ...)
		local ok, problem = coroutine.resume(thread, ...)
		if not ok then
			table.insert(h.errors, tostring(problem))
		end
	end
	local function schedule(seconds, thread, ...)
		order += 1
		table.insert(queue, { at = h.time + math.max(0, seconds or 0), order = order, thread = thread, args = table.pack(...) })
	end
	local task = {}
	function task.spawn(fn, ...)
		local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
		resume(thread, ...)
		return thread
	end
	function task.delay(seconds, fn, ...)
		schedule(seconds, coroutine.create(fn), ...)
	end
	function task.defer(fn, ...)
		schedule(0, coroutine.create(fn), ...)
	end
	function task.wait(seconds)
		-- A frame at least, so a loop on task.wait() moves the clock on
		schedule(math.max(seconds or 0, 1 / 60), coroutine.running())
		return coroutine.yield()
	end
	function h.advance(seconds)
		local finish = h.time + seconds
		while true do
			local best
			for i, item in queue do
				if
					item.at <= finish
					and (not best or item.at < queue[best].at or (item.at == queue[best].at and item.order < queue[best].order))
				then
					best = i
				end
			end
			if not best then
				break
			end
			local item = table.remove(queue, best)
			h.time = math.max(h.time, item.at)
			resume(item.thread, table.unpack(item.args, 1, item.args.n))
		end
		h.time = finish
	end

	local remotes = setmetatable({}, {
		__index = function(self, name)
			local remote = { OnServerEvent = signal() }
			function remote:FireClient(player, ...)
				table.insert(h.sent, { remote = name, player = player, args = table.pack(...) })
			end
			function remote:FireAllClients(...)
				table.insert(h.sent, { remote = name, args = table.pack(...) })
			end
			rawset(self, name, remote)
			return remote
		end,
	})
	-- A client's message: every handler on that remote hears it
	function h.fire(name, player, ...)
		for _, fn in remotes[name].OnServerEvent.listeners do
			task.spawn(fn, player, ...)
		end
	end
	-- A game decided: everything listening to Match.onFinished hears it
	function h.finished(result)
		for _, fn in h.finishedListeners do
			task.spawn(fn, result)
		end
	end
	-- How many messages were sent on
	-- `name`, and the last one's values
	function h.got(name)
		local count, last = 0, nil
		for _, message in h.sent do
			if message.remote == name then
				count += 1
				last = message.args
			end
		end
		return count, last
	end

	local added, removing, closers, list = signal(), signal(), {}, {}
	local services = {
		Players = {
			PlayerAdded = added,
			PlayerRemoving = removing,
			GetPlayers = function()
				return table.clone(list)
			end,
		},
		RunService = {
			IsStudio = function()
				return options.studio == true
			end,
		},
		HttpService = {
			made = 0,
			GenerateGUID = function(self)
				self.made += 1
				return `guid-{options.job or "job"}-{self.made}`
			end,
		},
		DataStoreService = {
			GetDataStore = function()
				return {
					UpdateAsync = function(_, key, transform)
						if h.latency > 0 then
							task.wait(h.latency)
						end
						return h.store:UpdateAsync(key, transform)
					end,
				}
			end,
		},
		PolicyService = {
			GetPolicyInfoForPlayerAsync = function()
				if options.policyLatency then
					task.wait(options.policyLatency)
				end
				return options.policy or { ArePaidRandomItemsRestricted = false }
			end,
		},
		ReplicatedStorage = { Shared = {} },
		-- What was logged, by call name, or an error while options.analyticsDown
		AnalyticsService = setmetatable({}, {
			__index = function(_, name)
				return function(_, player, ...)
					if options.analyticsDown then
						error("analytics is down")
					end
					table.insert(h.analytics, { call = name, player = player, args = { ... } })
				end
			end,
		}),
	}
	local game = { JobId = options.job or "job" }
	function game:GetService(name)
		return services[name] or error("harness has no service " .. name)
	end
	function game:BindToClose(fn)
		table.insert(closers, fn)
	end

	function h.join(userId)
		local player = { UserId = userId, Name = "P" .. userId, DisplayName = "P" .. userId, Parent = services.Players, attributes = {} }
		function player:SetAttribute(name, value)
			self.attributes[name] = value
		end
		function player:GetAttribute(name)
			return self.attributes[name]
		end
		table.insert(list, player)
		for _, fn in added.listeners do
			task.spawn(fn, player)
		end
		return player
	end
	function h.leave(player)
		table.remove(list, table.find(list, player))
		player.Parent = nil
		for _, fn in removing.listeners do
			task.spawn(fn, player)
		end
	end
	-- Whether every BindToClose handler has returned is in h.closed, once the clock moves on
	function h.shutDown()
		h.closed = false
		task.spawn(function()
			for _, fn in closers do
				fn()
			end
			h.closed = true
		end)
	end

	-- Script paths, as script.Parent.X and ReplicatedStorage.Shared.X.Y give them
	local function node(path)
		return setmetatable({ path = path }, {
			__index = function(_, name)
				return node(path .. "/" .. name)
			end,
		})
	end
	services.ReplicatedStorage.Shared = node("Shared")
	local loaded = {
		["Shared/Remotes"] = remotes,
		["Shared/PhysicsTestAccess"] = {
			canTest = function()
				return options.studio == true
			end,
		},
		["Server/Match"] = {
			onFinished = function(fn)
				table.insert(h.finishedListeners, fn)
			end,
			setLoadouts = function(fn)
				h.loadoutOf = fn
			end,
		},
		["Server/TableService"] = {
			busy = function(player)
				return h.inGame[player] == true
			end,
		},
		["Server/TestStore"] = TestStore,
	}
	function h.require(path)
		if loaded[path] == nil then
			if path:sub(1, 7) == "Shared/" then
				loaded[path] = require("../src/" .. path)
			else
				local chunk = luau.load(fs.readFile("src/" .. path .. ".luau"), {
					debugName = path,
					environment = {
						game = game,
						script = { Parent = node("Server") },
						task = task,
						require = function(target)
							return h.require(target.path)
						end,
						warn = function() end,
						Enum = {
							AnalyticsCustomFieldKeys = {
								CustomField01 = { Name = "CustomField01" },
								CustomField02 = { Name = "CustomField02" },
							},
						},
						Random = {
							new = function()
								return {
									NextNumber = function()
										return 0.5
									end,
								}
							end,
						},
						os = setmetatable({
							clock = function()
								return h.time
							end,
							time = function()
								return math.floor(start + h.time)
							end,
						}, { __index = os }),
					},
				})
				loaded[path] = chunk()
			end
		end
		return loaded[path]
	end

	h.PlayerData = h.require("Server/PlayerData")
	h.Progression = h.require("Server/Progression")
	h.Cosmetics = h.require("Server/Cosmetics")
	h.PlayerData.start()
	h.Progression.start()
	h.Cosmetics.start()
	return h
end

return Harness
