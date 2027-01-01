--!nocheck
-- U28: every display effect a table plays is gone once it has run its course, and at once when its table racks, resets
-- or goes, with no connection left connected and no tween still running on something that stays. Runs the real client
-- modules on tests/clientworld's fake Roblox, with a clock moved by hand.
local World = require("./clientworld")
local roblox = require("@lune/roblox")

local function newWorld()
	local w = World.new()
	local Config = w.require("Shared/Config")
	w.stubs["Shared/PhysicsTestAccess"] = {
		params = function()
			return { Table = Config.Table, Physics = Config.Physics }
		end,
		canTest = function()
			return false
		end,
	}
	local budget = w.require("Client/FeelBudget")
	local caps = { level = 3, particles = 24, effects = 12, trailSegments = 20, lights = 4, screenFlashes = true, flashRate = 3, camera = true }
	budget.setup({
		caps = function()
			return caps
		end,
		begin = function()
			return true
		end,
		flash = function()
			return true
		end,
		shake = function() end,
		here = function()
			return true
		end,
		distance = function()
			return 0
		end,
		reduced = function()
			return false
		end,
	}, 40)
	return w
end

-- A table the effects draw on: its felt, and the cue ball and the 8 in Balls
local function newTable(w, name)
	local tableModel = w.make("Model")
	tableModel.Name = name or "Table1"
	local felt = w.make("Part")
	felt.Name = "Felt"
	felt.Size = roblox.Vector3.new(16, 0.2, 8)
	felt.CFrame = roblox.CFrame.new(0, 3, 0)
	felt.Parent = tableModel
	local balls = w.make("Folder")
	balls.Name = "Balls"
	balls.Parent = tableModel
	for _, id in { 0, 8 } do
		local ball = w.make("Part")
		ball.Name = "Ball" .. id
		ball.Size = roblox.Vector3.new(0.44, 0.44, 0.44)
		ball.CFrame = roblox.CFrame.new(id * 0.4 - 2, 3.32, 0)
		ball.Parent = balls
	end
	tableModel.Parent = w.workspace
	return tableModel, felt
end

-- Plays every FeelDraw look on `tableModel` once
local function playAll(w, FeelDraw, tableModel)
	local Theme = w.require("Shared/Theme")
	for _, kind in { "normal", "hard", "power", "break" } do
		FeelDraw.strike(tableModel, kind, 1, 1, 0)
	end
	FeelDraw.breakHit(tableModel, 0, 0)
	FeelDraw.goldPocket(tableModel, 8, 4)
	for _, pattern in { "flash", "twin", "split", "embers", "orbit" } do
		FeelDraw.rail(tableModel, pattern, roblox.Color3.new(1, 0.8, 0.2))
	end
	local items = {}
	for item in Theme.Feel.Items do
		table.insert(items, item)
	end
	table.sort(items)
	for i, item in items do
		local spot = { item = item, x = (i % 5) - 2, y = (i % 3) - 1, size = 2 }
		FeelDraw.placed(tableModel, spot, nil)
		FeelDraw.removed(tableModel, spot)
		FeelDraw.impact(tableModel, item, roblox.Vector3.new(spot.x, 3.2, spot.y))
	end
	FeelDraw.blastEcho(tableModel, 0, 0, 3)
	return items
end

-- GameEvents as a stub the spec fires by hand
local function events(w)
	local listeners = {}
	w.stubs["Client/GameEvents"] = {
		on = function(kind, fn)
			listeners[kind] = listeners[kind] or {}
			table.insert(listeners[kind], fn)
		end,
	}
	w.stubs["Shared/Remotes"] = { ItemsChanged = { OnClientEvent = w.signal() }, Banner = { OnClientEvent = w.signal() } }
	return function(kind, event)
		for _, fn in listeners[kind] or {} do
			fn(event)
		end
	end
end

-- Every kind of ability effect ItemEffects draws, on the 8, pocket 1 and around the middle
local function everything()
	return {
		blast = true,
		frozen = { 8 },
		blocked = { 1 },
		oil = { { x = 1, y = 0 } },
		pads = { { rail = 1, from = 0.2, to = 0.4, hits = 0 } },
		barriers = { { ax = -1, ay = -1, bx = -1, by = 1, hits = 0 } },
		vortices = { { x = 2, y = 1 } },
		spaces = { { x = -2, y = -1 } },
	}
end

-- CosmeticLooks with the screens and settings it reads stubbed: full effects, normal motion
local function looks(w)
	local caps = { level = 3, particles = 24, effects = 12, trailSegments = 20, lights = true, screenFlashes = true, flashRate = 3, camera = true }
	w.stubs["Client/CharacterPose"] = { play = function() end, stop = function() end }
	w.stubs["Client/Settings"] = {
		get = function()
			return { shotCamera = "cinematic" }
		end,
		onChanged = function() end,
	}
	w.stubs["Client/EffectLevel"] = {
		caps = function()
			return caps
		end,
		begin = function()
			return true
		end,
		flash = function()
			return true
		end,
	}
	w.stubs["Client/TableView"] = { setEdgeStyle = function() end, isBusy = function()
		return false
	end }
	w.stubs["Client/CosmeticStore"] = { get = function() end, onChanged = function() end }
	w.stubs["Client/Device"] = { isTouch = function()
		return false
	end, changed = w.signal() }
	w.stubs["Client/Ui"] = {}
	w.stubs["Client/UiScale"] = {}
	w.stubs["Shared/Remotes"] = {}
	return w.require("Client/CosmeticLooks")
end

-- An R6-ish character standing by the table
local function character(w)
	local model = w.make("Model")
	model.Name = "Tester"
	for _, name in { "Head", "Torso", "HumanoidRootPart" } do
		local part = w.make("Part")
		part.Name = name
		part.CFrame = roblox.CFrame.new(10, if name == "Head" then 4.5 else 3, 0)
		part.Parent = model
	end
	model.Parent = w.workspace
	return model
end

-- RewardReveal with the settings and screens it reads stubbed; `reduced` is the Reduced motion camera
local function reveals(w, reduced)
	local caps = { level = 3, particles = 24, effects = 12, trailSegments = 20, lights = true, screenFlashes = true, flashRate = 3, camera = true }
	w.stubs["Client/Settings"] = {
		get = function()
			return { shotCamera = if reduced then "reduced" else "cinematic", uiScale = 1, sound = 1, music = 1 }
		end,
		onChanged = function() end,
	}
	w.stubs["Client/EffectLevel"] = {
		caps = function()
			return caps
		end,
		begin = function()
			return true
		end,
		flash = function()
			return true
		end,
	}
	w.stubs["Client/Device"] = { isTouch = function()
		return false
	end, changed = w.signal() }
	w.stubs["Client/PhoneHud"] = { get = function()
		return false
	end, changed = w.signal() }
	w.stubs["Client/UiScale"] = { get = function()
		return 1
	end, onChanged = function() end, apply = function() end }
	return w.require("Client/RewardReveal")
end

local function card(w, rarity)
	return {
		rarity = rarity,
		picture = function(frame)
			local view = w.make("ViewportFrame")
			view.Parent = frame
		end,
		status = "NEW!",
		duplicate = false,
		name = "Aurora Cue",
		kind = string.upper(rarity) .. " · Cues",
		line = "The northern lights",
		footer = "Added to your inventory.",
		buttons = { { text = "Close", action = function() end } },
		progress = { label = "Cues", from = 1, to = 2, total = 14 },
	}
end

return function(test, check)
	test("the fake catches a leak: a Heartbeat left connected, a looping tween, a part left behind", function()
		local w = newWorld()
		local connected = w.connected
		local mark = w.mark()
		local part = w.make("Part")
		part.Parent = w.workspace
		w.runService.Heartbeat:Connect(function() end)
		local TweenService = w.game:GetService("TweenService")
		TweenService:Create(part, w.globals.TweenInfo.new(1, nil, nil, -1), { Transparency = 1 }):Play()
		w.advance(5)
		check.equal(w.connected, connected + 1)
		check.equal(#w.running(), 1)
		check.equal(#w.leftSince(mark, { w.workspace }), 1)
		part:Destroy()
		check.equal(#w.running(), 0)
	end)

	test("GameFeel: a whole game's looks on a table, then the table goes: nothing left, nothing connected", function()
		local w = newWorld()
		local fire = events(w)
		local GameFeel = w.require("Client/GameFeel")
		GameFeel.start(w.playerGui)
		local tableModel = newTable(w)
		local connected = w.connected
		local mark = w.mark()
		local cue, eight = tableModel.Balls.Ball0, tableModel.Balls.Ball8
		fire("rack", { table = tableModel })
		fire("cueStrike", { table = tableModel, speed = 60, dirX = 1, dirY = 0 })
		fire("ballHit", { table = tableModel, id = 0, part = cue })
		for _, item in { "powerShot", "freeze", "oilSlick", "pocketBlock", "barriers", "springPad" } do
			fire("abilityActivated", { table = tableModel, item = item })
		end
		fire("abilityImpact", { table = tableModel, item = "barrier", id = 8 })
		fire("parry", { table = tableModel })
		fire("foul", { table = tableModel })
		fire("pocket", { table = tableModel, id = 8, part = eight })
		fire("matchResult", { table = tableModel, reason = "eightPotted", won = true })
		w.advance(0.2)
		tableModel:Destroy()
		w.advance(12)
		check.equal(table.concat(w.errors, "\n"), "")
		check.equal(table.concat(w.leftSince(mark, { w.workspace, w.playerGui }), ", "), "")
		check.equal(w.connected, connected)
		check.equal(#w.running(), 0)
	end)

	test("RewardReveal: an Epic card's payoff and the card go when it closes, early or late", function()
		for _, reduced in { false, true } do
			for _, early in { false, true } do
				local w = newWorld()
				local RewardReveal = reveals(w, reduced)
				local screen = RewardReveal.screen(w.playerGui, "Reveal")
				local connected = w.connected
				local mark = w.mark()
				local reveal = RewardReveal.new(screen, card(w, "Epic"), function() end)
				reveal.run(function(self)
					self.wait(1)
				end)
				w.advance(if early then 0.3 else 1.5)
				reveal.finish()
				w.advance(if early then 0.1 else 3)
				local glow = 0
				for _, item in screen:GetDescendants() do
					if item.Name == "PayoffGlow" then
						glow += 1
					end
				end
				check.truthy(glow > 0, "the Epic glow shows")
				reveal.close()
				w.advance(3)
				check.equal(table.concat(w.errors, "\n"), "")
				check.equal(table.concat(w.leftSince(mark, { w.playerGui }), ", "), "")
				check.equal(w.connected, connected)
				check.equal(#w.running(), 0)
			end
		end
	end)

	test("RewardReveal: a Common card has no payoff, and a new reveal closes the one showing", function()
		local w = newWorld()
		local RewardReveal = reveals(w, false)
		local screen = RewardReveal.screen(w.playerGui, "Reveal")
		local other = RewardReveal.screen(w.playerGui, "AbilityReveal")
		local connected = w.connected
		local mark = w.mark()
		local first = RewardReveal.new(screen, card(w, "Common"), function() end)
		first.finish()
		w.advance(1)
		for _, item in screen:GetDescendants() do
			check.truthy(item.Name ~= "PayoffGlow" and item.Name ~= "PayoffSparkle", "nothing extra for a Common")
		end
		local second = RewardReveal.new(other, card(w, "Rare"), function() end)
		w.advance(0.5)
		check.equal(#screen:GetChildren(), 0)
		second.finish()
		w.advance(2)
		second.close()
		w.advance(2)
		check.equal(table.concat(w.errors, "\n"), "")
		check.equal(table.concat(w.leftSince(mark, { w.playerGui }), ", "), "")
		check.equal(w.connected, connected)
		check.equal(#w.running(), 0)
	end)

	test("CosmeticLooks: every victory's burst, halo and light go on their own, and the shared Heartbeat stops", function()
		local w = newWorld()
		local CosmeticLooks = looks(w)
		local Theme = w.require("Shared/Theme")
		local who = character(w)
		local connected = w.connected
		local mark = w.mark()
		local count = 0
		for id in Theme.Cosmetics.Victory do
			CosmeticLooks.victory(who, id)
			count += 1
		end
		check.truthy(count >= 5, `{count} victories`)
		check.truthy(#w.leftSince(mark, { w.workspace }) > 0, "the victories drew something")
		w.advance(15)
		check.equal(table.concat(w.errors, "\n"), "")
		check.equal(table.concat(w.leftSince(mark, { w.workspace }), ", "), "")
		check.equal(w.connected, connected)
		check.equal(#w.running(), 0)
	end)

	test("CosmeticLooks: a character that respawns mid-victory leaves nothing behind", function()
		local w = newWorld()
		local CosmeticLooks = looks(w)
		local Theme = w.require("Shared/Theme")
		local who = character(w)
		local connected = w.connected
		local mark = w.mark()
		for id in Theme.Cosmetics.Victory do
			CosmeticLooks.victory(who, id)
		end
		w.advance(0.3)
		who:Destroy()
		w.advance(15)
		check.equal(table.concat(w.errors, "\n"), "")
		check.equal(table.concat(w.leftSince(mark, { w.workspace }), ", "), "")
		check.equal(w.connected, connected)
		check.equal(#w.running(), 0)
	end)

	test("CosmeticLooks: a shot trail lives on its ball and goes with it", function()
		local w = newWorld()
		local CosmeticLooks = looks(w)
		local Theme = w.require("Shared/Theme")
		local tableModel = newTable(w)
		local ball = tableModel.Balls.Ball0
		local connected = w.connected
		local mark = w.mark()
		for id in Theme.Cosmetics.Effects do
			for _, made in CosmeticLooks.trail(ball, id) do
				check.truthy(made:IsDescendantOf(ball) or made.Parent == nil, `{id}'s trail is on the ball`)
			end
		end
		w.advance(3)
		ball:Destroy()
		w.advance(3)
		check.equal(table.concat(w.errors, "\n"), "")
		check.equal(table.concat(w.leftSince(mark, { w.workspace }), ", "), "")
		check.equal(w.connected, connected)
		check.equal(#w.running(), 0)
	end)

	test("ItemEffects: every ability's look goes when the table clears, and with its table", function()
		local w = newWorld()
		local fire = events(w)
		local ItemEffects = w.require("Client/ItemEffects")
		ItemEffects.start()
		local tableModel = newTable(w)
		local connected = w.connected
		local mark = w.mark()
		ItemEffects.show(tableModel, everything())
		local drew = #w.leftSince(mark, { tableModel })
		check.truthy(drew >= 8, `{drew} pieces drawn`)
		-- A Power Shot's flames while the cue ball rolls, then the shot settles
		fire("turnChange", { table = tableModel, shooter = w.localPlayer })
		fire("abilityActivated", { table = tableModel, item = "powerShot" })
		fire("cueStrike", { table = tableModel, speed = 30 })
		local cue = tableModel.Balls.Ball0
		for _ = 1, 20 do
			cue.CFrame = cue.CFrame + roblox.Vector3.new(0.3, 0, 0)
			w.advance(1 / 30)
		end
		fire("shotSettled", { table = tableModel })
		w.advance(3)
		-- A rack: everything drawn goes
		ItemEffects.show(tableModel, nil)
		w.advance(5)
		check.equal(table.concat(w.errors, "\n"), "")
		local left = {}
		for _, name in w.leftSince(mark, { tableModel }) do
			if name ~= "Folder ItemEffects" and name ~= "Folder Feel" then
				table.insert(left, name)
			end
		end
		check.equal(table.concat(left, ", "), "")
		check.equal(#w.running(), 0)
		-- One connection stays per table seen, its Destroying watch; destroying the table drops it
		tableModel:Destroy()
		check.equal(w.connected, connected)
	end)

	test("ItemEffects: a table destroyed with its effects still up leaves nothing connected", function()
		local w = newWorld()
		local fire = events(w)
		local ItemEffects = w.require("Client/ItemEffects")
		ItemEffects.start()
		local tableModel = newTable(w, "TutorialTable")
		local connected = w.connected
		ItemEffects.show(tableModel, everything())
		fire("turnChange", { table = tableModel, shooter = w.localPlayer })
		fire("abilityActivated", { table = tableModel, item = "powerShot" })
		fire("cueStrike", { table = tableModel, speed = 30 })
		w.advance(0.2)
		tableModel:Destroy()
		w.advance(6)
		check.equal(table.concat(w.errors, "\n"), "")
		check.equal(w.connected, connected)
		check.equal(#w.running(), 0)
	end)

	test("Effects: bursts, flames and hit sparks go on their own", function()
		local w = newWorld()
		local Effects = w.require("Client/Effects")
		local tableModel, felt = newTable(w)
		local connected = w.connected
		local mark = w.mark()
		Effects.burst(felt, 0.22, 0, 0, 3)
		Effects.flame(felt, 0.22, 1, 0, 1.5)
		Effects.pulse({ tableModel.Balls.Ball8 })
		for _, kind in { "ball", "rail", "pocket" } do
			Effects.hit(kind, tableModel.Balls.Ball8, felt, 1)
		end
		w.advance(6)
		check.equal(table.concat(w.errors, "\n"), "")
		check.equal(table.concat(w.leftSince(mark, { tableModel }), ", "), "")
		check.equal(w.connected, connected)
		check.equal(#w.running(), 0)
	end)

	test("BoxModel: everything it builds is in its model, so the model going takes all of it", function()
		local w = newWorld()
		local BoxModel = w.require("Client/BoxModel")
		local view = w.make("ViewportFrame")
		view.Parent = w.playerGui
		local mark = w.mark()
		for _, look in { "cue", "balls", "style" } do
			local made = BoxModel.build(look, roblox.CFrame.new())
			made.model.Parent = view
			BoxModel.pose(made, { rock = 0.2, squash = 0.1, open = 1 })
		end
		check.truthy(#w.leftSince(mark, { view }) > 30, "boxes built")
		for _, model in view:GetChildren() do
			model:Destroy()
		end
		check.equal(table.concat(w.leftSince(mark, { view }), ", "), "")
		check.equal(w.connected, 0)
	end)

	test("FeelDraw: every look is gone after its time, with no Heartbeat or tween left", function()
		local w = newWorld()
		local FeelDraw = w.require("Client/FeelDraw")
		local tableModel = newTable(w)
		local connected = w.connected
		local mark = w.mark()
		local items = playAll(w, FeelDraw, tableModel)
		check.truthy(#items >= 9, `{#items} ability looks`)
		check.truthy(#w.leftSince(mark, { tableModel }) > 0, "the looks drew something")
		w.advance(12)
		check.equal(table.concat(w.errors, "\n"), "")
		-- Only the table's empty "Feel" folder stays, for the next look; a rack or the table going removes it
		local folder = tableModel:FindFirstChild("Feel")
		check.truthy(folder and #folder:GetChildren() == 0, "the Feel folder is empty")
		check.equal(table.concat(w.leftSince(mark, { tableModel }), ", "), "Folder Feel")
		check.equal(w.connected, connected)
		check.equal(#w.running(), 0)
		check.equal(w.pending(), 0)
	end)

	test("FeelDraw: a rack mid-effect clears it at once, and nothing delayed draws after", function()
		local w = newWorld()
		local FeelDraw = w.require("Client/FeelDraw")
		local tableModel = newTable(w)
		local connected = w.connected
		local mark = w.mark()
		playAll(w, FeelDraw, tableModel)
		w.advance(0.1)
		FeelDraw.clear(tableModel)
		check.equal(table.concat(w.leftSince(mark, { tableModel }), ", "), "")
		w.advance(0.5)
		check.equal(table.concat(w.leftSince(mark, { tableModel }), ", "), "")
		w.advance(12)
		check.equal(table.concat(w.errors, "\n"), "")
		check.equal(w.connected, connected)
		check.equal(#w.running(), 0)
	end)

	test("FeelDraw: a table destroyed mid-effect leaves nothing and no connection", function()
		local w = newWorld()
		local FeelDraw = w.require("Client/FeelDraw")
		local tableModel = newTable(w, "TutorialTable")
		local connected = w.connected
		local mark = w.mark()
		playAll(w, FeelDraw, tableModel)
		w.advance(0.1)
		tableModel:Destroy()
		w.advance(12)
		check.equal(table.concat(w.errors, "\n"), "")
		check.equal(table.concat(w.leftSince(mark, { w.workspace }), ", "), "")
		check.equal(w.connected, connected)
		check.equal(#w.running(), 0)
	end)
end
