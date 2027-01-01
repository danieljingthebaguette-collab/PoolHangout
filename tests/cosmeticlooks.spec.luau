--!nocheck
-- U33: each shot trail and victory in the catalogue (Shared/Progress/Cosmetics), drawn by the real CosmeticLooks on
-- tests/clientworld: it has a look, it animates where its description says it moves, and Reduced motion and a low
-- effects level take out what they should.
local World = require("./clientworld")
local roblox = require("@lune/roblox")

local FULL = {
	level = 3,
	particles = 24,
	effects = 12,
	trailSegments = 20,
	lights = true,
	screenFlashes = true,
	flashRate = 3,
	camera = true,
}
local LOW = {
	level = 1,
	particles = 0,
	effects = 0,
	trailSegments = 2,
	lights = false,
	screenFlashes = false,
	flashRate = 0,
	camera = false,
}

-- `before(w)` changes stubs before CosmeticLooks loads
local function setup(caps, reduced, before)
	local w = World.new()
	w.stubs["Client/CharacterPose"] = { play = function() end, stop = function() end }
	w.stubs["Client/Settings"] = {
		get = function()
			return { shotCamera = if reduced then "reduced" else "cinematic" }
		end,
		onChanged = function() end,
	}
	w.stubs["Client/EffectLevel"] = {
		caps = function()
			return caps
		end,
		begin = function()
			return caps.effects > 0
		end,
		flash = function()
			return caps.screenFlashes
		end,
		changed = w.signal(),
	}
	w.stubs["Client/TableView"] = {
		setEdgeStyle = function() end,
		isBusy = function()
			return false
		end,
	}
	w.stubs["Client/CosmeticStore"] = { get = function() end, onChanged = function() end }
	w.stubs["Client/Device"] = {
		isTouch = function()
			return false
		end,
		changed = w.signal(),
	}
	w.stubs["Client/Ui"] = {}
	w.stubs["Client/UiScale"] = {}
	w.stubs["Shared/Remotes"] = {}
	if before then
		before(w)
	end
	return w, w.require("Client/CosmeticLooks"), w.require("Shared/Theme"), w.require("Shared/Progress/Cosmetics")
end

local function ball(w)
	local part = w.make("Part")
	part.Name = "Ball0"
	part.Size = roblox.Vector3.new(0.44, 0.44, 0.44)
	part.Parent = w.workspace
	return part
end

local function ofClass(list, class)
	local out = {}
	for _, item in list do
		if item:IsA(class) then
			table.insert(out, item)
		end
	end
	return out
end

return function(test, check)
	test("every shot effect in the catalogue has a trail, and sparks exactly where its look has particles", function()
		local w, CosmeticLooks, Theme, Cosmetics = setup(FULL, false)
		for _, cosmetic in Cosmetics.ofKind("effect") do
			local look = Theme.Cosmetics.Effects[cosmetic.look]
			check.truthy(look, `{cosmetic.id} has a look`)
			local made = CosmeticLooks.trail(ball(w), cosmetic.look)
			if cosmetic.look == "effectNone" then
				check.equal(#made, 0)
			else
				check.equal(#ofClass(made, "Trail"), 1, cosmetic.id)
				local extra = Theme.CosmeticMotion.Trails[cosmetic.look]
				local wants = extra ~= nil and extra.Particles ~= nil
				check.equal(#ofClass(made, "ParticleEmitter"), if wants then 1 else 0, `{cosmetic.id}'s sparks`)
			end
		end
		check.equal(table.concat(w.errors, "\n"), "")
	end)

	test("Sparks fly off as dashes along their flight; Stardust drifts as slow round specks", function()
		local w, CosmeticLooks = setup(FULL, false)
		local spark = ofClass(CosmeticLooks.trail(ball(w), "effectSpark"), "ParticleEmitter")[1]
		local dust = ofClass(CosmeticLooks.trail(ball(w), "effectStars"), "ParticleEmitter")[1]
		check.equal(spark.Orientation, roblox.Enum.ParticleOrientation.VelocityParallel)
		check.truthy(dust.Orientation ~= roblox.Enum.ParticleOrientation.VelocityParallel)
		check.truthy(spark.Speed.Max > 3 * dust.Speed.Max, "sparks much faster")
		check.truthy(dust.Drag > 0, "stardust slows to a hang")
	end)

	test("trails that move (Rainbow, Confetti, Electric) change as they run", function()
		local w, CosmeticLooks = setup(FULL, false)
		for _, id in { "effectRainbow", "effectConfetti", "effectElectric" } do
			local made = CosmeticLooks.trail(ball(w), id)
			local trail = ofClass(made, "Trail")[1]
			local a0 = ofClass(made, "Attachment")[1]
			local before = tostring(trail.Color) .. tostring(a0.Position)
			w.advance(0.37)
			check.truthy(tostring(trail.Color) .. tostring(a0.Position) ~= before, `{id} moves`)
		end
	end)

	test("a low effects level drops the sparks and light and shortens the tail", function()
		local wf, full, Theme = setup(FULL, false)
		local wl, low = setup(LOW, false)
		for id in Theme.Cosmetics.Effects do
			local madeFull, madeLow = full.trail(ball(wf), id), low.trail(ball(wl), id)
			check.equal(#ofClass(madeLow, "ParticleEmitter"), 0, `{id}: no sparks`)
			local trailFull, trailLow = ofClass(madeFull, "Trail")[1], ofClass(madeLow, "Trail")[1]
			if trailLow then
				check.equal(trailLow.LightEmission, 0, `{id}: no light`)
				check.truthy(trailLow.Lifetime < trailFull.Lifetime, `{id}: a shorter tail`)
			end
		end
	end)

	test("Reduced motion keeps a plain tail: no sparks and nothing moving", function()
		local w, CosmeticLooks, Theme = setup(FULL, true)
		local connected = w.connected
		for id in Theme.Cosmetics.Effects do
			local made = CosmeticLooks.trail(ball(w), id)
			check.equal(#ofClass(made, "ParticleEmitter"), 0, id)
		end
		check.equal(w.connected, connected, "no step runs")
	end)

	test("every victory in the catalogue has a look; with no effect slot it plays without its burst", function()
		for _, caps in { FULL, LOW } do
			local w, CosmeticLooks, Theme, Cosmetics = setup(caps, false)
			local who = w.make("Model")
			for _, name in { "Head", "Torso", "HumanoidRootPart" } do
				local part = w.make("Part")
				part.Name = name
				part.Parent = who
			end
			who.Parent = w.workspace
			for _, cosmetic in Cosmetics.ofKind("victory") do
				check.truthy(Theme.Cosmetics.Victory[cosmetic.look], `{cosmetic.id} has a look`)
				local mark = w.mark()
				CosmeticLooks.victory(who, cosmetic.look)
				w.advance(0.3)
				local parts = 0
				for _, item in w.leftSince(mark, { w.workspace }) do
					parts += 1
				end
				if caps == LOW then
					check.equal(parts, 0, `{cosmetic.id}: nothing drawn at the lowest level`)
				end
				w.advance(15)
			end
			check.equal(table.concat(w.errors, "\n"), "")
		end
	end)
	test("the Neon Set keeps every ball's ink edge and colour: its neon is the cue ball's glow only", function()
		local _, _, Theme = setup(FULL)
		local neon = Theme.Cosmetics.Balls.ballsNeon
		check.equal(neon.Edge, nil, "no cyan edge over every ball")
		check.equal(neon.EdgeScale, nil)
		check.truthy(neon.CueGlow ~= nil, "the cue ball still glows")
	end)

	test("ball set previews and icons show three different colours", function()
		local w, _, Theme = setup(FULL)
		local Preview = w.require("Client/CosmeticPreview")
		local Icons = w.require("Client/CosmeticIcons")
		local ballColors = {}
		for id, color in Theme.BallColors do
			if id ~= 0 then
				ballColors[color:ToHex()] = true
			end
		end
		local function distinct(root)
			local seen, n = {}, 0
			for _, item in root:GetDescendants() do
				local color = if item:IsA("BasePart")
					then item.Color
					elseif item:IsA("Frame") then item.BackgroundColor3
					else nil
				local hex = color and color:ToHex()
				if hex and ballColors[hex] and not seen[hex] then
					seen[hex] = true
					n += 1
				end
			end
			return n
		end
		check.equal(distinct(Preview.model("ballsNeon")), 3, "the 3D preview")
		local frame = w.make("Frame")
		Icons.draw("ballsNeon", frame)
		check.equal(distinct(frame), 3, "the shop and inventory icon")
	end)

	test("the Aurora Cue is a solid ribbon no wider than the plain cue, its lights a band at the butt", function()
		local w, CosmeticLooks, Theme = setup(FULL)
		local Config = w.require("Shared/Config")
		-- A template-like cue whose shaft piece's box is much wider than the cue: the ribbon mustn't follow it
		local cue = w.make("Model")
		cue.Name = "Cue"
		local shaft = w.make("Part")
		shaft.Name = "WoodColour"
		shaft.Size = roblox.Vector3.new(6, 0.8, 0.8)
		shaft.CFrame = roblox.CFrame.new(0, 3, 0)
		shaft.Parent = cue
		local grip = w.make("Part")
		grip.Name = "GripColour"
		grip.Size = roblox.Vector3.new(2, 0.3, 0.3)
		grip.CFrame = roblox.CFrame.new(-4, 3, 0)
		grip.Parent = cue
		cue.Parent = w.workspace
		CosmeticLooks.paintCue(cue, "cueAurora")
		w.advance(0.1)
		local beam = shaft:FindFirstChild("CosmeticRibbon")
		check.truthy(beam ~= nil, "the ribbon is drawn")
		local widest = 2 * Config.Table.BallRadius * Config.Aim.CueThickness
		check.truthy(beam.Width0 <= widest + 1e-9, `{beam.Width0} wide, at most the plain cue's {widest}`)
		check.equal(beam.LightEmission, 0, "solid, not added light")
		check.equal(shaft.Color:ToHex(), Theme.Cosmetics.Cues.cueAurora.Shaft:ToHex())
		-- The ribbon's ends: the one at the grip (x = -3) is the aurora, the tip's the plain night navy
		local base = Theme.CosmeticMotion.Cues.cueAurora.Band.Base:ToHex()
		local keys = beam.Color.Keypoints
		local a0 = beam.Attachment0
		local startAtGrip = a0.Position.X < 0
		local gripEnd = if startAtGrip then keys[1].Value else keys[#keys].Value
		local tipEnd = if startAtGrip then keys[#keys].Value else keys[1].Value
		check.equal(tipEnd:ToHex(), base, "the tip end is plain")
		check.truthy(gripEnd:ToHex() ~= base, "the butt end wears the lights")
		cue:Destroy()
		w.advance(0.1)
		check.equal(table.concat(w.errors, "\n"), "")
	end)

	test('a box you can\'t afford is dark with grey words, "Need 200 Coins"; one you can is mint', function()
		for _, have in { 0, 500 } do
			local w = World.new()
			local Theme = w.require("Shared/Theme")
			local coins = have
			local progressListeners = {}
			w.stubs["Client/Progress"] = {
				get = function()
					return { coins = coins }
				end,
				onChanged = function(fn)
					table.insert(progressListeners, fn)
				end,
			}
			local storeListeners = {}
			w.stubs["Client/CosmeticStore"] = {
				get = function()
					return {
						owned = {},
						equipped = {},
						fresh = {},
						boxes = { { id = "cueBox", held = 0, price = 200, odds = {}, refund = 0 } },
						prices = {},
						daily = {},
						dailyEndsAt = 0,
					}
				end,
				onChanged = function(fn)
					table.insert(storeListeners, fn)
				end,
				onResult = function() end,
				open = function() end,
				buyBox = function() end,
			}
			w.stubs["Client/Settings"] = {
				get = function()
					return { shotCamera = "cinematic", uiScale = 1 }
				end,
				onChanged = function() end,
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
			local Shop = w.require("Client/CosmeticShop")
			local daily, boxes, direct = w.make("Frame"), w.make("Frame"), w.make("Frame")
			daily.Parent, boxes.Parent, direct.Parent = w.playerGui, w.playerGui, w.playerGui
			Shop.build(daily, boxes, direct)
			for _, fn in storeListeners do
				fn()
			end
			local function buy()
				local holder = boxes:FindFirstChild("Buy", true)
				return holder and holder:FindFirstChildWhichIsA("TextButton", true)
			end
			local button = buy()
			check.truthy(button ~= nil, `{have}: the box's buy button`)
			local colors = Theme.Kit.Colors
			if have == 0 then
				check.equal(button.Text, "Need 200 Coins")
				check.equal(button.BackgroundColor3:ToHex(), colors.Dark:ToHex(), "dark")
				check.equal(button.TextColor3:ToHex(), colors.Grey:ToHex(), "warm grey words")
				check.equal(button:FindFirstChildWhichIsA("UIGradient"), nil, "no mint")
				button.Activated:Fire()
				check.equal(button.Text, "Need 200 more", "a press explains")
				-- Coins arrive: the button is redrawn mint
				coins = 300
				for _, fn in progressListeners do
					fn()
				end
				check.equal(buy().Text, "200 Coins")
				check.truthy(buy():FindFirstChildWhichIsA("UIGradient") ~= nil, "mint once affordable")
			else
				check.equal(button.Text, "200 Coins")
				check.truthy(button:FindFirstChildWhichIsA("UIGradient") ~= nil, "mint")
			end
			w.advance(5)
			check.equal(table.concat(w.errors, "\n"), "")
		end
	end)
	test("every ball set keeps the palette's ink edge: a set's colour is only a ring inside it", function()
		local _, _, Theme = setup(FULL)
		for id, look in Theme.Cosmetics.Balls do
			check.equal(look.Edge, nil, `{id}: no coloured edge in place of the ink`)
			check.truthy((look.EdgeScale or 1) >= 1, `{id}: the ink edge is never thinner`)
		end
	end)

	test("on the table: the edges stay ink and each set's ring sits inside them, following their thickness", function()
		local Theme0 = World.new().require("Shared/Theme")
		for id, look in Theme0.Cosmetics.Balls do
			local styles = {}
			local w, CosmeticLooks = setup(FULL, false, function(w)
				w.stubs["Client/TableView"].setEdgeStyle = function(color, scale)
					table.insert(styles, { color = color, scale = scale })
				end
				w.stubs["Client/Ui"] = {
					kitButton = function(text, _, parent)
						local holder = w.make("Frame")
						holder.Parent = parent
						local button = w.make("TextButton")
						button.Text = text
						button.Parent = holder
						return { holder = holder, button = button }
					end,
				}
				w.stubs["Client/UiScale"] = {
					get = function()
						return 1
					end,
					onChanged = function() end,
					apply = function() end,
				}
				w.stubs["Shared/Remotes"] = {
					TurnStarted = { OnClientEvent = w.signal() },
					ShotStarted = { OnClientEvent = w.signal() },
					GameOver = { OnClientEvent = w.signal() },
					PlayEmote = { OnClientEvent = w.signal() },
				}
			end)
			w.localPlayer:SetAttribute("Cosmetic_balls", id)
			local tables = w.make("Folder")
			tables.Name = "Tables"
			tables.Parent = w.workspace
			local tableModel = w.make("Model")
			tableModel.Name = "Table1"
			tableModel.Parent = tables
			-- TableView's ink edge for a ball, as it builds one
			local function edge(folder, n)
				local part = w.make("Part")
				part.Name = "Ball" .. n .. "Edge"
				local gui = w.make("SurfaceGui")
				local ring = w.make("Frame")
				local ink = w.make("UIStroke")
				ink.Thickness = 7.5
				ink.Parent = ring
				ring.Parent = gui
				gui.Parent = part
				part.Parent = folder
				return ring, ink
			end
			local shadows = w.make("Folder")
			shadows.Name = "Shadows"
			local early = edge(shadows, 1)
			shadows.Parent = tableModel
			CosmeticLooks.start()
			w.advance(0.1)
			local later, ink = edge(shadows, 2)
			w.advance(0.1)
			local last = styles[#styles]
			check.truthy(last ~= nil and last.color == nil, `{id}: the edges are drawn in the palette's ink`)
			for which, ring in { early, later } do
				local set = ring:FindFirstChild("SetRing")
				if look.Ring then
					check.truthy(set ~= nil, `{id}: its ring inside edge {which}`)
					local stroke = set:FindFirstChildWhichIsA("UIStroke")
					check.equal(stroke.Color:ToHex(), look.Ring:ToHex(), `{id}: in its colour`)
				else
					check.equal(set, nil, `{id}: no ring`)
				end
			end
			if look.Ring then
				-- TableView thickens the ink for a small ball: the ring moves in with it, thinner than the ink
				ink.Thickness = 12
				local set = later:FindFirstChild("SetRing")
				check.equal(set.Size.X.Offset, -24, `{id}: inside the thicker ink`)
				local stroke = set:FindFirstChildWhichIsA("UIStroke")
				check.truthy(stroke.Thickness < ink.Thickness, `{id}: thinner than the ink`)
			end
			check.equal(table.concat(w.errors, "\n"), "")
		end
	end)
end
