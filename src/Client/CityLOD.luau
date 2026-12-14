--!strict
-- Shows each hero building's fine facade detail (Client/Facade's "Fine" folders: a glass tower's slim mullions and
-- storey bands, brick and stone sills) only while the camera is close enough that its thinnest part draws at least
-- Config.City.FinePixels across. Farther away those parts would fall between the screen's pixels and blink, so they
-- go, and the coarse frame (sized for the deck) carries the facade. Each folder's Reach, Center and Radius come from
-- Facade; a folder shows inside its Reach of the building's bounding sphere and hides past FineHysteresis times it,
-- so it never flickers on the boundary. On each screen only; the server never sees any of it.

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local CityLOD = {}

type Entry = {
	folder: Folder,
	home: Instance,
	center: Vector3,
	radius: number,
	reach: number,
	shown: boolean,
}

local entries: { Entry } = {}
-- Bumped by every watch and stop, so an older loop sees it and ends
local generation = 0

local function update()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local at = camera.CFrame.Position
	local slack = Config.City.FineHysteresis
	for _, e in entries do
		local gap = (at - e.center).Magnitude - e.radius
		if e.shown and gap > e.reach * slack then
			e.folder.Parent = nil
			e.shown = false
		elseif not e.shown and gap < e.reach then
			e.folder.Parent = e.home
			e.shown = true
		end
	end
end

-- Starts managing every Fine folder in `city` (Workspace.City once it's Ready)
function CityLOD.watch(city: Instance)
	CityLOD.stop()
	generation += 1
	local mine = generation
	for _, item in city:GetDescendants() do
		if item:IsA("Folder") and item.Name == "Fine" and item.Parent then
			local center = item:GetAttribute("Center")
			local radius = item:GetAttribute("Radius")
			local reach = item:GetAttribute("Reach")
			if typeof(center) == "Vector3" and type(radius) == "number" and type(reach) == "number" then
				table.insert(entries, {
					folder = item,
					home = item.Parent,
					center = center,
					radius = radius,
					reach = reach,
					shown = true,
				})
			end
		end
	end
	update()
	task.spawn(function()
		while mine == generation do
			task.wait(Config.City.FineCheckSeconds)
			if mine == generation then
				update()
			end
		end
	end)
end

-- Stops managing them and destroys any that are hidden (their city is going away)
function CityLOD.stop()
	generation += 1
	for _, e in entries do
		if not e.shown then
			e.folder:Destroy()
		end
	end
	table.clear(entries)
end

return CityLOD
