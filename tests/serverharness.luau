--!nocheck
-- Runs the real src/Server modules (PlayerData, Progression, Cosmetics) in Lune, against fakes: a clock the spec moves
-- by hand, players, remotes that record what was sent, and Server/TestStore for the DataStore. Not a spec itself. Pure
-- Shared modules are the real ones, the same copies the spec requires, so a change to Config shows on both sides.
-- Never touches Roblox or real records.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Config = require("../src/Shared/Config")
local TestStore = require("../src/Server/TestStore")
local World = require("./serverworld")

local Harness = {}

local function signal()
	local self = { listeners = {} }
	function self:Connect(fn)
		table.insert(self.listeners, fn)
		return {
			Disconnect = function()
				local at = table.find(self.listeners, fn)
				if at then
					table.remove(self.listeners, at)
				end
			end,
		}
	end
	return self
end

-- options: studio (boolean), latency (seconds each store call takes), store (a TestStore to share between servers),
-- job (this server's JobId), now (os.time at the start), policy (what PolicyService answers), and tables: a list of
-- modes, like { "1v1", "2v2" }, which also runs the real Match, Balls, TableService and TutorialService at tables of those
-- modes, on tests/serverworld's fake instances. Then players have characters, and h.press(player, table) is E.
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
		table.insert(
			queue,
			{ at = h.time + math.max(0, seconds or 0), order = order, thread = thread, args = table.pack(...) }
		)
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
		local from = h.time
		schedule(math.max(seconds or 0, 1 / 60), coroutine.running())
		coroutine.yield()
		return h.time - from
	end
	function h.advance(seconds)
		local finish = h.time + seconds
		while true do
			local best
			for i, item in queue do
				if
					item.at <= finish
					and (
						not best
						or item.at < queue[best].at
						or (item.at == queue[best].at and item.order < queue[best].order)
					)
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
		for _, fn in table.clone(remotes[name].OnServerEvent.listeners) do
			task.spawn(fn, player, ...)
		end
	end
	-- How many handlers a client's message on that remote reaches now
	function h.listening(name)
		return #remotes[name].OnServerEvent.listeners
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
	local world = if options.tables then World.new(signal) else nil
	if world then
		h.workspace = world.workspace
		h.workspace.GetServerTimeNow = function()
			return h.time
		end
		world.tables(options.tables, Config.Table)
		services.Players.CreateHumanoidModelFromDescription = function()
			if options.coachLatency then
				task.wait(options.coachLatency)
			end
			return world.character("Coach")
		end
		-- No mesh, so the balls are plain parts
		services.AssetService = {}
		-- E at a table, as its prompt hears it
		function h.press(player, tableModel)
			for _, fn in
				table.clone(tableModel.Felt.JoinPrompt:FindFirstChildOfClass("ProximityPrompt").Triggered.listeners)
			do
				task.spawn(fn, player)
			end
		end
	end
	-- ServerStorage and Instance.new, for Server/Fixtures' BindableFunction (made only in Studio with the test
	-- store); with a world, its own instances, else a plain stand-in that keeps children by name
	local makeInstance
	if world then
		services.ServerStorage = world.make("Folder")
		makeInstance = world.globals.Instance.new
	else
		local storage = { kids = {} }
		function storage:FindFirstChild(name)
			return self.kids[name]
		end
		services.ServerStorage = storage
		makeInstance = function(class)
			local object = { ClassName = class, Name = class }
			function object:Destroy()
				if storage.kids[self.Name] == self then
					storage.kids[self.Name] = nil
				end
			end
			function object:Invoke(...)
				return self.OnInvoke(...)
			end
			return setmetatable({}, {
				__index = object,
				__newindex = function(_, key, value)
					if key == "Parent" and value == storage then
						storage.kids[object.Name] = object
					end
					object[key] = value
				end,
			})
		end
	end
	h.ServerStorage = services.ServerStorage
	local game = { JobId = options.job or "job" }
	function game:GetService(name)
		return services[name] or error("harness has no service " .. name)
	end
	function game:BindToClose(fn)
		table.insert(closers, fn)
	end

	function h.join(userId)
		local player = {
			UserId = userId,
			Name = "P" .. userId,
			DisplayName = "P" .. userId,
			Parent = services.Players,
			attributes = {},
		}
		function player:SetAttribute(name, value)
			self.attributes[name] = value
		end
		function player:GetAttribute(name)
			return self.attributes[name]
		end
		if world then
			local plain = player
			player = world.make("Player")
			player.UserId, player.Name, player.DisplayName = userId, plain.Name, plain.DisplayName
			player.Character = world.character(plain.Name)
			player.Character.Parent = h.workspace
			world.list = world.list or world.make("Folder")
			player.Parent = world.list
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
			params = function()
				return { Table = Config.Table, Physics = Config.Physics }
			end,
		},
		["Server/Match"] = if world
			then nil
			else {
				onFinished = function(fn)
					table.insert(h.finishedListeners, fn)
				end,
				setLoadouts = function(fn)
					h.loadoutOf = fn
				end,
			},
		["Server/TableService"] = if world
			then nil
			else {
				busy = function(player)
					return h.inGame[player] == true
				end,
			},
		["Server/TestStore"] = TestStore,
	}
	-- Shared modules that use Roblox's own types, so Lune can't require them as they are
	local TYPED = { ["Shared/Theme"] = true, ["Shared/Seat"] = true, ["Shared/TableSpace"] = true }
	-- A module's globals, with the fake world's when there is one
	local function withWorld(environment)
		for name, value in if world then world.globals else {} do
			environment[name] = value
		end
		return environment
	end
	function h.require(path)
		if loaded[path] == nil then
			if path:sub(1, 7) == "Shared/" and not TYPED[path] then
				loaded[path] = require("../src/" .. path)
			else
				local chunk = luau.load(fs.readFile("src/" .. path .. ".luau"), {
					debugName = path,
					environment = withWorld({
						game = game,
						script = { Parent = node("Server") },
						task = task,
						require = function(target)
							return h.require(target.path)
						end,
						warn = function() end,
						print = function(...)
							h.printed = h.printed or {}
							table.insert(h.printed, table.concat({ ... }, " "))
						end,
						Instance = { new = makeInstance },
						Enum = {
							AnalyticsCustomFieldKeys = {
								CustomField01 = { Name = "CustomField01" },
								CustomField02 = { Name = "CustomField02" },
							},
						},
						Random = {
							new = function()
								return {
									NextNumber = function(_, low, high)
										return if low then (low + high) / 2 else 0.5
									end,
									NextInteger = function(_, low, high)
										return (low + high) // 2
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
					}),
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
	if world then
		h.require("Server/TableService").start()
		h.require("Server/TutorialService").start()
	end
	return h
end

return Harness
