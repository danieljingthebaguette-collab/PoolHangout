--!strict
-- Where the kit's floating pieces go, with no Roblox services, so Lune tests it (tests/kitmaths.spec.luau).

local KitMaths = {}

export type Box = { x: number, y: number, width: number, height: number }

-- A tooltip of `width` by `height` for `target`, `gap` away (its pointer's room): over it, or under it when there's no
-- room above, and slid sideways to stay `margin` inside the screen. Returns its top left, the pointer's middle measured
-- from the tooltip's left (still at the target when it can be, never past `corner` from an end), and whether it's under.
function KitMaths.tip(
	target: Box,
	width: number,
	height: number,
	gap: number,
	margin: number,
	corner: number,
	screenWidth: number
): (number, number, number, boolean)
	local middle = target.x + target.width / 2
	local x = math.max(math.min(middle - width / 2, screenWidth - margin - width), margin)
	local under = target.y - gap - height < margin
	local y = if under then target.y + target.height + gap else target.y - gap - height
	local pointer = math.max(math.min(middle - x, width - corner), corner)
	return x, y, pointer, under
end

-- The scale a panel `width` wide is drawn at on a screen roomX by roomY: the UI scale setting times the screen's height
-- over the design's (at least MinScale), and never wider than the screen allows.
export type MenuLook = { DesignHeight: number, MinScale: number, ScreenShare: number }
function KitMaths.menuScale(roomX: number, roomY: number, uiScale: number, width: number, look: MenuLook): number
	local scale = uiScale * math.max(roomY / look.DesignHeight, look.MinScale)
	return math.min(scale, roomX * look.ScreenShare / width)
end

-- A lobby panel pinned at its top (U27): its top edge `TopShare` of the screen down whatever its height, so switching
-- tabs or a refresh never moves the tab row under the pointer, and the tallest it can be in screen pixels, down to
-- `BottomShare` from the bottom. Returns the card's centre in pixels from the screen's top (it springs about its
-- middle) for a card `height` screen pixels tall, and that tallest height.
export type PinLook = { TopShare: number, BottomShare: number }
function KitMaths.pinned(roomY: number, height: number, look: PinLook): (number, number)
	local top = roomY * look.TopShare
	return top + height / 2, roomY * (1 - look.TopShare - look.BottomShare)
end

-- A panel's close button and header, by touch: in the panel's own units, which are drawn at `scale`, both big enough
-- that the button is at least `target` pixels, and the header a little taller than it.
function KitMaths.touchHeader(close: number, header: number, target: number, scale: number): (number, number)
	local size = math.max(close, target / scale)
	return size, math.max(header, size + (header - close) / 4)
end

return KitMaths
