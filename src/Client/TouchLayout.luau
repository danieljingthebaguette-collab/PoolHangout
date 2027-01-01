--!strict
-- Where the touch buttons go (Client/TouchControls), in plain Luau so Lune can test them against a notch on either side
-- (tests/touchlayout.spec). In the top-down view a column beside the power meter: View, Lock (or Cancel in its place)
-- and Turn; on a phone, in the right column under the ability squares instead (Client/PhoneLayout). In the normal view
-- only View, at the right edge halfway down, between the level card and the jump button and away from the thumbstick's
-- side.

-- Rectangles in pixels from the screen's real top left
export type Area = { left: number, top: number, right: number, bottom: number }
export type Sizes = {
	meter: number, -- the width kept for the power meter, left of the column
	width: number,
	height: number,
	gap: number,
	least: number?, -- the smallest a button may be either way, at any UI scale (Config.Touch.MinTarget)
}
-- A phone's right column, from the safe area's top, with the UI scale already in it
export type Column = {
	top: number, -- where the buttons start, under the squares
	width: number, -- of a button
	gap: number,
	column: number, -- the column's own width, against the safe area's right edge
}
-- A button's top left corner, from the corner of the screen it's drawn on
export type Spot = { x: number, y: number }
export type Layout = {
	width: number,
	height: number,
	view: Spot,
	lock: Spot,
	turn: Spot,
	viewNormal: Spot,
	-- On the smallest phones there's no room for Turn under Lock, and beside it is over the table: it takes View's place
	-- while a Barrier is being placed (M27), and View hides then
	turnOverView: boolean,
}

local TouchLayout = {}

-- `gui` is what the buttons' ScreenGui covers, `safe` the screen clear of notches (Device.safeArea), `scale` the UI
-- scale. A ScreenGui that already keeps clear of the notch isn't moved a second time.
function TouchLayout.compute(gui: Area, safe: Area, sizes: Sizes, scale: number, phone: Column?): Layout
	local least = sizes.least or 0
	local width, height = math.max(sizes.width * scale, least), math.max(sizes.height * scale, least)
	local pitch = height + sizes.gap
	local left = math.max(safe.left - gui.left, 0)
	local right = math.min(safe.right, gui.right) - gui.left
	local top = math.max(safe.top - gui.top, 0)
	local bottom = math.min(safe.bottom, gui.bottom) - gui.top
	local x = left + sizes.meter * scale
	-- Lock level with the meter's middle, unless that pushes the column's ends off a short screen
	local lockY = (gui.bottom - gui.top) / 2 - height / 2
	lockY = math.max(math.min(lockY, bottom - height - pitch), top + pitch)
	if phone then
		local columnX = right - (phone.column + phone.width) / 2
		-- Not `top`: the column starts at the safe area's top, which is above a screen that starts under Roblox's bar
		local first, step = safe.top - gui.top + phone.top, height + phone.gap
		local buttonWidth = math.max(phone.width, least)
		-- Turn goes under Lock, or on the smallest phones, where that runs off the bottom, in View's place (beside Lock
		-- would be over the table's rail)
		local turn = { x = columnX, y = first + 2 * step }
		local turnOverView = turn.y + height > bottom
		if turnOverView then
			turn = { x = columnX, y = first }
		end
		return {
			width = buttonWidth,
			height = height,
			view = { x = columnX, y = first },
			lock = { x = columnX, y = first + step },
			turn = turn,
			turnOverView = turnOverView,
			-- The squares are there in the normal view too
			viewNormal = { x = columnX, y = math.max(lockY, first) },
		}
	end
	return {
		width = width,
		height = height,
		view = { x = x, y = lockY - pitch },
		lock = { x = x, y = lockY },
		turn = { x = x, y = lockY + pitch },
		turnOverView = false,
		viewNormal = { x = right - sizes.gap - width, y = lockY },
	}
end

-- The size to give a button drawn `drawn` wide that shows `shown` pixels wide on the screen (a UIScale shrinks it), so
-- it's never under `least` pixels there: a touch area round something small
function TouchLayout.hitSize(drawn: number, shown: number, least: number): number
	if shown <= 0 then
		return math.max(drawn, least)
	end
	return math.max(drawn, least * drawn / shown)
end

-- Whether (x, y) is on one of `cards` (boxes as drawn now), each grown about its middle by `grow`: 1 over the smallest
-- share of its size a card's opening spring draws it at (Theme.Motion.OpenFrom), so a touch where a springing card is
-- about to be counts as on it, and never reaches the table under it
export type Box = { x: number, y: number, width: number, height: number }
function TouchLayout.covered(x: number, y: number, cards: { Box }, grow: number): boolean
	local scale = math.max(grow, 1)
	for _, box in cards do
		local middleX, middleY = box.x + box.width / 2, box.y + box.height / 2
		if math.abs(x - middleX) <= box.width * scale / 2 and math.abs(y - middleY) <= box.height * scale / 2 then
			return true
		end
	end
	return false
end

-- Whether a card is mid-spring, by its fade alone (Motion.open fades it in over OpenFadeShare of the spring, and it's
-- drawn under its full size only inside that share; tests/touchcards.spec proves it from Theme.Motion). A card at rest
-- is opaque, so an open panel never blocks the table round its edge, only Roblox's own Active check on it does.
function TouchLayout.springing(groupTransparency: number): boolean
	return groupTransparency > 0
end

-- Which buttons show. While an ability has the table (`targeting`) Lock is gone; Cancel takes its place once there's
-- something to back out of, so not while the ability's use bar fills, and Turn shows for one that turns.
function TouchLayout.shown(
	touch: boolean,
	targeting: boolean,
	cancels: boolean,
	turns: boolean,
	turnOverView: boolean?
): { view: boolean, lock: boolean, cancel: boolean, turn: boolean }
	return {
		view = touch and not (turnOverView and targeting and turns),
		lock = touch and not targeting,
		cancel = touch and targeting and cancels,
		turn = touch and targeting and turns,
	}
end

-- Whether the touch Emote button shows: by touch, with an emote equipped, and only in the lobby. At a table (joined,
-- in a game or in the tutorial) or in the top-down view it would sit over the felt, right of the table (M27)
function TouchLayout.emoteShown(touch: boolean, equipped: boolean, atTable: boolean, topDown: boolean): boolean
	return touch and equipped and not atTable and not topDown
end

return TouchLayout
