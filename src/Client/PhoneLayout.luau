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
	EdgePad: number,
	TopBarScale: number,
	CardHeight: number,
	SideColumn: number,
	ColumnTop: number,
	ColumnGap: number,
	ColumnButton: number,
	TouchButtons: number,
	RobloxButtons: number,
	Slot: number,
	SlotGap: number,
	SlotBar: number,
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
	topBarGap: number,
	leaveClear: number,
	meterHeight: number,
	spinIcon: number,
	spinTag: number,
	slotSize: number,
	hintHeight: number,
	touchHeight: number, -- Leave and the touch buttons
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
	-- What the table's view keeps clear, in screen units with uiScale included: the cards above, the hints below (down to
	-- the screen's real bottom, home bar included), and a column inside the safe area at each side
	topBand: number,
	bottomBand: number,
	sideColumn: number,
	-- The right column, down from the safe area's top, uiScale included: where the ability squares start, and where the
	-- touch buttons go under them, each `touchWidth` wide and centred in the column
	slotsTop: number,
	touchTop: number,
	touchWidth: number,
	touchGap: number,
	lobby: number,
	lobbyWidth: number, -- one lobby button's width, before its scale
	level: number,
	moments: number, -- the banner, the big moments' card and the ability's name card
}

function PhoneLayout.compute(screen: Screen, look: Look, sizes: Sizes): Layout
	local pad = sizes.padding
	local slots = look.Slot / sizes.slotSize

	-- The UI scale setting grows the HUD only until the table would get too little of the screen's height, the right
	-- column would run off the bottom, or the spin ball over the meter would reach Roblox's top bar
	local topBand = look.CardHeight * look.TopBarScale + 2 * look.EdgePad
	local bottomBand = sizes.hintHeight * look.HintScale + 2 * look.EdgePad
	local byTable = (screen.height * (1 - look.TableShare) - screen.insetBottom) / (topBand + bottomBand)
	local slotsHeight = 2 * look.Slot + 2 * look.SlotGap + look.SlotBar
	local columnGaps = look.ColumnTop + look.SlotGap + look.TouchButtons * look.ColumnGap
	local byColumn = (screen.height - columnGaps) / ((1 + look.TouchButtons) * sizes.touchHeight + slotsHeight)
	local meterTop = (0.5 - sizes.meterHeight / 2) * (screen.height - screen.topInset)
	local bySpin = meterTop / (sizes.spinIcon + sizes.spinTag + 1.5 * pad)
	local uiScale = math.clamp(screen.uiScale, 1, math.max(math.min(byTable, byColumn, bySpin), 1))
	local slotsTop = look.ColumnTop + sizes.touchHeight * uiScale + look.SlotGap
	local sideColumn = look.SideColumn * uiScale

	-- Both cards the same width: clear of Leave at the right, and of Roblox's own buttons at the left
	local topBar = look.TopBarScale * uiScale
	local half = screen.width / 2 - sizes.topBarGap / 2 * topBar
	local beside = math.max(sideColumn + sizes.leaveClear, look.RobloxButtons)
	local cardWidth = math.max(math.floor(math.min(sizes.cardWidth, (half - beside) / topBar)), 1)

	-- Two hints side by side along the bottom, between the two columns
	local hintScale = look.HintScale * uiScale
	local hintRoom = (screen.width - 2 * sideColumn - look.ColumnGap * hintScale) / 2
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
		topBand = topBand * uiScale,
		bottomBand = bottomBand * uiScale + screen.insetBottom,
		sideColumn = sideColumn,
		slotsTop = slotsTop,
		touchTop = slotsTop + slotsHeight * uiScale + look.ColumnGap,
		touchWidth = look.ColumnButton * uiScale,
		touchGap = look.ColumnGap,
		lobby = lobby,
		lobbyWidth = look.LobbyWidth,
		level = look.LevelScale,
		moments = look.MomentScale,
	}
end

return PhoneLayout
