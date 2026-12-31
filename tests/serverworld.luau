--!nocheck
-- The bits of Roblox that src/Server's table modules touch, faked for tests/serverharness (options.tables): instances
-- with parents, attributes and signals, and Lune's own Vector3, CFrame, Color3 and Enum. Not a spec itself. It only
-- knows what those modules use; anything else reads as nil, like a missing child.
local roblox = require("@lune/roblox")

local World = {}

local PARENT_CLASS = { Part = "BasePart", MeshPart = "BasePart", SpawnLocation = "BasePart", BasePart = "PVInstance", Model = "PVInstance" }
local SIGNALS = { Triggered = true, CharacterAdded = true, CharacterRemoving = true, ChildAdded = true, Destroying = true }

-- `signal` makes one of the harness's signals
function World.new(signal)
	local w = {}
	local state = setmetatable({}, { __mode = "k" }) -- each instance's own table
	local methods = {}

	local function isA(class, wanted)
		while class do
			if class == wanted then
				return true
			end
			class = PARENT_CLASS[class]
		end
		return wanted == "Instance"
	end

	local meta = {}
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
		elseif key == "Position" and s.props.CFrame then
			return s.props.CFrame.Position
		elseif s.props[key] ~= nil then
			return s.props[key]
		end
		return self:FindFirstChild(key)
	end
	function meta.__newindex(self, key, value)
		local s = state[self]
		if key == "Parent" then
			if s.destroyed and value then
				error("the parent of a destroyed instance is locked")
			end
			if s.parent then
				local siblings = state[s.parent].children
				table.remove(siblings, table.find(siblings, self))
			end
			s.parent = value
			if value then
				table.insert(state[value].children, self)
			end
		elseif key == "Position" and s.props.CFrame then
			s.props.CFrame = s.props.CFrame.Rotation + value
		else
			s.props[key] = value
		end
	end
	function meta.__tostring(self)
		return state[self].props.Name
	end

	local function make(class)
		local self = setmetatable({}, meta)
		state[self] = { class = class, props = { Name = class }, children = {}, attributes = {}, signals = {} }
		if isA(class, "BasePart") then
			local props = state[self].props
			props.CFrame, props.Size, props.Transparency = roblox.CFrame.new(), roblox.Vector3.new(4, 1, 2), 0
		end
		return self
	end
	w.make = make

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
			table.move(child:GetDescendants(), 1, #child:GetDescendants(), #all + 1, all)
		end
		return all
	end
	function methods:FindFirstChild(name)
		for _, child in state[self].children do
			if child.Name == name then
				return child
			end
		end
		return nil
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
	function methods:SetAttribute(name, value)
		state[self].attributes[name] = value
	end
	function methods:GetAttribute(name)
		return state[self].attributes[name]
	end
	function methods:Clone()
		local copy = make(state[self].class)
		state[copy].props = table.clone(state[self].props)
		state[copy].attributes = table.clone(state[self].attributes)
		for _, child in state[self].children do
			child:Clone().Parent = copy
		end
		return copy
	end
	function methods:Destroy()
		self.Parent = nil
		state[self].destroyed = true
		for _, child in table.clone(state[self].children) do
			child:Destroy()
		end
	end
	function methods:GetPivot()
		local root = self:FindFirstChild("HumanoidRootPart") or self:FindFirstChild("Felt")
		return root and root.CFrame or roblox.CFrame.new()
	end
	function methods:PivotTo(target)
		local move = target * self:GetPivot():Inverse()
		for _, part in self:GetDescendants() do
			if part:IsA("BasePart") then
				part.CFrame = move * part.CFrame
			end
		end
	end

	-- An R6 character, enough of one to stand somewhere
	function w.character(name)
		local model = make("Model")
		model.Name = name
		local humanoid = make("Humanoid")
		humanoid.RigType = roblox.Enum.HumanoidRigType.R6
		humanoid.Parent = model
		local root = make("Part")
		root.Name, root.Size = "HumanoidRootPart", roblox.Vector3.new(2, 2, 1)
		root.Parent = model
		return model
	end

	w.workspace = make("Workspace")
	-- Tables of these modes in Workspace.Tables, named Table1 up, with a felt and seat markers
	function w.tables(modes, tableConfig)
		local folder = make("Folder")
		folder.Name = "Tables"
		folder.Parent = w.workspace
		for i, mode in modes do
			local model = make("Model")
			model.Name = "Table" .. i
			model:SetAttribute("Mode", mode)
			local felt = make("Part")
			felt.Name = "Felt"
			felt.Size = roblox.Vector3.new(tableConfig.Length, 0.2, tableConfig.Width)
			felt.CFrame = roblox.CFrame.new(i * 30, 3, 0)
			felt.Parent = model
			local seats = make("Folder")
			seats.Name = "Seats"
			seats.Parent = model
			for seat, name in { "A1", "B1", "A2", "B2" } do
				if seat <= (if mode == "2v2" then 4 else 2) then
					local marker = make("Part")
					marker.Name = name
					marker.Size = roblox.Vector3.new(1, 0.1, 1)
					marker.CFrame = roblox.CFrame.new(i * 30, 0, if seat % 2 == 1 then -7 else 7)
					marker.Parent = seats
				end
			end
			model.Parent = folder
		end
	end

	-- What the modules' code sees as globals
	w.globals = {
		workspace = w.workspace,
		Instance = { new = make },
		Enum = roblox.Enum,
		Content = {
			fromUri = function(uri)
				return uri
			end,
		},
		print = function() end,
		typeof = function(value)
			return if state[value] then "Instance" else typeof(value)
		end,
	}
	for _, name in {
		"Vector3", "Vector2", "CFrame", "Color3", "UDim", "UDim2", "Rect", "Font", "ColorSequence",
		"ColorSequenceKeypoint", "NumberSequence", "NumberSequenceKeypoint", "NumberRange",
	} do
		w.globals[name] = roblox[name]
	end
	return w
end

return World
