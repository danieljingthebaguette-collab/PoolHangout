--!strict
-- Every tuning number lives here. Plain numbers, strings, booleans and lists of them, so Lune can load it too.
-- Distances are in studs, times in seconds, speeds in studs/s.
-- The 30-player server size is set in Studio's Game Settings, not by this file.
-- The models guide, docs/MODELS.md, repeats the table, ball, pocket and cue numbers: change both together.

local Config = {
	Table = {
		Length = 16,
		Width = 8,
		BallRadius = 0.22,
		CornerPocketMouth = 0.68,
		SidePocketMouth = 0.71,
		RackGap = 0.01, -- space between neighboring balls in the rack: 0 is a tight rack. 8 Ball Duels' is nearly tight
	},

	Physics = {
		-- Measured from 8 Ball Duels, frame by frame
		FullPowerSpeed = 25,
		BreakPower = 2.5, -- the break's full power, as a multiple of a normal shot's: about 62.5 studs/s, like 8 Ball Duels
		RollingSlowdown = 1.84, -- studs/s², so full power rolls about 170 studs, about 11 table lengths
		-- Extra slowdown per stud/s of speed: slowdown = RollingSlowdown + SpeedDrag × speed. Fast balls lose speed
		-- quicker while slow rolls barely change. 0 is a steady slowdown at every speed, like 8 Ball Duels.
		SpeedDrag = 0,
		RailBounce = 0.73, -- fraction of speed kept after a rail hit
		BallBounce = 0.94, -- a full hit leaves the cue ball (1 - BallBounce) / 2 of its speed: 3%, almost dead
		Follow = 0, -- forward roll a ball keeps after running into another: 0 stops it dead, 0.29 is natural roll
		-- A pull's speed, like 8 Ball Duels: even the softest shot leaves at SoftestShot of full speed (about 5 studs/s,
		-- rolling about half the table), and the rest of the speed rises with pull ^ PowerCurve
		SoftestShot = 0.21,
		PowerCurve = 2,
		StopSpeed = 0.032,
		TimeStep = 1 / 960,
		-- Ball radii the fastest ball may move in one step. A faster ball, like on the break, splits the step into
		-- smaller ones, so hits stay exact and nothing passes through a ball or rail at any speed.
		MaxStepTravel = 1 / 3,
		-- A sub-step where a ball touched a rail before a ball it hit is played again in up to this many pieces, so the
		-- rail counts first (tests/railorder.spec)
		MaxPieces = 16,
		TimeCap = 20,
		-- Spin (GAME_SPEC: Spin; Approach A). Provisional until calibrated against recordings.
		-- Cloth friction on a sliding (spinning) ball, μ·g in studs/s²: how quickly spin turns into speed and fades
		SlideFriction = 6,
		-- How much spin a contact point gives: extra slip = 5/2 × StrikeSpin × offset (ball radii) × cue speed
		StrikeSpin = 1.5,
		-- Side spin (english), stage C. How much of the spinning surface's slide along a cushion the cushion's friction
		-- turns into speed along it: it also takes 5/2 of that share off the spin. 0.2 halves the spin at each cushion.
		RailEnglish = 0.2,
		-- How quickly side spin fades on the cloth, studs/s² of R·ω (it never curves the path: no massé)
		SideDecay = 3,
		-- What a hit (ball, cushion, frozen ball, lid, barrier) does to a spinning ball (docs/PHYSICS_SPIN.md). "slip"
		-- (today): the slip carries through unchanged, so a drawn ball can leave a hit spinning harder than it came in
		-- (a full-draw rebound off a cushion speeds up to 1.49×). "capped" (a calibration candidate, waiting on Daniel):
		-- the same, except a hit may never leave a ball spinning faster than before it, so no hit adds energy (it also
		-- halves draw off an object ball). "rails" (the recommended candidate): capped at cushions, lids, frozen balls and
		-- barriers only, so draw off an object ball stays as today. Shots without spin play the same in every mode.
		SpinHits = "slip",
	},

	-- Where the cue may strike the cue ball (GAME_SPEC: Spin)
	Spin = {
		MaxOffset = 0.5, -- ball radii from the centre the contact point may be, in any direction (provisional)
	},

	Shot = {
		ClockSeconds = 45,
		ClockWarningSeconds = 10,
		CancelRadius = 2.5, -- ball radii: the first stretch of a pull back, where letting go cancels
		-- Studs you pull straight back past the cancel zone for full power: 6.6 studs in all with the cancel zone, about
		-- 41% of the table length
		FullPullDistance = 6,
		MeterSpringSeconds = 0.15, -- how long the cue takes to slide back to rest from a full pull
		StrikeSeconds = 0.08, -- how long the cue takes to strike forward into the cue ball after you let go
		FollowThroughSeconds = 0.15, -- after the strike, how long the cue carries on forward while it fades out
		DropSeconds = 0.2, -- how long a ball takes to sink into a pocket. Keep under ResolveBufferSeconds
		DropDepth = 3, -- ball radii a pocketed ball sinks, enough to go fully under the felt
		-- If the server never starts a shot this screen already started, put the balls back after this long
		PredictTimeoutSeconds = 2,
		TimeoutsToRemove = 2, -- timeouts in a row that remove a player
		-- Physics steps the server runs per frame per table: 7.5× faster than the replay at 60 FPS, in slices small
		-- enough that 6 tables breaking at once fit in a frame (time it with tools/BenchPhysics.luau)
		ServerStepsPerFrame = 120,
		ResolveBufferSeconds = 0.25, -- extra wait after a shot's replay ends before the result is sent
		RequestCooldown = 0.5, -- the server ignores a player's shot requests closer together than this
		NiceShotLength = 0.5, -- "Nice shot!" for a pot off a rail, or one that crossed this share of the table's length
	},

	Aim = {
		-- The aim indicator's parts: the line from the cue ball to the circle where it first touches something, with a
		-- dot at the circle's center; the white line from that dot showing where the cue ball goes after the hit; and
		-- the yellow line from the hit ball showing where it goes
		ShowAimLine = true,
		ShowCueLine = true,
		ShowTargetLine = true,
		-- Ball radii. Each after-hit line is its longest times the share of the speed its ball gets, so a full hit
		-- draws a long yellow line and a short white one, but never shorter than LineMinLength.
		TargetLineLength = 6,
		CueLineLength = 6,
		LineMinLength = 1.5,
		DragDeadZone = 2, -- ball radii: a pointer this close to the cue ball doesn't turn the aim, where it would jump
		GrabRadius = 4, -- ball radii: on phones, an unlocked touch this close to the cue ball or the cue pulls instead of aiming
		PlaceGrabRadius = 3, -- ball radii: with ball in hand, clicking this close to the cue ball picks it up again
		PlaceRingRadius = 1.6, -- ball radii: the faint ring around the cue ball while it follows the mouse with ball in hand
		-- Ball radii: on the 8, the ring around the called pocket's middle, and how close a click must be to call one
		PocketPickRadius = 2.5,
		CueLength = 0.6, -- share of the table length
		CueThickness = 0.5, -- share of a ball's width
		CueTipGap = 1, -- ball radii between the cue ball and the cue's tip
		CuePullBack = 6, -- ball radii the cue slides back at a full pull
		CueFollowThrough = 2, -- ball radii the cue carries on past where the cue ball was, after the strike
		CueHeight = 4, -- ball radii above the felt, clear of the rails; from straight above it looks the same as ball height
		-- Live aim for everyone in the top-down view: how often the shooter's screen sends its aim, the closest together
		-- the server passes updates on, and how quickly other screens catch up with the latest one
		RelayRate = 10, -- updates a second
		RelayMinGap = 0.08, -- seconds
		RelaySmoothSeconds = 0.1,
	},

	-- Items (GAME_SPEC, Items): each player's item bar gives a random item every BarPoints, into the first empty slot
	Items = {
		BarPoints = 12,
		TurnPoints = 3, -- at the start of each of your turns; the break is the breaker's first turn
		OwnBallPoints = 4, -- for each of your own group's balls you sink, when the balls stop. On an open table, any legal pot
		-- For each ball the other side sinks that earns them OwnBallPoints, to the other side's player who shoots next
		OpponentBallPoints = 2,
		-- When true, an item your own sinks fill waits for the end of your turn, instead of arriving at once
		SinkItemsWaitForTurnEnd = false,
		Slots = 2,
		-- Power Shot: the meter goes past 100% up to this, at this many times FullPullDistance, and the shot leaves at
		-- this many times full-power speed
		PowerShotMax = 1.5,
		-- Blast Ball: at the cue ball's first hit, balls within BlastReach ball radii of the hit ball's center are
		-- pushed away from it, a touching ball at BlastPush of full-power speed, fading to nothing at the edge
		BlastReach = 6,
		BlastPush = 0.4,
		-- Oil Slick: a patch OilRadius ball radii round its spot (5 ball widths across), where balls slow at OilSlowdown
		-- of the normal rate. Patches don't stack.
		OilRadius = 5,
		OilSlowdown = 0.25,
		UseCooldown = 0.5, -- the server ignores a player's item uses closer together than this
		PickRadius = 2, -- ball radii: picking a ball for Freeze takes the nearest one within this of the click
		-- Every item a bar can give, each equally likely
		List = { "powerShot", "blastBall", "freeze", "oilSlick", "pocketBlock" },
	},

	-- The storyboard's abilities (docs/ABILITIES.md, docs/APPROVALS.md). DEVELOPMENT ONLY: every number here is a
	-- provisional placeholder, not Daniel's approved design, and none of these abilities reaches a normal game while
	-- DevOnly is true: only testers (PhysicsTestAccess) can be given them, from the test panel, and they're never in a
	-- loadout, the shop or a reward.
	Abilities = {
		DevOnly = true,
		-- Storyboard abilities in the order they're built; each is also an item name, so it can sit in a slot
		Dev = {
			"springPad",
			"barriers",
			"vortex",
			"freezeSpace",
			"shot200",
			"bombBall",
			"infiniteSpin",
			"parry",
			"ratio",
		},
		-- The storyboard's use flow: 1 or 2 selects (a white highlight) without using, the same key deselects, a
		-- left-click activates. Then a use animation plays for ActivationSeconds while the shot clock stops, the slot
		-- empties and the other slot's ability moves up. Storyboard abilities always use it; this switch would move the
		-- five legacy abilities onto it too (off: their flow stays as it is, until Daniel decides).
		StoryboardFlowForLegacy = false,
		ActivationSeconds = 3, -- storyboard: "around 3 seconds"; ABILITIES.md recommends 1 or less (undecided)
		-- What cancelling a placement (right-click or Esc, or Leave) does with the charge: "refund" puts it back in the
		-- first slot, "lose" spends it. Undecided. Running out of time while placing always spends it.
		PlacementCancel = "refund",
		ActivateCooldown = 0.5, -- the server ignores a player's activations and placements closer together than this
		SpringPad = {
			Length = 4, -- ball radii along the cushion (2 ball widths); provisional
			Hits = 2, -- storyboard: it goes away after 2 hits; every hit launches, the second breaks it
			-- "100% additional" (undecided): "double" leaves at Boost times its normal rebound speed; "fixed" leaves at
			-- FixedLaunch of full-power speed, however hard it arrived
			Launch = "double",
			Boost = 2,
			FixedLaunch = 1,
			-- No launch leaves faster than this share of the break's full speed (62.5 studs/s), the fastest the physics
			-- already handles in one step, so a boosted ball can't pass through anything
			MaxSpeedShare = 1,
			PocketClearance = 0.5, -- ball radii between the pad's ends and the jaws of a pocket
			-- How long it stays: "turn" until the end of the other side's next turn, like Freeze (or until it breaks);
			-- "hits" until it breaks. Undecided.
			Lifetime = "turn",
			PerSide = 1, -- pads one side can have on the table at once; a new one past it is refused
		},
		-- One physical collision costs one durability point at most: a ball's further touches on the same pad or
		-- barrier within this many seconds (a corner touching two of a barrier's sides, a ball pressed along it) are the
		-- same hit
		HitGap = 0.1,
		-- Development prototypes of the other placements (docs/ABILITIES.md); every number is provisional
		Barrier = {
			Length = 6, -- ball radii (3 ball widths)
			Thickness = 0.5, -- ball radii; balls bounce off its sides and rounded ends
			Hits = 2, -- storyboard: gone after 2 distinct hits; the first cracks it
			-- Its turn: the mouse wheel steps it round in Turns equal steps of a half turn (4 = every 45°)
			Turns = 4,
			Clearance = 0.2, -- ball radii it keeps clear of every ball when placed, so nothing starts inside it
			PocketClearance = 2, -- ball radii between it and a pocket's mouth
			Lifetime = "turn", -- as SpringPad.Lifetime
			PerSide = 1,
		},
		Vortex = {
			Radius = 4, -- ball radii (4 ball widths across, as ABILITIES.md proposes)
			-- The pull toward its centre, as a share of RollingSlowdown, at the centre. It bends a passing ball and slows
			-- one heading out, but never makes a ball faster, so it can't add energy or keep a shot going.
			Strength = 0.3, -- ABILITIES.md: "about 30% of the normal slowdown rate"
			Falloff = "linear", -- "linear": full at the centre, nothing at the edge; "none": the same everywhere inside
			-- "slow" (the spec): a pull of Strength times the slowdown, which bends slow balls and barely touches fast ones
			-- (tools/VortexLab). "turn": a bend of TurnRate per stud travelled at the centre, the same at every speed. Both
			-- keep the cap: a ball is never made faster, the cloth still slows it, so every shot ends
			Model = "turn", -- development (Shubhan, 2026-12-25); "slow" is the spec's model
			TurnRate = 1,
			-- Only moving balls feel it: a ball resting inside isn't moved until something hits it
			PocketClearance = 0, -- ball radii its edge keeps from a pocket's mouth (0: it may cover one)
			Lifetime = "turn",
			PerSide = 1,
		},
		FreezeSpace = {
			Radius = 5, -- ball radii (5 ball widths across, as ABILITIES.md proposes)
			-- Inside, balls don't slow: no rolling slowdown, and spin doesn't grip (it waits until the ball leaves).
			-- Safeguard so every shot ends: below CreepSpeed studs/s a ball slows normally even inside, so a slow ball
			-- can't drift forever. Where a Vortex overlaps it, the vortex's rule wins (normal slowdown).
			CreepSpeed = 1,
			HoldSpin = true,
			Lifetime = "turn",
			PerSide = 1,
		},
		-- The enhancers, development prototypes (docs/ABILITIES.md), each for the one shot it's used on.
		-- 200% Shot: the meter keeps filling past 100% up to Max at Max times the full pull, like Power Shot's
		-- (ABILITIES.md's "meter" reading; speed past 100% rises in step, so 2 is 50 studs/s, under the break's 62.5)
		-- OnBreak: whether it works on the break too (undecided; off, a 200% break would leave at 125 studs/s). Power Shot
		-- already allows 150% on the break today.
		DoubleShot = { Max = 2, OnBreak = false },
		-- Bomb Ball: at the cue ball's first hit, balls within Reach ball radii of the cue ball are pushed away from it,
		-- a touching one at Push of full-power speed, fading to nothing at the edge (ABILITIES.md: 4 ball widths, 60%)
		BombBall = { Reach = 8, Push = 0.6, PushHitBall = false },
		-- Infinite Spin: side spin doesn't fade on the cloth for the shot. Cushions still use it up (half at each), so
		-- the speed it adds stays bounded. Draw and follow are unchanged: holding them would keep pushing the ball with
		-- nothing to stop it, so that reading isn't built (docs/ABILITIES.md).
		InfiniteSpin = {},
		-- Parry: a guard that lasts until the end of the other side's next turn; the first ability they use while it's up
		-- does nothing, and both are spent. Blocks: "any" ability (ABILITIES.md) or only "targeted" ones (a ball, spot,
		-- pocket or placement, or a blast), so it never stops them helping their own shot. Undecided.
		Parry = { Blocks = "any" },
		-- Ratio (development, a stand-in for the storyboard's split: docs/ABILITIES.md): pick a ball within PickRadius
		-- ball radii of the click (not the cue ball or the 8), and a marker sweeps from 0 to 1 and back once every
		-- SweepSeconds; the click stops it. Within Window of Sweet, the first time the cue ball touches that ball this
		-- shot it leaves Boost times as fast (never past the break's speed); anywhere else, nothing. One shot.
		-- Mode "split" (the storyboard's split, prototype 2026-12-25): on the sweet spot, that touch splits the ball: it keeps
		-- Sweet of its speed, turned one way by the spread (SpreadCos, SpreadSin: a unit vector, about 16 degrees, so no
		-- sin or cos runs), and a temporary half leaves beside it with the rest, turned the other way. The half bounces
		-- like a ball but never scores: it's gone at the end of the shot, and dropping just removes it. Mode "boost": the
		-- stand-in above (Boost times as fast). Mode "variable" (a prototype beside "split", 2026-12-26): wherever the
		-- marker stops between VariableMin and VariableMax, the ball splits, keeping that share of its speed, so a timing
		-- choice sets the split instead of a hit-or-miss window; outside them, nothing.
		Ratio = {
			Sweet = 0.7,
			Window = 0.06,
			Boost = 1.6,
			SweepSeconds = 1.2,
			PickRadius = 2,
			Mode = "split",
			SpreadCos = 0.96,
			SpreadSin = 0.28,
			VariableMin = 0.2,
			VariableMax = 0.8,
			-- Whether the temporary half touching a cushion counts as "a ball touched a rail after the first hit" for the
			-- foul rule. Undecided (Daniel): with a 20% split it made 89 of 400 test shots legal that would have fouled
			-- (docs/ABILITIES.md "Ratio"); false is recommended.
			HalfCountsForRail = true,
		},
	},

	-- Placeholder sounds, the free "Pool Table SFX" set by m6oru on the Creator Store. Final ones come in Phase 4.
	Sounds = {
		CueStrike = "rbxassetid://99615500877700",
		BallHit = "rbxassetid://117508975923124",
		BallHitLight = "rbxassetid://80983335100955",
		RailHit = "rbxassetid://76430601675724",
		Pocket = "rbxassetid://117731873975344",
		Volume = 1, -- at a full-power hit; softer hits are quieter
		LightHitShare = 0.15, -- ball hits slower than this share of full-power speed use the light clip
		MaxPerFrame = 4, -- only the loudest few sounds play in a single frame, so a break isn't a wall of clicks
		FullVolumeDistance = 10, -- studs: closer than this, sounds play at full volume
		SilentDistance = 60, -- studs: sounds fade to nothing this far away, so each table sounds like its own
		-- The game's other sounds (Client/Audio, from GameEvents), each one of the clips above by name, at a volume (0-1,
		-- times the sound setting), a pitch and the least time between two of them, or false while it waits for a sound
		-- Daniel picks (docs/AUDIO.md). Placeholders: the same five clips, pitched, until then.
		Cues = {
			yourTurn = { clip = "BallHitLight", volume = 0.35, pitch = 1.6, gap = 0.5 },
			abilityActivated = { clip = "RailHit", volume = 0.5, pitch = 1.4, gap = 0.2 },
			abilityDestroyed = { clip = "BallHit", volume = 0.6, pitch = 0.6, gap = 0.1 },
			parry = { clip = "RailHit", volume = 0.7, pitch = 0.8, gap = 0.3 },
			foul = { clip = "RailHit", volume = 0.45, pitch = 0.55, gap = 0.5 },
			victory = { clip = "Pocket", volume = 0.8, pitch = 1.25, gap = 1 },
			defeat = { clip = "Pocket", volume = 0.6, pitch = 0.75, gap = 1 },
			purchase = { clip = "Pocket", volume = 0.6, pitch = 1.5, gap = 0.2 },
			equip = { clip = "BallHitLight", volume = 0.5, pitch = 1.2, gap = 0.1 },
			refused = { clip = "RailHit", volume = 0.3, pitch = 0.5, gap = 0.3 },
			levelUp = { clip = "Pocket", volume = 0.8, pitch = 1.6, gap = 0.5 },
			achievement = { clip = "Pocket", volume = 0.7, pitch = 1.4, gap = 0.3 },
			uiClick = false,
		} :: { [string]: { clip: string, volume: number, pitch: number, gap: number } | false },
		-- A looping sound for the rooftop, at this volume times the music setting, or false until Daniel picks one
		Ambience = false :: string | false,
		AmbienceVolume = 0.4,
	},

	Camera = {
		MaxNormalPitch = 0.97, -- leaving the top-down view, the normal camera never looks more nearly straight down than this
		-- Studs the eased-back normal camera keeps in front of the floor, walls and furniture between it and the character
		NormalClearance = 0.5,
		-- Degrees, top to bottom. Narrow and high above, so balls near the table's edges don't look stretched.
		TopDownFieldOfView = 20,
		TopDownMargin = 1.3, -- studs of room the top-down view shows around the playing surface: the rails plus a little
		-- Degrees down: as a game starts, each player's normal camera turns to face the table from behind their seat
		SeatPitch = 25,
		-- Studs: leaving the top-down view after your character has moved this far since it opened (stepping round the
		-- table to shoot), the normal camera turns to face the table from where you stand, keeping its pitch. Kept as it
		-- was, it could point away, and Roblox only shows a prompt that's on screen, so E couldn't join (2026-12-27).
		RefaceMoved = 2,
		EaseSeconds = 0.6, -- how long the camera takes to ease into or out of the top-down view, or between its heights
		WatchingHeight = 1.25, -- while it isn't your turn, the top-down view sits this many times higher
		-- The shot camera: what the top-down view shows while the balls roll. "classic" stays straight above;
		-- "cinematic" eases down beside the table, behind the shot (looking the way the cue ball first rolls), follows
		-- the moving balls, holds a moment on the result, then eases back up; "reduced" eases to one fixed, angled view
		-- of the whole table with no following, for less motion.
		-- Presentation only. Each player picks on the settings page (default Settings.ShotCamera); testers can also
		-- step through the modes with K (PhysicsTestPanel), which changes the same setting.
		Shot = {
			Pitch = 36, -- degrees down from level while following: low, like watching from beside the table (was 55)
			ReducedPitch = 62, -- degrees down for "reduced"
			FieldOfView = 42, -- degrees, top to bottom (was 40)
			EnterSeconds = 0.7, -- easing down from the top-down view once the shot goes (was 0.45)
			ReturnSeconds = 0.6, -- easing back up after the hold (was 0.7)
			-- Once the balls stop on screen, it stays on the result this long before easing back up (and never before the
			-- server's result). Was 0.5, counted from the result: the next aim showed about 1.05 s after the balls stopped
			EndHoldSeconds = 0.35,
			-- Slow motion while it swings down, so the eye can follow the cue ball: screens showing "cinematic" play the
			-- shot at SlowRate of normal speed for SlowHold seconds, then ease back to full speed over SlowRamp.
			-- Presentation only; the server waits the time it costs (ShotCamera.slowMotionDebt) before the result.
			-- Off since 2026-12-22 (was on from 2026-12-09): easing back up to full speed drew balls that were really slowing
			-- down as if they sped up, about 2.7× in 0.6 s (tests/playback.spec.luau). Turning it on brings that back.
			SlowMotion = false,
			SlowRate = 0.35,
			SlowHold = 0.7, -- as long as the swing down (EnterSeconds), so the impact lands with the camera settled
			SlowRamp = 0.6,
			MinHoldSeconds = 0.6, -- after easing down, it stays at least this long, so a short shot doesn't bob
			-- The next turn's cue, aim line and hints wait until the swing back up is at least this many degrees down
			ControlsPitch = 80,
			-- The table turns on screen only while the camera tilts, finishing its turn once the tilt is this far through,
			-- so it never spins flat from straight above
			TurnShare = 0.6,
			NearTableHide = 2, -- studs past the playing surface: anyone standing within it is hidden during the shot
			PanSeconds = 0.35, -- how quickly the framing's middle catches up with the action
			ZoomSeconds = 0.6, -- how quickly its size and distance catch up (slower than panning: less zooming)
			MaxPanSpeed = 30, -- studs/s the middle of the frame may move at most
			MaxZoomSpeed = 25, -- studs/s the camera's distance may change at most
			MinDistance = 10, -- studs from the frame's middle, nearest and farthest (were 13 and 21)
			MaxDistance = 18, -- a wide frame (the break, "reduced") goes past it: the whole table must fit
			MinHeight = 3, -- studs above the felt the camera always stays, clear of the rails (was 4)
			WallMargin = 1.5, -- studs the camera keeps inside the lodge's walls: nearer the action if it would pass one
			BreakWide = true, -- frame the whole table on the break
			-- What the framing follows (Shared/ShotCamera.luau)
			MovingSpeed = 0.3,
			CueWeight = 2,
			SpeedForFullWeight = 8,
			HitSeconds = 0.8,
			HitWeight = 0.6,
			PocketSeconds = 0.9,
			PocketWeight = 1.2,
			PocketLeanDistance = 0.9, -- about 2 ball widths: a moving ball this close to a pocket leans the frame to it
			PocketLeanWeight = 3,
			Lookahead = 0.25,
			Margin = 1.6,
			MinHalfX = 5,
			MinHalfY = 3.2,
			-- Characters between the shot camera and the action fade on this screen only: how see-through, and how long
			-- they take to fade either way
			ObstructionFade = 0.85, -- (was 0.7: the low view looks past the shooter)
			ObstructionFadeSeconds = 0.2,
		},
	},

	Join = {
		PromptHeight = 3, -- studs above the felt's top: the "Join table" prompt over each table's centre
		PromptDistance = 12, -- studs: how close a player must be to use it
		-- Studs from a table's centre within which players see its banners, like "Starting...": everyone at the table
		-- and around its rails, but not the players at the next table (provisional, 2026-11-30; was 25)
		BannerDistance = 14,
		-- The table a screen's shot controls and HUD follow, when this player isn't playing at or joined to one: the
		-- nearest, checked this often, and only once another is this many studs nearer than the one followed now
		ActiveTableCheckSeconds = 0.5,
		ActiveTableMargin = 2,
		-- Quick Play and the Play panel (P): a player asks to be joined to a table of a mode, or to one table; the server
		-- picks (Shared/Rules/QuickPlay) and walks them to their seat. One request per this many seconds
		PlayCooldown = 1,
		-- After a Leave that called a table's 3-second start off, that player waits this long to join any table
		CalledOffCooldown = 10,
		-- A player's scripts asking to hear every game on (ClientReady): answered at most once per this many seconds (one late answer covers a request inside it)
		ReadyCooldown = 2,
	},

	-- The lodge: where the tables stand, and the room around them (Shared/TableLayout works it out; tools/BuildArena
	-- and tools/BuildTable build it). Tables stand on a grid of PitchX × PitchZ studs, never rotated: columns along x,
	-- rows on both sides of the central aisle at z = 0. Built of the Capacity spots are the first Built: two rows of
	-- three today, with the rest kept free for later wings.
	Lodge = {
		PitchX = 30, -- studs between table centres along a row
		PitchZ = 26, -- studs between rows' centres; the central aisle runs between the first two
		FirstColumnX = -30, -- the first column's centre
		-- 12 tables since 2026-12-22 (Daniel agreed, Shubhan's brief; was 6 in 2 rows): 3 columns by 4 rows, the two
		-- new rows outside the old ones, 26 studs apart like them, so the aisle and every spacing stay as they were
		Columns = 3, -- columns the grid can grow to (was 5)
		Rows = 6, -- rows the grid can grow to, alternating south and north of the aisle
		Capacity = 18, -- every spot the grid holds (was 30, with 5 columns)
		Built = 12, -- (was 6)
		-- The 2v2 tables; every other built table is 1v1. 8 × 1v1 and 4 × 2v2: 32 seats (provisional). Table1 stays
		-- the 1v1 the physics test mode uses, and Table2 the 2v2
		TwoVsTwo = { 2, 4, 6, 12 },
		FeltCentreY = 2.3, -- the felt's centre height, so its top is 2.4 above the floor's top
		FloorTop = 0.1,
		StanceRoom = 4, -- studs a shooter can stand past a table's rails, behind a ball at the end rail
		Walkway = 6, -- clear studs between the outermost tables' reach and the walls
		-- The walls, up to the roof's eaves. The top-down camera sits 52+ studs above the felt, far above any roof, so
		-- the roof, beams and lanterns (Lodge.Overhead) hide on your own screen while the view is on (TopDownView)
		WallHeight = 16,
		WallThickness = 1,
		RoofRise = 9, -- studs the roof's ridge, over the aisle, stands above the walls' tops
		RafterSpacing = 4, -- studs between the exposed rafters, along the room
		WainscotHeight = 4, -- the darker panelling along the bottom of every wall, up to its rail
		WindowWidth = 8,
		WindowSill = 5, -- studs above the floor: a window's bottom and top
		WindowHead = 12,
		DoorHeight = 10, -- the entrance's opening, under its lintel
		-- Studs from a wall that props beside the tables may reach into the walkway, so it stays at least
		-- Walkway − WallPropDepth wide
		WallPropDepth = 2.2,
		-- The lantern over each table: one PointLight under its lanterns, LanternLightHeight over the felt's top, so the
		-- felt's middle is the brightest thing in the room. Gentle (2026-12-10, third pass; was 6 and 11): at 6 the light
		-- alone washed the felt to a pale lime and the balls to pastels (with it off the felt was a rich green). At 1.8
		-- the felt keeps its green and the balls their colors, with a soft warm pool that fades out past the rails. (A
		-- SpotLight drew nothing in Studio's captures on 2026-12-10, so it's a PointLight.)
		LanternBrightness = 1.8,
		LanternRange = 12,
		LanternLightHeight = 5.5,
		-- The counter's two pendants and the fire: each leaves its own warm pool in the spawn area
		PendantBrightness = 2.6,
		PendantRange = 14,
		FireBrightness = 3.4,
		FireRange = 18,
		SpawnDepth = 24, -- the entrance and spawn area at the west end, before the tables
		EntranceWidth = 12, -- the openings into the spawn area and on into the tables, both on the aisle
		DividerHeight = 3, -- the low wall between the spawn area and the tables
		AisleWidth = 4.2, -- the runner along the central aisle (was 6; narrower and muted so it stays quiet)
		-- Outside: the porch's railing, and the pines past the door, studs out from the porch's edge
		PorchRailHeight = 3,
		PineNear = 15,
		PineFar = 40,
		-- Studs above the felt's top: the bottoms of the lanterns over the tables, high enough that a player's normal
		-- camera beside a table (about 10 studs up) passes under them (was 7)
		LampHeight = 9.5,
	},

	-- The rooftop lounge on a skyscraper at sunset (2026-12-12, Shubhan; waiting on Daniel's OK of the look). The tables
	-- keep Config.Lodge's grid and floor height; the deck is built round TableLayout.room() by tools/BuildRooftop.luau,
	-- and the tower below it and the city round it are drawn on each screen (Client/City, Client/CityLife) from
	-- Shared/CityLayout, which is pure and seeded, so every screen and every run draws the same city.
	Rooftop = {
		-- Studs of deck past the old room's walls on each side: the west end is the sunset terrace by the spawn, the
		-- east end the bar and lounge, north and south the lounges and the elevator lobby
		MarginWest = 26,
		MarginEast = 36,
		MarginNorth = 24,
		MarginSouth = 24,
		RailHeight = 4.2, -- the glass railing round the deck's edge
		-- An invisible wall in the glass's own plane, this tall above the deck, so nobody jumps over the rail
		RailGuardHeight = 12,
		-- Recovery: a character this far below the deck, or this far outside its edge, goes back to the spawn
		FallRecoverDepth = 20,
		EdgeRecoverDistance = 8,
		RecoverCheckSeconds = 0.5,
		-- The tower: studs from the deck down to the street (Workspace.FallenPartsDestroyHeight is −500)
		TowerHeight = 460,
		FloorHeight = 12, -- one storey, for the facade's bands
		FinSpacing = 9, -- studs between the facade's vertical fins
		-- Table lights: one warm light over each table's felt, no fixture over the tables, so the open sky stays
		-- open; gentle, like the lodge's lanterns after their 2026-12-10 pass
		TableLightBrightness = 1.2,
		TableLightRange = 13,
		TableLightHeight = 7,
	},

	-- The city round the tower, generated by Shared/CityLayout from one seed
	City = {
		Seed = 20261212,
		BlockSize = 150, -- studs across one city block, sidewalks included
		StreetWidth = 32, -- studs between blocks, kerb to kerb
		SidewalkWidth = 6,
		LaneOffset = 5, -- studs from a street's centre line to a lane's
		-- Detail by distance from the tower's centre: near buildings get floor bands, fins, crowns and lit windows; mid
		-- ones a setback and a few bands; far ones a box; the horizon ring big, sparse boxes on a coarser grid
		NearRadius = 560,
		MidRadius = 1500,
		FarRadius = 3200,
		HorizonRadius = 6000,
		HorizonPitchScale = 2, -- the horizon ring's grid is this many blocks per cell
		PlazaMargin = 44, -- studs of open plaza round the tower's foot, at street level
		-- Heights, in studs: the tower is 460 tall. A downtown cluster sits east (the sunlit side, opposite the
		-- sunset), so its faces catch the sun; within SunCorridorDegrees of the sunset every top stays under the
		-- sun as seen from the deck (SunElevationDegrees), so the deck sees it go down and stays in its light.
		MinHeight = 80,
		MaxHeight = 640,
		DowntownBearingDegrees = 0, -- from the tower, measured from +X (east) towards +Z
		DowntownDistance = 700,
		DowntownRadius = 900,
		-- Where the sun sets, from the tower, like DowntownBearingDegrees: Lighting's sun at Theme.Sunset's clock time
		-- and latitude sets towards (−0.95, 0.30), west and a little south
		SunBearingDegrees = 162,
		SunCorridorDegrees = 30,
		-- The sun stands about this many degrees up at Theme.Sunset.ClockTime; in its corridor every top stays at least
		-- SunClearanceDegrees under it, seen from the deck
		SunElevationDegrees = 5,
		SunClearanceDegrees = 2,
		SunCapMinShare = 0.55, -- toward the sun, a top reaches between this share and all of its clearance limit
		LotJitter = 0.3, -- beyond the near ring, how far a building drifts off its lot's centre, as a share of the room it has
		AvenueEvery = 5, -- beyond the near ring, every 5th row of blocks each way is an open avenue
		AvenueOffset = 2, -- shifts the avenues so none runs straight out from the tower
		-- Every block gets this many lots across, near to far
		NearLots = 2,
		MidLots = 2,
		FarLots = 1,
		EmptyLotChance = 0.12, -- a lot left as a low park or car park
		LitWindowChance = 0.025, -- share of a near building's window cells lit in its shaded faces
		-- Traffic and life, all on each screen only
		TrafficRadius = 900, -- studs from the tower where cars drive
		Cars = 70,
		ParkedCars = 36,
		CarSpeedMin = 22,
		CarSpeedMax = 40,
		CarFarUpdateEvery = 3, -- cars past NearRadius move every this many frames
		BirdFlocks = 3,
		BirdsPerFlock = 7,
		BirdMinDistance = 160, -- studs from the deck's edge a bird's path keeps
		BirdMaxDistance = 520,
		BirdSpeed = 28,
		Planes = 1,
		PlaneDistance = 2200,
		PlaneHeight = 700,
		PlaneSpeed = 70,
		BuildPerFrame = 350, -- parts the city makes per frame while it loads
		-- Roblox stops drawing a part once its nearest point is farther than the graphics level allows (about 500 studs at
		-- the lowest, 1,200 at level 3, 1,500+ from level 5: measured 2026-12-12). So everything within MergeReach of the
		-- tower is merged, one square of MergeCell studs at a time, into unions that also hold a small hidden block inside
		-- the tower's top: each union then reaches the deck and is drawn at every level. A union can't span more than
		-- 2,048 studs, which sets the reach; beyond it buildings stay plain parts, drawn at higher levels in the haze
		MergeCell = 300,
		MergeReach = 1800, -- a multiple of MergeCell, and at most about 1,950
		MergeLimit = 2000, -- a part reaching farther than this from the tower stays a plain part
		MergeWorkers = 8, -- merges running at once while the city loads
		PaintHeight = 0.3, -- road lines and crossings stand this proud of the asphalt, so the two never fight from the deck
		-- No facade line thinner than a pixel or two (2026-12-13). Seen from the deck, a band, fin, mast or road line
		-- narrower than one pixel falls between the screen's samples and blinks on and off as the camera moves, so whole
		-- buildings seem to flicker (measured: toggling pixels on the banded towers in a slow sideways move; a 0.05-stud
		-- step in front of a wall never fought at any distance, so it isn't depth precision). Every thin, repeated detail
		-- is at least FeaturePixels pixels across, at FeatureScreenHeight pixels tall and Roblox's 70 degree view, from
		-- the deck: about 1.6 studs at 600 studs away and 3.9 at 1,500. Spacing widens with it, so a facade keeps its look
		FeaturePixels = 2,
		FeatureScreenHeight = 1080,
		FeatureFieldOfView = 70,
		FeatureGapShare = 4, -- a repeated detail's spacing is at least this many times its thickness
		-- Whether the hero buildings' facade detail casts shadows (its unions have tight bounds, so only the cascades near
		-- it draw them)
		HeroShadows = false,
		-- Whether each hero's facade detail is merged into a few unions (fewer instances, a longer load) or left as
		-- plain parts, drawn by their own distance over the merged glass core
		HeroMerge = false,
		-- Fine facade detail (Client/CityLOD) shows only while its thinnest part is at least this many pixels across
		FinePixels = 1.5,
		FineHysteresis = 1.15, -- fine detail hides only this many times farther than it shows
		FineCheckSeconds = 0.15, -- how often each screen checks the camera against the fine detail
		-- The hero buildings (Shared/CityDetail, Client/Facade): the ones filling at least FlightShare of the screen's
		-- height at some moment of the opening's flight, or DeckShare seen from the deck, get the full facade. The
		-- flight is sampled Samples times at Roblox's FieldOfView and a 16:9 screen
		Hero = {
			FlightShare = 0.4,
			DeckShare = 0.4,
			-- The second tier: buildings filling at least FacadeShare in the flight or from the deck get the facade
			-- without its storefront awnings, balconies, roof plant and fine detail
			FacadeShare = 0.2,
			Samples = 200,
			FieldOfView = 70,
			Aspect = 16 / 9,
		},
	},

	-- The city's season, on every screen (Client/Season). "Standard" is the sunset city as built; "Christmas" adds snow
	-- on every upward face, falling snow, winter trees, decorations on the deck and through the city, and a winter
	-- light. All of it is made on each screen and taken away again cleanly, so the season can change without touching
	-- the place or the game. On for December 2026 (Shubhan, 2026-12-12; waiting on Daniel's OK); there's no switch by
	-- date. In a test, setting Workspace's "Season" attribute on the server ("Standard" or "Christmas") switches every
	-- screen at once.
	-- The street kit along the opening's corridor (Client/Street), in studs at real sizes (a lane about 10 studs, an R6
	-- character 5 tall)
	Street = {
		CorridorSamples = 200, -- points along the opening's flight checked against each street
		CorridorHeight = 140, -- a street gets the kit if the flight passes this low over it...
		CorridorReach = 90, -- ...within this far of its centre line
		LaneEdge = 9, -- the dashed white line between each side's traffic lane and its parking lane, from the centre line
		DashLength = 8,
		DashGap = 10,
		StopBack = 5, -- stop lines this far back from a crossing's edge
		ZebraPitch = 2.4, -- a zebra crossing's stripe spacing
		Manholes = 2, -- per street
		KerbInset = 1.5, -- poles stand this far in from the kerb's edge, on the pavement
		LampSpacing = 60,
		LampHeight = 18,
		LampArm = 5,
		TreeSpacing = 36,
		TreeBack = 4, -- trees stand this far behind the kerb
		TreeHeight = 16,
		Branches = 6,
		BulbsPerBranch = 3,
		Benches = 1, -- per side
		ShelterShare = 0.5, -- the share of a street's sides with a bus shelter
		SignalHeight = 16,
		SignalArm = 10,
		GarlandBulbs = 18,
		GarlandSag = 3,
		-- Snowbanks along the kerb: short, low wedges sloping down to the road, BankHeight tall times 0.6 to 1.4 and
		-- BankWidth across...
		BankHeight = 0.9,
		BankWidth = 2.4,
		BankMin = 3, -- ...between these lengths...
		BankMax = 6,
		BankGapMin = 1, -- ...and these gaps apart, clear of the crossings
		BankGapMax = 4,
		SlushWidth = 1.5, -- the grey slush strip along each kerb, in winter
		TrackWidth = 1.6, -- the worn wheel tracks in each lane, in winter...
		TrackSpread = 1.6, -- ...each this far either side of the lane's centre
		SurfaceReach = 350, -- slush and tracks show only this close, so the deck never sees their edges
	},
	-- How the rooftop and the tables look on each screen (Client/PremiumLook, Theme.Premium; 2026-12-27, waiting on
	-- Daniel's OK): "Premium", the textured materials, turned legs and a shadowed light over each table, or "Standard", the
	-- place as stored. Workspace's "Environment" attribute overrides it on every screen at once. Looks only: nothing the
	-- game measures changes either way
	Environment = {
		Look = "Premium",
	},
	Season = {
		Theme = "Christmas",
		-- Snow on the city's tops (Client/WinterKit): a top narrower than SnowMinWidth gets none; the rest a slab inset
		-- from the edges (so its sides never share a face) between SnowThin and SnowThick deep, thicker on wide roofs,
		-- with drifts heaped toward the downwind edge on the widest
		SnowMinWidth = 0.9,
		SnowThin = 0.12,
		SnowThick = 0.9,
		SnowWideRoof = 14, -- studs: a top at least this wide each way gets drifts
		SnowDrifts = 3, -- at most, on one top
		-- Street trees along the near streets' sidewalks (Shared/ChristmasLayout), this far in from the kerb, about
		-- TreeSpacing apart along a street, with a share of spots left empty so they never line up perfectly
		TreeInset = 3.5,
		TreeSpacing = 34,
		TreeSkipChance = 0.3,
		TreeRadius = 420, -- studs from the tower: street trees only this far out (past it they're too small to see)
		LitTreeChance = 0.35, -- a street tree with warm lights in it
		-- The neighbours' festive touches: roof lines of lights, lit corners and rooftop Christmas trees
		RoofLightChance = 0.1, -- a near or mid building with a string of lights round its roof
		RoofBulbLength = 2, -- each bulb on it, in its thickness (gaps the same length)
		CornerLightChance = 0.05, -- a near building with strings of lights down its corners
		RooftopTrees = 7, -- near buildings with a Christmas tree on the roof, the closest low roofs first
		LitWindowChance = 0.07, -- the share of window cells lit while it's Christmas (Config.City.LitWindowChance otherwise)
		Vents = 10, -- near roofs with steam rising from a vent
		LayerPartsPerJob = 30, -- about how many parts one job of a season layer makes, for the build's per-frame budget
		-- The deck's Christmas tree, west of the spawn, between it and the sunset terrace, facing the spawn
		TreeX = -79.5,
		TreeZ = 0,
		TreeHeight = 26,
		TreeRadiusBase = 5, -- the skirt, presents and collider
		TreeReach = 6.5, -- the lowest branches' reach
		-- The plaza's tree at the tower's foot, under the west railing
		PlazaTreeHeight = 70,
	},

	-- The opening (Client/Intro): a loading screen while the city builds, a cinematic flight down a city street, up
	-- beside the tower and over the rooftop, the POOL! title and a Play button. Once per join (a LocalScript in
	-- StarterPlayerScripts), never on a respawn or a rematch. Until Play this screen holds the character still,
	-- keeps the table prompts off and swallows the game's keys; the character waits at the spawn
	Intro = {
		Enabled = true,
		PlayDelay = 0.35, -- after the title settles
		ReducedSeconds = 4, -- reduced motion: a slow drift toward the rooftop, then the menu
		-- The flight starts once the city is built, or after this long anyway
		LoadTimeout = 25,
		HandBackSeconds = 1.1, -- the camera's ease from the menu view down to behind the character
		CharacterWait = 5, -- Play waits this long for a character to ease down to, then hands back without the ease
		-- If the menu hasn't come this long after joining (a stall nobody foresaw), the game is handed back anyway
		Deadline = 60,
		-- The flight keeps at least this far from every building and the tower (tests/intropath.spec.luau)
		Clearance = 12,
		-- The flight's keys (Shared/IntroPath): seconds, where the camera is and what it looks at, in world studs, with
		-- each y counted up from the street or from the deck's top. A smooth curve passes through them
		Keys = {
			{ t = 0, at = { 950, 30, 91 }, look = { 650, 55, 91 }, from = "street" },
			{ t = 3.4, at = { 430, 42, 91 }, look = { 40, 170, 30 }, from = "street" },
			{ t = 5.8, at = { 150, 130, 88 }, look = { 30, 330, 20 }, from = "street" },
			{ t = 8, at = { 110, 22, 66 }, look = { -40, 6, 0 }, from = "deck" },
			-- The reveal: over the deck's east edge, looking west down the tables to the tree and the sunset, the sky
			-- behind the title. The tables are about 70, 90 and 130 pixels wide at 1080p, far to near (2026-12-14; from
			-- 150 studs back and 75 up they were about 45)
			{ t = 10, at = { 95, 46, 0 }, look = { -70, -4, 0 }, from = "deck" },
		},
		Samples = 400, -- points along the flight the clearance test checks
	},

	Timers = {
		CountdownSeconds = 3, -- the "Starting..." banner once every seat is taken, before the game starts
		-- The Red v Blue coin flip that picks who breaks: the first turn, and its shot clock, start this long after it
		CoinFlipSeconds = 5,
		TakeoverSeconds = 5,
		OpenSpotWaitSeconds = 15,
		EndScreenSeconds = 10, -- the end screen, before the table re-racks unless every player pressed Rematch
		FoulBannerSeconds = 3, -- the banner naming a foul and who has ball in hand
		NoticeSeconds = 3, -- short banners, like a start called off because someone left
		ResultSeconds = 5, -- the banner with who won and why, for anyone near the table who wasn't playing
	},

	-- The shot pose: on their turn the shooter glides to stand behind the cue ball, facing along the shot, on top of the
	-- table when that spot is over it (ShotStance), and steps off afterwards
	Stance = {
		Distance = 3, -- studs behind the cue ball, along the aim
		-- Studs to the left of the shot's line, so the cue passes the back (right) hand rather than through the head
		Side = 1,
		TableEdge = 1.1, -- studs the table reaches past its felt: the rails. Closer in than this, they stand on top
		TableStandHeight = 0.35, -- studs above the felt they stand on, level with the rails' tops
		Speed = 16, -- studs/s across, about a player's walking speed
		Climb = 12, -- studs/s up onto the table or down off it
		-- Studs a shooter standing beside the table keeps from its edge, aiming or stepping off after their turn, so no
		-- body hangs over the rails. The seat markers are this far out too (docs/MODELS.md)
		Clear = 2,
		-- Step off within the Join prompt's range of the table's centre (ShotStance.inReach), so E works after a game without
		-- a step in: corners slide along the long side. Off until Daniel OKs the feel (BUILD_PLAN known issue, 2026-12-27)
		StepOffInReach = false,
		ReachMargin = 0.5, -- studs kept inside that range
	},

	-- Coach, the bot opponent: for testing alone (see Debug.Coach), and later the tutorial's bot. Never in normal
	-- matches. How it plays, for Shared/Rules/ShotPicker.
	Coach = {
		-- Its turn, slow enough to follow, with its aim showing live: it waits, swings its aim onto the shot from AimSwing
		-- degrees off, draws the cue back, then shoots
		ReadySeconds = 1.5,
		AimSeconds = 1.5,
		PullSeconds = 1,
		AimSwing = 20,
		MaxCut = 70, -- degrees: the thinnest cut it tries
		AimError = 0.25, -- degrees: its aim is off by up to this much either way, so it misses now and then
		PowerMargin = 1.3, -- times the speed a pot needs, so the ball reaches the pocket with some to spare
		PlaceDistances = { 1, 1.8, 2.8 }, -- studs behind the ball it places the cue ball with ball in hand
	},

	-- Studio only; the server also checks RunService:IsStudio() before using these, except PhysicsTestLive.
	-- Each player's settings page: the defaults and the UI scale's range. Saved in their record (SaveData).
	Settings = {
		Music = 0.5, -- volume, 0 to 1
		Sound = 1,
		CameraGlide = true, -- the camera eases between views; off, it cuts
		ScreenShake = true,
		ControlHints = true,
		UiScale = 1,
		ShowStats = false, -- frame rate and ping, bottom left
		-- The shot camera players start with until they choose one: "cinematic", "classic" or "reduced" (TopDownView).
		-- Cinematic is the intended experience (2026-12-03); a player's own choice is kept (SaveData.shotCameraChosen)
		ShotCamera = "cinematic",
		UiScaleMin = 0.8,
		UiScaleMax = 1.25,
		UiScaleStep = 0.05, -- 10 steps from min to max
	},

	-- The first-join tutorial (GAME_SPEC "First join: the tutorial", docs/TUTORIAL.md, Server/TutorialService):
	-- after Play, a player who hasn't finished or skipped it gets a private room with one table and Coach.
	Tutorial = {
		-- Development until Daniel OKs the flow: only testers (the physics test mode's owner check) get it
		TestersOnly = true,
		-- Where rooms go: this far from the deck's centre and this high above its floor, out of sight, each room
		-- RoomSpacing studs from the last. A room is a floor RoomSize wide and deep with walls, round a cloned 1v1 table
		RoomOffset = 2400,
		RoomHeight = 300,
		RoomSpacing = 80,
		RoomSize = { X = 44, Z = 34, Wall = 12 },
		-- The 1v1 table each room's table is copied from (already built, seat markers included)
		Template = "Table1",
		-- Coach's scripted turns: this long to watch, then it hands the turn over
		CoachSeconds = 2.5,
		-- Seconds per shot in the tutorial (a normal game has Config.Shot.ClockSeconds, 45): time to read the tip and try
		-- the control. Two timeouts in a row still end it, unmarked, so an idle player isn't held there for ever
		ShotSeconds = 120,
		-- Training (the Play panel): a finished player can open either course again, at most once this often. A replay
		-- records and pays nothing
		ReplayCooldown = 10,
		-- A beginner whose turn passes this many times in a row on a step that needs a pot gets a straight, short pot set
		-- up while Coach has the turn (Rules/Tutorial.easyPot); they still have to sink it
		EasyAfterMisses = 2,
		EasyText = "Coach lined up an easy one: aim straight through the ball at the pocket behind it, with a soft pull.",
		-- The ability course (Rules/AbilityTutorial, docs/TUTORIAL.md) after the pool course, in the same room. Its charges
		-- are lent for the game only. Off: the pool course alone, as before.
		AbilityCourse = true,
		-- Which version of each course a first join gets: the pool course without spin ("essential", or "full"), and the
		-- ability course's three lessons ("basic", or "full": all 15). Training opens the full ones, and the basic ability
		-- course too (docs/TUTORIAL.md "Pacing")
		FirstPoolCourse = "essential",
		FirstAbilityCourse = "basic",
		-- The pad lesson lines the cue ball up this many studs straight out from the pad, closer by PadShotCloser for each
		-- lost try, down to PadShotNearest
		PadShotDistance = 3,
		PadShotCloser = 0.6,
		PadShotNearest = 1.2,
		ParryText = "Coach raised a Parry: the next ability you use is stopped and spent.",
		CoachPassText = "Coach passes. Your turn.",
		CoachFoulText = "Foul: Coach scratched on purpose. You have ball in hand.",
		-- After the last step (or Skip), this long before the player goes to the rooftop, so the end can be read
		EndSeconds = 4,
		-- A player may send at most one tutorial event (F, spin, Skip) per this many seconds
		EventCooldown = 0.25,
		-- After a player's first paid game, one short card pointing at their Coins, the shop's Abilities tab and the loadout
		-- (docs/TUTORIAL.md "The economy pointer"); no purchase is asked for
		EconomyTip = true,
		-- The 8's step sets the table up: the 8 this far from the foot-right corner pocket's centre along the diagonal,
		-- the cue ball on the line behind it, with every ball of the player's group down
		-- (2026-12-25: was 2.2 and 3, which only dropped within 0.05 degrees of dead straight, so a beginner could miss for
		-- ever; 0.7 and 1.5 forgive about 1.6 degrees either side, measured in the real physics)
		EightFromPocket = 0.7,
		CueBehindEight = 1.5,
		-- The easy pot after repeated misses (EasyAfterMisses): nearer still, about 3.7 degrees either side
		EasyFromPocket = 0.7,
		EasyCueBehind = 0.9,
	},

	-- Progression: Coins, the permanent ability collection, loadouts and unlocks (docs/PROGRESSION.md). Every amount
	-- and price here is a placeholder until Daniel approves the economy; the code enforces the rules around them.
	Progress = {
		-- Achievements (Shared/Progress/Achievements): one-time goals counted only from real games (the Coins rules'
		-- "complete": not with Coach, not short, left or idle), each paying a few Coins once. Placeholders until Daniel
		-- approves them; names and goals are proposals.
		Achievements = {
			Enabled = true,
			List = {
				{
					id = "firstWin",
					name = "First Win",
					text = "Win a real game",
					stat = "realWins",
					goal = 1,
					coins = 25,
				},
				{
					id = "regular",
					name = "Regular",
					text = "Finish 10 real games",
					stat = "realGames",
					goal = 10,
					coins = 50,
				},
				{
					id = "veteran",
					name = "Veteran",
					text = "Finish 50 real games",
					stat = "realGames",
					goal = 50,
					coins = 150,
				},
				{
					id = "tenWins",
					name = "Ten Wins",
					text = "Win 10 real games",
					stat = "realWins",
					goal = 10,
					coins = 100,
				},
				{
					id = "potter",
					name = "Potter",
					text = "Sink 50 of your own balls",
					stat = "pots",
					goal = 50,
					coins = 75,
				},
				{
					id = "potMaster",
					name = "Pot Master",
					text = "Sink 250 of your own balls",
					stat = "pots",
					goal = 250,
					coins = 200,
				},
				{ id = "level5", name = "Level 5", text = "Reach level 5", stat = "level", goal = 5, coins = 50 },
				{ id = "level10", name = "Level 10", text = "Reach level 10", stat = "level", goal = 10, coins = 100 },
			},
		},
		-- Ability mastery (Shared/Progress/Mastery): uses of each ability in real games (the Coins rules' "complete"),
		-- with a tier at each count below. For show: tiers unlock nothing. Placeholders until Daniel approves them.
		Mastery = {
			Enabled = true,
			Tiers = { 5, 20, 50, 120 }, -- uses for tiers 1 to 4
			TierNames = { "Bronze", "Silver", "Gold", "Master" },
			PerGameCap = 6, -- uses counted from one game, at most
		},
		-- XP and levels (Shared/Progress/Levels): for show, they unlock nothing. Placeholders until Daniel approves them.
		Xp = {
			Enabled = true,
			Complete = 40, -- a real game finished (the same rules as Coins: not with Coach, not short, not left, not idle)
			Win = 25, -- on top, for the winning side
			PerPot = 5, -- each of your group's balls sunk on a shot that wasn't a foul...
			PotCap = 7, -- ...counting at most this many
			LevelBase = 100, -- XP from level 1 to 2
			LevelStep = 25, -- each later level needs this much more than the one before
			MaxLevel = 100,
			-- XP for participation, not for games started (docs/PROGRESSION.md "XP and how often you play"): a finished
			-- game's Complete XP grows with its length up to FullSeconds, so short games can't out-earn real play. 0 turns it off
			FullSeconds = 240,
			FullFloor = 0.5, -- the least share of Complete a paid game gets, so a quick legal win still counts
			-- true (recommended 2026-12-25, docs/PROGRESSION.md "XP and how often you play"): the whole game's XP, pots and win
			-- too, scales with its length, so XP an hour is about the same however quick the games; false: only Complete
			ScaleAll = true,
			-- Alternatives, off (0) by default: a hard cap a day, or a soft one past which XP is SoftShare
			DailyCap = 0,
			SoftCap = 0,
			SoftShare = 0.5,
		},
		Coins = {
			Complete = 20, -- finishing a game you played in meaningfully, win or lose
			Win = 15, -- on top, for the winning side, when the losing side played meaningfully too
			PerPot = 2, -- each of your group's balls you sank on a shot that wasn't a foul...
			PotCap = 7, -- ...counting at most this many a game
			Tutorial = 50, -- once per player, for finishing the tutorial (skipping pays nothing)
			DailyCap = 600, -- match Coins per UTC day; the tutorial doesn't count
			MinShots = 3, -- a player who took fewer shots than this in a game earns nothing from it
			MinGameSeconds = 60, -- a game decided sooner pays nobody (quick forfeits, arranged losses)
			ForfeitMinSeconds = 150, -- a game someone left (Leave, a disconnect) sooner than this: the leaver gets nothing...
			AbandonShare = 0.5, -- ...and a player who stayed and played gets this share of a finished game, no win bonus...
			AbandonDaily = 3, -- ...this many times a day, then nothing, so arranged quick forfeits earn next to nothing
			-- Save today's count of those payouts in the record (`daily.abandoned`, already optional in SaveData v4) without
			-- PersistRepeats, so hopping servers doesn't reset AbandonDaily. Off until Daniel OKs it (docs/PROGRESSION.md)
			PersistForfeits = false,
			RepeatWindowSeconds = 1800, -- games against the same opponents within this...
			RepeatLimit = 3, -- ...pay in full this many times...
			RepeatShare = 0.25, -- ...and this share of it after that
			-- A repeat that was a real game (Rewards.quality) pays RepeatQualityShare instead: friends playing each other
			-- aren't farming. Real means at least QualitySeconds long, QualityShots shots on each side, nobody left
			-- (or decided on the 8 with nobody gone: a quick legal win is a real game too)
			RepeatQuality = true,
			RepeatQualityShare = 1, -- recommended 2026-12-25 (docs/PROGRESSION.md "Playing with friends"); 0.75 was tried
			QualitySeconds = 90,
			QualityShots = 6,
			-- Keep each player's recent opponents in their saved record (SaveData v5 `recent`), so hopping servers doesn't
			-- reset the repeat rule. Development: off until Daniel OKs the new saved field; Studio uses it anyway with
			-- Config.Debug.PersistRepeatsInStudio, on the in-memory test store only
			PersistRepeats = false,
			RecentKept = 30, -- at most this many recent games kept per record (a 30-minute window holds at most 30 games of 60 s)
			-- Balance proposals (P15, 2026-12-31), every one off, so today's rewards are unchanged until Daniel picks
			-- (docs/PROGRESSION.md "Balance proposals, P15"; compare with `lune run tools/EconomySim personas <name>`):
			-- one shot is enough to have played a real-length game nobody left (a run-out loser isn't "idle")
			FewShotsPay = false,
			-- in 2v2, each player's pots count their side's own balls (at most PotCap), so 2v2 pays like 1v1
			TeamPots = false,
			LossBonus = 0, -- extra Coins for finishing a game you lost (proposed 5)
			NewPlayerGames = 0, -- a player's first this many paid games... (proposed 10)
			NewPlayerBonus = 0, -- ...each pay this many more Coins (proposed 10); counted in games, never time
		},
		Loadout = {
			Slots = 3, -- abilities a player brings into a game (2, 3 and 4 to be tried: docs/PROGRESSION.md)
			Min = 1, -- a loadout can't be emptied below this
		},
		Unlock = {
			RollCost = 100, -- a random ability unlock, from Coins earned by playing only
			-- A direct unlock of one chosen ability, by its rarity
			DirectCost = { Common = 150, Uncommon = 300, Rare = 600, Epic = 1200 },
			-- A roll picks a rarity by these weights among the rarities it can still give, then an ability of it
			Weights = { Common = 60, Uncommon = 28, Rare = 10, Epic = 2 },
			-- An ability the player already owns: "exclude" rolls only abilities they don't own; "refund" rolls any and
			-- gives back RefundShare of the roll's cost on a duplicate
			Duplicates = "exclude",
			RefundShare = 0.5,
		},
		-- Cosmetics (Shared/Progress/Cosmetics): every price and chance a placeholder until Daniel approves them
		Cosmetics = {
			-- Buying one directly, in the shop's Cosmetics tab or today's daily shop, by rarity
			Price = { Common = 120, Uncommon = 250, Rare = 500, Epic = 1000 },
			DailyCount = 4, -- offers in the daily shop, a new set each UTC day, the same on every server
		},
		Boxes = {
			-- A box picks a rarity by these weights among the rarities it can still give, then an item of it
			Weights = { Common = 60, Uncommon = 28, Rare = 10, Epic = 2 },
			-- An item the player already owns: "exclude" picks only items they don't own; "refund" picks any and gives
			-- back RefundShare of the box's price on a duplicate
			Duplicates = "exclude",
			RefundShare = 0.5,
			GamesPerBox = 5, -- a free box every this many paid games (the box is the next in Boxes.ORDER)
			-- Proposal (P15), 0 (off) by default: the first free box after this many paid games (proposed 2, under
			-- GamesPerBox), then the usual schedule, so a new player opens a box in their first session
			FirstBoxAt = 0,
			MaxHeld = 20, -- unopened boxes of one kind a player can hold; earned ones past it aren't given
		},
		Ledger = 40, -- the last this many transactions are kept in the record, so a repeated one is caught
		RequestCooldown = 0.4, -- the server ignores a player's shop and loadout requests closer together than this
		EmoteCooldown = 3, -- seconds between one player's emotes
	},

	-- The saved player record (SaveData, Server/PlayerData)
	Data = {
		StoreName = "PlayerData",
		KeyPrefix = "player_",
		Tries = 3, -- a load or save tries this many times...
		RetrySeconds = 2, -- ...this far apart
		AutosaveSeconds = 120, -- changed records are saved this often, and when the player leaves
		SaveCooldown = 0.5, -- the server takes a player's settings at most this often
		-- Session lock: a server holds a player's record while they're in it, renewed at every save. A lock older than
		-- this belongs to a server that died, and can be taken over.
		LockSeconds = 900,
		LockWaits = 5, -- a record locked by a live server is tried again this many times...
		LockWaitSeconds = 6, -- ...this far apart, before the player plays this session without saving
		-- Server/Analytics: where new players stop, as funnels on the Creator Dashboard. Off until Daniel agrees; never
		-- from Studio
		Analytics = false,
	},

	Debug = {
		SoloTables = true,
		-- In Studio only: light clients for multi-client tests on a PC short of memory. No city, tower decoration, snow
		-- or opening, so each client is a few hundred MB lighter; tables, rules, physics, abilities, rewards and every screen
		-- a game needs stay. Also on with a LightTest = true attribute on Workspace. Never read outside Studio.
		LightClients = false,
		-- In Studio only: the tutorial room opens on this course ("abilities"), to test the ability course without playing
		-- the pool course first. Nil in normal use; never read outside Studio.
		TutorialCourse = nil :: string?,
		-- In Studio only: keep recent opponents in the record (Config.Progress.Coins.PersistRepeats) though that is off.
		-- Studio saves go to the in-memory test store (Server/TestStore), never real records
		PersistRepeatsInStudio = true,
		-- Coach takes every other seat when a tester (PhysicsTestAccess) alone in the server joins a table, instead of
		-- solo play. Like the test mode, it also works in published servers for the owner while PhysicsTestLive is on.
		Coach = true,
		LogShots = true,
		TestCoins = 500, -- the test panel's Give Coins button, for testers only (PhysicsTestAccess)
		-- Studio only: saves go to an in-memory store (Server/TestStore) that lasts one test session, never to real
		-- records, so saving, the session lock and failures can be tested without API access (docs/PROGRESSION.md)
		TestStore = true,
		PhysicsTest = true, -- R racks Table1, the shot controls work on it, sliders tune the physics live
		-- Also runs the physics test mode in published servers, for the place's owner only. Off before launch.
		PhysicsTestLive = true,
		-- How long a failed lookup of a group-owned place's owner is remembered before PhysicsTestAccess asks again
		GroupLookupRetrySeconds = 60,
		-- The physics test mode's live sliders: the Config value each one sets, its range and its step
		TestSliders = {
			{ group = "Physics", name = "RollingSlowdown", min = 1, max = 24, step = 0.01 },
			{ group = "Physics", name = "SpeedDrag", min = 0, max = 0.1, step = 0.001 },
			{ group = "Physics", name = "FullPowerSpeed", min = 8, max = 45, step = 0.5 },
			{ group = "Physics", name = "BreakPower", min = 1, max = 5, step = 0.1 },
			{ group = "Physics", name = "RailBounce", min = 0.3, max = 1, step = 0.01 },
			{ group = "Physics", name = "BallBounce", min = 0.5, max = 1, step = 0.01 },
			{ group = "Physics", name = "Follow", min = 0, max = 0.6, step = 0.01 },
			{ group = "Physics", name = "PowerCurve", min = 0.5, max = 3, step = 0.05 },
			-- Spin, provisional until calibrated (tools/SpinLab measures the same shots offline). RailEnglish stays
			-- under 0.4, where a cushion would take all the side spin off
			{ group = "Physics", name = "StrikeSpin", min = 0, max = 3, step = 0.05 },
			{ group = "Physics", name = "SlideFriction", min = 1, max = 15, step = 0.1 },
			{ group = "Physics", name = "RailEnglish", min = 0, max = 0.39, step = 0.01 },
			{ group = "Physics", name = "SideDecay", min = 0, max = 10, step = 0.1 },
			{ group = "Table", name = "RackGap", min = 0, max = 0.08, step = 0.001 },
			-- These two rebuild Table1 to match, so they only move while the test mode has the table
			{ group = "Table", name = "CornerPocketMouth", min = 0.6, max = 1.2, step = 0.01 },
			{ group = "Table", name = "SidePocketMouth", min = 0.6, max = 1.3, step = 0.01 },
			{ group = "Shot", name = "FullPullDistance", min = 2, max = 10, step = 0.1 },
		},
	},

	-- Touch controls (Mobile)
	Touch = {
		-- Pixels: a touch screen whose shorter side is under this counts as a phone, over it as a tablet
		PhoneShortSide = 500,
		-- Pixels, since a ball is only about 8 across on a small phone: a finger that never strays further than this from
		-- where it pressed is a tap
		TapSlop = 10,
		-- Pixels round a touch within which it means the nearest ball or pocket, or the cue ball and the cue: a
		-- 48-pixel-wide fingertip. Where the mouse's own distance is more, that counts instead.
		FingerReach = 24,
		-- Pixels: by touch, the first stretch of a pull, where letting go cancels, is at least this long, about a
		-- fingertip. Shot.CancelRadius counts instead where it's more. 0 leaves it to CancelRadius, as on PC (but never
		-- shorter than TapSlop).
		CancelReach = 24,
		-- Pixels either side of the aim line ahead of the cue ball where an unlocked touch whose first move runs straight
		-- back along the line (within LineAngle degrees) pulls instead of aiming, so a shot off the near rail reaches
		-- full power, Power Shot's 150% included, without locking first (docs/MOBILE.md). 0 leaves the line to aiming.
		LineReach = 32,
		LineAngle = 35,
		-- Pixels: the touch buttons (View, Lock, Cancel, Turn) are never smaller than this, at any UI scale
		MinTarget = 44,
	},
	-- Effects levels (Mobile): how much of the effects each screen gets (Shared/EffectBudget, Client/EffectLevel). No
	-- gameplay reads these; colours and timings stay in Theme.
	Effects = {
		-- Roblox's graphics levels: up to Minimal is "minimal", up to Reduced "reduced", above "full"; 0 (automatic) is
		-- "full", since Roblox already thins its own particles as it drops quality
		QualityBands = { Minimal = 3, Reduced = 6 },
		-- A phone gets this many levels less than its graphics level alone
		PhoneStepsDown = 1,
		-- Photosensitivity: nothing flashes more often than this a second at any level (WCAG's three-flash limit), and
		-- with reduced flashing or Reduced motion no more than ReducedFlashRate, with no full-screen flashes
		MaxFlashRate = 3,
		ReducedFlashRate = 1,
		Levels = {
			full = {
				Particles = 40,
				Effects = 12,
				TrailSegments = 20,
				Lights = true,
				ScreenFlashes = true,
				FlashRate = 3,
				Camera = true,
			},
			reduced = {
				Particles = 20,
				Effects = 8,
				TrailSegments = 10,
				Lights = true,
				ScreenFlashes = true,
				FlashRate = 2,
				Camera = true,
			},
			minimal = {
				Particles = 8,
				Effects = 4,
				TrailSegments = 4,
				Lights = false,
				ScreenFlashes = false,
				FlashRate = 1,
				Camera = false,
			},
		},
		-- Released instances a pool keeps for reuse; more are destroyed
		PoolKeep = 16,
	},
}

return Config
