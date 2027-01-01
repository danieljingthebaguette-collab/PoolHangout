--!nocheck
-- U35: the five launch abilities' looks on tests/clientworld's fake Roblox, for what effectcleanup.spec doesn't already
-- cover (it has every look clearing on a reset or rack and with its table): each appears when it's used and lasts
-- exactly as long as the server's Items state keeps it (the state itself is items.spec's), Power Shot's flames last
-- the shooter's turn and never carry into a rematch, Blast Ball goes off once, and Reduced motion and the lowest
-- effects level get a quieter form, never none. Then box reveals at every rarity the catalogue has.
local World = require("./clientworld")
local roblox = require("@lune/roblox")

-- A world with FeelBudget set up: `reduced` is Reduced motion, `particles` the effects level's cap
local function newWorld(reduced, particles)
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
	local caps = {
		level = 3,
		particles = particles or 40,
		effects = 12,
		trailSegments = 20,
		lights = true,
		screenFlashes = not reduced,
		flashRate = 3,
		camera = not reduced,
	}
	w.require("Client/FeelBudget").setup({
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
			return reduced == true
		end,
	}, 40)
	return w
end

-- A table with its felt and the cue ball, the 3 and the 8
local function newTable(w)
	local tableModel = w.make("Model")
	tableModel.Name = "Table1"
	local felt = w.make("Part")
	felt.Name = "Felt"
	felt.Size = roblox.Vector3.new(16, 0.2, 8)
	felt.CFrame = roblox.CFrame.new(0, 3, 0)
	felt.Parent = tableModel
	local balls = w.make("Folder")
	balls.Name = "Balls"
	balls.Parent = tableModel
	for _, id in { 0, 3, 8 } do
		local ball = w.make("Part")
		ball.Name = "Ball" .. id
		ball.Size = roblox.Vector3.new(0.44, 0.44, 0.44)
		ball.CFrame = roblox.CFrame.new(id * 0.5 - 3, 3.32, 0)
		ball.Parent = balls
	end
	tableModel.Parent = w.workspace
	return tableModel, felt
end

-- GameEvents and Remotes as stubs the spec fires by hand
local function events(w)
	local listeners = {}
	w.stubs["Client/GameEvents"] = {
		on = function(kind, fn)
			listeners[kind] = listeners[kind] or {}
			table.insert(listeners[kind], fn)
		end,
	}
	w.stubs["Shared/Remotes"] =
		{ ItemsChanged = { OnClientEvent = w.signal() }, Banner = { OnClientEvent = w.signal() } }
	return function(kind, event)
		for _, fn in listeners[kind] or {} do
			fn(event)
		end
	end
end

local function effectsOn(tableModel)
	local folder = tableModel:FindFirstChild("ItemEffects")
	return if folder then folder:GetChildren() else {}
end

-- Rolls the cue ball fast along the felt for `seconds`; returns the most effect parts on the felt at once
local function roll(w, tableModel, felt, seconds)
	local cue = tableModel.Balls.Ball0
	local most = 0
	for _ = 1, math.round(seconds * 30) do
		cue.CFrame = cue.CFrame + roblox.Vector3.new(0.3, 0, 0)
		if cue.Position.X > 7 then
			cue.CFrame = roblox.CFrame.new(-7, 3.32, 0)
		end
		w.advance(1 / 30)
		most = math.max(most, #felt:GetChildren())
	end
	return most
end

return function(test, check)
	test(
		"Freeze, Oil Slick and Pocket Block appear when used and last exactly as long as the server keeps them",
		function()
			local w = newWorld()
			events(w)
			local Items = w.require("Shared/Items")
			local Config = w.require("Shared/Config")
			local ItemEffects = w.require("Client/ItemEffects")
			ItemEffects.start()
			local tableModel = newTable(w)
			local balls = {
				{ id = 0, x = -4, y = 0, vx = 0, vy = 0 },
				{ id = 2, x = -2, y = 1, vx = 0, vy = 0 },
				{ id = 3, x = 2, y = 1, vx = 0, vy = 0 },
				{ id = 11, x = 3, y = -1, vx = 0, vy = 0 },
				{ id = 8, x = 4, y = 0, vx = 0, vy = 0 },
			}
			local roll0 = function()
				return 0
			end
			local state = Items.new(2)
			for _, item in { "freeze", "oilSlick" } do
				Items.give(state, 1, item)
			end
			Items.give(state, 2, "pocketBlock")
			local function send()
				ItemEffects.show(tableModel, Items.effects(state))
				w.advance(0.1)
			end
			send()
			check.equal(#effectsOn(tableModel), 0, "nothing before anything is used")
			-- Seat 1 freezes the 3, then lays oil on its next shot
			Items.newShot(state, 1, true)
			check.truthy(Items.use(state, 1, 1, 3, balls, Config.Table, roll0))
			send()
			local drawn = effectsOn(tableModel)
			check.equal(#drawn, 1, "the frozen ring shows as Freeze is used")
			local ring = drawn[1]
			Items.newShot(state, 1, false)
			check.truthy(Items.use(state, 1, 2, { x = 1, y = -1 }, balls, Config.Table, roll0))
			send()
			check.equal(#effectsOn(tableModel), 2, "the oil joins it")
			check.truthy(ring.Parent ~= nil, "the ring is the same one, not drawn again")
			Items.turnEnded(state, 1)
			send()
			-- Seat 2's turn: it blocks a pocket; seat 1's effects last through it
			Items.newShot(state, 2, true)
			check.truthy(Items.use(state, 2, 1, 2, balls, Config.Table, roll0))
			send()
			check.equal(#effectsOn(tableModel), 3, "the lid shows too")
			Items.newShot(state, 2, false)
			send()
			check.equal(#effectsOn(tableModel), 3, "every shot of the other side's turn")
			Items.turnEnded(state, 2)
			send()
			check.equal(#effectsOn(tableModel), 1, "seat 1's freeze and oil end with seat 2's turn; the lid stays")
			check.truthy(ring.Parent == nil, "the frozen ring is gone")
			Items.newShot(state, 1, true)
			Items.turnEnded(state, 1)
			send()
			check.equal(#effectsOn(tableModel), 0, "the lid ends after seat 1's next turn")
			w.advance(5)
			check.equal(table.concat(w.errors, "\n"), "")
			check.equal(#w.running(), 0)
		end
	)

	test("Power Shot's flames last every shot of its turn and stop when the turn passes", function()
		local w = newWorld()
		local fire = events(w)
		local ItemEffects = w.require("Client/ItemEffects")
		ItemEffects.start()
		local tableModel, felt = newTable(w)
		local me, other = w.localPlayer, w.make("Model")
		fire("turnChange", { table = tableModel, shooter = me })
		fire("cueStrike", { table = tableModel, speed = 20 })
		check.equal(roll(w, tableModel, felt, 0.5), 0, "no flames without Power Shot")
		fire("shotSettled", { table = tableModel })
		fire("abilityActivated", { table = tableModel, item = "powerShot" })
		fire("cueStrike", { table = tableModel, speed = 20 })
		check.truthy(roll(w, tableModel, felt, 0.5) > 0, "flames behind the cue ball once it's on")
		fire("shotSettled", { table = tableModel })
		w.advance(1)
		check.equal(#felt:GetChildren(), 0, "each flame goes on its own")
		-- A pot keeps the turn: the same shooter's next shot still burns
		fire("turnChange", { table = tableModel, shooter = me })
		fire("cueStrike", { table = tableModel, speed = 20 })
		check.truthy(roll(w, tableModel, felt, 0.5) > 0, "the rest of the turn")
		-- The turn passing mid-roll stops them at once
		fire("turnChange", { table = tableModel, shooter = other })
		w.advance(1)
		check.equal(roll(w, tableModel, felt, 0.5), 0, "none once the turn passed")
		fire("cueStrike", { table = tableModel, speed = 20 })
		check.equal(roll(w, tableModel, felt, 0.5), 0, "none on the other side's shots")
		check.equal(table.concat(w.errors, "\n"), "")
	end)

	test("a rematch, a reset or a forfeit starts with no Power Shot flames and no armed blast", function()
		for _, ending in { "withTurnMessage", "itemsOnly" } do
			local w = newWorld()
			local fire = events(w)
			local ItemEffects = w.require("Client/ItemEffects")
			ItemEffects.start()
			local blasts = 0
			ItemEffects.onBlast(function()
				blasts += 1
			end)
			local tableModel, felt = newTable(w)
			local me = w.localPlayer
			fire("turnChange", { table = tableModel, shooter = me })
			fire("abilityActivated", { table = tableModel, item = "powerShot" })
			ItemEffects.show(tableModel, { blast = true })
			fire("cueStrike", { table = tableModel, speed = 20 })
			-- The game ends as the winner's shot rolls (the 8 drops): the server clears the table
			if ending == "withTurnMessage" then
				fire("turnChange", { table = tableModel, shooter = nil })
			end
			ItemEffects.show(tableModel, nil)
			w.advance(1)
			check.equal(#felt:GetChildren(), 0, `{ending}: the flames stop with the game`)
			-- Rematch: the same player breaks
			ItemEffects.show(tableModel, {})
			fire("turnChange", { table = tableModel, shooter = me })
			fire("cueStrike", { table = tableModel, speed = 60 })
			check.equal(roll(w, tableModel, felt, 0.5), 0, `{ending}: no flames on the rematch's break`)
			fire("ballHit", { table = tableModel, id = 0, part = tableModel.Balls.Ball0 })
			check.equal(blasts, 0, `{ending}: no blast carried over`)
			check.equal(table.concat(w.errors, "\n"), "")
		end
	end)

	test("Blast Ball goes off once, at the cue ball's first hit, and only on the shot it's used for", function()
		local w = newWorld()
		local fire = events(w)
		local ItemEffects = w.require("Client/ItemEffects")
		ItemEffects.start()
		local blasts = 0
		ItemEffects.onBlast(function()
			blasts += 1
		end)
		local tableModel, felt = newTable(w)
		local cue = tableModel.Balls.Ball0
		fire("turnChange", { table = tableModel, shooter = w.localPlayer })
		ItemEffects.show(tableModel, { blast = true })
		fire("cueStrike", { table = tableModel, speed = 10 })
		fire("ballHit", { table = tableModel, id = 3, part = tableModel.Balls.Ball3 })
		check.equal(blasts, 0, "another ball's hit doesn't set it off")
		fire("ballHit", { table = tableModel, id = 0, part = cue })
		check.equal(blasts, 1, "the cue ball's first hit")
		check.truthy(#felt:GetChildren() > 0, "the burst shows")
		fire("ballHit", { table = tableModel, id = 0, part = cue })
		check.equal(blasts, 1, "never twice in a shot")
		fire("shotSettled", { table = tableModel })
		-- The server's next message has Blast Ball spent
		ItemEffects.show(tableModel, {})
		fire("cueStrike", { table = tableModel, speed = 10 })
		fire("ballHit", { table = tableModel, id = 0, part = cue })
		check.equal(blasts, 1, "the next shot is plain")
		w.advance(2)
		check.equal(#felt:GetChildren(), 0, "the burst goes on its own")
		check.equal(#w.running(), 0)
		check.equal(table.concat(w.errors, "\n"), "")
	end)

	test(
		"Reduced motion: the blast ring only fades at its full reach, no sparks fly, and flames fade in place",
		function()
			local w = newWorld(true)
			local Config = w.require("Shared/Config")
			local Theme = w.require("Shared/Theme")
			local Effects = w.require("Client/Effects")
			local _, felt = newTable(w)
			local r = 0.22
			Effects.burst(felt, r, 0, 0, Config.Items.BlastReach)
			local parts = felt:GetChildren()
			check.equal(#parts, 1, "the ring alone, still there to read, no sparks")
			check.near(parts[1].Size.X, 2 * Config.Items.BlastReach * r, 1e-6, "drawn at the blast's reach")
			Effects.flame(felt, r, 1, 0, 1)
			check.equal(#felt:GetChildren(), 2, "the flame still shows")
			local flame
			for _, part in felt:GetChildren() do
				if part ~= parts[1] then
					flame = part
				end
			end
			local at = flame.Position
			for tween in w.tweens do
				check.equal(tween.goal.Size, nil, "nothing grows or shrinks")
				check.equal(tween.goal.CFrame, nil, "nothing moves")
			end
			w.advance(Theme.Effects.FlameSeconds / 2)
			check.truthy((flame.Position - at).Magnitude < 1e-6, "the flame stays where it is")
			w.advance(2)
			check.equal(#felt:GetChildren(), 0)
			check.equal(#w.running(), 0)
		end
	)

	test("the lowest effects level caps the blast's sparks and Power Shot's flames, never to none", function()
		local w = newWorld(false, 3)
		local fire = events(w)
		local Config = w.require("Shared/Config")
		local Effects = w.require("Client/Effects")
		local ItemEffects = w.require("Client/ItemEffects")
		ItemEffects.start()
		local tableModel, felt = newTable(w)
		Effects.burst(felt, 0.22, 0, 0, Config.Items.BlastReach)
		-- The ring, and each spark with its ink outline
		check.equal(#felt:GetChildren(), 1 + 2 * 3, "sparks cut to the cap")
		w.advance(2)
		fire("turnChange", { table = tableModel, shooter = w.localPlayer })
		fire("abilityActivated", { table = tableModel, item = "powerShot" })
		fire("cueStrike", { table = tableModel, speed = 60 })
		local most = roll(w, tableModel, felt, 1)
		check.truthy(most > 0 and most <= 3, `{most} flames at once, at most 3`)
		fire("shotSettled", { table = tableModel })
		w.advance(2)
		check.equal(#felt:GetChildren(), 0)
		check.equal(table.concat(w.errors, "\n"), "")
	end)

	test(
		"box reveals at every rarity: the item's own name, rarity and colour; Skip and Reduced motion end on the same card",
		function()
			local ids = {}
			local seen = {}
			for _, cosmetic in World.new().require("Shared/Progress/Cosmetics").LIST do
				if cosmetic.source ~= "default" and not seen[cosmetic.rarity] then
					seen[cosmetic.rarity] = true
					table.insert(ids, cosmetic.id)
				end
			end
			check.truthy(#ids >= 4, `{#ids} rarities in the catalogue`)
			for _, id in ids do
				local cards = {}
				for _, mode in { "play", "skip", "reduced" } do
					local reduced = mode == "reduced"
					local w = newWorld(reduced)
					local caps = {
						level = 3,
						particles = 40,
						effects = 12,
						lights = true,
						screenFlashes = not reduced,
						flashRate = 3,
						camera = true,
					}
					w.stubs["Client/Settings"] = {
						get = function()
							return {
								shotCamera = if reduced then "reduced" else "cinematic",
								uiScale = 1,
								sound = 1,
								music = 1,
							}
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
					w.stubs["Client/Device"] = {
						isTouch = function()
							return false
						end,
						changed = w.signal(),
					}
					w.stubs["Client/PhoneHud"] = {
						get = function()
							return false
						end,
						changed = w.signal(),
					}
					w.stubs["Client/UiScale"] = {
						get = function()
							return 1
						end,
						onChanged = function() end,
						apply = function() end,
					}
					-- The 3D item the stage and the card ask for
					local asked = {}
					w.stubs["Client/CosmeticPreview"] = {
						model = function(which)
							table.insert(asked, "model " .. which)
							local model = w.make("Model")
							model.Name = which
							return model
						end,
						view = function(which, parent)
							table.insert(asked, "view " .. which)
							local view = w.make("ViewportFrame")
							view.Name = "PreviewView"
							view.Parent = parent
							return view, function() end
						end,
					}
					local listener
					w.stubs["Client/CosmeticStore"] = {
						get = function()
							return { owned = {} }
						end,
						onResult = function(fn)
							listener = fn
						end,
						equip = function() end,
						release = function() end,
					}
					local Theme = w.require("Shared/Theme")
					local Cosmetics = w.require("Shared/Progress/Cosmetics")
					local cosmetic = Cosmetics.get(id)
					local BoxReveal = w.require("Client/BoxReveal")
					BoxReveal.build(w.playerGui)
					local screen = w.playerGui:FindFirstChild("BoxReveal")
					local connected = w.connected
					local mark = w.mark()
					listener({ kind = "open", box = "styleBox", id = id, duplicate = false })
					-- Every ring the lid sends, and its colour, until the card shows
					local rings, ringColors = 0, {}
					local counted = {}
					local function watch(seconds)
						for _ = 1, math.round(seconds * 60) do
							w.advance(1 / 60, 1 / 60)
							for _, item in screen:GetDescendants() do
								if item.Name == "Pulse" and not counted[item] then
									counted[item] = true
									rings += 1
									ringColors[item:FindFirstChildWhichIsA("UIStroke").Color:ToHex()] = true
								end
							end
						end
					end
					if mode == "skip" then
						watch(0.4)
						screen:FindFirstChild("Skip"):FindFirstChildWhichIsA("GuiButton", true).Activated:Fire()
					end
					watch(8)
					local result = screen:FindFirstChild("Result")
					check.truthy(result and result.Visible, `{id} {mode}: the card shows`)
					local texts = {}
					for _, item in result:GetDescendants() do
						if item:IsA("TextLabel") then
							texts[item.Text] = item.TextColor3:ToHex()
						end
					end
					local kindLine = `{string.upper(cosmetic.rarity)} · {Cosmetics.KIND_NAMES[cosmetic.kind]}`
					check.truthy(texts[cosmetic.name] ~= nil, `{id} {mode}: its own name`)
					check.equal(
						texts[kindLine],
						Theme.Menu.RarityText[cosmetic.rarity]:ToHex(),
						`{id} {mode}: rarity word`
					)
					local edge = result:FindFirstChildWhichIsA("UIStroke")
					check.equal(
						edge.Color:ToHex(),
						Theme.Menu.Rarity[cosmetic.rarity]:ToHex(),
						`{id} {mode}: rarity colour`
					)
					check.truthy(#asked >= 2, `{id} {mode}: the stage's model and the card's preview`)
					for _, what in asked do
						check.truthy(string.sub(what, -#id) == id, `{id} {mode}: the 3D item is the one given ({what})`)
					end
					if mode == "play" then
						check.equal(
							rings,
							Theme.Cosmetics.Opening.Tiers[cosmetic.rarity].Rings,
							`{id}: the tier's rings`
						)
						for hex in ringColors do
							check.equal(
								hex,
								Theme.Menu.Rarity[cosmetic.rarity]:ToHex(),
								`{id}: rings in its own colour`
							)
						end
					else
						check.equal(rings, 0, `{id} {mode}: no rings once skipped or with Reduced motion`)
					end
					local words = {}
					for text in texts do
						table.insert(words, text)
					end
					table.sort(words)
					table.insert(cards, table.concat(words, "|") .. edge.Color:ToHex())
					result:FindFirstChild("Close", true):FindFirstChildWhichIsA("GuiButton", true).Activated:Fire()
					w.advance(3)
					check.equal(table.concat(w.errors, "\n"), "")
					check.equal(table.concat(w.leftSince(mark, { w.playerGui }), ", "), "")
					check.equal(w.connected, connected)
					check.equal(#w.running(), 0)
				end
				check.equal(cards[2], cards[1], `{id}: Skip ends on the same card`)
				check.equal(cards[3], cards[1], `{id}: Reduced motion ends on the same card`)
			end
		end
	)
end
