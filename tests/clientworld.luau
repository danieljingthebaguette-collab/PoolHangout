--!nocheck
-- A small fake of the Roblox client for the effect cleanup spec (tests/effectcleanup.spec.luau): instances with
-- parents, properties and signals, a clock the spec moves by hand that runs task.delay/wait and fires Heartbeat and
-- RenderStepped, TweenService tweens that finish on that clock, and the real src/ modules loaded through their own
-- `script` and ReplicatedStorage paths, with any module swapped for a stub. Lune's own Vector3, CFrame, Color3, UDim2
-- and Enum. It counts what cleanup is about: instances made and not destroyed, connections still connected and tweens
-- still running. Not a spec itself, and it only knows what the effect modules use.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local World = {}

-- src/ as a table, read once up front: a metamethod can't wait on the file system
local tree = {}
local function scan(dir)
	local entries = {}
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			entries[name] = "dir"
			scan(path)
		elseif string.sub(name, -5) == ".luau" then
			entries[string.sub(name, 1, -6)] = "file"
		end
	end
	tree[dir] = entries
end
scan("src/Shared")
scan("src/Client")
local sources = {}

local PARTS = { Part = true, WedgePart = true, MeshPart = true, CornerWedgePart = true }
local GUIS = {
	Frame = true,
	TextLabel = true,
	TextButton = true,
	ImageLabel = true,
	ImageButton = true,
	ScrollingFrame = true,
	CanvasGroup = true,
	ViewportFrame = true,
}
local SIGNALS = {
	Destroying = true,
	Changed = true,
	AncestryChanged = true,
	ChildAdded = true,
	ChildRemoved = true,
	Activated = true,
	MouseButton1Click = true,
	InputBegan = true,
	InputChanged = true,
	InputEnded = true,
	MouseEnter = true,
	MouseLeave = true,
	OnClientEvent = true,
	Ended = true,
	Stopped = true,
}

function World.new()
	local w = { time = 0, made = {}, errors = {}, stubs = {}, connected = 0 }

	-- Signals: each connection counted while it's connected
	local function signal()
		local self = { listeners = {} }
		local function add(fn, once)
			local entry = { fn = fn, once = once, live = true }
			table.insert(self.listeners, entry)
			w.connected += 1
			local sig, connection = self, {}
			function connection:Disconnect()
				if entry.live then
					entry.live = false
					w.connected -= 1
					local at = table.find(sig.listeners, entry)
					if at then
						table.remove(sig.listeners, at)
					end
				end
			end
			return setmetatable(connection, {
				__index = function(_, key)
					return if key == "Connected" then entry.live else nil
				end,
			})
		end
		function self:Connect(fn)
			return add(fn, false)
		end
		function self:Once(fn)
			return add(fn, true)
		end
		function self:Wait()
			local thread = coroutine.running()
			add(function(...)
				coroutine.resume(thread, ...)
			end, true)
			return coroutine.yield()
		end
		function self:Fire(...)
			for _, entry in table.clone(self.listeners) do
				if entry.live then
					if entry.once then
						entry.live = false
						w.connected -= 1
						table.remove(self.listeners, table.find(self.listeners, entry))
					end
					local ok, problem = pcall(entry.fn, ...)
					if not ok then
						table.insert(w.errors, tostring(problem))
					end
				end
			end
		end
		-- A destroyed instance's own signals go with it, as in Roblox: not a leak
		function self:Clear()
			for _, entry in self.listeners do
				if entry.live then
					entry.live = false
					w.connected -= 1
				end
			end
			table.clear(self.listeners)
		end
		return self
	end
	w.signal = signal

	-- Instances
	local state = {}
	local methods = {}
	local meta = {}
	local make

	local function isA(class, wanted)
		if wanted == "Instance" or class == wanted then
			return true
		elseif wanted == "BasePart" then
			return PARTS[class] == true
		elseif wanted == "PVInstance" then
			return PARTS[class] == true or class == "Model"
		elseif wanted == "GuiObject" then
			return GUIS[class] == true
		elseif wanted == "GuiButton" then
			return class == "TextButton" or class == "ImageButton"
		elseif wanted == "LayerCollector" then
			return class == "ScreenGui"
		end
		return false
	end

	-- A folder standing for a directory of src/: its modules appear as children on first use
	local function module(self, key)
		local s = state[self]
		if not s.dir or type(key) ~= "string" then
			return nil
		end
		local path = s.dir .. "/" .. key
		local kind = tree[s.dir] and tree[s.dir][key]
		if kind == "file" then
			local child = make("ModuleScript")
			child.Name = key
			state[child].file = path .. ".luau"
			child.Parent = self
			return child
		elseif kind == "dir" then
			local child = make("Folder")
			child.Name = key
			state[child].dir = path
			child.Parent = self
			return child
		end
		return nil
	end

	function meta.__index(self, key)
		local s = state[self]
		if methods[key] then
			return methods[key]
		elseif SIGNALS[key] then
			s.signals[key] = s.signals[key] or signal()
			return s.signals[key]
		elseif key == "ClassName" then
			return s.class
		elseif key == "Parent" then
			return s.parent
		elseif key == "Position" and PARTS[s.class] then
			return s.props.CFrame.Position
		elseif s.props[key] ~= nil then
			return s.props[key]
		end
		for _, child in s.children do
			if child.Name == key then
				return child
			end
		end
		return module(self, key)
	end
	function meta.__newindex(self, key, value)
		local s = state[self]
		if key == "Parent" then
			if s.destroyed then
				error("The Parent property of " .. tostring(s.props.Name) .. " is locked")
			end
			if s.parent then
				local siblings = state[s.parent].children
				local at = table.find(siblings, self)
				if at then
					table.remove(siblings, at)
				end
			end
			s.parent = value
			if value then
				table.insert(state[value].children, self)
				-- As in Roblox, the new parent hears of it (U37)
				local added = state[value].signals.ChildAdded
				if added then
					added:Fire(self)
				end
			end
		elseif key == "Position" and PARTS[s.class] then
			s.props.CFrame = s.props.CFrame.Rotation + value
		else
			s.props[key] = value
			if s.changed[key] then
				s.changed[key]:Fire()
			end
		end
	end
	meta.__tostring = function(self)
		return tostring(state[self].props.Name)
	end

	function make(class)
		local self = setmetatable({}, meta)
		local props = { Name = class, Visible = true }
		state[self] = { class = class, props = props, children = {}, attributes = {}, signals = {}, changed = {} }
		if PARTS[class] then
			props.CFrame, props.Size, props.Transparency = roblox.CFrame.new(), roblox.Vector3.new(4, 1, 2), 0
			props.Color = roblox.Color3.new(1, 1, 1)
		elseif GUIS[class] or class == "ScreenGui" then
			props.AbsoluteSize, props.AbsolutePosition = roblox.Vector2.new(100, 100), roblox.Vector2.new(0, 0)
			props.Size, props.Position = roblox.UDim2.new(), roblox.UDim2.new()
			props.ZIndex, props.BackgroundTransparency, props.GroupTransparency = 1, 0, 0
			props.TextBounds = roblox.Vector2.new(50, 14)
		elseif class == "UIListLayout" or class == "UIGridLayout" then
			props.AbsoluteContentSize = roblox.Vector2.new(100, 100)
		elseif class == "UIScale" then
			props.Scale = 1
		end
		table.insert(w.made, self)
		return self
	end
	w.make = make
	function w.destroyed(instance)
		return state[instance].destroyed == true
	end

	function methods:IsA(class)
		return isA(state[self].class, class)
	end
	function methods:GetChildren()
		return table.clone(state[self].children)
	end
	function methods:GetDescendants()
		local all = {}
		for _, child in state[self].children do
			table.insert(all, child)
			for _, below in child:GetDescendants() do
				table.insert(all, below)
			end
		end
		return all
	end
	function methods:FindFirstChild(name, recursive)
		for _, child in state[self].children do
			if child.Name == name then
				return child
			end
		end
		if recursive then
			for _, child in state[self].children do
				local found = child:FindFirstChild(name, true)
				if found then
					return found
				end
			end
		end
		return module(self, name)
	end
	methods.WaitForChild = methods.FindFirstChild
	function methods:FindFirstChildOfClass(class)
		for _, child in state[self].children do
			if state[child].class == class then
				return child
			end
		end
		return nil
	end
	function methods:FindFirstChildWhichIsA(class, recursive)
		for _, child in state[self].children do
			if child:IsA(class) then
				return child
			end
			if recursive then
				local found = child:FindFirstChildWhichIsA(class, true)
				if found then
					return found
				end
			end
		end
		return nil
	end
	function methods:FindFirstAncestorWhichIsA(class)
		local at = state[self].parent
		while at do
			if at:IsA(class) then
				return at
			end
			at = state[at].parent
		end
		return nil
	end
	function methods:IsDescendantOf(other)
		local at = state[self].parent
		while at do
			if at == other then
				return true
			end
			at = state[at].parent
		end
		return false
	end
	function methods:SetAttribute(name, value)
		local s = state[self]
		local was = s.attributes[name]
		s.attributes[name] = value
		local fired = s.changed["@" .. name]
		if fired and was ~= value then
			fired:Fire()
		end
	end
	function methods:GetAttribute(name)
		return state[self].attributes[name]
	end
	function methods:GetAttributeChangedSignal(name)
		local s = state[self]
		s.changed["@" .. name] = s.changed["@" .. name] or signal()
		return s.changed["@" .. name]
	end
	function methods:GetPropertyChangedSignal(name)
		local s = state[self]
		s.changed[name] = s.changed[name] or signal()
		return s.changed[name]
	end
	function methods:ClearAllChildren()
		for _, child in table.clone(state[self].children) do
			child:Destroy()
		end
	end
	function methods:Clone()
		local copy = make(state[self].class)
		for key, value in state[self].props do
			state[copy].props[key] = value
		end
		for _, child in state[self].children do
			child:Clone().Parent = copy
		end
		return copy
	end
	function methods:Destroy()
		local s = state[self]
		if s.destroyed then
			return
		end
		if s.signals.Destroying then
			s.signals.Destroying:Fire()
		end
		for _, child in table.clone(s.children) do
			child:Destroy()
		end
		self.Parent = nil
		s.destroyed = true
		for _, own in s.signals do
			own:Clear()
		end
		for _, own in s.changed do
			own:Clear()
		end
	end
	function methods:GetPivot()
		local s = state[self]
		if PARTS[s.class] then
			return s.props.CFrame
		end
		return s.pivot or roblox.CFrame.new()
	end
	function methods:PivotTo(cframe)
		local s = state[self]
		if PARTS[s.class] then
			s.props.CFrame = cframe
			return
		end
		local move = cframe * self:GetPivot():Inverse()
		for _, part in self:GetDescendants() do
			if part:IsA("BasePart") then
				part.CFrame = move * part.CFrame
			end
		end
		s.pivot = cframe
	end
	function methods:GetBoundingBox()
		return self:GetPivot(), roblox.Vector3.new(4, 4, 4)
	end
	function methods:ScaleTo() end
	function methods:PlayLocalSound() end
	function methods:GetServerTimeNow()
		return w.time
	end
	function methods:WorldToViewportPoint(point)
		return roblox.Vector3.new(406, 311, (point - w.camera.CFrame.Position).Magnitude), true
	end
	function methods:WorldToScreenPoint(point)
		return roblox.Vector3.new(406, 311, (point - w.camera.CFrame.Position).Magnitude), true
	end
	function methods:Emit() end
	function methods:Play() end
	function methods:Stop() end

	-- The clock: delayed threads, run in order as the spec advances
	local queue = {}
	local order = 0
	local function resume(thread, ...)
		if coroutine.status(thread) ~= "suspended" then
			return
		end
		local ok, problem = coroutine.resume(thread, ...)
		if not ok then
			table.insert(w.errors, tostring(problem))
		end
	end
	local function schedule(seconds, thread, ...)
		order += 1
		table.insert(
			queue,
			{ at = w.time + math.max(seconds or 0, 0), order = order, thread = thread, args = table.pack(...) }
		)
	end
	local fakeTask = {}
	local function threadOf(fn)
		return if type(fn) == "thread" then fn else coroutine.create(fn)
	end
	function fakeTask.spawn(fn, ...)
		local thread = threadOf(fn)
		resume(thread, ...)
		return thread
	end
	function fakeTask.defer(fn, ...)
		local thread = threadOf(fn)
		schedule(0, thread, ...)
		return thread
	end
	function fakeTask.delay(seconds, fn, ...)
		local thread = threadOf(fn)
		schedule(seconds, thread, ...)
		return thread
	end
	function fakeTask.wait(seconds)
		local start = w.time
		-- At least one frame, as in Roblox, so a loop of task.wait() moves on with the clock
		schedule(math.max(seconds or 0, 1 / 60), coroutine.running())
		coroutine.yield()
		return w.time - start
	end
	function fakeTask.cancel(thread)
		for i = #queue, 1, -1 do
			if queue[i].thread == thread then
				table.remove(queue, i)
			end
		end
	end

	-- Tweens: each runs on the clock and sets its goal when it's done; Cancel stops it where it is
	w.tweens = {}
	local tweenService = {}
	function tweenService:Create(instance, info, goal)
		local tween = { Instance = instance, goal = goal, Completed = signal() }
		function tween:Play()
			local repeats = info.RepeatCount or 0
			self.ends = if repeats < 0
				then math.huge
				else w.time + (info.DelayTime or 0) + info.Time * (1 + repeats) * (if info.Reverses then 2 else 1)
			w.tweens[self] = true
		end
		function tween:Cancel()
			w.tweens[self] = nil
		end
		tween.Pause = tween.Cancel
		function tween:Destroy()
			w.tweens[self] = nil
		end
		return tween
	end
	-- Tweens still running on an instance that isn't destroyed: something an effect never stopped
	function w.running()
		local list = {}
		for tween in w.tweens do
			if not state[tween.Instance] or not state[tween.Instance].destroyed then
				table.insert(list, tween)
			end
		end
		return list
	end

	local camera
	local runService = { Heartbeat = signal(), RenderStepped = signal(), Stepped = signal(), PreRender = signal() }
	function runService:IsStudio()
		return false
	end
	function runService:IsClient()
		return true
	end
	function runService:IsServer()
		return false
	end
	w.runService = runService

	local game = make("DataModel")
	local workspace = make("Workspace")
	workspace.Name = "Workspace"
	workspace.Parent = game
	camera = make("Camera")
	camera.CFrame = roblox.CFrame.new(0, 40, 0) * roblox.CFrame.Angles(-math.pi / 2, 0, 0)
	camera.ViewportSize = roblox.Vector2.new(812, 623)
	camera.Parent = workspace
	workspace.CurrentCamera = camera
	workspace.Gravity = 196.2
	local players = make("Players")
	local localPlayer = make("Player")
	localPlayer.Name, localPlayer.UserId = "Tester", 1
	localPlayer.Parent = players
	players.LocalPlayer = localPlayer
	local playerGui = make("PlayerGui")
	playerGui.Name = "PlayerGui"
	playerGui.Parent = localPlayer
	local replicated = make("ReplicatedStorage")
	local shared = make("Folder")
	shared.Name = "Shared"
	state[shared].dir = "src/Shared"
	shared.Parent = replicated
	local client = make("Folder")
	client.Name = "Client"
	state[client].dir = "src/Client"
	w.game, w.workspace, w.camera, w.playerGui, w.localPlayer = game, workspace, camera, playerGui, localPlayer

	local debris = {}
	function debris:AddItem(instance, seconds)
		fakeTask.delay(seconds or 10, function()
			instance:Destroy()
		end)
	end
	local services = {
		Workspace = workspace,
		Players = players,
		ReplicatedStorage = replicated,
		RunService = runService,
		TweenService = tweenService,
		Debris = debris,
		GroupService = {},
		GuiService = {
			MenuOpened = w.signal(),
			MenuClosed = w.signal(),
			MenuIsOpen = false,
			GetGuiInset = function()
				return roblox.Vector2.new(0, 58), roblox.Vector2.new(0, 0)
			end,
		},
		ContextActionService = { BindAction = function() end, UnbindAction = function() end },
		UserInputService = { InputBegan = w.signal(), InputEnded = w.signal(), TouchEnabled = false },
		SoundService = make("SoundService"),
		Lighting = make("Lighting"),
	}
	function methods:GetService(name)
		return assert(services[name], "the fake has no service " .. tostring(name))
	end

	-- Advances the clock `seconds`, a frame at a time: due threads, finished tweens, RenderStepped then Heartbeat
	function w.advance(seconds, frame)
		frame = frame or 1 / 30
		local stop = w.time + seconds
		while w.time < stop - 1e-9 do
			local step = math.min(frame, stop - w.time)
			w.time += step
			while true do
				table.sort(queue, function(a, b)
					return if a.at == b.at then a.order < b.order else a.at < b.at
				end)
				local due = queue[1]
				if not due or due.at > w.time + 1e-9 then
					break
				end
				table.remove(queue, 1)
				resume(due.thread, table.unpack(due.args, 1, due.args.n))
			end
			for tween in table.clone(w.tweens) do
				if tween.ends <= w.time then
					w.tweens[tween] = nil
					if not state[tween.Instance] or not state[tween.Instance].destroyed then
						for key, value in tween.goal do
							tween.Instance[key] = value
						end
					end
					tween.Completed:Fire(roblox.Enum.PlaybackState.Completed)
				end
			end
			runService.RenderStepped:Fire(step)
			runService.Heartbeat:Fire(step)
		end
	end
	-- Threads still waiting on the clock
	function w.pending()
		return #queue
	end

	-- Modules: src/ files run with `script` set to their own fake ModuleScript; `w.stubs["Client/Name"]` replaces one
	local loaded = {}
	local globals
	-- Each file runs once, whether it's required by its instance or by a relative path (pure Shared modules)
	local load
	local function loadPath(path, moduleScript)
		if loaded[path] ~= nil then
			return loaded[path]
		end
		local short = string.gsub(string.gsub(path, "^src/", ""), "%.luau$", "")
		if w.stubs[short] ~= nil then
			loaded[path] = w.stubs[short]
			return w.stubs[short]
		end
		local folder = string.match(path, "^(.*)/[^/]+$")
		local function relative(target)
			if type(target) ~= "string" then
				return load(target)
			end
			local parts = {}
			for name in string.gmatch(folder, "[^/]+") do
				table.insert(parts, name)
			end
			for name in string.gmatch(target, "[^/]+") do
				if name == ".." then
					table.remove(parts)
				elseif name ~= "." then
					table.insert(parts, name)
				end
			end
			return loadPath(table.concat(parts, "/") .. ".luau", nil)
		end
		local env = setmetatable({ script = moduleScript, require = relative }, { __index = globals })
		sources[path] = sources[path] or fs.readFile(path)
		local result = luau.load(sources[path], { debugName = short, environment = env, injectGlobals = false })()
		loaded[path] = result
		return result
	end
	function load(moduleScript)
		local path =
			assert(state[moduleScript] and state[moduleScript].file, "not a module: " .. tostring(moduleScript))
		return loadPath(path, moduleScript)
	end
	-- Requires a module by its path under src, like "Client/FeelDraw" or "Shared/Physics/Geometry"
	function w.require(path)
		local at = if string.sub(path, 1, 7) == "Client/" then client else shared
		for name in string.gmatch(string.gsub(path, "^%a+/", ""), "[^/]+") do
			at = assert(at:FindFirstChild(name), "no module " .. path)
		end
		return load(at)
	end

	local fakeOs = setmetatable({
		clock = function()
			return w.time
		end,
	}, { __index = os })
	globals = setmetatable(
		{
			game = game,
			workspace = workspace,
			Instance = {
				new = function(class, parent)
					local made = make(class)
					if parent then
						made.Parent = parent
					end
					return made
				end,
			},
			Enum = roblox.Enum,
			task = fakeTask,
			os = fakeOs,
			require = function(target)
				return load(target)
			end,
			print = function() end,
			warn = function() end,
			typeof = function(value)
				return if state[value] then "Instance" else typeof(value)
			end,
			TweenInfo = {
				new = function(time, style, direction, repeatCount, reverses, delayTime)
					return {
						Time = time or 1,
						EasingStyle = style,
						EasingDirection = direction,
						RepeatCount = repeatCount or 0,
						Reverses = reverses or false,
						DelayTime = delayTime or 0,
					}
				end,
			},
		},
		{
			__index = {
				math = math,
				string = string,
				table = table,
				coroutine = coroutine,
				debug = debug,
				utf8 = utf8,
				bit32 = bit32,
				buffer = buffer,
				pairs = pairs,
				ipairs = ipairs,
				next = next,
				select = select,
				type = type,
				tostring = tostring,
				tonumber = tonumber,
				pcall = pcall,
				xpcall = xpcall,
				error = error,
				assert = assert,
				setmetatable = setmetatable,
				getmetatable = getmetatable,
				rawget = rawget,
				rawset = rawset,
				rawequal = rawequal,
				rawlen = rawlen,
				unpack = table.unpack,
				newproxy = newproxy,
			},
		}
	)
	for _, name in
		{
			"Vector3",
			"Vector2",
			"CFrame",
			"Color3",
			"UDim",
			"UDim2",
			"Rect",
			"Font",
			"ColorSequence",
			"ColorSequenceKeypoint",
			"NumberSequence",
			"NumberSequenceKeypoint",
			"NumberRange",
			"BrickColor",
		}
	do
		rawset(globals, name, roblox[name])
	end
	w.globals = globals

	-- UDim and UDim2 with pixel offsets rounded: Roblox takes fractions there, Lune's types only whole numbers
	local function px(value)
		return if type(value) == "number" then math.round(value) else value
	end
	rawset(globals, "UDim", {
		new = function(scale, offset)
			return roblox.UDim.new(scale or 0, px(offset or 0))
		end,
	})
	rawset(globals, "UDim2", {
		new = function(a, b, c, d)
			if typeof(a) == "UDim" then
				return roblox.UDim2.new(a, b)
			end
			return roblox.UDim2.new(a or 0, px(b or 0), c or 0, px(d or 0))
		end,
		fromOffset = function(x, y)
			return roblox.UDim2.fromOffset(px(x or 0), px(y or 0))
		end,
		fromScale = function(x, y)
			return roblox.UDim2.fromScale(x or 0, y or 0)
		end,
	})

	-- Random, which Lune's roblox library doesn't have: a seeded stream, the same every run
	rawset(globals, "Random", {
		new = function(seed)
			local value = (seed or 1) % 2147483647
			local random = {}
			local function next01()
				value = (value * 16807) % 2147483647
				return value / 2147483647
			end
			function random:NextNumber(low, high)
				low, high = low or 0, high or 1
				return low + (high - low) * next01()
			end
			function random:NextUnitVector()
				local z = 2 * next01() - 1
				local angle = 2 * math.pi * next01()
				local r = math.sqrt(1 - z * z)
				return roblox.Vector3.new(r * math.cos(angle), r * math.sin(angle), z)
			end
			function random:NextInteger(low, high)
				return low + math.floor((high - low + 1) * next01())
			end
			return random
		end,
	})

	-- Instances made since `mark` that aren't destroyed and still sit under one of `roots`
	function w.mark()
		return #w.made
	end
	function w.leftSince(mark, roots)
		local left = {}
		for i = mark + 1, #w.made do
			local instance = w.made[i]
			local s = state[instance]
			if
				not s.destroyed and s.class ~= "ModuleScript" and s.class ~= "Folder"
				or (s.class == "Folder" and not s.dir and not s.destroyed)
			then
				for _, root in roots do
					if instance:IsDescendantOf(root) then
						table.insert(left, s.class .. " " .. tostring(s.props.Name))
						break
					end
				end
			end
		end
		return left
	end
	return w
end

return World
