--!strict
-- M24: Studio's TestInput override (Client/Device, Client/TouchDevice.testInput), a layout and screenshot aid only.
-- Proves from the source that the attribute is read only behind RunService:IsStudio(), that nothing in the game sets
-- it, and that changing it fires Device.changed (in Studio), so a live server's detection can't change.
local fs = require("@lune/fs")
local TouchDevice = require("../src/Client/TouchDevice")

local function code(path: string): string
	return (string.gsub(fs.readFile(path), "\r\n", "\n"))
end

-- Every .luau under `dir`, recursively
local function files(dir: string, into: { string }): { string }
	for _, entry in fs.readDir(dir) do
		local path = dir .. "/" .. entry
		if fs.isDir(path) then
			files(path, into)
		elseif string.sub(entry, -5) == ".luau" then
			table.insert(into, path)
		end
	end
	return into
end

return function(test, check)
	test("TestInput reads Touch, Desktop, or nothing", function()
		check.equal(TouchDevice.testInput("Touch"), true)
		check.equal(TouchDevice.testInput("Desktop"), false)
		check.equal(TouchDevice.testInput(nil), nil, "unset: real detection")
		for _, other in { "touch", "Phone", "", 1, true } :: { any } do
			check.equal(TouchDevice.testInput(other), nil, `{other}: real detection`)
		end
	end)

	test("Device reads the attribute only behind RunService:IsStudio()", function()
		local device = code("src/Client/Device.luau")
		check.truthy(string.find(device, "\nlocal STUDIO = RunService:IsStudio()\n", 1, true))
		-- One read, inside testInput, after the Studio check returns nil outside Studio
		local _, reads = string.gsub(device, "GetAttribute%(", "")
		check.equal(reads, 1, "one GetAttribute")
		local from = string.find(device, "local function testInput(): boolean?", 1, true)
		local guard = string.find(device, "\tif not STUDIO then\n\t\treturn nil\n\tend\n", from, true)
		local read = string.find(device, "workspace:GetAttribute(TEST_INPUT)", from, true)
		local stop = string.find(device, "\nend\n", from, true)
		check.truthy(from and guard and read and stop and from < guard and guard < read and read < stop, "guard first")
		-- isTouch asks it before Roblox's own input
		local touch = string.find(device, "function Device.isTouch(): boolean\n\tlocal forced = testInput()", 1, true)
		check.truthy(touch and touch < string.find(device, "TouchDevice.isTouch(", touch, true))
		-- The change signal too, only in Studio, and it re-checks, so Device.changed fires
		check.truthy(
			string.find(
				device,
				"if STUDIO then\n\tworkspace:GetAttributeChangedSignal(TEST_INPUT):Connect(check)\nend",
				1,
				true
			)
		)
	end)

	test("nothing in the game sets TestInput", function()
		for _, path in files("src", {}) do
			local text = code(path)
			check.equal(string.find(text, 'SetAttribute%(%s*"TestInput"'), nil, path)
			check.equal(string.find(text, "SetAttribute%(%s*TEST_INPUT"), nil, path)
			if string.find(text, "TestInput", 1, true) then
				check.truthy(
					path == "src/Client/Device.luau" or path == "src/Client/TouchDevice.luau",
					`{path} names TestInput`
				)
			end
		end
	end)
end
