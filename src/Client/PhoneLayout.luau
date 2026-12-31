--!strict
-- Where the HUD goes on a phone held sideways: pure maths, with no Roblox services, so Lune tests it
-- (tests/phonelayout.spec.luau). It takes the screen, the HUD's own sizes (Theme.Ui and the others) and the phone's
-- (Theme.Phone), and gives the scale of each piece. Every length is in Roblox's screen units, which on phones are points,
-- not the panel's pixels: a 1334 x 750 phone is 667 x 375 here. PhoneHud uses it; a PC never does.

local PhoneLayout = {}

export type Screen = {
	width: number, -- the safe area: clear of notches and the home bar
	height: number,
	insetBottom: number, -- what the safe area leaves out below
	topInset: number, -- Roblox's own top bar, inside the safe area
	uiScale: number, -- the player's UI scale setting
}

-- Theme.Phone
export type Look = {
	Target: number,
	TopBarScale: number,
	RobloxButtons: number,
	Slot: number,
	BadgeScale: number,
	HintScale: number,
	HintWidth: number,
	MeterHeight: number,
	TableShare: number,
	LobbyColumns: number,
	LobbyScale: number,
	LobbyWidth: number,
	LevelScale: number,
	MomentScale: number,
}

-- The HUD's own sizes this needs, from Theme.Ui, Theme.Abilities, Theme.Controls and Theme.Kit.Button
export type Sizes = {
	padding: number,
	cardWidth: number,
	cardHeight: number,
	topBarGap: number,
	leaveWidth: number,
	leaveClear: number,
	meterHeight: number,
	spinIcon: number,
	spinTag: number,
	slotSize: number,
	slotStack: number, -- the squares, the bar and their margins, from the screen's bottom edge up
	barWidth: number,
	buttonHeight: number,
}

export type Layout = {
	uiScale: number, -- the setting, kept to what fits; never under 1, so touch targets keep their size
	topBar: number, -- each piece's scale, before uiScale
	slots: number,
	badge: number, -- the refusal badge's own scale inside the squares' box, so its words stay readable
	hints: number,
	hintWidth: number, -- a hint row's width, before its scale
	meterHeight: number,
	cardWidth: number, -- before the top bar's scale
	bottomBand: number, -- the squares' height above the safe area's bottom, uiScale included
	lobby: number,
	lobbyWidth: number, -- one lobby button's width, before its scale
	level: number,
	moments: number, -- the banner, the big moments' card and the ability's name card
}

function PhoneLayout.compute(screen: Screen, look: Look, sizes: Sizes): Layout
	local pad = sizes.padding
	local slots = look.Slot / sizes.slotSize

	-- The UI scale setting grows the HUD only until the table would get too little of the screen's height, or the spin
	-- ball over the meter would reach Roblox's top bar
	local growing = sizes.cardHeight * look.TopBarScale + sizes.slotStack * slots
	local byTable = (screen.height * (1 - look.TableShare) - 3 * pad) / growing
	local meterTop = (0.5 - sizes.meterHeight / 2) * (screen.height - screen.topInset)
	local bySpin = meterTop / (sizes.spinIcon + sizes.spinTag + 1.5 * pad)
	local uiScale = math.clamp(screen.uiScale, 1, math.max(math.min(byTable, bySpin), 1))

	-- Both cards the same width: clear of Leave at the right, and of Roblox's own buttons at the left
	local topBar = look.TopBarScale * uiScale
	local half = screen.width / 2 - sizes.topBarGap / 2 * topBar
	local beside = math.max(sizes.leaveWidth * uiScale + sizes.leaveClear + pad, look.RobloxButtons)
	local cardWidth = math.max(math.floor(math.min(sizes.cardWidth, (half - beside) / topBar)), 1)

	-- The hints share the bottom with the squares: from the bar's right end to the screen's edge
	local hintScale = look.HintScale * uiScale
	local hintRoom = screen.width / 2 - sizes.barWidth / 2 * slots * uiScale - 3 * pad
	local hintWidth = math.max(math.floor(math.min(look.HintWidth, hintRoom / hintScale)), 1)

	-- The lobby's buttons, in rows of LobbyColumns so they stay clear of the thumbstick and the jump button
	local lobby = math.max(look.LobbyScale, look.Target / sizes.buttonHeight)

	return {
		uiScale = uiScale,
		topBar = look.TopBarScale,
		slots = slots,
		badge = look.BadgeScale / slots,
		hints = look.HintScale,
		hintWidth = hintWidth,
		meterHeight = look.MeterHeight,
		cardWidth = cardWidth,
		bottomBand = sizes.slotStack * slots * uiScale + screen.insetBottom + pad,
		lobby = lobby,
		lobbyWidth = look.LobbyWidth,
		level = look.LevelScale,
		moments = look.MomentScale,
	}
end

return PhoneLayout
