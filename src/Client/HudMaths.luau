--!strict
-- Sizes the table HUD works out from the window, with no Roblox services, so Lune tests them
-- (tests/hudmaths.spec.luau).

local HudMaths = {}

export type TraySizes = {
	padding: number,
	leaveHeight: number, -- the Leave button over it
	bottomBand: number, -- kept clear for the control hints under it (Hints.bottomBand)
	width: number,
	gap: number, -- between balls
}
export type Tray = { top: number, height: number, ball: number }

-- The share of the tray's width a ball takes at most
HudMaths.TRAY_BALL = 0.8
HudMaths.TRAY_BALLS = 15

-- The sunk-ball tray in a window `screenHeight` tall at UI scale `scale`, in screen pixels: from under Leave down to the
-- hints, both of which grow with the scale, and how big each ball is once all 15 are down.
function HudMaths.tray(screenHeight: number, scale: number, sizes: TraySizes): Tray
	local top = sizes.leaveHeight * scale + 2 * sizes.padding
	local height = math.max(screenHeight - top - sizes.bottomBand * scale, 0)
	local each = (height - 2 * sizes.padding) / HudMaths.TRAY_BALLS - sizes.gap
	return { top = top, height = height, ball = math.max(math.min(HudMaths.TRAY_BALL * sizes.width, each), 0) }
end

return HudMaths
