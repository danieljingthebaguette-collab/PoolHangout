--!strict
-- The phone HUD's layout while the device is a phone (Device.isPhone), or nil on a PC. The HUD's parts read it with
-- `get` and hear it change with `follow`; the maths is in PhoneLayout and the sizes in Theme.Phone. On a PC nothing here
-- calls anyone, so every part keeps exactly the layout it was built with.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)

local Device = require(script.Parent.Device)
local PhoneLayout = require(script.Parent.PhoneLayout)
local UiScale = require(script.Parent.UiScale)

local PhoneHud = {}

local current: PhoneLayout.Layout? = nil
local listeners: { (PhoneLayout.Layout?) -> () } = {}

local ui = Theme.Ui
local SIZES: PhoneLayout.Sizes = {
	padding = ui.Padding,
	cardWidth = ui.CardWidth,
	topBarGap = ui.TopBarGap,
	leaveClear = ui.LeaveClear,
	meterHeight = ui.MeterHeight,
	spinIcon = ui.SpinIcon,
	spinTag = ui.SpinTag,
	slotSize = Theme.Abilities.SlotSize,
	hintHeight = Theme.Controls.Height,
	touchHeight = ui.ButtonHeight,
	buttonHeight = Theme.Kit.Button.Height,
}

local function compute(setting: number): PhoneLayout.Layout
	local camera = workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.one
	local safe = Device.safeArea()
	return PhoneLayout.compute({
		width = safe.Width,
		height = safe.Height,
		insetBottom = math.max(viewport.Y - safe.Max.Y, 0),
		topInset = GuiService:GetGuiInset().Y,
		uiScale = setting,
	}, Theme.Phone, SIZES)
end

local function refresh()
	if not Device.isPhone() then
		-- A tablet by touch is never drawn under 1 either, so its panels' buttons and tabs keep a thumb's size (M29,
		-- tests/touchpanels.spec); a PC keeps the whole setting
		UiScale.setBounds(if Device.isTouch() then 1 else nil, nil)
		if current then
			current = nil
			for _, listener in listeners do
				task.spawn(listener, nil)
			end
		end
		return
	end
	-- As far as the setting may grow the HUD here, then the layout at the setting kept inside that. The bounds are set
	-- after the layout, since changing them tells the parts that listen to UiScale.
	local most = compute(math.huge).uiScale
	local layout = compute(math.clamp(UiScale.setting(), 1, most))
	current = layout
	UiScale.setBounds(1, most)
	for _, listener in listeners do
		task.spawn(listener, layout)
	end
end

-- The layout to use now, or nil on a PC
function PhoneHud.get(): PhoneLayout.Layout?
	return current
end

-- Calls `listener` with the layout: at once if this is a phone, and each time it changes (nil: back to a PC's). Never
-- called on a PC that stays one. Returns a function that stops it, for a part that's taken down.
function PhoneHud.follow(listener: (PhoneLayout.Layout?) -> ()): () -> ()
	table.insert(listeners, listener)
	if current then
		listener(current)
	end
	return function()
		local at = table.find(listeners, listener)
		if at then
			table.remove(listeners, at)
		end
	end
end

-- Starts following the device, before the HUD's parts are built. The HUD is built once and never reset, so these
-- connections last as long as it does.
function PhoneHud.start()
	-- By touch, wait for the camera to know the screen's size: the panels are built just after this, once, and size
	-- their buttons by whether it's a phone
	if Device.isTouch() then
		local giveUp = os.clock() + 5
		while os.clock() < giveUp do
			local camera = workspace.CurrentCamera
			if camera and camera.ViewportSize.X > 1 then
				break
			end
			task.wait()
		end
	end
	Device.changed:Connect(refresh)
	UiScale.onSetting(refresh)
	local size: RBXScriptConnection? = nil
	local function watchCamera()
		if size then
			size:Disconnect()
		end
		local camera = workspace.CurrentCamera
		size = if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(refresh) else nil
		refresh()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	watchCamera()
end

return PhoneHud
