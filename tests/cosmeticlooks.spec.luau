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

local function setup(caps, reduced)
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
end
