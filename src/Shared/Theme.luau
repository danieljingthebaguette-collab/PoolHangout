--!strict
-- Colors, fonts and UI sizes for everything built in code. docs/STYLE.md describes the look they make.

local YELLOW = Color3.fromRGB(245, 196, 30)
local BLUE = Color3.fromRGB(30, 70, 190)
local RED = Color3.fromRGB(200, 35, 35)
local PURPLE = Color3.fromRGB(140, 80, 200) -- a light violet, so 4 and 12 never pass for the 8
local ORANGE = Color3.fromRGB(240, 120, 30)
local GREEN = Color3.fromRGB(88, 184, 58) -- light and yellow enough that 6 and 14 stand out on the felt
local MAROON = Color3.fromRGB(122, 46, 28) -- brick brown, so 7 and 15 differ from red by hue, not just darkness
local BALL_CREAM = Color3.fromRGB(254, 250, 234) -- the palette's cream
local BALL_INK = Color3.fromRGB(21, 19, 15) -- the palette's ink

local CREAM = Color3.fromRGB(246, 239, 224)
local INK = Color3.fromRGB(36, 28, 22)
local NEAR_BLACK = Color3.fromRGB(32, 26, 22)
local ACCENT = Color3.fromRGB(255, 196, 46) -- sunny gold
local ICE = Color3.fromRGB(150, 215, 255) -- Freeze's icy blue, the one color outside the palette
local OIL = Color3.fromRGB(66, 50, 42)
-- The UI kit's colours that the menus reuse (Kit.Colors and Menu share them)
local KIT_DARK = Color3.fromRGB(23, 21, 19)
local KIT_BAND = Color3.fromRGB(235, 231, 219)
local KIT_MINT_BRIGHT = Color3.fromRGB(68, 255, 171)

local Theme = {
	-- Bold condensed, for every bit of HUD text. It's a Font, so set it as FontFace.
	Font = Font.new(Font.fromEnum(Enum.Font.RobotoCondensed).Family, Enum.FontWeight.Bold),
	TextSize = 18,
	-- For big moments only: an item's name shown big (docs/STYLE.md)
	DisplayFont = Font.fromEnum(Enum.Font.LuckiestGuy),

	Colors = {
		Panel = CREAM, -- cards and panels
		Text = INK, -- text on cards and accent buttons, and the cards' corner brackets and dot texture
		Dark = NEAR_BLACK, -- dark boxes: key boxes, the % readout, the tray
		DarkText = CREAM, -- text and corner brackets on dark boxes
		Button = ACCENT, -- bright accent buttons
		LeaveButton = Color3.fromRGB(237, 16, 93), -- the kit's side red, for leaving a table (Leave and its Yes)...
		LeaveText = Color3.fromRGB(255, 254, 237), -- ...with cream-white text
		ClockWarning = Color3.fromRGB(237, 16, 93), -- side red: the shot clock's last seconds and their pulse
		-- The top bar, the timer and the sunk-ball tray on the kit (step 4a)
		KitBracket = Color3.fromRGB(194, 146, 123), -- tan corner brackets on kit cards and dark boxes, and their dots
		SideA = Color3.fromRGB(237, 16, 93), -- side red: the square by side A's names
		SideB = Color3.fromRGB(51, 132, 250), -- side blue: the square by side B's names
		ClockPlate = Color3.fromRGB(23, 21, 19), -- the timer's dark box, the full gap between the cards wide
		ClockDigits = Color3.fromRGB(194, 146, 123), -- tan, the timer's seconds
		ClockTurnText = Color3.fromRGB(254, 250, 234), -- cream, whose turn it is, along the timer's foot
		ClockRule = Color3.fromRGB(194, 146, 123), -- the thin tan line between the seconds and whose turn it is
		ClockRolling = Color3.fromRGB(128, 123, 111), -- warm grey: the "--" in the seconds' place while the balls roll
		Tray = Color3.fromRGB(23, 21, 19), -- the sunk-ball tray: a solid dark box, never see-through
		-- Ability bars (yours at the bottom and the small ones on the top bar's cards, step 4c): a dark box with its
		-- segments' empty tracks a step lighter, filling mint; a full bar with both slots taken shimmers with the
		-- kit's rainbow instead (Kit.Colors.Rainbow)
		AbilityBarBox = Color3.fromRGB(23, 21, 19),
		AbilityBarTrack = Color3.fromRGB(58, 53, 47),
		AbilityFill = Color3.fromRGB(56, 255, 165), -- the kit's mint, and the "+4" pops
		AbilityTile = Color3.fromRGB(23, 21, 19), -- an ability square, empty or held: the kit's dark box...
		AbilityTileEdge = Color3.fromRGB(254, 250, 234), -- ...with a cream border
		AbilityPicking = Color3.fromRGB(248, 215, 52), -- the kit's gold round the square picking a target (your turn's action)...
		AbilityPickingEdge = Color3.fromRGB(21, 19, 15), -- ...with an ink ring outside it
		RefusalBox = Color3.fromRGB(23, 21, 19), -- the refusal badge above the squares: a dark box...
		RefusalSquare = Color3.fromRGB(237, 16, 93), -- ...with a red-pink square...
		RefusalText = Color3.fromRGB(255, 254, 237), -- ...and cream-white text
		PowerBadge = Color3.fromRGB(23, 21, 19), -- the small dark box with a flame on the avatar of a seat whose Power Shot is on
		AvatarBack = Color3.fromRGB(194, 146, 123), -- tan behind a top bar card's headshots...
		AvatarFigure = Color3.fromRGB(21, 19, 15), -- ...and the ink head and shoulders for Coach, or one still loading
		-- Coach's own badge on a top bar card (U27), a bot having no picture: a dark kit tile with a cream border and
		-- Coach's cap and whistle drawn in cream, so it reads as meant, not as a missing image
		CoachBadge = Color3.fromRGB(23, 21, 19),
		CoachBadgeFigure = Color3.fromRGB(254, 250, 234),
		CoachBadgeEdge = 2,
		TurnArrow = ACCENT, -- the "Turn" card over the shooter's head
		Coach = Color3.fromRGB(150, 150, 150), -- Coach's plain grey body
		Fill = ACCENT, -- the sliders' fill (ability bars fill AbilityFill)
		MeterTrack = Color3.fromRGB(23, 21, 19), -- the power meter, on the kit: the dark box's track...
		MeterFill = Color3.fromRGB(56, 255, 165), -- ...filling mint, like the kit's full bars...
		MeterEdge = Color3.fromRGB(212, 238, 213), -- ...with the kit's thin pale border round mint pieces
		MeterFlash = Color3.fromRGB(255, 254, 237), -- the cream-white flash over the meter as it reaches 100%
		PowerOver = ORANGE, -- the power meter's second fill past 100%, with Power Shot on: the one orange on it
		BlastRing = ORANGE, -- the aim indicator's ring showing Blast Ball's reach
		Track = Color3.fromRGB(214, 200, 176), -- a slider's bar, on a cream card
		Cue = Color3.fromRGB(214, 170, 112), -- light maple
		AimLine = Color3.fromRGB(254, 250, 234), -- the kit's cream: the aim line, its circle and dot, the cue ball's line
		TargetLine = Color3.fromRGB(255, 214, 60), -- the aim indicator's yellow line from the hit ball
		AimOutline = Color3.fromRGB(21, 19, 15), -- the kit's ink: the thin edge round every part of the aim indicator
		CalledPocket = ACCENT, -- the ring round the pocket called for the 8
		-- The aim line, its circle and dot when the cue ball would first hit a ball that isn't legal for you (the shooter's
		-- screen only): the kit's side red, STYLE.md's warning color (the art director: the first muted red read brownish);
		-- the "Wrong ball" tag beside the circle says it in words
		AimWrong = Color3.fromRGB(237, 16, 93),
		-- The flat, solid ring on the felt under each of your balls: a light green, clear of the felt's and the plants'
		OwnRing = Color3.fromRGB(150, 240, 170),
		TurnGlow = ACCENT, -- the glow round the top bar card whose turn it is, and the ring round its shooter's avatar
		SunkBall = Color3.fromRGB(176, 166, 152), -- a sunk ball on a top bar card, greyed out on the cream
		BallMark = BALL_CREAM, -- the cream of the cue ball, a stripe round its band, and the number circles
		CueBallMark = Color3.fromRGB(168, 115, 92), -- dark tan, the cue ball's two roll dots
		BallInk = BALL_INK, -- each ball's edge, and its number disc's ring and numeral
		BallShadow = Color3.fromRGB(10, 20, 40),
		ItemLine = Color3.fromRGB(98, 82, 70), -- an ability's line, on its row and in the Abilities panel: softer ink
		SpinBall = Color3.fromRGB(255, 254, 237), -- the spin selector's cue balls, small and large, with a BallInk edge like the table's balls
		SpinDot = BALL_INK, -- where the cue will strike: ink like the cue tip, with a SpinDotRing ring
		SpinDotRing = BALL_CREAM,
		SpinGuide = Color3.fromRGB(128, 123, 111), -- warm grey: the ring the dot stays inside, and the faint cross
		SpinArea = Color3.fromRGB(225, 208, 193), -- inside that ring, so where the dot may go reads as an area
		SpinCard = Color3.fromRGB(254, 250, 234), -- the open selector's card (the kit's cream), with a dark header
		SpinHeader = Color3.fromRGB(23, 21, 19),
		SpinHeaderText = Color3.fromRGB(254, 250, 234),
		SpinClose = Color3.fromRGB(255, 254, 237), -- its square close button, ink text
		SpinCloseText = Color3.fromRGB(21, 19, 15),
	},

	Ui = {
		Padding = 8,
		Corner = 4, -- cards and buttons are nearly square
		ButtonHeight = 44, -- big enough for a thumb
		PanelWidth = 240,
		SliderBar = 6,
		LargeTextSize = 24, -- the player's name, the % readout and the gear
		BracketLength = 10, -- the thin corner brackets on cards
		BracketThickness = 2,
		BracketInset = 4,
		DotSize = 10, -- text size of the faint dot texture on cream cards, which sets the dots about 12 px apart
		DotTransparency = 0.75,
		HintHeight = 28, -- the TEST MODE label's height, bottom left
		HintRows = 2, -- the most rows the controls column shows at once, so the bottom right keeps room for them
		MeterReserve = 72, -- screen width the top-down view keeps clear on the left for the power meter
		MeterTrack = 24, -- width of the power meter
		MeterHeight = 0.5, -- share of the screen's height
		MeterEdge = 1, -- pixels of Colors.MeterEdge border round the power meter's track
		MeterFlashSeconds = 0.25, -- the flash over the meter as the pull reaches 100%, fading out...
		MeterFlashTransparency = 0.15, -- ...from this solid
		-- The spin selector (GAME_SPEC: Spin): a small cue ball above the power meter that opens a large one with a dot to drag
		SpinIcon = 44, -- the small ball's size, centred over the meter
		SpinTag = 18, -- the dark "Spin" tag over it, so players know it opens
		SpinLarge = 140, -- the open selector's ball, on a card beside the small one
		SpinDot = 0.12, -- the large ball's dot, as a share of the ball
		SpinIconDot = 0.18, -- the small ball's dot
		SpinEdge = 0.05, -- both balls' ink edge, as a share of their radius (at least 2 px): 0.15 like the table's balls read as a heavy ring on a flat icon
		SpinDotRing = 2, -- the dot's cream ring
		SpinRing = 3, -- the warm grey ring round where the dot may go
		SpinHeader = 30, -- the card's dark header ("Spin" and the close button)
		SpinButton = 26, -- the Reset button's height
		SpinSnap = 0.08, -- a dot dropped this close to the centre (share of the allowed ring) snaps to it: no spin at all
		TrayReserve = 56, -- screen width the top-down view keeps clear on the right for the sunk-ball tray (72 until U31)
		TrayWidth = 36,
		TrayGap = 2, -- pixels between the balls stacked in the tray
		TrayWaitSeconds = 30, -- for a table's balls to load; after that, no tray
		CardWidth = 300, -- each side's card in the top bar at most: room for two avatars and a group's eight balls in 2v2...
		CardHeight = 82, -- ...as tall as the kit's score card, with each avatar's item slots and bar inside, under it
		-- Both cards shrink by the same amount so the right one ends at least this far left of Leave (pixels at 1080p,
		-- scaled with the UI scale), and Leave never covers a card
		LeaveClear = 12,
		CardNameTwoHeight = 18, -- 2v2's two names, one over the other: each line this tall...
		CardNameMinTextSize = 17, -- ...and names shrink to fit the card, down to this, before they're cut with "…"
		CardBallMinSize = 8, -- the group's ball icons shrink to fit too, down to this
		CardAvatar = 40, -- each avatar's square on a card...
		CardAvatarTop = 7, -- ...its top, with its item strip under it; with none showing it's centred
		CardSlotGap = 3, -- between an avatar and its item slots, inside the card
		CardBarHeight = 6, -- the small ability bar under the slots: a dark box...
		CardBarPadding = 1, -- ...its segments this far inside...
		CardBarSegmentGap = 1, -- ...and apart
		PowerBadge = 18, -- the flame badge on the avatar of a seat whose Power Shot is on, in its bottom corner
		PowerBadgeInset = 2, -- the flame's margin inside it
		ClockTextSize = 34, -- the shot clock's seconds, about 60% of the box's top part...
		ClockDigitsHeight = 58, -- ...which is this tall, over the tan line and whose turn it is
		ClockRollingText = "--", -- in the seconds' place while the balls roll
		TopBarGap = 120, -- the space between the top bar's two cards, kept for the shot clock
		ClockWarningTextSize = 40, -- the shot clock's seconds in its last stretch, a step bigger than ClockTextSize
		ClockPulseSeconds = 5, -- in its last seconds a side-red border pulses round it, once a second...
		ClockPulseThickness = 4, -- ...this many pixels at the start of each second, thinning and fading
		ClockTurnTextSize = 17,
		ClockPlateGap = 4, -- the timer's box fills the gap between the cards but this far from each
		ClockRule = 1, -- the tan line between the seconds and whose turn it is
		SideSquare = 12, -- the red or blue square by each side's names on the top bar
		BallIconBand = 0.56, -- a stripe icon's band, as a share of its height: narrower than the ball's 70%, so its cream caps show when small
		BallIconNumber = 0.5, -- a tray icon's cream number circle, half its width like the balls' (docs/STYLE.md)
		BallIconNumberRing = 1, -- ...with a thin ink ring, in pixels
		BallIconEdge = 1, -- pixels of ink edge round every ball icon, like the table's balls
		CalloutSeconds = 2.5, -- callouts on the banner: "You're Solids", "Call your pocket"
		NiceShotTextSize = 30, -- "Nice shot!" over a pocket: gold with an ink edge...
		NiceShotEdge = 2,
		NiceShotWidth = 220,
		NiceShotRise = 40, -- ...rising this many pixels...
		NiceShotSeconds = 1.2, -- ...over this long, fading out over the second half
		StatsTextSize = 14, -- Show stats: the frame rate and ping, bottom left...
		StatsSeconds = 0.5, -- ...counted over this long
		SettingsSendSeconds = 1, -- a settings change goes to the server this long after, so a slider's drag is one message
		TurnArrowWidth = 64, -- the "Turn" card over the shooter's head, in pixels whatever the distance; the narrowest
		-- it gets, since it widens to fit the shooter's name
		TurnArrowHeight = 42, -- two lines: "Turn", then the shooter's name
		TurnArrowNameSize = 15, -- text size of the name under "Turn"
		TurnArrowMaxWidth = 200, -- room for the longest name; only the card and its point show
		TurnArrowPoint = 10, -- the point under the card, aiming at the head
		TurnArrowStuds = 2.7, -- studs above the head's center
		CardBallSize = 14, -- the group's ball icons on a top bar card
		TurnGlow = 3, -- pixels, the gold outline on the card whose turn it is and the ring round its shooter's avatar
		TurnHalo = 6, -- pixels the soft gold glow reaches out round that card
		TurnHaloTransparency = 0.55,
		AimLineThickness = 3, -- pixels, for the aim indicator's lines and circle: the heaviest line on the felt
		AimDotSize = 6, -- pixels, the dot at the aim circle's center
		AimOutline = 1, -- pixels of dark edge round the aim indicator's lines, circle and dot, so they read on any ball
		AimFaintTransparency = 0.3, -- the aim indicator's cream fill while aiming or about to cancel (its ink edge stays solid); solid while locked
		PlaceRingTransparency = 0.6, -- the faint ring round a cue ball being placed (ball in hand)
		AimWrongSeconds = 0.12, -- the aim line eases between cream and AimWrong this fast as the aim moves
		AimWrongThickness = 4, -- pixels, the aim line while it warns, a touch heavier than AimLineThickness
		WrongTagTextSize = 14, -- the small dark "Wrong ball" tag beside the aim circle, square to the aim line on the
		WrongTagHeight = 20, -- side toward the top of the screen, so it never covers the cue ball, the cue or the line
		WrongTagPadding = 6, -- ...its margin each side of the words...
		WrongTagGap = 8, -- ...and the gap between the circle's edge and the tag
		PocketRingThickness = 3, -- pixels, the ring round the pocket called for the 8
		BlastRingThickness = 3, -- pixels, the ring showing Blast Ball's reach round the ball the cue ball will hit
		PickRingThickness = 3, -- pixels, the ring showing what a click would pick while an item waits for its target
		RingTick = 9, -- pixels, the four ticks on that ring, pointing in, and on the ball-in-hand ring, pointing out...
		RingTickWidth = 3, -- ...and how wide they are
		BannerWidth = 560, -- the banner under the top bar naming a foul or the winner
		LeaveButtonWidth = 80, -- the Leave button top right, and the Yes and No under its question
		AskWidth = 360, -- the card asking "Leave and lose this game?"
		BannerHeight = 44,
		LockButtonWidth = 80, -- the phones' Lock button, beside the power meter
		TestButtonWidth = 80, -- the physics test panel's Test button, beside the settings gear
		-- Under each other player's avatar, inside their top bar card: its seat's 2 item slots side by side, as wide as
		-- the avatar together, and the ability bar under them (CardBar*)
		ItemSlotGap = 2, -- between the two slots, and between the slots and the bar
		ItemPopTextSize = 16, -- the "+4" that rises from a bar when it fills...
		ItemPopRise = 16, -- ...this many pixels...
		ItemPopSeconds = 0.8, -- ...as it fades out
		-- An item's name as it's used (ItemName; its card's sizes are AbilityCard)
		ItemNameSeconds = 3, -- on screen in all, long enough to read the line...
		ItemNamePopSeconds = 0.15, -- ...popping in...
		ItemNamePopScale = 0.6, -- ...from this size, with a little overshoot...
		ItemNameFadeSeconds = 0.3, -- ...and fading out at the end
	},

	-- The item icons (ItemIcons), drawn in code on the dark slots. Icy blue is the one color outside the palette, since
	-- Freeze glows icy blue (GAME_SPEC)
	ItemIcons = {
		Flame = ORANGE, -- Power Shot: an orange flame...
		FlameHeart = ACCENT, -- ...with a gold heart...
		FlameCore = CREAM, -- ...and a cream core
		Burst = ACCENT, -- Blast Ball: a gold burst...
		BurstInner = ORANGE, -- ...an orange one inside it...
		BurstCore = CREAM, -- ...and a cream core
		Ice = ICE, -- Freeze: an icy blue snowflake...
		IceCore = CREAM, -- ...with a cream heart
		Oil = OIL, -- Oil Slick: a dark drop over a puddle...
		OilEdge = CREAM, -- ...edged in cream, so they read on the dark slots...
		OilShine = CREAM, -- ...with a cream gloss on each
		PocketRim = Color3.fromRGB(122, 70, 40), -- Pocket Block: a black pocket in painted wood...
		PocketHole = Color3.fromRGB(14, 11, 9),
		Lid = ACCENT, -- ...with a gold lid across it...
		LidEdge = INK, -- ...edged in ink
		Edge = 0.05, -- the edges, as a share of the icon's width
		-- The storyboard's 9 (docs/ABILITIES.md), first drawings for the collection and shop until the art pass
		Wall = Color3.fromRGB(196, 140, 84), -- Barriers: a plank wall with a crack
		WallCrack = INK,
		Spring = ACCENT, -- Spring Pad: a gold coil on a cream pad
		Pad = CREAM,
		Double = ORANGE, -- 200% Shot: two flames side by side
		Swirl = Color3.fromRGB(150, 110, 235), -- Vortex: rings closing on a dark core
		SwirlCore = INK,
		IcePatch = ICE, -- Freeze Space: a flat icy patch with a cream glint
		Shield = Color3.fromRGB(120, 180, 240), -- Parry: a shield with a cream band
		ShieldBand = CREAM,
		Split = CREAM, -- Ratio: a ball with a gold marker line across it
		SplitMark = ACCENT,
		Bomb = INK, -- Bomb Ball: a dark ball with a cream glint and a gold spark on its fuse
		BombFuse = ACCENT,
		BombShine = CREAM,
		Orbit = Color3.fromRGB(186, 104, 240), -- Infinite Spin: a cream cue ball inside a violet ring
		OrbitBall = CREAM,
	},

	-- Bottom center of the screen, sized for a 1080-pixel-high screen and scaled to the real one (UIScale). At a table
	-- (AbilitySlots), on the kit (step 4c): your 2 ability squares side by side, each a dark tile with a cream border and
	-- its key on a kit key tab, holding the ability's icon; your ability bar under them, a dark box with mint segments;
	-- and above them a kit badge saying why a target was refused. In the lobby the same spot holds the lobby's buttons
	-- (Lobby, below).
	Abilities = {
		DesignHeight = 1080, -- the screen height these sizes are for
		BottomMargin = 12, -- from the screen's bottom edge
		SlotSize = 100,
		SlotGap = 12,
		IconInset = 14, -- the icon's margin inside its square
		DimTransparency = 0.45, -- a dark veil over the squares while you can't use one
		BarGap = 18, -- between the squares and the bar under them, room for the tabs
		BarWidth = 240, -- a little wider than both squares together
		BarSegments = 4, -- Config.Items.BarPoints split evenly: 3 points each
		RefusalGap = 8, -- the refusal badge's gap above the squares
		-- Every square an opaque dark tile with a cream border, empty or held, so it reads on the felt and over your
		-- avatar in the normal view; square corners
		TileEdge = 2,
		KeyTab = 28, -- the kit's key tab: a cream-white square with the key in ink...
		KeyTabInside = 2 / 3, -- ...this share of it inside the square's bottom edge
		KeyTabTextSize = 18,
		PickEdge = 5, -- the gold outline round the square picking a target...
		PickInk = 2, -- ...with an ink ring this thick outside it
		BarBoxHeight = 16, -- your ability bar: a dark box this tall...
		BarPadding = 2, -- ...its 4 segments this far inside it...
		BarTrackGap = 3, -- ...and this far apart
		BadgeHeight = 34, -- the refusal, a kit badge: a dark box...
		BadgeSquare = 15, -- ...a red-pink square at its left...
		BadgePadding = 10, -- ...this margin round its contents...
		BadgeTextSize = 18,
	},

	-- The lobby's row of kit buttons, bottom center while you're not at a table (LobbyButtons), sized from Kit.Button
	-- and scaled to the screen and the UI scale setting
	Lobby = {
		BottomMargin = 17, -- from the screen's bottom edge to the buttons, the kit's margin
		-- A screen at least this far forward (an open panel, the end screen) covers the row: it fades out under one
		CoverDisplayOrder = 5,
		-- An open panel (Shop, Settings, Abilities) sits one step in front of the end screen, so the gear's Settings opens
		-- over it
		PanelDisplayOrder = 6,
	},

	-- The menus on the kit (steps 3b, 6b, 6c and 6d's look, 2026-12-10): the Shop, Settings and Abilities panels and
	-- the end screen share one shell (Panel): a cream kit card with tan brackets and dots, a dark header bar with the
	-- title in cream and a square cream-white close button, and a scrolling body. Pixels on a 1080-pixel-high screen,
	-- scaled to the real one and the UI scale setting (never below MinScale while it fits), and kept inside
	-- ScreenShare of the screen; a body too tall for that scrolls.
	Menu = {
		DesignHeight = 1080,
		MinScale = 0.75, -- a small window still gets this much of the 1080 size (times the UI scale), if it fits across
		ScreenShare = 0.92, -- the card stays inside this share of the screen's width and height
		-- The lobby panels (Shop, Inventory, Abilities, Profile, Settings, Play) keep their top edge here, a share of the
		-- screen's height, whatever their contents, so tabs never move under the pointer; a body taller than the room
		-- left above BottomShare scrolls (U27). The end screen stays centred.
		TopShare = 0.1,
		BottomShare = 0.04,
		Header = 60, -- the dark header bar (Kit.Panel)...
		TitleSize = 31, -- ...its title in cream...
		TitleInset = 22, -- ...this far in from the left
		Close = 36, -- the square cream-white close button, ink cross...
		CloseMargin = 12, -- ...this far in from the header's right end...
		CloseCross = 16, -- ...the cross's arms, this long...
		CloseLine = 3, -- ...and this thick
		CloseHover = KIT_BAND, -- the close button's fill while hovered (the kit's band)...
		ClosePress = Color3.fromRGB(214, 206, 188), -- ...and pressed
		Padding = 26, -- the body's margin inside the card (Kit.Panel)
		Gap = 10, -- between the body's pieces
		ScrollBar = 6, -- a tall body's scroll bar: solid tan, square ends (the middle piece of Roblox's own bar art, tinted)
		ScrollImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
		Band = 33, -- a section band: the kit's band colour, its name in warm grey capitals
		BandTextSize = 16,
		BandInset = 12, -- the band's name this far in
		Row = 61, -- a setting's row: a bold title over a grey line, its control at the right
		RowTitleSize = 23,
		RowLineSize = 17,
		RowInset = 12, -- the row's words this far in, lined up with the band's name
		RowTitleDrop = 1, -- the title's foot this far below the row's middle...
		RowLineGap = 3, -- ...and the grey line's top this far below it...
		RowLineSlack = 2, -- ...its box this much taller than its words
		RowRule = 1, -- the thin line under each row, a step darker than the cream
		RuleColor = Color3.fromRGB(230, 222, 204),
		-- The kit toggle: a light track with a square knob, mint on the right when on, ink on the left when off
		ToggleWidth = 69,
		ToggleHeight = 34,
		ToggleKnob = 26,
		ToggleTextSize = 15, -- "ON" or "OFF", small, in the track's free end...
		ToggleWordInset = 4, -- ...this far in from the track's end and from the knob
		ToggleKnobEdge = 1, -- the pale mint edge round the knob while on
		-- The kit slider: 10 square segments, mint up to the value and ink after, its value in a dark box beside it
		SliderWidth = 200,
		SliderHeight = 26,
		SliderSegments = 10,
		SliderGap = 3,
		SliderValueWidth = 58, -- the value's dark box, left of the segments
		SliderValueSize = 18,
		SliderInk = Color3.fromRGB(58, 53, 47), -- a segment past the value: the kit's dark, a step lighter
		ChoiceWidth = 170, -- a button that steps through choices, like "Reduced motion"
		ChoiceHeight = 38,
		ChoiceTextSize = 19,
		-- The tab row: dark tabs in a strip under the header; the hovered tab lightens, the selected one is cream
		TabHeight = 40,
		TabWidth = 150,
		TabTextSize = 19,
		TabStripPadding = 4, -- round and between the tabs in their strip
		TabStrip = Color3.fromRGB(38, 35, 31), -- the strip, a step lighter than the header
		TabIdle = KIT_DARK,
		TabHover = Color3.fromRGB(60, 55, 48),
		TabText = Color3.fromRGB(254, 250, 234),
		-- Opening fades the card in and closing fades it out, where it sits (Kit.Times.PanelIn, PanelOut); with the
		-- Reduced motion shot camera it just shows and hides
		ToggleSeconds = 0.08, -- a toggle's knob sliding across
		-- Main action: mint, top to bottom, with the kit's pale mint edge
		Mint = ColorSequence.new(KIT_MINT_BRIGHT, Color3.fromRGB(46, 226, 146)),
		MintEdge = Color3.fromRGB(212, 238, 213),
		ButtonHeight = 48,
		ButtonTextSize = 23,
		SpentTint = Color3.fromRGB(170, 170, 160), -- a main button already pressed, like Rematch: its fill dimmed by this
		-- The Settings page
		SettingsWidth = 560,
		-- The Play panel (PlayPanel, P): Quick Play's two buttons (1v1 the mint main action, 2v2 pastel blue), then
		-- a "Tables" band and a row per table: its name and mode over its state tag, a square per seat with the count,
		-- and a dark Join button. Tables that can be joined are listed first, then by number.
		PlayWidth = 600,
		PlayQuickHeight = 64, -- the Quick Play row: 1v1 this tall, the full row's height...
		PlayQuickShare = 0.6, -- ...and this share of its width
		PlayQuickSecondHeight = 54, -- 2v2, the rest of the width, shorter, centred beside it
		PlayQuickTextSize = 26,
		PlayQuickSecondTextSize = 22,
		-- Quick Play 1v1's mint: flat kit mint with only a slightly darker foot (its border is MintEdge)
		PlayMint = ColorSequence.new(Color3.fromRGB(56, 255, 165), Color3.fromRGB(48, 236, 152)),
		PlayJoin = Vector2.new(96, 34), -- each table's Join button: a dark kit button
		PlayJoinTextSize = 18,
		PlayCantUse = 0.7, -- a Join that can't be used right now (playing, starting or full): 30% opaque
		PlaySeat = 28, -- a square per seat: tan with an ink silhouette when empty, the player's headshot when taken
		PlaySeatGap = 4,
		PlayCountSize = 20, -- "1/2" in bold ink beside the seats...
		PlayCountWidth = 40, -- ...in this much room
		PlayTagHeight = 22, -- the state ("OPEN", "PLAYING"): a dark tag under the table's name...
		PlayTagTextSize = 15, -- ...in cream capitals...
		PlayTagPadding = 8, -- ...this far in from its ends
		PlayRule = Color3.fromRGB(194, 146, 123), -- the 1 px rule under each row, kit tan
		PlayNoteSize = 18, -- why a request was turned down, on a band-coloured box at the top...
		PlayTrainingOrder = 3, -- the Training band, its buttons and note (3 to 5), between Quick Play and the Tables band (6; rows from 11)
		PlayTrainingText = "Practice with Coach any time: no Coins or XP, and nothing is kept.",
		-- Training's buttons: the label and the course each opens (TutorialService)
		PlayTrainingCourses = {
			{ "Pool and spin", "replayPool" },
			{ "Abilities", "replayAbilities" },
			{ "Advanced", "replayAdvanced" },
		},
		PlayNoteSeconds = 4, -- ...shown this long
		-- The Abilities panel: narrow, so no line runs past about 40 characters
		AbilitiesWidth = 360,
		AbilitiesIntroSize = 20, -- how you earn and use them, on a band-coloured box...
		AbilitiesIntroPadding = 14, -- ...with this margin
		AbilitiesIcon = 52, -- each ability's icon on a dark square...
		AbilitiesIconInset = 6, -- ...this far inside it...
		AbilitiesIconGap = 14, -- ...and this far from its name
		AbilitiesNameSize = 23,
		AbilitiesLineSize = 19,
		-- The Abilities panel as the collection (docs/PROGRESSION.md): wider, with the loadout's squares at the top, the
		-- filters, then a row per ability with its rarity tag and its button (Equip, Equipped, Locked, Coming soon)
		CollectionWidth = 640,
		CoinsSize = 22, -- "1,240 Coins" at the top
		LoadoutSlot = 76, -- each loadout square...
		LoadoutSlotGap = 12,
		LoadoutKeySize = 15, -- ...with its number on a tab
		FilterHeight = 34, -- the rarity and category filters, small dark tabs
		FilterWidth = 104,
		FilterTextSize = 16,
		-- The Inventory's filter rows each start with a warm-grey label (U33)
		FilterLabelWidth = 90,
		FilterRarityLabel = "RARITY",
		FilterShowLabel = "SHOW",
		RarityTagSize = 16, -- "COMMON", in the rarity's colour on a dark tag
		RarityTag = Vector2.new(92, 22),
		RowButton = Vector2.new(130, 38),
		RowButtonTextSize = 17,
		LockedTint = Color3.fromRGB(120, 112, 100), -- a locked ability's icon and name, greyed
		NoticeSize = 17, -- "Change your loadout after the game", "Not enough Coins"
		-- The shop's Abilities tab: the random unlock's card with its odds, then each ability to unlock directly
		ShopOddsSize = 16,
		ShopRollButton = Vector2.new(260, 48),
		-- Each rarity's colour: its tag, the reveal's glow and the collection's row edge
		Rarity = {
			Common = Color3.fromRGB(190, 182, 166),
			Uncommon = Color3.fromRGB(86, 196, 120),
			Rare = Color3.fromRGB(70, 150, 245),
			Epic = Color3.fromRGB(186, 104, 240),
		},
		-- The same rarities as words on a cream card or band: darker, at body-text contrast (at least 4.5:1 on the
		-- kit's Band, tests/revealcontrast.spec.luau), for the reveal's "COMMON · Cues" line (U27)
		RarityText = {
			Common = Color3.fromRGB(105, 96, 82),
			Uncommon = Color3.fromRGB(30, 115, 60),
			Rare = Color3.fromRGB(28, 92, 190),
			Epic = Color3.fromRGB(130, 60, 190),
		},
		-- A Rare or Epic reward's payoff on the result card (RewardReveal, U29), only once the item is shown: a soft
		-- glow of concentric rings in the rarity's colour behind the preview, a few sparkles round it and a short pop
		-- on the name. No flash. Reduced motion keeps the glow only; the effects level caps the sparkles.
		RevealPayoff = {
			Tiers = { Rare = true, Epic = true },
			GlowTransparency = 0.78, -- one soft disc in the rarity's colour behind the preview (no stacked rings, U31)
			GlowShare = 0.9, -- of the preview's square
			NamePop = 1.12, -- the name starts this big and settles to its size
			NamePopSeconds = 0.35,
		},
		-- The unlock reveal (AbilityReveal): a capsule shakes, glows in the result's rarity, opens, and the ability
		-- rises out with its name, rarity, line and "New!"; the server picked it before any of this plays
		RevealScrim = 0.1, -- the dark cover's transparency: #171513 at 90% (75% still let the Shop's words read, U32)
		RevealSkipFromBottom = 72, -- a reveal's Skip, bottom centre this far up: the top right is under Roblox's player list, which takes its clicks
		RevealHoldSeconds = 8, -- the shop and collection wait at most this long for the reveal before updating
		RevealShakeSeconds = 0.9,
		RevealGlowSeconds = 0.5,
		RevealOpenSeconds = 0.35,
		RevealIcon = 180, -- the ability's icon, on a dark square
		RevealCapsule = 170,
		RevealNameSize = 44,
		RevealRaritySize = 20,
		RevealLineSize = 21,
		RevealCardWidth = 520,
		RevealNewSize = 22, -- "NEW!" or "Duplicate: +50 Coins back"
		RevealTagPadding = 10, -- "NEW!" as a tag in the rarity's colour with ink words, this far in each side
		RevealTagHeight = 30,
		RevealProgressSize = 19, -- the collection after it: "Cues 4/9", counting up as the card shows
		RevealProgressBar = Vector2.new(200, 8), -- its bar, dark filling in the rarity's colour
		-- The mock shop. Nothing in it may look buyable: every price box says "Coming soon" at rest, flat, with no hover
		ShopWidth = 860,
		ShopCardGap = 10,
		ShopCardPadding = 8,
		ShopCardHeight = 204, -- each of today's items, its body the band colour: a preview tile, its name, its price...
		ShopPreview = 96, -- ...the tile this tall...
		ShopEffectWidth = 0.9, -- ...and a shot effect's streak this share of its width (U27)
		ShopNameSize = 20,
		ShopTextInset = 2, -- the words this far in from the tile's edge...
		ShopNameGap = 6, -- ...the name this far under the tile...
		ShopPriceGap = 4, -- ...and the price this far over its box
		ShopPriceSize = 17, -- the price, plain warm grey words in the regular weight, over the price box
		ShopBuyHeight = 34, -- the price box: flat band colour, a 1 px tan edge, "Coming soon" in warm grey
		ShopSoonSize = 16,
		ShopWideHeight = 168, -- a bundle or pass card: the preview at its left, the words beside it...
		ShopKindSize = 16, -- ...its kind in warm grey...
		ShopBuyWidth = 200, -- ...and its price box this wide
		-- The featured item, across the whole card: its preview tile, its name, kind and line, its price box
		ShopFeaturedTile = Vector2.new(300, 190),
		ShopFeaturedPadding = 10,
		ShopFeaturedNameSize = 28,
		ShopFeaturedKindSize = 17,
		ShopFeaturedLineSize = 19,
		ShopFeaturedBuy = Vector2.new(220, 44),
		ShopPreviewBack = KIT_DARK, -- the preview tile: the kit's dark box with the item drawn on it
		ShopBallEdge = 1.5, -- the ink edge round a preview's balls
		ShopCueThickness = 7, -- a preview's cue, this thick...
		ShopCueTilt = -18, -- ...and tilted this many degrees
		ShopFeltRail = 10, -- the felt preview's wooden rail, both sides together
		ShopGlowTransparency = 0.55, -- the pocket effect's cream glow
		-- The kit's tooltip and ribbon (Panel.tooltip, Panel.ribbon); the tooltip's height and words are Kit.Tooltip's
		TipPadding = 10,
		TipGap = 3, -- between the pointer and what it points at
		TipMargin = 8, -- from the screen's sides
		TipEdge = 1,
		TipZ = 50, -- over everything on its screen
		Ribbon = {
			Tail = 15, -- each cut tail's length, and half its height
			TailColor = Color3.fromRGB(194, 146, 123), -- kit tan
			Edge = 1,
			Inset = 8,
			TitleSize = 21,
			ReasonSize = 15,
			ReasonDrop = 2, -- the reason's top this far under the middle
		},
		ShopNoteHeight = 38, -- the money note on every tab: a band...
		ShopNoteTag = 100, -- ...a dark "COINS ONLY" tag...
		ShopNoteTagHeight = 26,
		ShopNoteTagSize = 16,
		ShopNoteSize = 20, -- ...and its line in ink, bold
		ShopTagSize = 16, -- the kind's small cream tag on a preview
		ShopTagHeight = 20,
		ShopTagPadding = 6, -- the tag's words this far in from each end
		ShopCountdownSize = 16, -- the daily countdown at the right of its band, plain warm grey...
		ShopCountdownSeconds = 1, -- ...refreshed this often while the shop is open
		ShopDailyColumns = 4, -- the cosmetic grids (Daily Shop, Cosmetics): this many cards to a row
		InventoryWidth = 900, -- the Inventory panel (B)
		ConfirmSeconds = 4, -- how long a shop button's "Unlock for …?" waits for its second click
		-- The same words for the same states in every panel (Panel.note, Panel.confirm): loading, nothing to show, a refusal
		LoadingText = "Loading…",
		NoMatchText = "Nothing here with these filters.",
		RefusedText = "Can't do that now",
		SendingText = "…", -- a confirmed button while the server answers
		NoteFadeSeconds = 0.15, -- a note's new words fade in (instant with Reduced motion)
		InventoryPreview = 260, -- its turning 3D preview of the chosen item, this big
		InventoryTile = 112, -- each item in its grid, a square this big...
		InventoryColumns = 5, -- ...this many to a row
		InventoryNameSize = 16,
		InventoryNewSize = 16, -- the "NEW" tag on an item not seen yet
		-- A locked item (not owned): dimmed more, a grey edge instead of its rarity's, and a cream padlock drawn over
		-- its icon, this share of the tile (U27)
		InventoryLockedVeil = 0.3, -- the dark cover's transparency
		InventoryLock = 0.3,
		-- The end screen
		EndWidth = 620,
		EndHeader = 84, -- the header bar holds the result, the biggest words on it...
		EndHeadlineSize = 36, -- ...wrapping to two lines if it must
		EndColumnSize = 15, -- the stats' column names: small warm grey capitals
		EndColumnHeight = 22,
		EndRow = 40, -- each player's line
		EndRowSize = 21,
		EndNameShare = 0.4, -- the share of a line the name gets; the four numbers split the rest
		EndCrown = 18, -- the winner's crown, drawn in ink before the name
		EndSideSquare = 10, -- the red or blue square for each player's side
		EndWinnerRow = KIT_BAND, -- the winners' lines on the kit's band colour
		-- The score across rematches, RED 2 - 1 BLUE: the winner's number counts up this long after the card opens
		EndScore = {
			Height = 44,
			NumberSize = 38,
			NumberWidth = 44,
			SideSize = 19,
			SideWidth = 52,
			DashWidth = 20,
			CountDelay = 0.5,
			Pop = 1.4,
			PopSeconds = 0.25,
		},
		EndRibbons = { Width = 278, Height = 52, Gap = 10 }, -- the awards, two to a row
		EndStatusSize = 17,
		EndStatusLeading = 6, -- a status line's box this much taller than its words
		EndCoinsFresh = 5, -- seconds: a game's Coins arriving this soon before its end screen still show on it
		EndButtonWidth = 176, -- three side by side, with their gaps, inside the card's padding (200 ran past it, U32)
	},

	-- The UI kit's values, measured from Illegal Soccer on 2026-11-12 (docs/audits/ILLEGAL_SOCCER.md, docs/STYLE.md's
	-- UI kit) for the step 7 style pass, which rebuilds every screen on them. Sizes are pixels on a 1080-pixel-high
	-- screen, scaled with UIScale; times are seconds. Nothing reads them until a screen is rebuilt.
	Kit = {
		DesignHeight = 1080,
		-- Second lines in warm grey: the same family as Theme.Font, regular weight
		LineFont = Font.new(Font.fromEnum(Enum.Font.RobotoCondensed).Family, Enum.FontWeight.Regular),
		Colors = {
			Cream = Color3.fromRGB(254, 250, 234), -- cards, labels, panels' bodies, tooltips
			CreamWhite = Color3.fromRGB(255, 254, 237), -- key tabs, the close button
			Ink = Color3.fromRGB(21, 19, 15), -- text on cream
			Dark = KIT_DARK, -- key boxes, the timer, header bars, dark labels
			Grey = Color3.fromRGB(128, 123, 111), -- second lines
			Band = KIT_BAND, -- section bands inside panels
			Tan = Color3.fromRGB(194, 146, 123), -- corner brackets, the dot texture, the timer's digits
			Mint = Color3.fromRGB(56, 255, 165), -- main action, toggles on, sliders, full bars, big-moment tags
			MintBright = KIT_MINT_BRIGHT, -- the one main button
			MintEdge = Color3.fromRGB(212, 238, 213), -- the thin border round mint pieces
			Red = Color3.fromRGB(237, 16, 93), -- side A, warnings, badges
			Blue = Color3.fromRGB(51, 132, 250), -- side B
			Gold = Color3.fromRGB(248, 215, 52), -- only the turn and the called pocket
			WorldText = Color3.fromRGB(240, 238, 246), -- names over the world, with a dark edge
			ToggleTrack = ColorSequence.new(Color3.fromRGB(226, 222, 210), Color3.fromRGB(210, 206, 195)),
			-- Second-rank buttons, top to bottom
			PastelBlue = ColorSequence.new(Color3.fromRGB(219, 222, 219), Color3.fromRGB(189, 205, 224)),
			PastelBeige = ColorSequence.new(Color3.fromRGB(231, 221, 209), Color3.fromRGB(225, 208, 193)),
			PastelLilac = ColorSequence.new(Color3.fromRGB(229, 209, 218), Color3.fromRGB(214, 175, 222)),
			-- Ours, not measured: a fourth for the lobby's fourth button, a soft sage clear of the mint main action
			PastelSage = ColorSequence.new(Color3.fromRGB(223, 228, 214), Color3.fromRGB(196, 214, 190)),
			-- Ours, not measured: the fifth, for Inventory, a soft peach (provisional, for the art pass)
			PastelPeach = ColorSequence.new(Color3.fromRGB(236, 222, 210), Color3.fromRGB(232, 196, 172)),
			-- Only a full ability bar, scrolling sideways
			Rainbow = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(243, 92, 232)),
				ColorSequenceKeypoint.new(0.33, Color3.fromRGB(246, 179, 121)),
				ColorSequenceKeypoint.new(0.66, Color3.fromRGB(153, 255, 122)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(79, 184, 255)),
			}),
		},
		Margin = 17, -- from the screen's edges
		Border = 2, -- cream, round mint and pastel buttons and bar segments
		Bracket = { Arm = 13, Line = 2, Inset = 9 }, -- cards' corner brackets
		Dots = { Size = 2, Spacing = 5.5, Transparency = 0.85 }, -- the halftone grid, tan
		DimTransparency = 0.7, -- a control label you can't use right now lets the world through
		HoverGlow = 12,
		ScoreCard = { Height = 82, Width = 223, NumeralSize = 60, SideSquare = 19 },
		Timer = { Height = 40, Width = 103, Gap = 13, TextSize = 27 },
		Controls = { Height = 42, Pitch = 52, KeyBox = 29, TextSize = 21, Padding = 10, KeyInset = 5, Divider = 19 },
		MainButton = { Height = 83, Width = 234, TextSize = 45 },
		Button = { Height = 58, Width = 202, Gap = 13, TextSize = 29, KeyTag = 26, KeyTagTextSize = 18 },
		-- Every kit button's states (Ui.kitButton): the hover glow (HoverGlow wide) as cream rings fading outward, each
		-- ring's transparency from the button out; a press darkens the fill to this share of its color; a key press
		-- shows the press this long
		ButtonStates = { GlowRings = { 0.55, 0.75, 0.9 }, PressShade = 0.82, KeyPressSeconds = 0.12 },
		Tooltip = { Height = 28, TextSize = 19, Pointer = 9 },
		Badge = { Height = 34, Square = 15 },
		Slot = { Size = 85, Gap = 12, Tab = 28, Dash = 6, DashGap = 4 },
		ThinBar = { Height = 7, Width = 86 }, -- the pale bar over the slots
		Bar = { Height = 20, SegmentWidth = 84, Gap = 6, Below = 18 }, -- the ability bar's 4 segments
		Panel = { Width = 507, Header = 60, TitleSize = 31, Close = 36, CloseMargin = 12, Padding = 26 },
		Row = { Height = 61, TitleSize = 23, LineSize = 17, Band = 33, BandTextSize = 17 },
		Toggle = { Width = 69, Height = 34, Knob = 27 },
		Slider = { Width = 170, Height = 30, Segments = 10, Gap = 3 },
		BigMoment = { Height = 96, Width = 378, NameSize = 60, TagHeight = 40, TagTextSize = 22 },
		Ribbon = { Height = 82, Width = 275, TitleSize = 29, ReasonSize = 19, Tail = 30 },
		DarkLabel = { Height = 39 },
		InfoPill = { Height = 42, Transparency = 0.15 },
		Times = {
			PanelIn = 0.1,
			PanelOut = 0.13,
			CrossFade = 0.1,
			BigLine = 0.1, -- a big moment: the line wiping out...
			BigFlash = 0.15, -- ...the flash in the side's color...
			BigSettle = 0.1, -- ...brackets settling...
			BigLetter = 0.03, -- ...then the name typing on, per letter
			RainbowCycle = 1,
		},
	},

	-- The shared UI motion (Client/Motion, curves in Client/MotionMaths): every timing and spring in seconds and
	-- shares. A new motion on the same thing finishes the old one first; clicking an end screen jumps every motion on it
	-- to its end; the Reduced motion camera setting makes all of it instant. Nothing here moves or resizes a layout at
	-- rest: springs scale a card or button about its own middle and settle at exactly its size.
	Motion = {
		-- A panel or the end screen opening: from this share of its size, springing just past full, fading in over the
		-- first part; closing: a quick fade as it shrinks a little
		OpenSeconds = 0.24,
		OpenFrom = 0.9,
		OpenOvershoot = 1.4, -- MotionMaths.back's strength: about 8% past its size, back in a blink
		OpenFadeShare = 0.55,
		CloseSeconds = 0.12,
		CloseTo = 0.95,
		-- A kit button: held down to this size quickly, then springing back on release; its hover glow fades in
		PressScale = 0.94,
		PressSeconds = 0.05,
		ReleaseSeconds = 0.2,
		ReleaseOvershoot = 2.2,
		HoverSeconds = 0.1,
		-- Rows revealed one after another, each fading in; the last starts no later than RevealLongest
		RevealSeconds = 0.22,
		RevealStep = 0.07,
		RevealLongest = 0.45,
		RevealDelay = 0.2, -- after the Coins start counting
		-- Coins and XP counting up, and the XP bar filling, from when they arrive
		CountSeconds = 0.8,
		FillSeconds = 0.7,
		FillDelay = 0.1,
		-- A tag popping in (LEVEL UP!, the bar's "+4"): from this size with a bouncy spring
		PopFrom = 0.3,
		PopSeconds = 0.4,
		PopOvershoot = 2.6,
		LevelUpDelay = 0.55, -- once the XP bar has mostly filled
		-- The ability bar's segments filling as points arrive (a drop, like an item arriving, is instant)
		BarFillSeconds = 0.35,
		ItemPopIn = 0.25, -- the "+4" pops in over this, then rises and fades over the rest of Ui.ItemPopSeconds
	},

	-- The controls column at the right edge (Hints), stacked from the bottom, on the kit (docs/STYLE.md): each row a
	-- cream label with the control's name and a black key box inside its right end. Pixels, like the rest of the table
	-- HUD (scaled by the UI scale setting): about 0.8 of the kit's 1080p sizes (Kit.Controls), so two rows fit under
	-- the sunk-ball tray in a small window.
	Controls = {
		Height = 34, -- a row's cream label (kit: 42)...
		Width = 200, -- every row the same width, so the column has one straight left edge (kit: about 230 at 1080p)
		-- ...by touch off a phone (tablets) wider, for the touch hints' longer words; still clear of the ability squares
		-- at the bottom centre at the 125% UI scale on an 812 x 623 screen (tests/touchhints.spec)
		TouchWidth = 240,
		Gap = 8, -- ...one every Height + Gap (kit: every 52)
		KeyBox = 24, -- the black key box's height, and its narrowest width (kit: 29)
		KeyInset = 5, -- between the key box and the label's edges
		Padding = 10, -- text's margin inside the label and inside the key box
		TextSize = 18, -- the control's name (kit: 21)
		KeyTextSize = 17, -- the key, or a short word like "Drag back"
		Label = Color3.fromRGB(254, 250, 234), -- the kit's cream...
		Text = Color3.fromRGB(21, 19, 15), -- ...with ink text
		Key = Color3.fromRGB(23, 21, 19), -- the kit's dark box...
		KeyText = Color3.fromRGB(255, 254, 237), -- ...with cream-white text
		-- While its key or mouse button is held, the key box inverts: cream-white with ink text and an ink edge
		KeyEdge = 2, -- thick enough that a pressed box keeps its shape on the cream label
		-- A row you can't use right now (the spin selector holds the mouse): its cream label about 30% opaque, so the
		-- world shows through; its text and key box stay solid
		DimTransparency = 0.7,
	},

	-- The Red v Blue coin flip before the break (CoinFlip): one stage over a dim, a 3D coin built from parts in its own
	-- ViewportFrame (red face for side A, blue for side B) with each side's card level with it either side, and the
	-- result card just under it. Sizes are pixels on a 1080-pixel-high screen (scaled to the real one and the UI scale)
	-- or studs inside the viewport; times are seconds from the flip's start, all inside its length
	-- (Config.Timers.CoinFlipSeconds, 5).
	Coin = {
		DesignHeight = 1080,
		MinScale = 0.5, -- a phone's short screen still gets this much of the 1080 size, if it fits
		FitShare = 0.94, -- the whole stage stays inside this share of the screen's width and height
		CenterY = 0.4, -- the coin's resting centre, as a share of the screen's height; the cards sit level with it
		Dim = Color3.fromRGB(21, 19, 15), -- the kit's ink, over the screen while it plays...
		DimTransparency = 0.45, -- ...this see-through
		-- The coin's viewport. Its pixels per stud follow from its height and the camera, so the coin is about
		-- Diameter * ViewHeight / (2 * CameraDistance * tan(CameraFov / 2)) pixels across: about 294 here
		ViewWidth = 380,
		ViewHeight = 460,
		CameraFov = 30,
		CameraDistance = 14, -- studs from the coin, straight in front
		CameraLookY = 0.6, -- studs above the coin's resting centre, leaving room for it to rise
		Ambient = Color3.fromRGB(96, 84, 78), -- warm, low ambient so the faces shade as it turns...
		LightColor = Color3.fromRGB(255, 236, 210),
		LightDirection = Vector3.new(-0.45, -0.75, -0.5), -- ...lit from the upper right, in front
		-- The coin, in studs: three reads only. A rim (a dark brass side, then on each face an ink ring and a brass ring),
		-- a coloured face, and an 8-ball emblem (an ink ball, a cream circle, an ink 8 drawn as two loops)
		Diameter = 4.8,
		Thickness = 0.46, -- the side's thickness
		BallDiameter = 2.28,
		CircleDiameter = 1.22,
		LoopLower = { Diameter = 0.55, Hole = 0.24, Y = -0.2 }, -- the 8's loops, centred this far from the middle
		LoopUpper = { Diameter = 0.46, Hole = 0.18, Y = 0.24 },
		Layer = 0.009, -- each flat layer sits this far over the one under it
		LayerThickness = 0.02,
		Ink = Color3.fromRGB(21, 19, 15), -- the kit's ink
		Rim = Color3.fromRGB(205, 152, 70), -- brass, never the turn's gold
		EmblemCream = Color3.fromRGB(254, 250, 234), -- the kit's cream
		-- The edge: the side in dark brass, so tilted it reads as metal; on each face an ink ring at the edge,
		-- then a brass ring, then the face. Each ring at least about 4 screen pixels at 0.62 scale
		Side = Color3.fromRGB(107, 74, 30),
		InkRing = 0.187, -- the ink ring's width on each face
		BrassRing = 0.3, -- the brass ring's width inside it
		NeutralFace = Color3.fromRGB(254, 250, 234), -- Reduced motion's starting face: cream, with the same 8 and rim
		Tilt = 14, -- degrees the face leans back at rest, so the rim shows and it reads as a coin, not an icon
		Yaw = -16, -- degrees it's turned sideways, the same
		-- Motion
		InSeconds = 0.35, -- fading and scaling in, the cards with it...
		InScale = 0.88, -- ...from this size, with a small overshoot
		FlipStart = 0.35, -- the flip, end over end round a horizontal axis, slowing as it comes down...
		FlipEnd = 2.9,
		Turns = 7, -- ...this many whole turns, plus a half when it lands blue
		Rise = 1.5, -- studs it rises at the top of the flip
		BounceEnd = 3.6, -- the landing: two small hops...
		Bounce = 0.4, -- ...the first this many studs high...
		Wobble = 22, -- ...and a teeter of this many degrees toward the other face, both dying away, so it nearly tips over
		GlowStart = 3.55, -- the winner's card glows in its side colour, swelling...
		GlowPeak = 3.7,
		GlowEnd = 4, -- ...then settling back
		-- Reduced motion: no flip; the coin shows a neutral cream face, and the winner's face fades in over it, opaque
		-- over opaque, so the world never shows through the coin
		ReducedRevealStart = 2.4,
		ReducedRevealSeconds = 0.25,
		-- The glow: rings of the side colour round the winner's card, never blended toward ink, in kit pixels (they
		-- scale with the stage), from the card's edge outward. They swell by GlowSwell at GlowPeak and settle back by
		-- GlowEnd
		GlowBands = {
			{ Width = 2, Transparency = 0 },
			{ Width = 4, Transparency = 0.55 },
			{ Width = 8, Transparency = 0.82 },
		},
		GlowSwell = 0.6,
		LoserSeconds = 0.15, -- from GlowStart, the other card's header turns dark and its names grey
		ResultStart = 3.75, -- the result pops in, and holds to the end...
		ResultIn = 0.2,
		OutSeconds = 0.3, -- ...and the cards, the result and the dim fade out over the end of the flip...
		CoinOutSeconds = 0.2, -- ...the coin faster, finishing this long before the end, so nothing shows through it
		CoinOutLead = 0.15,
		-- The sides' cards, level with the coin either side
		CardWidth = 300,
		CardHeight = 132,
		CardGap = 40, -- between a card's inner edge and the coin's edge
		CardHeader = 40, -- the strip in the side's colour with "RED" or "BLUE" (dark once the other side wins)
		CardTagTextSize = 26,
		CardPadding = 14,
		HeaderText = Color3.fromRGB(255, 254, 237), -- the kit's cream-white, on the side colours and the dark box
		LoserHeader = Color3.fromRGB(23, 21, 19), -- the kit's dark box
		LoserName = Color3.fromRGB(128, 123, 111), -- the kit's warm grey
		-- "YOU": a cream-white key tab half over the top edge of this player's card, at its right
		YouWidth = 84,
		YouHeight = 40,
		YouTextSize = 28,
		YouInset = 12, -- from the card's right edge
		YouColor = Color3.fromRGB(255, 254, 237),
		YouBorder = 2, -- an ink edge round it, so it reads on cream and on the side colour
		-- Each player's row in the card's body: their headshot (a silhouette for Coach and anyone without one), then
		-- their name; 2v2 cards stack two smaller rows
		Avatar = 56,
		AvatarTwo = 36,
		RowGap = 6,
		-- Coach, a bot, or a headshot still loading: an ink head-and-shoulders silhouette on tan, as shares of the square
		AvatarTan = Color3.fromRGB(194, 146, 123), -- the kit's tan
		AvatarInk = Color3.fromRGB(21, 19, 15),
		SilhouetteHead = 0.42, -- the head's width...
		SilhouetteHeadY = 0.38, -- ...centred this far down
		SilhouetteBody = 0.8, -- the shoulders' width...
		SilhouetteBodyTop = 0.64, -- ...their top this far down, running off the bottom
		-- Coach's own figure over that: a cap with its peak sticking out to the right, and a whistle on a cord. Each
		-- piece by its middle, as shares of the square, `Turn` in degrees; `Cut` ones are in the square's own color, so
		-- they show as gaps in the ink. Drawn in this order
		CoachPieces = {
			{ X = 0.5, Y = 0.23, Width = 0.48, Height = 0.26, Turn = 0, Round = 0.5, Cut = false }, -- the cap
			{ X = 0.5, Y = 0.39, Width = 0.5, Height = 0.05, Turn = 0, Round = 0, Cut = true }, -- the gap under it
			{ X = 0.61, Y = 0.33, Width = 0.7, Height = 0.08, Turn = 0, Round = 0.5, Cut = false }, -- its peak
			{ X = 0.42, Y = 0.75, Width = 0.26, Height = 0.06, Turn = 55, Round = 0, Cut = true }, -- the cord...
			{ X = 0.58, Y = 0.75, Width = 0.26, Height = 0.06, Turn = -55, Round = 0, Cut = true },
			{ X = 0.5, Y = 0.88, Width = 0.16, Height = 0.16, Turn = 0, Round = 0.5, Cut = true }, -- ...and the whistle
		},
		NameTextSize = 32,
		NameTextSizeTwo = 24,
		-- The result card, just under the coin: a mint tag over a cream card, a strip in the winner's colour along
		-- its top, "RED BREAKS" or "BLUE BREAKS", and under it "You break!" or "Name breaks" in the side's colour
		ResultGap = 24, -- between the coin's bottom and the card
		ResultWidth = 480,
		ResultHeight = 128,
		ResultStrip = 8,
		ResultTextSize = 56,
		ResultLineTextSize = 38, -- at least 60% of the headline, regular weight
		TagText = "COIN FLIP",
		TagHeight = 32,
		TagPadding = 14, -- each side of its text
		TagTextSize = 20,
		TagInset = 18, -- from the card's left edge
		TagColor = Color3.fromRGB(56, 255, 165), -- the kit's mint...
		TagBorder = Color3.fromRGB(212, 238, 213), -- ...with its thin pale border
		TagBorderThickness = 2,
		TagTextColor = Color3.fromRGB(21, 19, 15),
	},

	-- How the balls look, in ball radii unless it says otherwise. Each ball is one sphere with its paint in one texture
	-- (BallTextures), made from these values by tools/BallTextures.py: solids their color, stripes cream with one band
	-- of color, the cue ball cream with two tan roll dots, and every numbered ball two number circles. Each screen
	-- draws an ink edge on every ball's outline (TableView.luau), always facing the camera.
	BallMarks = {
		-- A stripe's band round its Z axis: 70% of the ball's width, where its cream ends seen from the side and its
		-- colored ring seen end-on come out about the same width
		BandWidth = 1.4,
		DotDiameter = 0.8, -- the cue ball's two roll dots, on its Y axis, so one faces up in the rack
		-- Each numbered ball's two number circles, on its X axis (the middle of the band, for stripes), which the rack
		-- turns up: cream, half the ball's width...
		CircleDiameter = 1,
		CircleRing = 0.035, -- ...with a thin ink ring, about half a pixel on a ball 30 px wide...
		-- ...and the number in plain ink, at most this share of the circle tall and shrunk so its corners stay this
		-- share of the circle clear of the ring: a single digit stands about 70% of the circle tall, two digits about 55%
		NumeralSize = 0.8,
		NumeralGap = 0.1,
		TextureWidth = 512, -- each texture's pixels round the ball; it's half as tall
		-- Each screen's ink edge, a ring on the ball's outline turned to the camera
		EdgeDiameter = 2, -- drawn just inside this circle, so the edge doesn't make the ball look bigger
		EdgeThickness = 0.15, -- about 2.2 px on a ball 30 px wide, the top-down view at 1080p...
		MinEdgePixels = 1.5, -- ...and never thinner than this on screen, so it stays a solid line on small balls
		EdgeRaise = 1.1, -- the edge sits this far in front of the ball's center, so nothing on the ball covers it
		EdgeLightInfluence = 0, -- unlit, so it stays ink
		GuiPixels = 50, -- the edge gui's pixels per ball radius
	},

	-- The balls' sphere mesh: tools/BallTextures.py's sphere.obj, brought in with Studio's Import 3D (2026-11-17)
	BallMesh = "rbxassetid://107668230577285",

	-- Each ball's texture, by ball id: made by tools/BallTextures.py and uploaded. Under it the part keeps the ball's
	-- main color (a stripe's band color), which shows while the texture loads.
	BallTextures = {
		[0] = "rbxassetid://136054050341755",
		[1] = "rbxassetid://134016018448551",
		[2] = "rbxassetid://131831439184726",
		[3] = "rbxassetid://82793906620633",
		[4] = "rbxassetid://84424263278079",
		[5] = "rbxassetid://126433662353388",
		[6] = "rbxassetid://89259511104589",
		[7] = "rbxassetid://113307315786554",
		[8] = "rbxassetid://134314994832824",
		[9] = "rbxassetid://125333795117379",
		[10] = "rbxassetid://111809289540274",
		[11] = "rbxassetid://85266821352872",
		[12] = "rbxassetid://138385008123540",
		[13] = "rbxassetid://126664362021836",
		[14] = "rbxassetid://89011075174483",
		[15] = "rbxassetid://132587007303048",
	} :: { [number]: string },

	-- The soft shadow under each ball, in ball radii: a little down and right of the ball, as if lit from above left
	BallShadow = {
		Diameter = 2.1,
		Offset = 0.25,
		Transparency = 0.55,
	},

	-- While the lodge's roof hides on your screen in the top-down view (Client/TopDownView), your screen's Lighting stands
	-- in for its shade: the sun at this brightness (the place's is 2.4), and the open sky's ambient the room's Ambient
	RoofShade = {
		SunBrightness = 0,
	},

	-- The rooftop at sunset (tools/BuildRooftop.luau sets the place's Lighting from it; 2026-12-12, waiting on Daniel's
	-- OK). Golden hour: a low warm sun from the west tints lit faces orange-gold, a dusty peach haze with a violet decay
	-- keeps the upper sky blue-violet rather than saturated blue, a light glare for a warm halo, no stars, and no rays or
	-- strong bloom, so the sun is never a blown white disc. The felt and the balls come first, so no strong grade or depth of field.
	Sunset = {
		ClockTime = 17.7, -- with GeographicLatitude 41 the sun sits about 5 degrees up (Config.City.SunElevationDegrees), low in the haze
		GeographicLatitude = 41,
		Brightness = 2.2,
		Ambient = Color3.fromRGB(92, 78, 96), -- cool violet in the shade, so sunlit faces read warm against it
		OutdoorAmbient = Color3.fromRGB(128, 112, 124),
		ColorShift_Top = Color3.fromRGB(255, 185, 125), -- the golden-hour tint on sunlit faces
		EnvironmentDiffuseScale = 0.6,
		EnvironmentSpecularScale = 0, -- no reflections: everything stays matte (STYLE: Materials)
		ExposureCompensation = 0,
		ShadowSoftness = 0.25,
		Atmosphere = {
			Density = 0.26, -- 0.4 swallowed the city and 0.32 washed it out; 0.26 keeps the backlit towers darker than the sky
			Offset = 0.45, -- lifts the haze band round the low sun
			Color = Color3.fromRGB(255, 175, 140),
			Decay = Color3.fromRGB(125, 85, 150),
			Glare = 0.4, -- a warm halo round the sun, so it never reads as a hard white disc
			Haze = 1.4,
		},
		Bloom = { Intensity = 0.15, Size = 16, Threshold = 2 },
		SunRays = { Intensity = 0, Spread = 0.2 }, -- off: rays blew the sun out to a white flare
		Grade = { Brightness = 0, Contrast = 0.05, Saturation = 0.04, Tint = Color3.fromRGB(255, 228, 200) }, -- warm, pulling the upper sky toward dusty violet
		-- Dusty pink clouds over much of the sky: Roblox's default skybox is saturated blue up high and has no tint, so
		-- the clouds carry the sunset's color there
		Clouds = { Cover = 0.62, Density = 0.5, Color = Color3.fromRGB(226, 176, 178) },
		Wind = Vector3.new(3, 0, 1.5), -- studs/s: the clouds drift slowly
		SunAngularSize = 5, -- degrees across: a small soft disc in the haze (11 still read as a blown white disc)
		StarCount = 0, -- no stars in a sunset sky
		-- No moon: Roblox's default moon (11 degrees across) rose opposite the sunset as a huge pale disc (2026-12-13)
		MoonAngularSize = 0,
	},

	-- The rooftop deck's colors (tools/BuildRooftop.luau). Matte, like the rest of the game (STYLE: Materials): every part
	-- is SmoothPlastic except the Neon glows and the railing's glass panes. Wood is painted planks in three warm tones with
	-- dark seams, the court under the tables warm stone with dark grout, stone cream, and the greenery faceted blocks.
	-- The Christmas season's light (Client/Season, Config.Season): a late winter sunset leaning toward blue hour.
	-- Cool blue and lavender in the shade, the low sun still gold on what it reaches, so the snow reads cold and the
	-- deck's lights warm. Same fields as Sunset; applied on each screen and put back when the season ends. Bloom stays
	-- low and the snow under 1.0 brightness, so nothing white blooms and the cue ball never glows
	-- Round 2 (2026-12-13, after the art director: "lavender-grey, not a sunset"): the sun a little higher, so it
	-- still sits above the skyline as a warm glow; a peach haze round it turning lavender and blue away from it; the
	-- shade a cool violet, the light gold, and the grade warm, so the scene reads as a winter sunset, not a dusk
	Winter = {
		ClockTime = 17.72,
		GeographicLatitude = 41,
		Brightness = 2.5,
		Ambient = Color3.fromRGB(92, 86, 118), -- violet shade
		OutdoorAmbient = Color3.fromRGB(138, 120, 140),
		ColorShift_Top = Color3.fromRGB(255, 186, 128), -- gold on everything the sun reaches
		EnvironmentDiffuseScale = 0.6,
		EnvironmentSpecularScale = 0,
		ExposureCompensation = 0.1,
		ShadowSoftness = 0.3,
		Atmosphere = {
			Density = 0.27,
			Offset = 0.3,
			Color = Color3.fromRGB(255, 192, 158), -- peach haze, gold toward the sun...
			Decay = Color3.fromRGB(118, 108, 168), -- ...lavender and blue away from it
			Glare = 0.85, -- a wide warm glow round the low sun, so it reads as a sunset, not a disc
			Haze = 2.1,
		},
		Bloom = { Intensity = 0.28, Size = 22, Threshold = 1.7 },
		SunRays = { Intensity = 0.03, Spread = 0.55 }, -- a faint warm fan round the sun, nothing like a flare
		Grade = { Brightness = 0.02, Contrast = 0.08, Saturation = 0.1, TintColor = Color3.fromRGB(255, 238, 222) },
		Clouds = { Cover = 0.58, Density = 0.42, Color = Color3.fromRGB(255, 214, 206) },
		-- The winter-sunset skybox (tools/SkyBox.js; previews in PoolHangout-Validation/overhaul-20261213/sky): its six
		-- uploaded image ids, keyed by the Sky's properties (SkyboxBk = "rbxassetid://...", and Dn, Ft, Lf, Rt, Up).
		-- Empty until Daniel approves the upload; Roblox's default sky, blue overhead, shows until then
		Skybox = nil :: { [string]: string }?,
		-- With the skybox in, the haze can thin so the city shows from the deck (measured 2026-12-14: 0.27 and 2.1
		-- turn the city into a mauve wash from the deck; 0.22 and 1.2 keep the backlit towers dark against the sky
		-- and show their windows). Without it, the thick haze hides the default sky's blue
		SkyAtmosphere = { Density = 0.22, Haze = 1.2 },
		Wind = Vector3.new(3, 0, 1.5),
		SunAngularSize = 5,
		StarCount = 0,
		MoonAngularSize = 0,
		-- Snow: a cool white, a step darker under the top layer and on the drifts' sides, and duller far out so the
		-- distant city never washes out in the haze
		Snow = Color3.fromRGB(250, 246, 236), -- a warm cream in the light...
		SnowShade = Color3.fromRGB(214, 220, 238), -- ...a cool blue in the shade
		SnowFar = Color3.fromRGB(206, 206, 222),
		-- The city's colors that change for winter (Client/City's palette): wet dark streets and snowy open ground
		City = {
			Street = Color3.fromRGB(52, 52, 60), -- wet asphalt, lighter than black so the street reads at kerb height
			Ground = Color3.fromRGB(188, 194, 210),
			-- Packed snow on the pavements, warm so the twilight's lavender doesn't turn them lilac
			Sidewalk = Color3.fromRGB(207, 195, 184),
			Park = Color3.fromRGB(214, 220, 234),
		},
		-- Evergreens: deep greens with a cooler, lighter tip; brown trunks
		Needles = { Color3.fromRGB(34, 68, 50), Color3.fromRGB(42, 80, 58), Color3.fromRGB(30, 58, 46) },
		Trunk = Color3.fromRGB(74, 52, 40),
		-- The deck's Christmas tree (WinterKit.fir): tiers of drooping branches in two greens, a darker core, snow on
		-- the branches' tops, ornaments near the tips and a spiral of warm lights. Sizes in studs, angles in degrees
		Fir = {
			Greens = { Color3.fromRGB(47, 107, 58), Color3.fromRGB(63, 138, 76), Color3.fromRGB(40, 94, 51) }, -- #2F6B3A #3F8A4C
			Core = Color3.fromRGB(26, 62, 36),
			Trunk = Color3.fromRGB(78, 54, 40),
			Tiers = 10,
			BranchesLow = 13, -- branches round the lowest tier...
			BranchesHigh = 6, -- ...and the highest
			DroopLow = 24, -- the lowest branches slope this far below level...
			DroopHigh = 40, -- ...the top ones more steeply
			SnowShare = 0.45, -- branches with snow on top
			SnowThick = 0.12,
			SnowWidth = 0.34, -- a snow strip's share of its branch's width...
			SnowLength = 0.42, -- ...and of its slope, toward the tip
			Ornaments = 22,
			OrnamentSize = { 0.55, 0.75 },
			Bulbs = 72,
			BulbSize = 0.34,
			Turns = 5, -- the light spiral's turns from bottom to top
			StarSize = 3.2,
			BaseLight = { Brightness = 1, Range = 16 }, -- a warm glow at the foot, over the presents
		},
		-- Falling snow (Client/Snowfall): three layers round the camera, each a ParticleEmitter on an invisible part
		-- that follows it. Near flakes fill a box round you; mid and far ones start on the faces of bigger boxes, so
		-- they're always some way off and give the depth. Sizes and boxes in studs, rates per second, lifetimes in
		-- seconds. In the table's view the near layer stops, so nothing falls between you and the felt
		Snowfall = {
			-- Round 2 (2026-12-13): cream, a little self-lit, and small at every distance; the old mid flakes (up to
			-- 1.4 studs) read as grey blobs bigger than a ball when they drifted near the camera
			Texture = "rbxasset://textures/particles/smoke_main.dds", -- Roblox's own soft puff: a round, soft flake
			Color = Color3.fromRGB(255, 251, 242),
			LightInfluence = 0.45,
			LightEmission = 0.4,
			Brightness = 1.1,
			Wind = Vector3.new(1.3, 0, 0.6), -- drift, as acceleration
			Drag = 0.35,
			Near = {
				Box = Vector3.new(70, 46, 70),
				Lift = 8,
				Surface = false,
				Rate = 210,
				Life = { 6, 9 },
				Size = { 0.08, 0.17 },
				Speed = { 2.4, 4 },
				Spread = 25,
			},
			Mid = {
				Box = Vector3.new(190, 170, 190),
				Lift = 20,
				Surface = true,
				Rate = 320,
				Life = { 9, 12 },
				Size = { 0.16, 0.3 },
				Speed = { 3, 5 },
				Spread = 20,
			},
			Far = {
				Box = Vector3.new(760, 620, 760),
				Lift = 0,
				Surface = true,
				Rate = 360,
				Life = { 12, 16 },
				Size = { 0.8, 1.6 },
				Speed = { 4, 7 },
				Spread = 15,
			},
			-- Lower graphics levels get fewer flakes: the rate is scaled by this for levels 1–3, 4–6 and 7 up
			QualityScale = { 0.35, 0.65, 1 },
			-- A gust now and then lifts snow off the west railing and blows it across the deck's edge
			EdgeRate = 14,
		},
	},

	-- Christmas decorations (Client/ChristmasDeck, Client/ChristmasCity): warm white, gold, deep red and evergreen, kept
	-- premium: few colors, matte except the lights, nothing on the felt
	Christmas = {
		Red = Color3.fromRGB(146, 26, 36),
		DeepRed = Color3.fromRGB(110, 20, 30),
		Gold = Color3.fromRGB(212, 168, 76),
		Cream = Color3.fromRGB(238, 228, 206),
		Light = Color3.fromRGB(255, 222, 168), -- warm white bulbs (Neon)
		LightGold = Color3.fromRGB(255, 196, 110),
		LightRed = Color3.fromRGB(230, 70, 60),
		-- The bulbs scalloped along the railing, this far apart: at 0.85 they were the biggest, brightest marks in the
		-- deck's view of the city (the art director, 2026-12-14)
		RailBulbSpacing = 2.8,
		Star = Color3.fromRGB(255, 214, 128),
		Garland = Color3.fromRGB(38, 74, 52),
		-- Deep red, cream and amber (the art director: amber, not the UI's gold)
		Ornaments = {
			Color3.fromRGB(160, 28, 40),
			Color3.fromRGB(242, 232, 210),
			Color3.fromRGB(160, 28, 40),
			Color3.fromRGB(255, 196, 106),
		},
		Presents = {
			{ box = Color3.fromRGB(146, 26, 36), ribbon = Color3.fromRGB(212, 168, 76) },
			{ box = Color3.fromRGB(212, 168, 76), ribbon = Color3.fromRGB(146, 26, 36) },
			{ box = Color3.fromRGB(238, 228, 206), ribbon = Color3.fromRGB(146, 26, 36) },
			{ box = Color3.fromRGB(38, 74, 52), ribbon = Color3.fromRGB(212, 168, 76) },
			{ box = Color3.fromRGB(110, 20, 30), ribbon = Color3.fromRGB(238, 228, 206) },
		},
		Skirt = Color3.fromRGB(110, 20, 30),
		LanternFrame = Color3.fromRGB(30, 30, 34),
		Cushion = Color3.fromRGB(128, 26, 34), -- the lounges' throw cushions, deep red for the season
		-- Lights on the neighbours' roofs and corners, picked per building
		CityLights = { Color3.fromRGB(255, 222, 168), Color3.fromRGB(255, 196, 110), Color3.fromRGB(230, 70, 60) },
		Steam = Color3.fromRGB(226, 228, 236),
		-- The deck's lights breathe gently, never flash: three groups, each fading between full and this share over
		-- TwinkleSeconds, out of step
		TwinkleLow = 0.55,
		TwinkleSeconds = 3.2,
		StarLight = { Brightness = 1.2, Range = 18 }, -- the one PointLight, in the tree's star
	},

	-- The opening (Client/Intro): the loading screen, the POOL! title and the menu over the live rooftop. Pixels at
	-- 1080p, scaled to the screen like the menus (Theme.Menu.DesignHeight)
	Intro = {
		DisplayOrder = 50, -- over every other screen
		Loading = Color3.fromRGB(14, 13, 16), -- the loading screen, near black
		LoadingWordSize = 120, -- the POOL! word over the bar
		LoadingBar = { Width = 260, Height = 4 },
		LoadingTrack = Color3.fromRGB(52, 48, 44), -- the bar's empty part
		LoadingText = "Building the city",
		SkippedText = "Building the city, then straight to the menu", -- after Skip while it loads
		LoadingTextSize = 24,
		LoadingTextColor = Color3.fromRGB(170, 160, 146),
		FadeSeconds = 0.8, -- the loading screen fading into the city...
		LoadingFadeShare = 0.6, -- ...its word, bar and line going in this share of that
		-- Where the loading screen's pieces sit: the word's centre and the bar's top as shares of the screen's height,
		-- the word's box in its text size, the line under the bar; and each title letter's box height in its text size
		Layout = {
			LoadingWordTop = 0.45,
			WordBox = Vector2.new(4, 1.2),
			LoadingBarTop = 0.56,
			StatusGap = 14,
			StatusWidth = 560,
			LineHeight = 1.4,
			LetterHeight = 1.15,
		},
		Margin = 28, -- Skip's distance from the screen's right edge
		SkipTop = 200, -- ...and from its top, under Roblox's top bar and its player popup
		SkipSize = Vector2.new(150, 48),
		SkipTextSize = 24,
		SkipText = "Skip",
		TitleSize = 230, -- the letters' height
		TitleTop = 0.2, -- the title's centre, as a share of the screen's height
		TitleColor = Color3.fromRGB(254, 250, 234),
		TitleStroke = 5,
		TitleStrokeColor = Color3.fromRGB(21, 19, 15), -- ink, like the kit
		TitleShadow = { Offset = 9, Transparency = 0.45 },
		TitleShadowColor = Color3.fromRGB(21, 19, 15),
		LetterWidths = { 0.62, 0.66, 0.66, 0.56, 0.3 }, -- each letter's box, as a share of its height: P O O L !
		LetterGap = -6, -- letters overlap a touch, so the word holds together
		LetterSeconds = 0.55, -- each letter's sweep in...
		LetterFadeShare = 0.5, -- ...fading in over this share of it...
		LetterStagger = 0.09, -- ...this long after the one before
		LetterTravel = 140, -- ...from this far left
		BangDrop = 90, -- the "!" drops in from above...
		BangTilt = 14, -- ...tilted this many degrees, and settles upright
		BangSeconds = 0.5,
		TitleSettleSeconds = 0.9, -- from the first letter moving to the whole title set
		-- Under the title, only while it's Christmas: ink on a cream kit card (text over the world sits on a card)
		Subtitle = "A ROOFTOP CHRISTMAS",
		SubtitleSize = 27,
		SubtitleCard = Vector2.new(360, 50),
		SubtitleGap = 12, -- under the letters' boxes
		PlayText = "PLAY",
		PlaySize = Vector2.new(300, 78),
		PlayTextSize = 46,
		PlayBottom = 140, -- from the screen's foot to the Play button's foot
		PlayRise = 40, -- Play rises into place from this far below...
		PlayDrop = 160, -- ...and drops this far as it goes after a press
		PlayHint = "Enter", -- on a key tab over the button
		HintSize = Vector2.new(84, 32),
		HintTextSize = 22,
		ButtonSeconds = 0.35,
		OutSeconds = 0.45, -- the menu sliding away after Play
		ReducedDrift = 14, -- reduced motion: studs the camera drifts in toward the rooftop
		-- Play's hand-back ends this far behind and above the character, looking at this height over its feet
		HandBack = { Distance = 12, Height = 5, LookHeight = 1.5 },
	},

	Rooftop = {
		Deck = Color3.fromRGB(106, 58, 34), -- #6A3A22, under the plank strips
		DeckPlanks = { Color3.fromRGB(94, 50, 28), Color3.fromRGB(106, 58, 34), Color3.fromRGB(122, 70, 40) }, -- #5E321C #6A3A22 #7A4628
		-- The gaps between planks and the court's grout: soft enough that butt joints seen edge on from eye height blend
		-- rather than shimmer (2026-12-14; at (42, 22, 12) and (62, 46, 36) they toggled in a slow camera move)
		DeckSeam = Color3.fromRGB(72, 40, 22),
		PlankWidth = 3, -- studs per plank strip (wide enough to keep the part count down)
		DeckDark = Color3.fromRGB(78, 44, 26), -- daybed frames, shelves, the pergola's slats
		Paver = Color3.fromRGB(107, 86, 70), -- #6B5646, the court under the tables
		PaverJoint = Color3.fromRGB(84, 66, 52),
		Stone = Color3.fromRGB(231, 221, 209), -- #E7DDD1: planters, plinths, bar tops
		Metal = Color3.fromRGB(38, 40, 44), -- frames, posts, the elevator core
		Brass = Color3.fromRGB(196, 150, 82),
		-- The railing's handrail: a muted brass, so it never reads as yellow plastic across the view of the city
		Handrail = Color3.fromRGB(184, 137, 74),
		HandrailSize = Vector2.new(0.28, 0.21), -- across and tall
		Glass = Color3.fromRGB(196, 222, 226),
		GlassTransparency = 0.88, -- the railing's panes: barely there, never a mirror
		DoorGlass = Color3.fromRGB(58, 70, 78), -- the elevator doors' panes, matte
		Steel = Color3.fromRGB(190, 190, 194), -- the espresso machine
		Fabric = Color3.fromRGB(226, 214, 192), -- sofa cushions, umbrellas, daybeds
		FabricAccent = Color3.fromRGB(70, 96, 92), -- deep teal throw cushions
		Leaf = { Color3.fromRGB(62, 107, 52), Color3.fromRGB(90, 138, 62) }, -- #3E6B34 lower faces, #5A8A3E the tops
		Trunk = Color3.fromRGB(96, 66, 44),
		Soil = Color3.fromRGB(62, 44, 32),
		Rug = Color3.fromRGB(106, 46, 30), -- #6A2E1E, the spawn rug
		RugTrim = Color3.fromRGB(194, 146, 123), -- #C2927B
		Glow = Color3.fromRGB(255, 196, 120), -- string lights, the rail's strip, lamps
		PendantShade = Color3.fromRGB(240, 230, 212), -- the bar's pendant shades, cream, with a small glowing core under each
		Footrail = Color3.fromRGB(194, 146, 123), -- #C2927B, the bar's footrail
		SlatWidth = 0.25, -- the pergola's slats, studs
		SlatSpacing = 2.6, -- studs between slat centres
		Fire = Color3.fromRGB(255, 150, 60),
		Drinks = {
			Cans = { Color3.fromRGB(214, 64, 56), Color3.fromRGB(120, 196, 120), Color3.fromRGB(240, 176, 60) }, -- cola, lime, orange
			CanTop = Color3.fromRGB(200, 200, 204),
			Shakes = { Color3.fromRGB(246, 190, 204), Color3.fromRGB(240, 226, 196), Color3.fromRGB(140, 90, 62) }, -- strawberry, vanilla, chocolate
			Cream = Color3.fromRGB(250, 244, 234),
			Straw = Color3.fromRGB(214, 64, 56),
			Cup = Color3.fromRGB(240, 234, 224),
			Coffee = Color3.fromRGB(86, 56, 38),
		},
		Menu = Color3.fromRGB(240, 228, 206), -- the bar's menu card
		MenuInk = Color3.fromRGB(58, 36, 24),
		TableLight = Color3.fromRGB(255, 232, 200),
		StripBrightness = 0.8,
		StringLightBrightness = 0.6,
		StringLightRange = 10,
	},

	-- The premium environment (Client/PremiumLook, Config.Environment.Look; 2026-12-27, Shubhan's brief, waiting on
	-- Daniel's OK, since it bends STYLE's "SmoothPlastic only, painted wood, never photoreal"): Roblox's own textured
	-- materials (no uploads) on the deck, the court, the tables and the furniture, warmer, more natural colours, turned
	-- table legs, aprons and brass corner castings, a slim steel canopy over the court with a linear light over each
	-- table, and a little reflection. Drawn on each screen only, over the place as it's stored; "Standard" puts back
	-- exactly what's in the place. Nothing here touches the felt's size, the cushions' faces or the pockets' openings.
	-- Sizes in studs; table pieces in the felt's own space (X along it, Y up from its centre, Z across)
	Premium = {
		Table = {
			-- Flat, not Fabric: the cloth weave read as knitwear up close and darkened the felt from above (art director,
			-- 2026-12-27); the playing surface's readability must not depend on a texture
			Felt = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(50, 122, 76) },
			Cushion = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(40, 104, 64) },
			-- Walnut, light enough that the black pockets read against the rails and corners from above
			Rail = { Material = Enum.Material.Wood, Color = Color3.fromRGB(110, 62, 36) },
			-- The prototype's rail planks (TableBuilder's "prototype" look) keep their own three tones, in walnut
			Planks = { Color3.fromRGB(102, 57, 33), Color3.fromRGB(110, 62, 36), Color3.fromRGB(118, 68, 40) },
			Body = { Material = Enum.Material.Wood, Color = Color3.fromRGB(76, 45, 28) },
			Corner = { Material = Enum.Material.Wood, Color = Color3.fromRGB(96, 60, 38) }, -- mid wood: only the hole is black
			Diamond = Color3.fromRGB(226, 216, 196), -- mother of pearl, a touch under the UI's cream
			DiamondSize = 0.08,
			DiamondThickness = 0.012, -- inlays nearly flush with the rail, not chips on it
			SidePocket = Color3.fromRGB(26, 18, 13), -- the side pockets' cups, dark leather
			Brass = { Material = Enum.Material.Metal, Color = Color3.fromRGB(140, 108, 62) }, -- antique: castings, collars, rings
			-- Brass strips on the corner blocks: off since the art director saw a loose L that stood past the rail (2026-12-27)
			Casting = { Enabled = false, Width = 0.22, Thickness = 0.03, Raise = 0.012 },
			-- The apron round the body under the rails: its boards' depth below the rails' foot, how far in from the
			-- rails' outer edge, and the bead moulding along its foot
			-- 0.62 and 0.4 left the legs stubby (2026-12-27): the rails already reach 0.6 under the felt
			Apron = { Depth = 0.25, Inset = 0.14, Thickness = 0.12, Bead = 0.08, BeadOut = 0.03 },
			ApronColor = Color3.fromRGB(58, 34, 21),
			BeadColor = Color3.fromRGB(104, 64, 40),
			-- A turned leg, top to bottom, in place of each block leg (which stays, unseen, for its collision): a square
			-- block, a brass collar, the upper column, a bulb (BulbShare of the way down from the collar to the foot), a
			-- long tapering lower column, and a foot with a brass ring. Diameters, then heights
			Leg = {
				Block = 0.7,
				BlockHeight = 0.22,
				Collar = 0.6,
				CollarHeight = 0.05,
				Column = 0.42,
				Bulb = 0.58,
				BulbShare = 0.42,
				Neck = 0.32,
				Foot = 0.5,
				FootHeight = 0.14,
				RingHeight = 0.04,
			},
			-- Soft contact shadow on the floor: layers by their inset from the table's outline (negative: past it)
			Shadow = {
				{ Inset = -0.3, Transparency = 0.92 },
				{ Inset = 0.4, Transparency = 0.8 },
				{ Inset = 1.4, Transparency = 0.7 },
			},
			ShadowColor = Color3.fromRGB(20, 14, 10),
			ShadowRaise = 0.014, -- over the floor, so they never share its plane
		},
		-- The deck and its furniture, by the model under Workspace.Rooftop and the part's name: a material and,
		-- optionally, a colour (a list of colours is picked from per part, so planks vary)
		Parts = {
			Deck = {
				-- Oak boards: WoodPlanks draws boards about a stud wide inside each 3-stud strip, so the strips' seams
				-- read as the occasional wider joint
				Plank = {
					Material = Enum.Material.WoodPlanks,
					Colors = {
						Color3.fromRGB(156, 118, 82),
						Color3.fromRGB(168, 128, 90),
						Color3.fromRGB(146, 108, 74),
					},
				},
				Decking = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(70, 50, 36) },
				-- Honed slate under the tables: calm enough that the tables read first (Limestone and Marble were too busy)
				Paver = { Material = Enum.Material.Slate, Color = Color3.fromRGB(94, 88, 82) }, -- about half the felt's brightness
				CourtBed = { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(64, 58, 52) },
				Inlay = { Material = Enum.Material.Metal, Color = Color3.fromRGB(150, 128, 96) },
			},
			Edge = {
				-- Slim bronze posts (0.35 read as black bars) and a faint reflection on the glass
				Post = { Material = Enum.Material.Metal, Color = Color3.fromRGB(62, 56, 50), Width = 0.2 },
				Glass = { Reflectance = 0.03, Transparency = 0.9 }, -- more reflectance turned the panes milky
				-- The tower's edge: a dim warm line, not a bright neon one
				Strip = { Color = Color3.fromRGB(150, 104, 62) },
				Handrail = { Material = Enum.Material.Metal, Color = Color3.fromRGB(150, 128, 96) },
				FasciaN = { Material = Enum.Material.Metal, Color = Color3.fromRGB(44, 42, 40) },
				FasciaS = { Material = Enum.Material.Metal, Color = Color3.fromRGB(44, 42, 40) },
				FasciaE = { Material = Enum.Material.Metal, Color = Color3.fromRGB(44, 42, 40) },
				FasciaW = { Material = Enum.Material.Metal, Color = Color3.fromRGB(44, 42, 40) },
			},
			Lobby = {
				-- The canopy's neon strip becomes a frosted diffuser washing the doors and the deck below
				CanopyGlow = {
					Material = Enum.Material.Glass,
					Color = Color3.fromRGB(246, 226, 196),
					Transparency = 0.3,
					Light = {
						Face = Enum.NormalId.Bottom,
						Brightness = 1.4,
						Range = 12,
						Angle = 150,
						Color = Color3.fromRGB(255, 214, 168),
						Shadows = false,
					},
				},
				Core = { Material = Enum.Material.Slate, Color = Color3.fromRGB(58, 56, 54) }, -- honed dark stone (Basalt read as rock)
				Plinth = { Material = Enum.Material.Limestone, Color = Color3.fromRGB(206, 196, 182) },
				Cap = { Material = Enum.Material.Metal, Color = Color3.fromRGB(150, 128, 96) },
				DoorFrame = { Material = Enum.Material.Metal, Color = Color3.fromRGB(150, 128, 96) },
				Seam = { Material = Enum.Material.Metal, Color = Color3.fromRGB(150, 128, 96) },
				Canopy = { Material = Enum.Material.Metal, Color = Color3.fromRGB(40, 38, 36) },
				CanopyPost = { Material = Enum.Material.Metal, Color = Color3.fromRGB(40, 38, 36) },
			},
			Lounge = {
				Seat = { Material = Enum.Material.Fabric, Color = Color3.fromRGB(214, 202, 182) },
				Back = { Material = Enum.Material.Fabric, Color = Color3.fromRGB(214, 202, 182) },
				Backrest = { Material = Enum.Material.Fabric, Color = Color3.fromRGB(214, 202, 182) },
				Mattress = { Material = Enum.Material.Fabric, Color = Color3.fromRGB(214, 202, 182) },
				Cushion = { Material = Enum.Material.Fabric, Color = Color3.fromRGB(62, 86, 82) },
				Pillow = { Material = Enum.Material.Fabric, Color = Color3.fromRGB(62, 86, 82) },
				Base = { Material = Enum.Material.Wood, Color = Color3.fromRGB(70, 44, 28) },
				ArmL = { Material = Enum.Material.Wood, Color = Color3.fromRGB(70, 44, 28) },
				ArmR = { Material = Enum.Material.Wood, Color = Color3.fromRGB(70, 44, 28) },
				Slat = { Material = Enum.Material.Wood, Color = Color3.fromRGB(96, 62, 40) },
				Frame = { Material = Enum.Material.Wood, Color = Color3.fromRGB(80, 50, 32) },
				Top = { Material = Enum.Material.Marble, Color = Color3.fromRGB(222, 216, 206) },
				HighTable = { Material = Enum.Material.Marble, Color = Color3.fromRGB(222, 216, 206) },
				Rim = { Material = Enum.Material.Metal, Color = Color3.fromRGB(150, 128, 96) },
				SideTable = { Material = Enum.Material.Metal, Color = Color3.fromRGB(150, 128, 96) },
				Head = { Material = Enum.Material.Metal, Color = Color3.fromRGB(150, 128, 96) },
				PergolaPost = { Material = Enum.Material.Metal, Color = Color3.fromRGB(40, 38, 36) },
				PergolaBeam = { Material = Enum.Material.Metal, Color = Color3.fromRGB(40, 38, 36) },
				Post = { Material = Enum.Material.Metal, Color = Color3.fromRGB(40, 38, 36) },
				Lens = { Material = Enum.Material.Metal, Color = Color3.fromRGB(40, 38, 36) },
				-- The fire tables' flame: a low, see-through ember glow with a small fire over it, not a solid yellow block
				Flame = {
					Material = Enum.Material.Neon,
					Color = Color3.fromRGB(255, 120, 48),
					Transparency = 0.45,
					Fire = {
						Size = 2.2,
						Heat = 4,
						Color = Color3.fromRGB(255, 150, 60),
						SecondaryColor = Color3.fromRGB(255, 90, 30),
					},
				},
			},
			Bar = {
				Counter = { Material = Enum.Material.Wood, Color = Color3.fromRGB(70, 42, 26) },
				BackBar = { Material = Enum.Material.Wood, Color = Color3.fromRGB(70, 42, 26) },
				CounterTop = { Material = Enum.Material.Marble, Color = Color3.fromRGB(226, 220, 210) },
				BackTop = { Material = Enum.Material.Marble, Color = Color3.fromRGB(226, 220, 210) },
				Shelf = { Material = Enum.Material.Wood, Color = Color3.fromRGB(80, 50, 32) },
				Canopy = { Material = Enum.Material.Metal, Color = Color3.fromRGB(40, 38, 36) },
				CanopyPost = { Material = Enum.Material.Metal, Color = Color3.fromRGB(40, 38, 36) },
				StoolPost = { Material = Enum.Material.Metal, Color = Color3.fromRGB(40, 38, 36) },
				StoolSeat = { Material = Enum.Material.Leather, Color = Color3.fromRGB(92, 56, 36) },
				Footrail = { Material = Enum.Material.Metal, Color = Color3.fromRGB(150, 128, 96) },
				EspressoBody = { Material = Enum.Material.Metal, Color = Color3.fromRGB(44, 42, 40) },
				EspressoTop = { Material = Enum.Material.Metal },
				EspressoTray = { Material = Enum.Material.Metal },
				EspressoHead = { Material = Enum.Material.Metal },
				Cord = { Material = Enum.Material.Metal },
			},
			Green = {
				Box = { Material = Enum.Material.Concrete, Color = Color3.fromRGB(196, 188, 176) }, -- cast-stone planters
				Soil = { Material = Enum.Material.Ground, Color = Color3.fromRGB(58, 42, 30) },
				Trunk = { Material = Enum.Material.Wood, Color = Color3.fromRGB(84, 60, 42) },
			},
		},
		-- The props (Client/PremiumProps): rounded foliage, bark, planters' copings, a needle garland, snow on leaves
		Props = {
			Leaf = {
				Material = Enum.Material.Grass,
				-- Tones low in a clump, then high in it (the sun's side)
				Dark = { Color3.fromRGB(46, 70, 36), Color3.fromRGB(54, 80, 40), Color3.fromRGB(62, 90, 44) },
				Light = { Color3.fromRGB(62, 92, 44), Color3.fromRGB(74, 104, 50), Color3.fromRGB(86, 114, 56) },
				PerStud = 5, -- shell balls per stud of the clump's width
				MinBalls = 7,
				MaxBalls = 24,
				Core = 0.72, -- the dark core's diameter, a share of the clump's smaller side
				Shell = 0.82, -- the shell's balls sit this share of the way out to the clump's edge
				Bottom = -0.55, -- how far under the middle the shell reaches (1 is the top)
				Jitter = 0.3,
				Sunlit = 0.25, -- shell balls above this height take the lighter tones
				Small = 0.24, -- the shell's balls, smallest and largest, shares of the width
				Large = 0.4,
				UpperCanopy = 10.8, -- a tree's canopy clumps above this height are its lighter, sunlit ones
			},
			Bark = {
				Material = Enum.Material.Wood,
				Color = Color3.fromRGB(78, 60, 46),
				Branch = 0.22,
				BranchDrop = 1.6, -- branches leave the trunk this far under its top
				BranchReach = 0.75, -- and reach this share of the way to their clump
				Flare = 1.5, -- the root flare's width, a share of the trunk's
			},
			Planter = {
				Coping = { Material = Enum.Material.Concrete, Color = Color3.fromRGB(206, 200, 190) },
				CopingOver = 0.14, -- past the box on every side
				CopingHeight = 0.16,
			},
			Bulb = 0.12, -- the railing's Christmas bulbs (Client/ChristmasDeck), 0.26 in the standard look
			-- The deck's fir (Client/WinterKit.fir), over Theme.Winter.Fir: finer branches in more tiers, a needle texture,
			-- darker natural greens, glass ornaments
			Fir = {
				-- Round 2 (art director, 2026-12-28): LeafyGrass over wide tier sheets read as a camouflage tarp; now many narrow
				-- separate branches in Grass, two greens round a darker core, glossy ornaments at the tips
				Material = Enum.Material.Grass,
				Greens = { Color3.fromRGB(47, 107, 58), Color3.fromRGB(63, 138, 76), Color3.fromRGB(40, 94, 51) },
				Core = Color3.fromRGB(31, 74, 42),
				Tiers = 12,
				BranchesLow = 22,
				BranchesHigh = 10,
				WidthShare = 0.34, -- each branch's share of its slot round the tier, so the dark core shows between them
				MinWidth = 0.35,
				SnowShare = 0, -- none: on a textured branch a snow strip reads as a white plank
				Ornaments = 34,
				OrnamentSize = { 0.35, 0.5 },
				Bulbs = 96,
				BulbSize = 0.2,
			},
			Garland = {
				Material = Enum.Material.Grass,
				Colors = { Color3.fromRGB(44, 78, 48), Color3.fromRGB(58, 94, 58), Color3.fromRGB(38, 68, 42) },
				Rope = 0.12,
				RopeStep = 1.6,
				Step = 0.28, -- a pair of tufts every this many studs
				Tuft = 0.3,
				TuftThickness = 0.12, -- each tuft is a little disc of needles, turned every which way
				Jitter = 0.1,
				Ornament = 0.2,
				OrnamentColor = Color3.fromRGB(142, 27, 34), -- deep red glass; amber ones read as oranges (art director)
				OrnamentMaterial = Enum.Material.Glass,
			},
			Snow = {
				Material = Enum.Material.Snow,
				Caps = 3, -- the uppermost balls of a clump that hold snow
				Lift = 0.62, -- the cap's centre over the ball's, a share of its radius
				Height = 0.32, -- the cap's thickness, a share of the radius
				Width = 0.7, -- its diameter, a share of the ball's
			},
		},
		-- The canopy over the court: slim dark steel columns at the aisles' crossings, girders along Z on them and a
		-- purlin along X over each row of tables, which carries that row's lights. Hidden on this screen in the
		-- top-down view and the shot camera, like the lodge's roof (Client/TopDownView). Heights over the floor
		Canopy = {
			Enabled = false, -- tried 2026-12-27: from the opening's last frame its grid caged all 12 tables
			Height = 17, -- the purlins' underside: over the table signs (Theme.TableSigns, about 11 up) and the jumps
			ColumnSize = 0.55,
			Girder = Vector2.new(0.4, 0.9), -- wide, deep
			Purlin = Vector2.new(0.3, 0.55),
			Color = Color3.fromRGB(36, 34, 32),
			Material = Enum.Material.Metal,
			ColumnsX = { -45, -15, 15, 45 }, -- the aisles between the columns of tables and the court's ends
			ColumnsZ = { -52, -26, 0, 26, 52 }, -- between the rows of tables and the court's edges
		},
		-- A linear light over each table, hung from its row's purlin on two rods: a dark bronze housing with a warm
		-- diffuser along its foot and a SurfaceLight shining down from it, in place of the deck's bare table light
		Fixture = {
			Length = 9,
			Width = 0.75,
			Height = 0.3,
			Above = 10.8, -- its foot over the felt's top: over the table sign and the Turn card
			Rod = 0.06,
			RodInset = 1.2, -- the rods this far in from the housing's ends
			Color = Color3.fromRGB(46, 38, 30),
			Diffuser = Color3.fromRGB(255, 226, 180),
			DiffuserTransparency = 0.2,
			Light = {
				Brightness = 3, -- the felt stays the brightest thing round the table without washing out
				Range = 18,
				Angle = 90, -- 70 left the felt's corners visibly darker
				Color = Color3.fromRGB(255, 228, 192),
				Shadows = true,
			},
		},
		-- The light, over each season's (Client/Season applies them on top of its own and puts them back with it).
		-- A low golden sun, a little more of the sky's bounce and a little reflection on the wood and stone; the felt
		-- is cloth, so it never shines
		-- The city over its season's palette (Client/City): glass that catches the sunset sky, and lit windows the size of
		-- one room's, warmer and more of them, in place of 4-stud bands
		City = {
			Reflectance = { Glass = 0.3, Metal = 0.12 } :: { [string]: number },
			LitWindow = Color3.fromRGB(240, 178, 112),
			LitWindowWidth = 1.8,
			LitWindowTall = 0.5,
			LitWindowMore = 2.2,
			LitWindowCap = 30,
		},
		-- The light, the same in both seasons: sunset at 18.0, picked on 2026-12-28 from five setups shot from the opening's
		-- last frame and the aisle (PoolHangout-Validation/env2-20261228/lighting): 16.8 washed the felt out under a flat
		-- blue sky, 17.6 kept the blue overhead, 17.85's haze hid the skyline and 18.4 (blue hour) lost the sun. At 18.0 the
		-- sun sits on the skyline, the haze turns the sky overhead a warm mauve, the city's windows glow, and the tables'
		-- own lights make the felt the brightest thing on the deck
		Light = (function()
			local sunset = {
				Lighting = {
					ClockTime = 18.0,
					Brightness = 2,
					EnvironmentDiffuseScale = 0.8,
					EnvironmentSpecularScale = 0.35,
					ShadowSoftness = 0.18,
					ExposureCompensation = 0.35,
					ColorShift_Top = Color3.fromRGB(255, 168, 104),
					OutdoorAmbient = Color3.fromRGB(128, 100, 112),
				},
				-- Round 2 (art director, 2026-12-28): a peach haze with a rose decay and less of it, so the skyline separates and
				-- the horizon holds a warm band (the first values read as mauve smog)
				Atmosphere = {
					Density = 0.28,
					Offset = 0.3,
					Haze = 1.3,
					Glare = 0.7,
					Color = Color3.fromRGB(255, 190, 140),
					Decay = Color3.fromRGB(170, 96, 112),
				},
				Sky = { SunAngularSize = 3.5 }, -- a smaller sun, so the disc stops being the focal point
				Clouds = { Color = Color3.fromRGB(226, 168, 158) },
				Bloom = { Intensity = 0.22, Size = 20, Threshold = 1.8 },
				Grade = {
					Brightness = 0,
					Contrast = 0.12,
					Saturation = 0.08,
					TintColor = Color3.fromRGB(255, 230, 210),
				},
			}
			return { Christmas = sunset, Standard = sunset }
		end)(),
	},

	-- The city's colors (Client/City), by style and tone. Glass towers in cool teals and blue-greys that catch the sky, offices
	-- in warm greys and sandstone, homes in brick and cream, the far city a hazy blue-grey that melts into the atmosphere.
	-- Round 2 (2026-12-12): the city stands backlit against the sunset, so every tone is about 30% darker than the sky
	-- behind it, spread over four families: dusty plum, brick, slate and a warm mid. Banded towers use two close greys.
	-- The hero buildings' facades (Client/Facade): frames, glass, storefronts and roofs, by facade style. Sizes in studs
	Facade = {
		Frame = {
			curtain = { Color3.fromRGB(46, 50, 58), Color3.fromRGB(72, 74, 80), Color3.fromRGB(96, 86, 74) },
			grid = {
				Color3.fromRGB(170, 162, 152),
				Color3.fromRGB(148, 142, 136),
				Color3.fromRGB(184, 172, 156),
				Color3.fromRGB(122, 120, 122),
			},
			brick = {
				Color3.fromRGB(135, 72, 58),
				Color3.fromRGB(110, 60, 50),
				Color3.fromRGB(150, 95, 72),
				Color3.fromRGB(124, 70, 58),
			},
			stone = { Color3.fromRGB(198, 186, 166), Color3.fromRGB(178, 166, 148), Color3.fromRGB(162, 152, 138) },
		} :: { [string]: { Color3 } },
		Glass = {
			curtain = {
				Color3.fromRGB(72, 92, 118),
				Color3.fromRGB(84, 98, 112),
				Color3.fromRGB(96, 90, 84),
				Color3.fromRGB(64, 84, 100),
			},
			grid = { Color3.fromRGB(44, 50, 58), Color3.fromRGB(54, 58, 64) },
			brick = { Color3.fromRGB(40, 44, 50), Color3.fromRGB(52, 50, 54) },
			stone = { Color3.fromRGB(42, 46, 52) },
		} :: { [string]: { Color3 } },
		-- Neon glows well past its color, so these sit darker than the light they show
		Lit = { Color3.fromRGB(214, 146, 92), Color3.fromRGB(226, 164, 112), Color3.fromRGB(200, 134, 84) },
		Sill = Color3.fromRGB(165, 145, 125),
		Rail = Color3.fromRGB(40, 42, 46),
		Plant = Color3.fromRGB(128, 124, 120),
		Louvre = Color3.fromRGB(92, 94, 98),
		Tank = Color3.fromRGB(110, 82, 58),
		-- The storefront storey: dark shop glass deep behind stone piers, a door in each bay and warm lit interiors in
		-- most, a rust sign band, canvas awnings
		StoreGlass = Color3.fromRGB(42, 46, 56),
		-- Neon, kept dim and pale: it glows well past its color and saturates it, so (118, 90, 64) and (88, 70, 46)
		-- read as orange boards from the street
		StoreGlow = Color3.fromRGB(70, 62, 48),
		StoreLitShare = 0.65,
		StoreDark = Color3.fromRGB(21, 19, 15), -- a lit shop's counter and mullion
		CounterHeight = 2.2,
		StoreMullion = 0.5,
		StoreLitHeight = 0.6, -- of the shop window's height
		Door = Color3.fromRGB(24, 24, 28),
		DoorWidth = 3.2,
		DoorHeight = 7.5,
		DoorProud = 0.3,
		SignBand = Color3.fromRGB(106, 46, 30),
		StorePier = Color3.fromRGB(168, 156, 140),
		Awnings = {
			Color3.fromRGB(128, 36, 36),
			Color3.fromRGB(36, 74, 52),
			Color3.fromRGB(40, 50, 84),
			Color3.fromRGB(196, 176, 140),
		},
		StoreHeight = 14,
		StoreInset = 1.2, -- the storefront glass sits this much deeper than the windows above
		PierProud = 0.2, -- piers stand this far past the spandrels, so no two faces share a plane
		StoreBay = 11,
		AwningShare = 0.55,
		AwningTilt = 22, -- degrees down from level
		AwningDepth = 4.5,
		Parapet = 3.5,
		ScreenWall = 7, -- a glass tower's parapet: its glass carried up past the roof
		MastHeight = 260, -- studs above the street a roof needs for masts
		-- Lit windows: this share of them, in runs of 2 to 5 bays (one panel a run), each LitHeight of its window's
		-- height, at most LitMax runs a section
		LitShare = 0.15,
		LitRunAverage = 3.5,
		LitHeight = 0.7,
		LitMax = 70,
		-- Glass towers: the core in CurtainTints stacked tints, lifting toward CurtainTop by CurtainLift at the top, a
		-- dark band at the floors
		CurtainTints = 3,
		CurtainTop = Color3.fromRGB(150, 170, 192),
		CurtainLift = 0.25,
		CurtainSpandrel = Color3.fromRGB(50, 55, 65),
		-- Fine detail, shown close up only (Client/CityLOD): a glass tower's band at every storey and its mullions, and
		-- brick and stone sills, in studs
		FineSpandrel = 0.6,
		FineMullion = 0.35,
		MullionSpacing = 5,
		FineSill = 0.3,
		StoneMaxHeight = 170, -- offices and homes up to this tall may be older stone buildings
		StoneShare = 0.55,
		RoundShare = 0.35, -- glass and brick towers with rounded corners
		RoundCorner = 0.12, -- a rounded corner's radius, as a share of the narrower side
		BalconyShare = 0.6,
	},

	-- The street kit (Client/Street)
	Street = {
		Line = 0.4, -- road paint's width: the thinnest part, so it sets how near the camera must be to show it
		Pole = 0.6, -- lamp and signal poles
		StopLine = 1.2,
		CentreLine = Color3.fromRGB(214, 172, 74),
		LaneLine = Color3.fromRGB(226, 220, 206),
		Manhole = Color3.fromRGB(58, 56, 54),
		Metal = Color3.fromRGB(44, 48, 50), -- poles, lamp heads, shelters and bench legs
		LampGlow = Color3.fromRGB(230, 176, 112),
		TreeGrate = Color3.fromRGB(40, 40, 40),
		Bark = Color3.fromRGB(70, 56, 46),
		Wood = Color3.fromRGB(120, 86, 58),
		ShelterGlass = Color3.fromRGB(120, 140, 150),
		Poster = Color3.fromRGB(210, 196, 170),
		Bollard = Color3.fromRGB(52, 52, 54),
		SignalHousing = Color3.fromRGB(34, 36, 36),
		SignalOff = Color3.fromRGB(46, 44, 40),
		SignalGreen = Color3.fromRGB(96, 200, 130),
		Wreath = Color3.fromRGB(46, 84, 52),
		Bow = Color3.fromRGB(170, 40, 40),
		FairyLight = Color3.fromRGB(240, 196, 130),
		GarlandColors = {
			Color3.fromRGB(255, 196, 106),
			Color3.fromRGB(184, 50, 42),
		},
		Snow = Color3.fromRGB(236, 232, 228),
		WheelTrack = Color3.fromRGB(69, 69, 78), -- worn, wetter tracks in each lane, in winter
		Slush = Color3.fromRGB(142, 138, 136), -- grey slush along the kerbs
	},
	City = {
		Glass = {
			Color3.fromRGB(76, 85, 102), -- slate #4C5566
			Color3.fromRGB(90, 67, 82), -- dusty plum #5A4352
			Color3.fromRGB(88, 74, 64), -- bronze glass
			Color3.fromRGB(58, 70, 84),
		},
		Office = {
			Color3.fromRGB(112, 104, 100), -- the banded style: mid grey against DarkBand's dark grey
			Color3.fromRGB(90, 67, 82), -- dusty plum
			Color3.fromRGB(124, 108, 94), -- warm mid
			Color3.fromRGB(84, 90, 104), -- slate
		},
		Residential = {
			Color3.fromRGB(138, 80, 64), -- brick #8A5040
			Color3.fromRGB(124, 108, 94), -- warm mid
			Color3.fromRGB(104, 78, 70),
			Color3.fromRGB(100, 72, 84), -- plum
		},
		Deco = {
			Color3.fromRGB(140, 122, 102),
			Color3.fromRGB(122, 106, 92),
			Color3.fromRGB(150, 132, 110),
			Color3.fromRGB(110, 96, 90),
		},
		Round = {
			Color3.fromRGB(62, 76, 90),
			Color3.fromRGB(84, 88, 100),
			Color3.fromRGB(70, 80, 90),
			Color3.fromRGB(52, 62, 76),
		},
		Band = Color3.fromRGB(122, 118, 116), -- floor slabs on glass towers and balconies: a mid grey, never cream
		DarkBand = Color3.fromRGB(70, 70, 76), -- window ribbons on offices and homes: dark grey, close to the walls
		Fin = Color3.fromRGB(50, 52, 58),
		Roof = Color3.fromRGB(76, 74, 78),
		Machine = Color3.fromRGB(112, 110, 110),
		LitWindow = Color3.fromRGB(255, 214, 150),
		Beacon = Color3.fromRGB(255, 60, 50),
		-- Darker than before but still lighter than the near city, so the layers read
		Far = { Color3.fromRGB(100, 96, 114), Color3.fromRGB(110, 104, 120), Color3.fromRGB(94, 92, 110) },
		Horizon = Color3.fromRGB(118, 110, 132),
		Tower = Color3.fromRGB(64, 92, 106), -- our tower's glass
		TowerBand = Color3.fromRGB(196, 188, 176),
		Street = Color3.fromRGB(58, 58, 62),
		Ground = Color3.fromRGB(134, 128, 122), -- the city floor between and past the streets
		Sidewalk = Color3.fromRGB(150, 144, 136),
		Plaza = Color3.fromRGB(170, 160, 146),
		Lane = Color3.fromRGB(226, 220, 200),
		CentreLine = Color3.fromRGB(226, 186, 70),
		Park = Color3.fromRGB(78, 110, 62),
		StreetLight = Color3.fromRGB(255, 220, 160),
		-- How shiny each material's merged city is (Client/City's unions): glass catches a little of the sky, the rest is
		-- matte. A material not listed has none
		Reflectance = { Glass = 0.18, Metal = 0.04 } :: { [string]: number },
		Cars = {
			Color3.fromRGB(210, 210, 214),
			Color3.fromRGB(30, 32, 36),
			Color3.fromRGB(160, 40, 40),
			Color3.fromRGB(40, 70, 130),
			Color3.fromRGB(230, 190, 40), -- taxis
			Color3.fromRGB(120, 124, 128),
			Color3.fromRGB(230, 190, 40),
			Color3.fromRGB(70, 110, 80),
		},
		CarGlass = Color3.fromRGB(34, 40, 48),
		Headlight = Color3.fromRGB(255, 236, 200),
		TailLight = Color3.fromRGB(220, 40, 40),
		-- A car's build (Client/CityLife), in studs
		Car = {
			Clearance = 0.9, -- the body's underside above the street
			CabinHeight = 1.5,
			RoofThickness = 0.25,
			BandHeight = 1.5, -- a van or bus's band of windows
			Wheel = 2,
			WheelWidth = 0.9,
			Tyre = Color3.fromRGB(28, 28, 30),
			Trim = Color3.fromRGB(46, 48, 52),
			HeadlightOff = Color3.fromRGB(196, 196, 186),
			TailLightOff = Color3.fromRGB(110, 30, 30),
		},
		Bird = Color3.fromRGB(40, 36, 40),
		Plane = Color3.fromRGB(220, 222, 228),
		WingFlapsPerSecond = 3.2,
		WingAngle = 35, -- degrees each way
		BeaconBlinkSeconds = 1.6,
	},

	-- The table's parts (Server/TableBuilder), matte SmoothPlastic. Sizes are studs; none of them is a physics surface
	-- (the physics never reads parts). The first block is today's look on every table; Prototype is step 2b's look,
	-- built on one table only (tools/BuildTable's prototype option) until Daniel approves it.
	Table = {
		Felt = Color3.fromRGB(50, 122, 76),
		Cushion = Color3.fromRGB(34, 88, 52),
		Wood = Color3.fromRGB(122, 70, 40), -- painted reddish-brown, darker than the honey floor planks
		Body = Color3.fromRGB(86, 50, 30),
		Diamond = Color3.fromRGB(246, 239, 224), -- the HUD's cream
		Black = Color3.fromRGB(20, 16, 14),
		Prototype = {
			-- Rails: three painted planks along each rail in close tones, thin seams of darker wood between them,
			-- ending short of each side pocket so the same darker wood rings the hole like a pocket surround
			Planks = { Color3.fromRGB(122, 70, 40), Color3.fromRGB(132, 77, 45), Color3.fromRGB(114, 65, 37) },
			PlankSeam = 0.03, -- the gap between planks
			PlankRaise = 0.03, -- planks stand this far over the rail, so their tops never share its face
			SideCollar = 0.14, -- how far past a side pocket's hole the planks stop
			-- Corner blocks, the rail under the planks and the side-pocket surrounds: a mid-dark wood, well above the
			-- pocket's black, so only the hole reads black (the art director: #462819 swallowed the holes)
			Corner = Color3.fromRGB(92, 52, 32),
			PocketCup = Color3.fromRGB(42, 24, 16), -- the side pockets' cups under the rail, in shade rather than black
			-- The felt's head line (the break's cue ball sits on it) and foot spot (the rack's apex), a little lighter
			Marking = Color3.fromRGB(74, 148, 100),
			HeadLineWidth = 0.035,
			FootSpotRadius = 0.18,
			-- Apron: a deeper body under the rails with a lighter trim band along its foot
			ApronDepth = 1.0, -- the body's bottom, this far under the felt's top (1.25 read as a heavy slab)
			Trim = Color3.fromRGB(140, 84, 50),
			TrimHeight = 0.14,
			TrimOut = 0.05, -- how far the trim stands proud of the body
			-- Legs: a plain square column on a wider foot block (three stacked steps read as stairs)
			Leg = Color3.fromRGB(74, 40, 22),
			LegWidth = 0.7,
			FootWidth = 1.0,
			FootHeight = 0.3,
			-- A soft shadow on the floor under the table, in two see-through layers so its edge fades: the inner one
			-- inset from the table's outline, the outer one reaching past it
			ShadowColor = Color3.fromRGB(42, 24, 16),
			ShadowInset = 0.35, -- the inner layer, this far inside the outline...
			ShadowInnerTransparency = 0.7,
			ShadowOuterGrow = 0.3, -- ...the outer, this far outside it
			ShadowOuterTransparency = 0.85,
		},
	},

	-- The hit effects on the table (Effects.luau). Sizes, distances and heights are in ball radii, so they scale
	-- with the table; heights are above the felt and stay under the cue's (Config.Aim.CueHeight).
	Effects = {
		SparkShare = 0.5, -- ball and rail hits softer than this share of full-power speed get no sparks
		SparkMinCount = 3, -- ball-hit sparks at SparkShare...
		SparkMaxCount = 5, -- ...up to a full-power hit
		SparkRailMinCount = 4, -- rail hits never get fewer
		-- A hit faster than full power is the break (it leaves at Config.Physics.BreakPower): more, bigger sparks
		SparkBreakCount = 6,
		SparkColors = { ACCENT, CREAM }, -- taken in turn, so each burst mixes gold and cream
		SparkOutlineColor = INK, -- a block just under each spark, so they read on the white and yellow balls
		-- Squat blocks, never longer than 2:1. A ball width is 2 ball radii.
		SparkLength = 0.9,
		SparkThickness = 0.5, -- across and tall
		-- The break's: about 10 px across and 18 px long from the top-down view at 1080p (78 px a stud), BUILD_PLAN 2b
		-- (were 1.4 and 0.8: 24 × 14 px)
		SparkBreakLength = 1.05,
		SparkBreakThickness = 0.6,
		SparkOutline = 0.12, -- the ink edge round each spark, about 2 px from the top-down view at 1080p
		SparkHeight = 1, -- where they start: ball center height
		SparkRise = 0.8, -- how much higher they end
		SparkReach = 2.4, -- how far they fly
		SparkBreakReach = 4,
		-- Degrees off the line between the two balls: sparks squirt out sideways from where they touch, clear of both
		BallSprayMin = 55,
		BallSprayMax = 125,
		-- Degrees off the line straight out from the cushion: sparks squirt along it, clear of the ball
		RailSprayMin = 35,
		RailSprayMax = 85,
		SparkSeconds = 0.25,
		-- The ring that pops out round a pocket a ball drops into: it grows and thins as it fades, never holding still
		PopColor = CREAM, -- never gold, so it isn't mistaken for the called-pocket ring
		PopStartScale = 1, -- times the pocket's mouth...
		PopEndScale = 1.7, -- ...growing to this
		PopLineStart = 5, -- screen pixels across its line...
		PopLineEnd = 1, -- ...thinning to this
		PopHeight = 1.8, -- just over the corner plates, so they never cover it
		PopTransparency = 0.1, -- at the start; it fades to nothing
		PopSeconds = 0.25,
		-- Your balls for the whole game, once your side has a group (then the 8 once it's cleared): a thin flat ring on the
		-- felt round each, in soft green (a frozen ball's ring is icy blue and tints the ball too), with no light on it.
		-- Your screen only
		OwnRingDiameter = 2.9, -- across its outer edge, in ball radii: its inside edge about 1.15 radii from the center
		OwnRingThickness = 0.3, -- its line (0.2 was too faint to find from the top-down view)
		OwnRingHeight = 0.08, -- just over the felt and the ball's shadow, under the turn-start ring
		OwnRingTransparency = 0, -- solid, with a crisp edge: flat paint, never a glow
		OwnRingPixels = 120, -- canvas pixels a ball radius, so its edge stays sharp up close in the shot camera
		-- Everyone playing at a table, on every screen: a flat ring on the floor round their feet in their side's color
		-- (Kit Red for A, Kit Blue for B; FeetRings). Studs, since it's sized to a character, not a ball
		FeetRingDiameter = 3.2, -- across its outer edge: just wider than an R6 character's stance
		FeetRingThickness = 0.2, -- its line
		FeetRingTransparency = 0.15,
		FeetRingPixels = 40, -- canvas pixels a stud, so its edge stays sharp
		FeetRingLift = 0.03, -- over the floor, so it never flickers into the planks
		FeetRingReach = 8, -- how far under a character's root to look for the floor
		-- Your balls when your turn starts: a flat ring on the felt round each, that grows and fades out once. It
		-- follows its ball if you shoot before it's done and goes when the ball drops; the balls keep their own colors
		PulseSeconds = 2,
		PulseColor = ACCENT, -- flat sunny gold, with no light on it
		PulseDiameter = 3.6, -- across its outer edge: 1.8 ball widths...
		PulseGrow = 1.6, -- ...growing to this many times that
		PulseThickness = 0.5, -- its line, a quarter of a ball width
		PulseHeight = 0.1, -- just over the felt and the balls' shadows, under the balls' middles
		PulseTransparency = 0, -- at the start; it fades to nothing
		-- Blast Ball going off: a ring out to the blast's reach, and the break's big sparks all round
		BurstColor = ORANGE, -- like the aim indicator's ring that showed where it would reach
		BurstLine = 1, -- its line at the start, in ball radii...
		BurstLineEnd = 0.1, -- ...thinning to this
		BurstHeight = 0.12,
		BurstSeconds = 0.3,
		BurstSparks = 8,
		-- Power Shot's flames behind the cue ball: chunky blocks that shrink as they rise
		FlameColors = { ORANGE, ACCENT },
		FlameSize = 1.1,
		FlameHeight = 0.7,
		FlameRise = 0.9,
		FlameSeconds = 0.25,
		FlameGap = 2, -- one every this many ball radii it rolls...
		FlameSpeed = 30, -- ...while it goes at least this many ball radii a second
		-- The most effect parts alive at once, so a full-power break stays cheap on phones: 18 outlined sparks, the
		-- break's first three bursts. Uncapped, a full-power break would reach about 100
		MaxParts = 36,
	},

	-- Game feel (Client/FeelDraw on the table, Client/GameFeel on the screen; numbers in Client/FeelMaths): a puff at
	-- the cue strike, a shockwave for Power Shot past 100%, a wide ring at the rack on the break, a gold burst from the
	-- pocket of a legal 8, each ability's own look as it's used, placed, hit and removed, a red edge pulse on a foul,
	-- and a short celebration on the winner's screen (a calm one for the loser). Every piece is short-lived, sits off the
	-- felt's play or under the screen's aim line (drawn over the world), never over the cue ball, and is capped by
	-- Client/EffectLevel: pieces per burst, effects at once, glow (Neon) only with light accents, flashes at most its
	-- rate a second, camera shakes only with camera emphasis. Sizes in ball radii, heights above the felt; screen sizes
	-- in pixels at 1080p.
	Feel = {
		SoftestStrike = 0.15, -- strikes softer than this share of full power get no puff
		BigMargin = 0.05, -- past full power by more than this is a Power Shot strike (or the break)
		PieceSeconds = 0.35, -- the default life of a flying piece
		-- The cue strike: a few cream puffs from behind the cue ball, back along the cue, never over the ball
		Puff = CREAM,
		PuffPieces = { 2, 5 }, -- at the softest strike, up to full power
		PuffSize = 0.35,
		PuffFrom = 1.3, -- from this far behind the ball's middle...
		PuffReach = 1.6, -- ...flying this much further back
		PuffSpread = 40, -- degrees either side of straight back
		PuffHeight = 0.6,
		PuffSeconds = 0.2,
		-- Power Shot past 100%: a flat orange shockwave out from the cue ball as it's struck, and its flames closer
		-- together and bigger (Effects.flame)
		Wave = ORANGE,
		WaveFrom = 2.4, -- across, in ball radii: clear of the ball
		WaveTo = 10,
		WaveLine = 0.5,
		WaveHeight = 0.06,
		WaveSeconds = 0.35,
		PowerFlameGap = 1.2, -- ball radii between flames past 100% (Effects.FlameGap otherwise)
		PowerFlameScale = 1.4,
		-- The break: a wide cream ring out from the rack where the cue ball first hits it, and more sparks
		BreakRing = CREAM,
		BreakFrom = 3,
		BreakTo = 16,
		BreakLine = 0.6,
		BreakSeconds = 0.45,
		BreakSparks = 10,
		-- The legal 8: gold rays and a ring out of its pocket, over the rails and the plates, not across the felt
		Gold = ACCENT,
		GoldRays = 10,
		GoldRayLength = 3.2,
		GoldRayWidth = 0.35,
		GoldRingTo = 3, -- times the pocket's mouth
		GoldHeight = 1.9, -- over the corner plates
		GoldSeconds = 0.6,
		-- Along the cushion tops, outside the felt: an ability's use, a parry. A bright band on each rail, pieces running
		-- round them, or embers rising off them, in the ability's own colour (Items)
		RailHeight = 1.75,
		RailOut = 0.7, -- out from the felt's edge, over the cushion
		RailLine = 0.3,
		RailTransparency = 0.2,
		RailSeconds = 0.4,
		TwinGap = 0.16, -- 200% Shot's second band
		OrbitPieces = 6,
		OrbitSize = 0.5,
		OrbitSeconds = 0.7, -- once round the table
		EmberPieces = 12,
		EmberSize = 0.3,
		EmberRise = 2.2,
		EmberSeconds = 0.55,
		-- Each ability: its colour (a Theme.ItemIcons name, its icon's), what plays as it's used (`Use`: a rail band
		-- "flash", "twin" bands, "embers", an "orbit" round the rails, a "split" from both ends; none for those placed on
		-- the table, which play `Place` there instead), as it's placed and as it goes (`Gone`)
		Items = {
			powerShot = { Color = "Flame", Use = "embers" },
			blastBall = { Color = "Burst", Use = "flash" },
			freeze = { Color = "Ice", Place = "crystals", Gone = "shatter" },
			oilSlick = { Color = "OilEdge", Place = "ripple", Gone = "evaporate" },
			pocketBlock = { Color = "Lid", Place = "slam", Gone = "lift" },
			springPad = { Color = "Spring", Place = "sparkle", Gone = "dust" },
			barriers = { Color = "Wall", Place = "dust", Gone = "dust" },
			vortex = { Color = "Swirl", Place = "swirl", Gone = "unwind" },
			freezeSpace = { Color = "IcePatch", Place = "crystals", Gone = "shatter" },
			shot200 = { Color = "Double", Use = "twin" },
			bombBall = { Color = "BombFuse", Use = "embers" },
			infiniteSpin = { Color = "Orbit", Use = "orbit" },
			parry = { Color = "Shield", Use = "flash" },
			ratio = { Color = "SplitMark", Use = "split" },
		} :: { [string]: { Color: string, Use: string?, Place: string?, Gone: string? } },
		-- Placed and gone, round the spot: crystals or shards flying out from just clear of it, a glossy ripple, a lid
		-- slamming down, sparkles, dust, a swirl closing in or opening out
		Crystal = Color3.fromRGB(214, 240, 255),
		CrystalPieces = 8,
		CrystalSize = 0.35,
		CrystalFrom = 1.6, -- ball radii from the middle: clear of the ball
		CrystalReach = 2.4,
		CrystalSeconds = 0.45,
		Ripple = CREAM,
		RippleRings = 2,
		RippleGap = 0.15,
		RippleLine = 0.18,
		RippleTransparency = 0.3,
		RippleHeight = 0.02, -- just over the oil, under the balls
		RippleSeconds = 0.6,
		SlamDrop = 3, -- the lid falls from this high
		SlamSeconds = 0.16,
		SlamShake = 3, -- pixels, at that table, with camera emphasis
		Dust = CREAM,
		DustPieces = 6,
		DustSize = 0.3,
		DustSeconds = 0.35,
		SwirlPieces = 8,
		SwirlSeconds = 0.6,
		SwirlSize = 0.35,
		-- Ability hits on pads and barriers: a ring off the spot in its colour
		ImpactLine = 0.3,
		ImpactTo = 4,
		ImpactSeconds = 0.3,
		-- A blast: a second, thinner cream shockwave just behind Effects.burst's orange ring
		BlastEcho = CREAM,
		BlastEchoDelay = 0.06,
		-- A parry: the rails flash in the shield's colour, and a small shake
		ParryShake = 3,
		-- A foul, on the players' screens at that table: a brief red pulse at the screen's edges, never a full flash
		Foul = Color3.fromRGB(237, 16, 93), -- the kit's side red
		FoulEdge = 0.07, -- of the screen's height, fading inward
		FoulPeak = 0.55, -- transparency at its strongest
		FoulSeconds = 0.5,
		-- The match's end, on its players' screens, under the end screen's card: confetti falling for the winners, a few
		-- slow motes rising for the others; with Reduced motion only a soft glow at the edges
		WinColors = { ACCENT, CREAM, KIT_MINT_BRIGHT },
		WinPieces = 36,
		WinSize = 12,
		WinSeconds = 1.6,
		WinFall = 0.7, -- of the screen's height
		LoseColor = CREAM,
		LosePieces = 10,
		LoseSize = 8,
		LoseSeconds = 1.8,
		LoseTransparency = 0.6,
		GlowSeconds = 0.8, -- Reduced motion's edge glow
		-- The feel screen: under the HUD (default 0) and the end screen, so the foul band never covers the top bar, the
		-- meter or the controls column (REVIEW-U19 #9)
		DisplayOrder = -1,
		-- A table's effects play on this screen only at the player's own table or within this many studs of the camera
		-- (tables are 26 apart): far ones never take this screen's effect slots (REVIEW-U19 #1)
		NearDistance = 40,
		-- How a watcher's result banner ends for a legal 8 (Server/Match's eightPotted reason), for their gold burst
		EightWords = "sank the 8 in the called pocket",
	},

	-- Client/GameEvents: the least time, in seconds, between two events of one kind on one table, so a break's
	-- dozens of clicks reach listeners as a readable few (docs/GAME_EVENTS.md)
	GameEvents = {
		MinGap = { ballHit = 0.03, cushion = 0.03 } :: { [string]: number },
	},

	-- Item effects on the table (ItemEffects), on every screen. Sizes and heights are
	-- in ball radii, heights above the felt; the oil patch's size comes from Config and the lid's span from the pocket
	ItemEffects = {
		SplitHalfTransparency = 0.35, -- Ratio's split (development): the temporary half, a see-through copy of the marked ball
		Frozen = ICE, -- a flat icy ring on the felt round a frozen ball...
		FrozenDiameter = 3, -- ...across its outer edge, hugging the ball...
		FrozenThickness = 0.45, -- ...its line...
		FrozenHeight = 0.1, -- ...just over the felt and the ball's shadow, like the turn-start ring
		FrozenFill = 0.7, -- and an icy tint and outline on the ball itself, the tint this see-through so its color reads
		Shard = Color3.fromRGB(214, 240, 255), -- pale ice shards standing out of the ring...
		FrozenShards = 6, -- ...this many...
		ShardLength = 0.9, -- ...every other one shorter...
		ShardShort = 0.6,
		ShardWidth = 0.35,
		ShardHeight = 0.25,
		Oil = Color3.fromRGB(28, 29, 38), -- a cool near-black puddle on the felt (brown read as a burn)...
		OilTransparency = 0.12, -- ...nearly solid...
		OilEdge = Color3.fromRGB(86, 90, 110), -- ...with a crisp, cooler edge...
		OilEdgeThickness = 0.12,
		OilEdgeTransparency = 0,
		OilShine = CREAM, -- ...a cream light along its upper rim, and two glints
		OilShineTransparency = 0.35,
		OilRim = 0.86, -- the rim light's ring, as a share of the puddle
		OilRimThickness = 0.16,
		OilGlints = {
			{ X = 0.33, Y = 0.3, Width = 0.2, Height = 0.07, Turn = -42 },
			{ X = 0.7, Y = 0.72, Width = 0.07, Height = 0.04, Turn = -42 },
		},
		OilHeight = 0.01, -- just over the felt, under the balls' shadows
		Lid = ACCENT, -- a gold slab across a blocked pocket's mouth, from jaw to jaw...
		LidDepth = 1, -- ...reaching back into the pocket this many times its width, so it covers the hole...
		LidTop = 1.2, -- ...up to under the cushions' tops, so the cushions and plates trim it to the pocket's opening...
		LidEdgeColor = INK, -- ...with a thin ink edge where it meets the felt
		LidEdge = 0.15,
		-- ...under a round lid over the hole, with an ink edge (LidEdge) and an ink bar across it, like a closed sign
		LidOver = 0.1, -- past the pocket's own radius
		LidThickness = 0.2,
		LidHeight = 1.85, -- its middle: just over the corner plates (1.68), under a ball's top
		LidBarLength = 0.6, -- the bar, as a share of the lid's width...
		LidBarWidth = 0.55, -- ...and across, in ball radii
	},

	-- Screen shake on big hits (Shake), behind the Screen shake setting, never with Reduced motion. Pixels on a
	-- 1080-pixel-high screen; shares are of a normal full-power hit (docs/STYLE.md: Timings)
	Shake = {
		FromShare = 0.6, -- ball hits and rail bounces from this hard...
		Least = 2, -- ...shake this much...
		Hard = 4, -- ...up to this at full power...
		Most = 10, -- ...and on up to this...
		MostShare = 2.5, -- ...at the break's (Config.Physics.BreakPower)
		Blast = 10, -- Blast Ball going off
		Seconds = 0.2, -- fading out over this
		Turns = 3, -- how many times it swings
	},

	-- The storyboard abilities in development (Config.Abilities): FUNCTIONAL looks only, so they can be tested. The final
	-- art comes later (docs/VISUAL_HANDOFF.md); every size here is in ball radii unless it says otherwise.
	AbilityLooks = {
		-- The use animation: a slim bar over the ability squares that fills while the shot clock is stopped
		UseBarWidth = 260, -- px at 1080p
		UseBarHeight = 10,
		UseBarFill = KIT_MINT_BRIGHT,
		UseBarBack = KIT_DARK,
		UseTextSize = 24,
		UseText = CREAM, -- the ability's name over the bar, with an ink outline so it reads over the rail and the felt
		UseTextStroke = INK,
		UseRise = 34, -- px above the ability squares' top
		-- The placement preview: a see-through outline the pad's size on the nearest cushion
		Preview = Color3.fromRGB(255, 255, 255),
		PreviewBad = RED,
		PreviewTransparency = 0.45,
		PreviewHeight = 1.5, -- standing a little above the cushion's top, so it reads from straight above
		WhyTextSize = 16,
		-- The pad on the cushion
		Pad = ACCENT,
		PadFace = CREAM,
		PadHeight = 1.5,
		-- How far the pad (and its preview) reaches into the table past the cushion's face, and back over the cushion's
		-- top: looks only, the physics is the cushion line itself (Config.Abilities.SpringPad)
		PadInward = 0.15,
		PadOutward = 1.2,
		PadFaceDepth = 0.12, -- the cream strike face on its table side
		Crack = INK, -- dark lines across it after its first hit
		CrackWidth = 0.08,
		-- The spring: pops out of the pad on every hit, then settles back
		Spring = Color3.fromRGB(190, 190, 200),
		SpringReach = 1.4, -- how far it reaches out of the pad
		SpringWidth = 0.5,
		SpringOutSeconds = 0.06,
		SpringBackSeconds = 0.3,
		-- Breaking: chips fly off and fade, and the pad fades away
		Chips = 7,
		ChipSize = 0.3,
		ChipFlight = 2.5, -- how far a chip flies
		BreakSeconds = 0.6,
		-- Placing: rings that grow and fade from the pad
		Ring = ACCENT,
		RingCount = 2,
		RingGrow = 3,
		RingSeconds = 0.6,
		RingThickness = 0.1,
		-- The other placements (development; functional placeholders for the visual pass, docs/VISUAL_HANDOFF.md).
		-- Barrier: a cream block on the felt with an ink base, cracked after its first hit; heights in ball radii
		Barrier = CREAM,
		BarrierEdge = INK,
		BarrierHeight = 1.6,
		-- Vortex: a violet disc with a slowly turning swirl; Freeze Space: a pale icy disc
		Vortex = Color3.fromRGB(110, 70, 170),
		VortexTransparency = 0.55,
		VortexSwirl = CREAM,
		VortexSwirlTransparency = 0.5,
		VortexTurnSeconds = 4,
		Space = ICE,
		SpaceTransparency = 0.6,
		AreaEdge = CREAM,
		AreaEdgeTransparency = 0.35,
		AreaEdgeThickness = 0.12, -- ball radii
		AreaHeight = 0.012, -- just over the felt, over an oil patch
	},

	-- By ball id. Each stripe shares its solid's color.
	BallColors = {
		[0] = BALL_CREAM,
		[1] = YELLOW,
		[2] = BLUE,
		[3] = RED,
		[4] = PURPLE,
		[5] = ORANGE,
		[6] = GREEN,
		[7] = MAROON,
		[8] = BALL_INK,
		[9] = YELLOW,
		[10] = BLUE,
		[11] = RED,
		[12] = PURPLE,
		[13] = ORANGE,
		[14] = GREEN,
		[15] = MAROON,
	} :: { [number]: Color3 },

	-- The shooter's ready-to-shoot R6 pose (ShotPose), in degrees at the full pose
	Pose = {
		Lean = 35, -- the body tips forward over the table from the hips; the legs stay upright
		BackArm = 60, -- the back (right) arm drawn back and down, as if holding a cue
		FrontArm = 80, -- the front (left) arm reaching forward along the felt
		Head = 20, -- the head tilts up a little, to look along the shot
		EaseSeconds = 0.25, -- into and out of the pose
		StillSpeed = 1, -- studs/s: slower than this counts as standing still
		OnTableSeeThrough = 0.6, -- a shooter standing on top of the table is this see-through (40% opaque)...
		OnTableAccessories = 1, -- ...with their accessories (hair, hats, wings) this see-through: hidden
		-- In the top-down view, that screen's own character, and anyone else standing on a table, is this see-through,
		-- hidden whole with the face and accessories, so nothing covers the balls
		TopDownHidden = 1,
	},

	-- Cosmetics' looks (Shared/Progress/Cosmetics' `look` keys), drawn by Client/CosmeticLooks. Every entry is a working
	-- placeholder for the art pass (docs/VISUAL_HANDOFF.md): replace a look here and every owner sees the new one.
	Cosmetics = {
		-- The 3D preview (Client/CosmeticPreview) framed per kind so the item fills its square (U27): the camera's
		-- distance in studs at a 40° field of view (it sees about 0.73 of the distance across), and the cue's tilt, so
		-- it lies along the diagonal at about 80% of it
		Preview = {
			FieldOfView = 40,
			Distance = { cue = 6.0, balls = 6.4, effect = 6.6, victory = 9, emote = 9 },
			-- (cue 7.3 → 6.0, U36: a 6-stud cue at 45° still fits the frame, about 22% bigger, so a pale cue is more than a thin line)
			DefaultDistance = 9,
			CueTilt = 45, -- degrees from level
			Sway = 0.35, -- radians a cue or a shot effect sways each way (they never turn round)
		},
		-- Cues: colors for the cue template's named pieces (Client/Cue), shaft, grip and ferrule; the tip stays dark so
		-- the strike point always reads. `Glow` adds a soft light along the shaft; `Shift` cycles the shaft's color
		Cues = {
			cueClassic = {},
			cueMaple = {
				Shaft = Color3.fromRGB(232, 205, 160),
				Grip = Color3.fromRGB(245, 238, 220),
				End = Color3.fromRGB(255, 254, 237),
			},
			cueMint = {
				Shaft = Color3.fromRGB(120, 220, 190),
				Grip = Color3.fromRGB(250, 250, 245),
				End = Color3.fromRGB(255, 254, 237),
			},
			cueEmber = {
				Shaft = Color3.fromRGB(70, 40, 30),
				Grip = Color3.fromRGB(30, 20, 18),
				End = Color3.fromRGB(255, 140, 60),
				Glow = Color3.fromRGB(255, 110, 40),
			},
			cueAurora = {
				Shaft = Color3.fromRGB(34, 40, 82), -- night navy; the aurora is a band near the butt (U36)
				Grip = Color3.fromRGB(40, 30, 70),
				End = Color3.fromRGB(255, 254, 237),
				Glow = Color3.fromRGB(150, 120, 255),
				Shift = { Color3.fromRGB(110, 160, 255), Color3.fromRGB(190, 110, 255), Color3.fromRGB(90, 230, 200) },
			},
			cueWalnut = {
				Shaft = Color3.fromRGB(120, 78, 48),
				Grip = Color3.fromRGB(60, 38, 26),
				End = Color3.fromRGB(214, 172, 92),
			},
			cuePastel = {
				Shaft = Color3.fromRGB(246, 196, 214),
				Grip = Color3.fromRGB(170, 210, 245),
				End = Color3.fromRGB(255, 254, 237),
			},
			cueSteel = {
				Shaft = Color3.fromRGB(176, 182, 190),
				Grip = Color3.fromRGB(34, 36, 40),
				End = Color3.fromRGB(230, 232, 236),
			},
			cueMarble = {
				Shaft = Color3.fromRGB(236, 230, 218),
				Grip = Color3.fromRGB(120, 118, 116),
				End = Color3.fromRGB(200, 170, 110),
			},
			cueCandy = {
				Shaft = Color3.fromRGB(220, 50, 60),
				Grip = Color3.fromRGB(250, 248, 240),
				End = Color3.fromRGB(255, 254, 237),
				Shift = { Color3.fromRGB(220, 50, 60), Color3.fromRGB(250, 246, 240) },
			},
			cueFrost = {
				Shaft = Color3.fromRGB(170, 220, 255),
				Grip = Color3.fromRGB(60, 100, 150),
				End = Color3.fromRGB(240, 250, 255),
				Glow = Color3.fromRGB(150, 210, 255),
			},
			cueCarbon = {
				Shaft = Color3.fromRGB(48, 50, 54),
				Grip = Color3.fromRGB(24, 25, 28),
				End = Color3.fromRGB(120, 220, 190),
			},
			cueEbony = {
				Shaft = Color3.fromRGB(30, 24, 22),
				Grip = Color3.fromRGB(214, 172, 70),
				End = Color3.fromRGB(240, 200, 90),
				Glow = Color3.fromRGB(255, 200, 90),
			},
			cueCelestial = {
				Shaft = Color3.fromRGB(40, 50, 120),
				Grip = Color3.fromRGB(20, 20, 50),
				End = Color3.fromRGB(255, 240, 200),
				Glow = Color3.fromRGB(140, 120, 255),
				Shift = { Color3.fromRGB(40, 50, 120), Color3.fromRGB(100, 60, 160), Color3.fromRGB(30, 80, 140) },
			},
		},
		CueShiftSeconds = 4, -- one full cycle of a shifting cue's colors
		CueGlowBrightness = 1.2,
		CueGlowRange = 4,
		-- Ball sets, on your own screen: how much heavier the ink edge is, a thin ring in the set's colour just inside
		-- it (`Ring`), and an optional glow on the cue ball. The ink edge itself is always the palette's ink (U37: a
		-- coloured edge in its place washed the balls out and hid stripes from solids). Numbers, stripes and the
		-- balls' own colors never change, so every ball reads the same
		SetRingShare = 0.6, -- the set's ring, as a share of the ink edge's thickness
		Balls = {
			ballsClassic = {},
			ballsInk = { EdgeScale = 1.6 },
			ballsGold = { Ring = Color3.fromRGB(240, 196, 70) },
			-- The neon is the cue ball's breathing glow only: a cyan edge on every ball washed their colours out and
			-- hid stripes from solids (U36, STYLE.md "Effects that hide the balls"), so the balls keep their ink edge
			ballsNeon = { CueGlow = Color3.fromRGB(90, 240, 255) },
			ballsRetro = { Ring = Color3.fromRGB(196, 120, 64) },
			ballsSteel = { Ring = Color3.fromRGB(190, 196, 204) },
			ballsFrost = { Ring = Color3.fromRGB(150, 210, 255), CueGlow = Color3.fromRGB(190, 230, 255) },
			ballsCelestial = { Ring = Color3.fromRGB(150, 110, 255), CueGlow = Color3.fromRGB(200, 180, 255) },
		},
		CueBallGlowBrightness = 1.5,
		CueBallGlowRange = 3,
		-- Shot effects: a trail behind the shooter's cue ball while it rolls, on every screen at the table
		Effects = {
			effectNone = {},
			effectChalk = {
				Colors = { Color3.fromRGB(110, 170, 255), Color3.fromRGB(200, 225, 255) },
				Lifetime = 0.25,
				Width = 0.35,
			},
			effectSpark = {
				Colors = { Color3.fromRGB(255, 230, 120), Color3.fromRGB(255, 150, 50) },
				Lifetime = 0.3,
				Width = 0.3,
				Light = 0.4,
			},
			effectComet = {
				Colors = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 200, 255) },
				Lifetime = 0.7,
				Width = 0.4,
				Light = 0.6,
			},
			effectRainbow = {
				Colors = {
					Color3.fromRGB(255, 80, 80),
					Color3.fromRGB(255, 200, 60),
					Color3.fromRGB(80, 220, 120),
					Color3.fromRGB(70, 150, 255),
					Color3.fromRGB(190, 100, 255),
				},
				Lifetime = 0.6,
				Width = 0.4,
				Light = 0.5,
			},
			effectInk = { Colors = { Color3.fromRGB(30, 26, 34) }, Lifetime = 0.35, Width = 0.25 },
			effectSoft = { Colors = { Color3.fromRGB(255, 244, 214) }, Lifetime = 0.4, Width = 0.35, Light = 0.3 },
			effectFrost = {
				Colors = { Color3.fromRGB(230, 245, 255), Color3.fromRGB(120, 190, 255) },
				Lifetime = 0.45,
				Width = 0.35,
				Light = 0.3,
			},
			effectStars = {
				Colors = { Color3.fromRGB(255, 225, 120), Color3.fromRGB(255, 255, 255) },
				Lifetime = 0.55,
				Width = 0.35,
				Light = 0.5,
			},
			effectElectric = {
				Colors = { Color3.fromRGB(120, 255, 255), Color3.fromRGB(60, 140, 255) },
				Lifetime = 0.35,
				Width = 0.3,
				Light = 0.7,
			},
			effectConfetti = {
				Colors = {
					Color3.fromRGB(255, 90, 120),
					Color3.fromRGB(255, 220, 80),
					Color3.fromRGB(80, 220, 160),
					Color3.fromRGB(110, 160, 255),
				},
				Lifetime = 0.6,
				Width = 0.4,
				Light = 0.4,
			},
		},
		-- Victory: a pose on the winner's character for `Seconds`, with an optional burst over them
		Victory = {
			victoryCheer = { Pose = "cheer", Seconds = 2.5 },
			victoryConfetti = {
				Pose = "cheer",
				Seconds = 3,
				Burst = { Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 220, 80), Color3.fromRGB(80, 220, 160) },
				BurstCount = 60,
			},
			victoryFireworks = {
				Pose = "cheer",
				Seconds = 3.5,
				Burst = { Color3.fromRGB(255, 240, 200), Color3.fromRGB(255, 120, 60), Color3.fromRGB(120, 180, 255) },
				BurstCount = 90,
				Rise = 8, -- studs above the head the burst goes off
			},
			victorySpotlight = {
				Pose = "cheer",
				Seconds = 3,
				Burst = { Color3.fromRGB(255, 244, 214) },
				BurstCount = 30,
				Rise = 10,
			},
			victorySnow = {
				Pose = "cheer",
				Seconds = 3,
				Burst = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 230, 255) },
				BurstCount = 70,
			},
			victoryStars = {
				Pose = "cheer",
				Seconds = 3.5,
				Burst = { Color3.fromRGB(255, 225, 120), Color3.fromRGB(200, 180, 255) },
				BurstCount = 80,
				Rise = 9,
			},
			victoryTrophy = {
				Pose = "cheer",
				Seconds = 4,
				Burst = { Color3.fromRGB(255, 210, 80), Color3.fromRGB(255, 240, 170), Color3.fromRGB(220, 160, 40) },
				BurstCount = 100,
				Rise = 8,
			},
		},
		-- Emotes: a pose (Poses below), played for `Seconds`
		Emotes = {
			emoteWave = { Pose = "wave", Seconds = 2.2 },
			emoteClap = { Pose = "clap", Seconds = 2.2 },
			emoteThink = { Pose = "think", Seconds = 2.5 },
			emoteSpin = { Pose = "spin", Seconds = 1.6 },
			emoteBow = { Pose = "bow", Seconds = 2 },
			emoteCheer = { Pose = "cheer", Seconds = 2.2 },
			emoteThumbs = { Pose = "thumbs", Seconds = 2 },
		},
		-- R6 poses as keyframes: each joint's turn in degrees (x, y, z) at a share of the pose's time, eased between.
		-- Joints: "Right Shoulder", "Left Shoulder", "Neck", "RootJoint", "Right Hip", "Left Hip"
		Poses = {
			cheer = {
				{ at = 0, joints = {} },
				{ at = 0.2, joints = { ["Right Shoulder"] = { 0, 0, 160 }, ["Left Shoulder"] = { 0, 0, -160 } } },
				{ at = 0.5, joints = { ["Right Shoulder"] = { 0, 0, 140 }, ["Left Shoulder"] = { 0, 0, -140 } } },
				{ at = 0.8, joints = { ["Right Shoulder"] = { 0, 0, 165 }, ["Left Shoulder"] = { 0, 0, -165 } } },
				{ at = 1, joints = {} },
			},
			wave = {
				{ at = 0, joints = {} },
				{ at = 0.2, joints = { ["Right Shoulder"] = { 0, 0, 150 } } },
				{ at = 0.4, joints = { ["Right Shoulder"] = { 0, -25, 150 } } },
				{ at = 0.6, joints = { ["Right Shoulder"] = { 0, 25, 150 } } },
				{ at = 0.8, joints = { ["Right Shoulder"] = { 0, -25, 150 } } },
				{ at = 1, joints = {} },
			},
			clap = {
				{ at = 0, joints = {} },
				{ at = 0.2, joints = { ["Right Shoulder"] = { 0, -60, 80 }, ["Left Shoulder"] = { 0, 60, -80 } } },
				{ at = 0.35, joints = { ["Right Shoulder"] = { 0, -80, 80 }, ["Left Shoulder"] = { 0, 80, -80 } } },
				{ at = 0.5, joints = { ["Right Shoulder"] = { 0, -60, 80 }, ["Left Shoulder"] = { 0, 60, -80 } } },
				{ at = 0.65, joints = { ["Right Shoulder"] = { 0, -80, 80 }, ["Left Shoulder"] = { 0, 80, -80 } } },
				{ at = 0.8, joints = { ["Right Shoulder"] = { 0, -60, 80 }, ["Left Shoulder"] = { 0, 60, -80 } } },
				{ at = 1, joints = {} },
			},
			think = {
				{ at = 0, joints = {} },
				{ at = 0.25, joints = { ["Right Shoulder"] = { 0, -40, 120 }, ["Neck"] = { 15, 0, 0 } } },
				{ at = 0.75, joints = { ["Right Shoulder"] = { 0, -40, 120 }, ["Neck"] = { 15, 15, 0 } } },
				{ at = 1, joints = {} },
			},
			bow = {
				{ at = 0, joints = {} },
				{ at = 0.3, joints = { ["RootJoint"] = { -35, 0, 0 }, ["Neck"] = { 15, 0, 0 } } },
				{ at = 0.7, joints = { ["RootJoint"] = { -35, 0, 0 }, ["Neck"] = { 15, 0, 0 } } },
				{ at = 1, joints = {} },
			},
			thumbs = {
				{ at = 0, joints = {} },
				{ at = 0.25, joints = { ["Right Shoulder"] = { 0, 0, 90 } } },
				{ at = 0.75, joints = { ["Right Shoulder"] = { 0, 0, 95 } } },
				{ at = 1, joints = {} },
			},
			spin = {
				{ at = 0, joints = {} },
				{ at = 0.25, joints = { ["RootJoint"] = { 0, 0, 90 } } },
				{ at = 0.5, joints = { ["RootJoint"] = { 0, 0, 180 } } },
				{ at = 0.75, joints = { ["RootJoint"] = { 0, 0, 270 } } },
				{ at = 1, joints = { ["RootJoint"] = { 0, 0, 360 } } },
			},
		},
		-- The boxes (Shared/Progress/Boxes' `look`), built from parts by Client/BoxModel for the opening
		Boxes = {
			-- Base: the plinth and latch plate; Glow: the neon inside before the lid opens, the box's own colour (never
			-- a rarity's, so nothing hints at what's inside)
			cue = {
				Body = Color3.fromRGB(70, 120, 200),
				Trim = Color3.fromRGB(240, 196, 70),
				Lid = Color3.fromRGB(90, 140, 220),
				Base = Color3.fromRGB(40, 66, 118),
				Glow = Color3.fromRGB(255, 236, 170),
			},
			balls = {
				Body = Color3.fromRGB(46, 140, 90),
				Trim = Color3.fromRGB(255, 254, 237),
				Lid = Color3.fromRGB(60, 165, 110),
				Base = Color3.fromRGB(28, 84, 54),
				Glow = Color3.fromRGB(255, 254, 237),
			},
			style = {
				-- Warm coral, well away from every rarity's colour (it was a purple close to Epic's, P22)
				Body = Color3.fromRGB(214, 96, 72),
				Trim = Color3.fromRGB(255, 220, 90),
				Lid = Color3.fromRGB(232, 122, 94),
				Base = Color3.fromRGB(122, 50, 38),
				Glow = Color3.fromRGB(255, 236, 170),
			},
		},
		BoxSize = Vector3.new(4, 2.6, 3), -- the body; the lid sits on top, as wide and deep
		BoxLidHeight = 0.7,
		BoxTrim = 0.18, -- the bands round the body and lid
		-- The box's pieces (Client/BoxModel), studs: the plinth under it, how far trim stands proud, the band's height
		-- as a share of the body's, the corner posts, the lid's overhang, its strap, the latch and its plate, and the
		-- glow slab inside
		BoxShape = {
			Plinth = { Height = 0.3, Out = 0.15 },
			Proud = 0.06,
			BandAt = 0.55,
			Post = 0.3,
			LidOut = 0.1,
			Strap = 0.5,
			Latch = Vector3.new(0.6, 0.55, 0.14),
			LatchPlate = Vector3.new(0.9, 0.75, 0.06),
			GlowHeight = 0.2,
			-- U27: a bevelled lid (a raised crown with sloped front and back edges), so it reads as a chest, not a
			-- block, and a soft shadow on the ground under it that stays put while the box bobs and rocks
			Bevel = 0.5, -- the crown's height and the slopes' depth (0.32 didn't read at 812x623, U29)
			CrownTrim = 0.08, -- a trim line along the crown's front and back top edges
			InsideThickness = 0.02, -- the lid's dark inside panel (U32)...
			InsideDarken = 0.55, -- ...the box's Base colour this far toward black
			ShadowSize = 1.35, -- the shadow's diameter, a share of the body's width
			ShadowTransparency = 0.3,
			ShadowColor = Color3.fromRGB(12, 10, 8),
			-- A warm pool of light on the ground round the shadow, so the shadow reads on the reveal's dark screen
			FloorSize = 2.1, -- its diameter, a share of the body's width
			FloorTransparency = 0.72,
			FloorColor = Color3.fromRGB(236, 206, 150),
		},
		-- The opening (Client/BoxReveal), in a ViewportFrame: the camera eases in while the box bobs and sways, then
		-- the same anticipation for every box and every item (a squash, then shakes that grow), the lid flies open
		-- past its angle and settles, a cream flash bursts, and only then does the item's real rarity show: the inside
		-- glow, the halo and the tier's own effect (Tiers). The item rises out, then the result card. About 1.4 s to
		-- the lid. Effects are 2D pieces over the view (particles don't show inside a ViewportFrame), at most
		-- MaxPieces per opening, all destroyed with the reveal.
		Opening = {
			ViewSize = 360, -- px square at 1080p
			CameraStart = Vector3.new(0, 6, 19), -- from the box's center, far enough for the open lid and the risen item
			CameraEnd = Vector3.new(0, 4.5, 14),
			Ambient = Color3.fromRGB(120, 112, 104), -- the view's own light: low ambient so the box's faces read apart...
			Light = Color3.fromRGB(255, 240, 220), -- ...and a warm key light from the upper left front
			LightDirection = Vector3.new(-0.6, -1, -0.8),
			CameraSeconds = 0.5,
			-- The idle: a gentle bob and sway while the camera comes in
			BobHeight = 0.12, -- studs
			BobSeconds = 1.6, -- one bob up and down
			SwayDegrees = 4,
			-- The anticipation, the same whatever is inside: squashing down, then shakes growing
			SquashSeconds = 0.18,
			Squash = 0.12,
			ShakeSeconds = 0.6,
			ShakeCycles = 5,
			ShakeFromDegrees = 1,
			ShakeToDegrees = 7,
			-- The lid flying open: past LidOpenDegrees and back (MotionMaths.back's strength), the box stretching up
			-- out of its squash as it goes
			LidSeconds = 0.4,
			LidOpenDegrees = 110,
			LidOvershoot = 2.2,
			Stretch = 0.06,
			FlashSeconds = 0.3, -- the cream burst as the lid opens
			FlashSize = 0.8, -- of the view's size
			RiseSeconds = 0.5,
			RiseHeight = 2.6, -- studs the item rises above the box
			ShowcaseTurn = 1.2, -- radians a second the item turns while it's held up
			-- As the lid opens, one ring pulse in the rarity's colour (U31: it replaced the halo, the sparkles, the
			-- ring bursts and the beams and rays turning behind the box)
			PulseSeconds = 0.3,
			PulseWidth = 5, -- the ring's line, thinning as it goes
			PulseReach = 1.1, -- of the view's size, across, where it ends
			-- A tier with more than one ring (Rings below) sends each after the one before, reaching a little further,
			-- a ripple that only starts once the lid shows the real rarity (U35); each takes an effect slot
			PulseGap = 0.12, -- seconds between a tier's rings
			PulseReachStep = 0.18, -- each later ring ends this much further, of the view's size
			-- How long each rarity's risen item is held up before the card, and its rings as the lid opens. Legendary
			-- isn't used by any cosmetic yet; its Color stands in until Theme.Menu.Rarity has one.
			Tiers = {
				Common = { Hold = 0.3, Rings = 1 },
				Uncommon = { Hold = 0.4, Rings = 1 },
				Rare = { Hold = 0.6, Rings = 2 },
				Epic = { Hold = 1.0, Rings = 3 },
				Legendary = { Hold = 1.3, Rings = 3, Color = Color3.fromRGB(255, 196, 106) },
			},
		},
	},
	-- The build label, testers only (Shared/BuildCheck): which build this screen runs, top left under Roblox's bar
	Build = {
		TextSize = 13,
		Color = Color3.fromRGB(254, 250, 234),
		TextTransparency = 0.3,
		Missing = Color3.fromRGB(237, 16, 93), -- when scripts are missing: the kit's side red
		Inset = 8,
		-- Bottom-left, in both views: the label's bottom edge this far above the screen's, over the gear (Ui.Padding 8 +
		-- ButtonHeight 44 + Ui.Padding 8) and the Show stats line (StatsTextSize 14 + 4), clear of the meter's % and of
		-- the player's own card in the top bar. Read by Shared/BuildCheck (the lead's) once it anchors the label there.
		Bottom = 78,
		-- Below Lobby.CoverDisplayOrder: a screen at or above it counts as a panel over the lobby buttons and hides them
		DisplayOrder = 1,
	},

	-- The tutorial room (Server/TutorialService), with unseen walls round it.
	TutorialRoom = {
		-- The room as a corner of the rooftop's deck (colors from Theme.Rooftop, the rail's height and the table light
		-- from Config.Rooftop): plank strips over a seam-coloured bed, the glass railing with its brass handrail round
		-- the edge, two cream planters, and the deck's one warm light over the table. Studs; few parts, since a room is
		-- made per player at run time.
		PlankHeight = 0.1, -- the strips' thickness over the bed, like the deck's
		PlankSeam = 0.14, -- the gap between strips, showing the bed's dark seam colour
		RailInset = 0.3, -- the railing's line inside the floor's edge
		RailSegment = 12, -- studs of railing between posts, at most
		PostSize = 0.35,
		PaneThickness = 0.15,
		Planter = { Size = Vector3.new(4, 2.2, 3), Inset = 2.5 }, -- in the two far corners, this far from the edges
		Bush = Vector3.new(1.9, 1.3, 1.9), -- each planter's two bushes, a smaller lighter top on each
		BushTop = 0.6, -- the top's share of the bush
	},

	-- Each table's mode, readable from across the deck (Client/TableSigns): 1v1 in mint and 2v2 in a saturated blue, so
	-- the two kinds differ at a glance (the Play panel's pastel blue read as grey on the deck, 2026-12-25). A plate
	-- painted on the deck at each short end of the table, like a court marking, and a sign floating over the table with
	-- the mode, a figure per seat and what it's doing. A soft glow and one slow sheen while the table can be joined;
	-- calm and dim while a game is on. Screen-only, built in code (waiting on Daniel's OK of the look).
	TableSigns = {
		Modes = {
			["1v1"] = {
				Color = Color3.fromRGB(56, 255, 165), -- the kit's mint, Quick Play 1v1's colour
				SignWidth = 7.4, -- studs: the sign over the table
			},
			["2v2"] = {
				Color = Color3.fromRGB(40, 160, 255), -- a saturated azure: periwinkle and the pastel read lavender-grey on the deck
				SignWidth = 8.2, -- studs: wider, so four figures keep clear of the count
			},
		},
		Ink = Color3.fromRGB(21, 19, 15), -- the kit's ink: the mode on its colour block
		Dark = KIT_DARK, -- the plates' and the sign's dark box
		Cream = Color3.fromRGB(254, 250, 234), -- the count
		Grey = Color3.fromRGB(214, 208, 194), -- the state word: the kit's warm grey, much lighter to read on dark
		-- The state word under the count, from the table's display-only Status and Joined (TableService)
		Words = {
			open = "OPEN",
			waiting = "NEEDS %d MORE", -- an open table someone has joined: %d seats still free
			starting = "STARTING",
			playing = "PLAYING",
			seat = "SEAT FREE",
		},
		Sheen = Color3.fromRGB(255, 254, 237), -- the cream-white band that sweeps across
		SheenPeak = 0.6, -- its transparency at its brightest
		SheenWidth = 0.12, -- the band's half width, a share of the plate
		SheenRotation = 20, -- degrees: the band leans
		SheenSeconds = 1.6, -- one sweep across...
		SheenPause = 4, -- ...then this long before the next
		SheenStagger = 0.21, -- seconds between neighbouring tables' first sweeps, so they don't all flash together
		PulseSeconds = 1.8, -- the glow breathing in or out while the table can be joined: slow, never a flicker
		BrightOpen = 1.3, -- SurfaceGui/BillboardGui Brightness at the pulse's top: a soft glow...
		BrightLow = 1.05, -- ...and its foot
		BrightCalm = 0.7, -- steady, while a game is on and nobody can join
		CalmDim = 0.35, -- the mode colour's see-through share while calm
		-- The floor plate, in studs, PixelsPerStud for its gui
		Floor = {
			Width = 7.2, -- studs across the table's end (the table is 10.2 wide)
			Depth = 3, -- studs out from the table
			Gap = 1.3, -- studs between the rail's end and the plate, clear of the rails and the floor shadow
			Lift = 0.04, -- studs above the deck, so it never shares a plane with it
			-- The plate's turn about the vertical at the table's +x end and its -x end, so both read from outside
			TurnOut = 0,
			TurnIn = math.pi,
			PixelsPerStud = 60,
			Edge = 0.15, -- studs: the one mode-coloured border round the dark plate, matte like paint
			Brightness = 1, -- steady: the plates never glow or pulse...
			LightInfluence = 1, -- ...and the scene's light falls on them like paint (0 glowed like a screen, U31)
			PaintValue = 0.7, -- the mode colour's value on the plate: its border, the mode and the figures
			ModeShare = 0.42, -- the mode's share of the plate's width, in the middle...
			ModeText = 0.62, -- ...and of its height
			Figure = 0.44, -- a 1v1 side's figure, a share of the plate's height...
			FigureTwo = 0.3, -- ...and each of a 2v2 side's two, smaller so they keep clear of the mode
			FigureGap = 0.08, -- between a side's two figures, a share of that side's width
			SideInset = 0.03, -- the figures' room from the plate's ends, a share of its width
			PlateTransparency = 0.08,
			CastDown = 12, -- studs to look down for the deck under the plate
		},
		-- The sign over the table, sized in studs, so it shrinks with distance like the table under it
		Sign = {
			HeightStuds = 2.55, -- studs: the sign's height; its width is each mode's SignWidth
			Height = 6.8, -- studs above the felt's top: over the Join prompt (3), low enough to sit over its own table from afar
			MaxDistance = 260, -- studs: the whole deck
			HideNear = 28, -- studs from the camera to the table's centre: closer, the sign hides, and the floor plates,
			-- the prompt and the Turn card speak for the table
			FadeNear = 32, -- studs: the sign fades in between HideNear and this
			HideFar = 55, -- studs: farther, the sign hides too, and the floor plates carry the colour; so the far signs never pile
			-- up into one band over the skyline
			CheckSeconds = 0.25, -- how often each screen checks that distance
			Edge = 3, -- pixels: the mode-coloured border round the sign
			ModeStuds = 2.96, -- studs: the mode block's width...
			ModeText = 0.8, -- ...and "1v1", a share of the sign's height
			TopRow = 0.3, -- the figures' and count's centre, a share of the sign's height down
			CountText = 0.44, -- "1/2" at the right
			WordText = 0.38, -- the state word under it, its foot WordFoot down
			WordFoot = 0.95,
			Pip = 0.25, -- each seat's figure, a share of the sign's height: solid in the mode colour once taken
			PipGap = 0.02,
			PipsWidth = 0.68, -- the figures' share of the right part's width; the count takes the rest
			PipEmpty = 0.72, -- an empty seat's figure: see-through mode colour...
			PipEdge = 1, -- ...with a faint cream edge this many pixels, so it reads on the dark box...
			PipEdgeTransparency = 0.45,
			PaddingPixels = 6, -- inside the right part, at each end
			CountGap = 8, -- pixels kept between the last figure and the count
			EdgeMargin = 40, -- pixels at 1080p: a sign closer than this to the screen's edge hides instead of being cut off
			CompactBelow = 150, -- pixels at 1080p: a sign drawn narrower than this turns compact...
			CompactReference = 7.4, -- studs: the width that test measures, the same for both modes so neighbours switch together
			CompactWidth = 6.4, -- ...on a narrower sign, studs: the mode block and the count only...
			CompactCountText = 0.7, -- ...the count this share of its height, at least 18 px at 1080p out to HideFar
		},
	},

	-- Progression on screen (2026-12-25): the lobby's level and Coins cards (LevelCard), the one-time economy pointer
	-- by the lobby row (EconomyTip), and the achievements and mastery badges in the Abilities panel. Pixels on a
	-- 1080-pixel-high screen, scaled to the real one and the UI scale setting, like the lobby row.
	ProgressUi = {
		EndXpJoin = "  ·  ", -- the end screen's Coins line, then the XP the game gave: "+40 Coins  ·  +65 XP"
		-- After the Coins when the repeat rule cut them (Progress/Rewards: "repeat" for quick or one-sided repeats,
		-- "repeatReal" for real games against the same players)
		EndRepeatNote = " (less: same players, short games)",
		EndRepeatRealNote = " (a bit less: same players again)",
		EndAbandonedNote = " (part: the other side left early)",
		EndNoWinBonusNote = " (no win bonus: the other side barely played)", -- Progress/Rewards "noWinBonus"
		-- Progress/Rewards "welcome" (Config.Progress.Coins.NewPlayerBonus, off by default), its own line under the Coins
		EndWelcomeNote = "Welcome bonus: +%d Coins for your first games",
		-- Under the end screen's Coins line, what else the game gave (Client/EndScreen showRewards): "LEVEL UP!" on a mint tag,
		-- the level with its XP bar, then a line for each achievement, mastery tier and box
		EndRewards = {
			BandText = "Rewards", -- the section band over the rewards (shown in capitals)
			CoinsTextSize = 26, -- the Coins line: ink bold, with the coin like the level card's
			CoinIcon = 34,
			CoinsRowHeight = 40,
			RowHeight = 34, -- the level row
			LevelTextSize = 22,
			TextSize = 17, -- mastery and box lines, and the XP count
			Bar = 14,
			BarWidth = 260,
			-- An achievement as a row: a mint square with a tick, its name, then its Coins
			RowTint = Color3.fromRGB(226, 240, 226),
			AchievementRowHeight = 44,
			Tick = 32,
			TickText = "✓",
			AchievementNameSize = 21,
			AchievementCoin = 20,
			ButtonGap = 24, -- space above the buttons
			TagSize = 15,
			Tag = Vector2.new(96, 22),
			LevelUpText = "LEVEL UP!",
			BoxText = "+1 Reward Box: open it in the Shop's Boxes tab",
			BoxesText = "Reward Boxes: open them in the Shop's Boxes tab",
			FindText = "Find a match",
			ShowNextUp = false, -- no "Next up" on the end card: the lobby's level card shows it (U31)
			CloseText = "Close",
			LingerText = "The table has reset. Everything above is saved.",
			FindDelay = 0.3, -- seconds after leaving the table before Quick Play asks, so the server has let them go
		},
		-- The coin drawn in code wherever Coins show here: a tan disc with a darker rim and a cream "C"
		Coin = {
			Face = Color3.fromRGB(194, 146, 123), -- the kit's tan
			Rim = Color3.fromRGB(168, 115, 92),
			RimShare = 0.09, -- the rim's thickness, as a share of the disc
			Letter = 0.62, -- the "C", as a share of the disc
		},
		-- Top right, under Roblox's top bar, while you're not at a table: one cream kit card, your level on a dark
		-- square with "Level 3", an XP bar and "120 / 200 XP", then under a band line your Coins
		Level = {
			Margin = 12, -- in from the screen's right edge (where Leave sits at a table) and down from under the top bar
			-- Roblox's player list sits in the top-right corner under the top bar and takes clicks there (measured 2026-12-25:
			-- about 172 px wide, a row per player), so while it's on the card sits this far further left, all of it clickable
			PlayerListClearance = 180,
			Width = 300,
			Height = 76, -- the level row...
			NextHeight = 48, -- ...the Next row under it: two lines of NextUp.LineSize at most...
			CoinHeight = 52, -- ...the Coins row under it...
			Rule = 1, -- ...a band-coloured line between them
			Padding = 10, -- inside the card
			Badge = 56, -- the dark square holding the level's number...
			BadgeLabelSize = 16, -- ..."LEVEL" in cream across its top...
			BadgeNumberSize = 34, -- ...and the number in cream-white under it
			TitleSize = 22, -- "Level 3" in ink...
			Bar = 10, -- ...the XP bar under it: a dark track filling mint, with a pale mint edge...
			BarInset = 2, -- (the fill sits this far inside the track)
			XpTextSize = 20, -- ...and "120 / 200 XP" in warm grey under that
			FillSeconds = 0.6, -- XP arriving slides the fill this long
			Coin = 34, -- the coin...
			CoinTextSize = 26, -- ...then "1,240" in ink...
			CoinWordSize = 20, -- ..."Coins" in warm grey after it
			MaxText = "Top level",
		},
		-- "Next up" (Client/NextUp, Phase 10): under the level card in the lobby, and on the end screen's rewards band, the
		-- player's nearest goals (Shared/Progress/Goals), each a plain line over a slim bar. Words in Client/GoalText
		NextUp = {
			Count = 2, -- the nearest goals shown (plus an affordable buy)
			Gap = 8, -- under the level card
			Width = 300, -- the level card's
			Padding = 10,
			Title = "NEXT UP",
			TitleSize = 16, -- warm grey capitals
			TextSize = 20, -- each goal's line, ink: the level card's XP line's size, so it reads at the card's scale
			MinTextSize = 16, -- a long line ("Sink 250 of your own balls · 12/250") shrinks to fit, never below this
			LineSize = 20, -- the level card's Next row, in ink: the XP count's size (U33; 17 in grey read too faint)
			LinePrefix = "Next:", -- in bold, then a space and the goal
			LineGap = 3, -- between a line and its bar
			Bar = 6, -- its bar under it: a dark track filling mint (gold when ready)
			RowGap = 6,
			FillSeconds = 0.5, -- a bar rising eases; a new list starts at its value
			EndBarWidth = 260, -- on the end screen, centred like the XP bar
		},
		-- The economy pointer: a cream kit card just above the lobby row, the Shop and Abilities buttons pulsing once
		Tip = {
			Width = 560,
			Padding = 14,
			Above = 16, -- this far above the row's key tabs
			TagText = "NEW",
			TagSize = 14, -- a short mint tag at the card's top left, like a big moment's
			Tag = Vector2.new(46, 22),
			TitleSize = 23, -- "You earned Coins!" in ink...
			TextSize = 17, -- ...and what to do with them in warm grey
			Button = Vector2.new(112, 40), -- Got it, a quiet dark button
			ButtonTextSize = 18,
			Gap = 14, -- between the words and the button
			PulseGrow = 11, -- each pulsing button's mint ring grows this far out...
			PulseThickness = 3, -- ...from this thick...
			PulseSeconds = 0.9, -- ...fading over this long...
			PulseDelay = 0.15, -- ...once the card has faded in
			PulseColor = Color3.fromRGB(56, 255, 165),
		},
		-- Mastery: a tag after an owned ability's kind, as tall as the rarity tag: before the first tier "MASTERY 3/5"
		-- in warm grey on the band colour, then the tier's name in its colour on a dark tag. Colours from the palette, so
		-- the turn keeps its gold
		Mastery = {
			Colors = {
				Color3.fromRGB(194, 146, 123), -- Bronze: the kit's tan
				Color3.fromRGB(219, 222, 219), -- Silver: the pale pastel
				Color3.fromRGB(255, 196, 106), -- Gold: lantern amber, not the turn's gold
				Color3.fromRGB(56, 255, 165), -- Master: mint
			},
			Tag = Vector2.new(70, 22), -- a tier's tag...
			NoneWidth = 104, -- ...and "MASTERY 3/5"'s
			TagSize = 15,
			NoneFill = KIT_BAND,
			Gap = 8, -- at least this far from the kind
		},
		-- The Profile panel (Client/ProfilePanel), opened from the level card: a head with the avatar, names, level and XP,
		-- then rows of stat tiles, mastery rows, the achievements and the collection, on the kit
		Profile = {
			HeadPadding = 12,
			Avatar = 96, -- the headshot on a dark square
			NameSize = 28, -- the display name in ink...
			UserSize = 17, -- ...@name in warm grey...
			LevelSize = 22, -- ..."Level 3"...
			XpBarWidth = 300, -- ...and the XP bar with "120 / 200 XP"
			XpTextSize = 16,
			CoinsSize = 18, -- ...then the coin and "350 Coins" in ink
			Bar = 8, -- every bar's height
			TileHeight = 76, -- a stat tile: the number big, its name under it
			TilePadding = 8,
			TileValueSize = 30,
			TileNameSize = 15,
			MasteryIcon = 48,
			MasteryNameSize = 20,
			MasteryTextSize = 15,
			KindWidth = 130, -- a collection row: the kind's name, a bar and "2/5  ·  Maple Cue"
			KindBarWidth = 160,
			-- The line under the kinds: each collection (Shared/Progress/Cosmetics.COLLECTIONS) owned out of its items
			SetsText = "Sets: ",
			SetsJoin = "  ·  ",
			EmptySize = 16,
			ClickTint = 0.92, -- the level card under the mouse, a touch darker (its press opens the Profile)
			LoadingText = "Loading…",
			NoTierText = "no tier yet",
			TopTierText = "Top tier",
			NoGamesText = "No games yet. Finish a game at any table and it counts here.",
			NoMasteryText = "Own an ability to start its mastery.",
			GamesNote = "Full games are games against players that ran their course: they count for achievements and mastery.",
		},
		-- Achievements: a band and a row each at the foot of the Abilities panel
		Achievements = {
			Tick = 32, -- a band-coloured square with a tan edge, mint with an ink tick once earned
			TickEdge = 2,
			TickSize = 26,
			NameSize = 23, -- the name in ink...
			TextSize = 17, -- ...its goal under it in warm grey...
			Bar = 8, -- ...then a dark track filling mint...
			BarWidth = 260,
			CountSize = 16, -- ...with "3/10" in ink after it
			RewardWidth = 128,
			Coin = 20, -- the coin before "+25 Coins"
			RewardSize = 18, -- "+25 Coins" in ink, or "Earned" in warm grey
			DoneTint = Color3.fromRGB(226, 240, 226), -- an earned row's band, a touch of mint
		},
	},

	-- The tutorial's screen (Client/Tutorial): a kit tip card at the bottom, just left of your ability bar, in the band
	-- the top-down view keeps clear under the table, so it never covers the felt; and a quiet dark Skip button where
	-- Leave sits (it hides here). Card sizes are for a 1080-pixel-high screen, scaled to the real one and the UI
	-- scale setting.
	Tutorial = {
		DesignHeight = 1080,
		CardWidth = 440, -- at most; narrower if a small window would push it onto the gear
		BottomMargin = 12, -- from the screen's bottom edge, level with the ability squares
		BarGap = 24, -- between the card's right edge and the ability bar's left edge
		Padding = 10, -- inside the card: with the step row and two lines of tip, about 440 x 96 at 1080p
		LineGap = 6, -- between the step row and the tip
		StepTextSize = 19, -- "STEP 2 OF 8", warm grey capitals
		TipTextSize = 22, -- the tip, ink, two lines at most
		-- One small square per step at the step row's right: mint for those done and the current one, dark after
		StepSquare = 10,
		StepSquareGap = 4,
		StepCurrentEdge = 2, -- the current step's square: mint with an ink outline this thick
		StepCurrentEdgeColor = Color3.fromRGB(21, 19, 15), -- the kit's ink
		StepDone = Color3.fromRGB(56, 255, 165), -- the kit's mint
		StepLeft = Color3.fromRGB(23, 21, 19), -- the kit's dark
		NextWidth = 110, -- the Next button under a step that only needs reading
		NextHeight = 36,
		TipFadeIn = 0.2, -- a new step's card fades in (at once with Reduced motion)
		NoteSeconds = 5, -- a note from the server (the 8's retry) on the banner
		DisplayOrder = 1, -- below Lobby.CoverDisplayOrder, so it never counts as a panel over the lobby row
	},

	-- The HUD on a phone held sideways (UI): PhoneLayout works out where everything goes from these, and PhoneHud hands
	-- it round. Only used while the device is a phone; a PC never reads them. In Roblox's screen units, which on phones
	-- are points: a 1334 x 750 phone is 667 x 375. Touch controls read their sizes from here too.
	Phone = {
		Target = 44, -- the smallest anything you touch may be
		EdgePad = 2, -- over the top bar's cards, under the hints, and between each and the table's room
		TopBarScale = 0.66, -- the cards and the clock, against their PC size...
		CardHeight = 60, -- ...and this tall before it, so the table gets the height...
		CardAvatarTop = 3,
		CardAvatarScale = 0.75, -- ...with each avatar and the item strip under it at this share
		ClockDigitsHeight = 40, -- the clock's seconds, in a box as tall as the cards
		SideColumn = 72, -- the width kept at each side: spin, the meter and the gear; Leave, the squares and touch buttons
		ColumnTop = 4, -- the right column's top edge...
		ColumnGap = 8, -- ...the space between its touch buttons...
		ColumnButton = 64, -- ...and how wide they and Leave are
		TouchButtons = 3, -- View, Lock or Cancel, and Turn, under the squares

		RobloxButtons = 112, -- kept clear at the top left for Roblox's own buttons
		Slot = 48, -- each ability square, one over the other in the right column...
		SlotGap = 6, -- ...this far apart, and from Leave over them...
		SlotBar = 8, -- ...over an ability bar this tall
		BadgeScale = 0.75, -- why a target was refused, against its PC size: at the squares' own scale it's too small to read
		HintScale = 0.66, -- the hints, side by side along the bottom...
		HintWidth = 330, -- ...and each one's width before that scale: the touch hints are longer than the keyboard's
		MeterHeight = 0.38, -- share of the screen's height, from the PC meter's top, so its % stays clear of the gear
		TableShare = 0.7, -- the table keeps at least this share of the height, however big the UI scale setting
		MenuTarget = 65, -- a panel's buttons, tabs and rows are at least this tall: 44 at the smallest a phone draws one (0.68)
		-- The widest a panel is laid out on a phone (Panel.new), so the Shop (860) and the Inventory (900) aren't drawn
		-- at about 0.6 on a 568 × 320 screen, where their tabs, buy buttons, filters and Equip fell under 44 points (M22)
		MenuWidth = 760,
		EndButtonWidth = 176, -- the end screen's three buttons, side by side inside its card, at its top
		RevealIcon = 96, -- a reveal's picture, so its card and buttons fit the height
		RevealSkipFromBottom = 12,
		RevealView = 0.75, -- the opening box, at most this share of the screen's height
		TipScale = 0.58, -- the tutorial's card, against its 1080p size: 13-point words, two lines over the near rail...
		TipSide = 110, -- ...this far in from each side at least, clear of the jump button
		SpinButton = 44, -- the open spin card's close button and Reset, beside its ball instead of over and under it...
		SpinButtonWidth = 64, -- ...this wide
		LobbyColumns = 3, -- the lobby's buttons in rows this long, between the thumbstick and the jump button...
		LobbyScale = 0.76, -- ...at this share of their PC size...
		LobbyWidth = 140, -- ...and this wide before it
		LevelScale = 0.7, -- the level and Coins card
		MomentScale = 0.8, -- the banner, the big moments' card and the ability's name card
	},

	-- Big moments (UI, step 4b): the card under the top bar for a foul, a result or a callout (BigMoment), timed by
	-- Kit.Times (docs/audits/ILLEGAL_SOCCER.md, section 4). A step smaller than the kit's 96 x 378 with a 60 name, since
	-- ours carries its reason inside and sits near the table. Pixels at 1080p.
	BigMoment = {
		Width = 480,
		Height = 88,
		Padding = 18, -- each side of the words
		TitleTop = 8,
		TitleSize = 48, -- "FOUL!" in ink, shrinking for long names...
		ReasonSize = 20, -- ...over the reason in warm grey
		ReasonBottom = 8,
		-- A callout ("CALL YOUR POCKET"), FOUL! or TIME'S UP!: a compact card in the banner's slot, drawn whole at once
		CalloutWidth = 400,
		CalloutHeight = 64,
		CalloutTitleSize = 26, -- the title over the reason, clear of it
		-- Its compact form (M32), where the band under the top bar is short (phones, 1366 x 768): the title over one
		-- short line of the reason, a result's too, with no tag
		CompactWidth = 360,
		CompactHeight = 30,
		CompactTitleTop = 1,
		CompactTitleSize = 14, -- both lines at least SlotMinText on a phone's 0.8 scale
		CompactReasonSize = 14,
		CompactReasonBottom = 0,
		Line = 5, -- the moment's color along the card's top edge
		TagHeight = 24, -- the short tag over that edge ("GAME OVER")
		TagTextSize = 16,
		TagPadding = 10,
		FadeSeconds = 0.2,
		-- Where the cards under the top bar go in the top-down view, so none covers the table (M30, Client/MomentMaths):
		SlotGap = 4, -- pixels between a card and the table, the top bar or an edge
		SlotMinText = 11, -- a card may shrink until its smaller words are this size, and no further
		SlotRail = 0.45, -- studs past the felt's edge kept clear with it: the pockets' mouths (0.36) and a little; the whole rail
		-- (1.1) leaves phones no room under the top bar (docs/MOBILE.md "Cards under the top bar")...
		SlotRailTop = 0.8, -- ...and how far their tops stand over the felt at most
		Accents = {
			foul = Color3.fromRGB(237, 16, 93), -- the kit's red: a warning
			result = Color3.fromRGB(56, 255, 165), -- the kit's mint
			callout = Color3.fromRGB(56, 255, 165),
		},
		Words = {
			Solids = { Title = "YOU'RE SOLIDS", Reason = "Sink balls 1 to 7, then the 8" },
			Stripes = { Title = "YOU'RE STRIPES", Reason = "Sink balls 9 to 15, then the 8" },
			CallPocket = { Title = "CALL YOUR POCKET", Reason = "Pick where the 8 goes in" },
		},
	},

	-- An ability's name as it's used (UI, step 4b; ItemName): a compact dark card with the user's picture and the
	-- ability's icon beside its name and up to two lines of what it does. Pixels at 1080p; 420 x 72 at most, so it stays
	-- over the far rail, clear of the felt.
	AbilityCard = {
		Width = 420,
		Height = 72,
		Padding = 14,
		Gap = 8, -- between the picture, the icon and the words
		Picture = 44, -- the user's headshot, and the icon, square
		NameTop = 7,
		NameSize = 25,
		LineGap = 1,
		LineSize = 15,
		LineBottom = 7,
		PullFadeSeconds = 0.1, -- gone this fast once you start a pull
		-- Its compact form (M32), where the band under the top bar is short: the picture, the icon and the name, no
		-- description (the Abilities panel and the effect itself explain it)
		CompactWidth = 300,
		CompactHeight = 38,
		CompactPicture = 28,
		CompactNameSize = 20,
	},

	-- The end screen's award ribbons (UI, step 6d), by Rules/Awards' ids. A reason follows the player's name ("Ann: 4 in
	-- a row"); {sunk}, {bestRun}, {shots} and {accuracy} are that player's own numbers (Client/EndLines).
	-- Rules/Awards' "workhorse" has no ribbon: a count of shots is not an award (U31); an id with no words shows none.
	Awards = {
		sharpshooter = { Title = "SHARPSHOOTER", Reason = "{accuracy} accuracy" },
		onARoll = { Title = "ON A ROLL", Reason = "{bestRun} balls in one turn" },
		topPotter = { Title = "TOP POTTER", Reason = "{sunk} balls sunk" },
		cleanCue = { Title = "CLEAN CUE", Reason = "no fouls all game" },
		trickShot = { Title = "TRICK SHOT", Reason = "most nice shots" },
	},

	-- The chevrons on the floor to the nearest open table (UI, step 7c; FloorArrows). Studs.
	FloorArrows = {
		AfterSeconds = 30, -- away from every table this long
		Colors = {
			["1v1"] = Color3.fromRGB(56, 255, 165), -- like the tables' signs (TableSigns.Modes)
			["2v2"] = Color3.fromRGB(40, 160, 255),
		},
		Transparency = 0.2,
		Count = 6,
		Gap = 3, -- from one to the next
		Start = 3.5, -- the first this far in front of the player
		Stop = 12, -- none this near the table's middle, where its prompt shows (Config.Join.PromptDistance)
		Length = 1.3, -- each arm...
		Width = 0.4,
		Thickness = 0.04,
		Lift = 0.06, -- above the floor, over the signs' floor plates (0.04)
		MarchSeconds = 1.2, -- to move up one gap
		PickSeconds = 0.5, -- how often the table is chosen again...
		KeepMargin = 5, -- ...and how much nearer another must be to change it
		RootHeight = 3, -- an R6 character's middle over the floor it stands on...
		LevelSlack = 1.2, -- ...and how far off that level (a jump, a low step) an arrow can still lie
		Reach = 8, -- how far down to look for the floor...
		FloorCell = 1, -- ...once for each square of it this wide...
		FloorSeconds = 5, -- ...remembered this long
	},

	-- The cue in each player's hand between their turns (UI, step 7d; HandCues). Studs; the pieces go from the butt up and
	-- are named like the table cue's, so equipped cues' colours paint them (CosmeticLooks).
	HandCue = {
		BelowHand = 1.8, -- the butt just clears the floor under an R6 hand (2 studs up)
		Lean = 6, -- degrees forward
		CheckSeconds = 0.5,
		Pieces = {
			{ Name = "EndColour", Length = 0.15, Thickness = 0.2, Color = Color3.fromRGB(40, 32, 28) },
			{ Name = "GripColour", Length = 1.5, Thickness = 0.18, Color = Color3.fromRGB(92, 52, 34) },
			{ Name = "WoodColour", Length = 1.6, Thickness = 0.15, Color = Color3.fromRGB(214, 168, 112) },
			{ Name = "WoodColour", Length = 1.5, Thickness = 0.12, Color = Color3.fromRGB(214, 168, 112) },
			{ Name = "Ferrule", Length = 0.1, Thickness = 0.12, Color = Color3.fromRGB(254, 250, 234) },
			{ Name = "ChalkColour", Length = 0.05, Thickness = 0.1, Color = Color3.fromRGB(60, 110, 170) },
		},
	},
	-- Animated cosmetics (Mobile, M20; Client/CosmeticLooks and CosmeticPreview, maths in Shared/CosmeticMotion). Display
	-- only. Every period is at least a second, under EffectLevel's flash limit, and with the Reduced motion camera each
	-- look holds still at its first frame. Counts are for the "full" effects level and shrink with EffectLevel.caps().
	CosmeticMotion = {
		-- Cues: a skin drawn over the shaft as a ribbon (a Beam the shaft's width, facing the camera), never longer or
		-- wider than the shaft, so the cue's length, tip and aim read exactly the same
		Cues = {
			-- The northern lights flowing up the shaft
			cueAurora = {
				Style = "flow",
				Colors = {
					Color3.fromRGB(90, 230, 200),
					Color3.fromRGB(110, 160, 255),
					Color3.fromRGB(190, 110, 255),
					Color3.fromRGB(120, 255, 170),
				},
				Bands = 1.2, -- loops of the colors along the shaft
				Period = 5, -- seconds for one loop to pass
				Light = 0, -- the ribbon's LightEmission: none, so it's as solid as the shaft (U36: 0.35 read pale and see-through)
				-- The lights only on the butt's share of the shaft, fading in over Soft, the rest night navy like the
				-- painted shaft under it, so from above it reads as a dark cue with an aurora band (U36)
				Band = { From = 0.55, Soft = 0.08, Base = Color3.fromRGB(34, 40, 82) },
			},
			-- Night blue drifting slowly through violet, with a pale star glint now and then
			cueCelestial = {
				Style = "flow",
				Colors = { Color3.fromRGB(40, 50, 120), Color3.fromRGB(100, 60, 160), Color3.fromRGB(30, 80, 140) },
				Bands = 0.8,
				Period = 9,
				Light = 0.2,
				Glint = { Color = Color3.fromRGB(255, 244, 214), Period = 4, Sweep = 0.35, Width = 0.06 },
			},
			-- Dark wood with coals glowing and dimming along it, each on its own beat
			cueEmber = {
				Style = "coals",
				Base = Color3.fromRGB(58, 32, 24),
				Hot = Color3.fromRGB(255, 120, 40),
				Spots = 6,
				Width = 0.1,
				Period = 2.6,
				Low = 0.05,
				Light = 0.5,
				LightPulse = { Low = 0.5, High = 1.3 }, -- the glow's brightness, times Cosmetics.CueGlowBrightness
			},
			-- Icy blue with a cold, bright band drifting slowly up and down
			cueFrost = {
				Style = "shimmer",
				Base = Color3.fromRGB(150, 205, 245),
				Hot = Color3.fromRGB(240, 252, 255),
				Width = 0.22,
				Period = 3.5,
				Low = 0.1,
				Light = 0.3,
			},
			-- Black ebony with a gold glint running down it every few seconds
			cueEbony = {
				Style = "glint",
				Base = Color3.fromRGB(30, 24, 22),
				Hot = Color3.fromRGB(255, 214, 110),
				Width = 0.12,
				Period = 3.2,
				Sweep = 0.4,
				Light = 0.4,
			},
		},
		CueRibbonWidth = 0.95, -- of each shaft piece's thickness, and never wider than the plain cue (Config.Aim.CueThickness)
		CueRibbonOffset = 0.03, -- studs toward the camera, so it draws over the shaft
		CueSamples = 16, -- color points along the shaft (EffectLevel's trailSegments caps it)
		-- Ball sets: the cue ball's glow breathing (ballsNeon, ballsCelestial), times Cosmetics.CueBallGlowBrightness
		BallGlowPulse = { Period = 2.8, Low = 0.6, High = 1.3 },
		-- Shot trails: extras on top of Cosmetics.Effects' trail. Particles use Roblox's default sparkle, stay small, live
		-- under half a second and are drawn under the ball (ZOffset), so they stay behind it and never hide a ball
		Trails = {
			effectSpark = {
				Particles = {
					-- The previews' and icons' stand-ins: "streak" (short angular dashes flying back fast) or "speck"
					-- (soft round dots drifting slowly), so Sparks and Stardust tell apart at tile size (U33)
					Shape = "streak",
					Speed = 5, -- ball radii a second at most, flying off (2 when not given)
					Squash = 1.5, -- stretched along the flight into a dash
					Colors = { Color3.fromRGB(255, 220, 110), Color3.fromRGB(255, 110, 40) },
					Rate = 30,
					Lifetime = 0.35,
					Size = 0.5, -- of the ball's radius
					Light = 0.6,
				},
			},
			effectComet = {
				Particles = {
					Colors = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 200, 255) },
					Rate = 40,
					Lifetime = 0.45,
					Size = 0.8,
					Light = 0.8,
				},
			},
			effectFrost = {
				Particles = {
					Colors = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 220, 255) },
					Rate = 25,
					Lifetime = 0.45,
					Size = 0.45,
					Light = 0.4,
				},
			},
			effectStars = {
				Particles = {
					Shape = "speck",
					Speed = 0.8, -- a slow drift...
					Drag = 2, -- ...that slows to a hang
					Colors = { Color3.fromRGB(255, 225, 120), Color3.fromRGB(255, 255, 255) },
					Rate = 30,
					Lifetime = 0.45,
					Size = 0.6,
					Light = 0.7,
				},
			},
			effectElectric = {
				Jitter = 0.35, -- of the ball's radius: the ribbon's ends crackle about
				JitterRate = 14, -- new positions a second (movement only: its brightness never changes)
				Particles = {
					Colors = { Color3.fromRGB(200, 255, 255), Color3.fromRGB(60, 160, 255) },
					Rate = 25,
					Lifetime = 0.2,
					Size = 0.4,
					Light = 0.9,
				},
			},
			effectRainbow = { Flow = { Bands = 1, Period = 1.2 } }, -- the colors run down the tail
			effectConfetti = {
				Flow = { Bands = 1.5, Period = 1.6 },
				Particles = {
					Colors = { Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 220, 80) },
					Rate = 20,
					Lifetime = 0.45,
					Size = 0.5,
					Light = 0.2,
				},
			},
		},
		ParticleZOffset = -0.3, -- studs away from the camera: under the ball
		-- Victories: how the burst plays (Cosmetics.Victory has its colors and count). "fountain" thrown up from over the
		-- head (the default), "fireworks" rockets that burst into rings, "fall" pieces drifting down from above
		Victories = {
			victoryFireworks = { Pattern = "fireworks", Shells = 3, Gap = 0.5, Climb = 0.45, Speed = 7 },
			victoryStars = { Pattern = "fall", Spread = 5, Fall = 3.5, Sway = 0.8, Size = 0.32 },
			victorySnow = { Pattern = "fall", Spread = 5, Fall = 2, Sway = 1.2, Size = 0.2 },
			victoryTrophy = {
				Pattern = "fountain",
				Halo = Color3.fromRGB(255, 210, 80),
				HaloPieces = 10,
				HaloRadius = 1.4,
			},
			victorySpotlight = {
				Pattern = "fountain",
				Light = Color3.fromRGB(255, 236, 196),
				Brightness = 4,
				Angle = 35,
			},
		},
		BurstSeconds = 2.5, -- how long a burst's pieces live
		HaloSpin = 1.2, -- radians a second the Trophy's halo turns
		-- Studs from the camera past which an animated cue holds its last frame: a table too far to watch closely
		-- (the next table over is about 26 studs away) costs nothing a frame
		CueAnimateDistance = 45,
		-- Inventory previews (ViewportFrames draw no beams, trails, particles or lights, so these are parts)
		PreviewSegments = 12, -- pieces a cue's shaft is drawn in
		PreviewSparks = 8, -- stand-ins for a trail's particles
		IconMarks = 5, -- a shop or inventory icon's particle marks, in the trail's Shape
	},
}

return Theme
