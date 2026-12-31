--!strict
-- The "UI scale" setting: one number the HUD is drawn at, from Config.Settings' range. `apply` gives every element of a
-- screen a UIScale, so each grows or shrinks toward the edge it's anchored to. Screens that size themselves to the
-- screen's height (ItemSlots, LobbyButtons) multiply by `get()` and listen with `onChanged`, as does anything placed
-- under the top bar. On a phone, PhoneHud keeps the number to what fits (`setBounds`) and gives some elements a scale of
-- their own on top of it (`setFactor`).

local UiScale = {}

-- The player's setting, and the number the HUD is drawn at: the same unless a phone's bounds hold it
local setting = 1
local scale = 1
local lowest: number? = nil
local highest: number? = nil
-- Every UIScale `apply` made, so a change reaches them all
local scales: { UIScale } = {}
-- An element's own scale on top of the setting, for the few that have one. Whoever sets one on an element it later
-- destroys clears it with nil first.
local factors: { [Instance]: number? } = {}
local listeners: { (number) -> () } = {}
local settingListeners: { () -> () } = {}

function UiScale.get(): number
	return scale
end

-- The player's own setting, before any bounds
function UiScale.setting(): number
	return setting
end

-- Calls `listener` with the new scale whenever it changes. Returns a function that stops it.
function UiScale.onChanged(listener: (number) -> ()): () -> ()
	table.insert(listeners, listener)
	return function()
		local at = table.find(listeners, listener)
		if at then
			table.remove(listeners, at)
		end
	end
end

-- Calls `listener` whenever the player's setting changes, before the bounds are applied
function UiScale.onSetting(listener: () -> ())
	table.insert(settingListeners, listener)
end

local function refresh()
	local low: number, high: number = lowest or -math.huge, highest or math.huge
	local value: number = math.min(math.max(setting, low), high)
	if value == scale then
		return
	end
	scale = value
	for i = #scales, 1, -1 do
		local each = scales[i]
		if each.Parent then
			each.Scale = value * (factors[each.Parent] or 1)
		else
			table.remove(scales, i)
		end
	end
	for _, listener in table.clone(listeners) do
		task.spawn(listener, value)
	end
end

function UiScale.set(value: number)
	if value == setting then
		return
	end
	setting = value
	for _, listener in settingListeners do
		listener()
	end
	refresh()
end

-- Keeps the scale between two numbers whatever the setting, or lets it go again with nils
function UiScale.setBounds(low: number?, high: number?)
	lowest, highest = low, high
	refresh()
end

-- Draws `item`, a direct child of a screen given to `apply`, at `factor` times the setting; nil goes back to the setting
function UiScale.setFactor(item: GuiObject, factor: number?)
	factors[item] = factor
	for _, each in scales do
		if each.Parent == item then
			each.Scale = scale * (factor or 1)
		end
	end
end

local function give(item: Instance)
	if item:IsA("GuiObject") and not item:FindFirstChildOfClass("UIScale") then
		-- Forget those of destroyed elements, so a tray per table switch doesn't add up
		for i = #scales, 1, -1 do
			if not scales[i].Parent then
				table.remove(scales, i)
			end
		end
		local each = Instance.new("UIScale")
		each.Scale = scale * (factors[item] or 1)
		each.Parent = item
		table.insert(scales, each)
	end
end

-- Scales every element of `gui`, those added later included
function UiScale.apply(gui: ScreenGui)
	for _, child in gui:GetChildren() do
		give(child)
	end
	gui.ChildAdded:Connect(give)
end

return UiScale
