--!strict
-- The power meter on the left of the top-down view, with its % readout in a dark box. It only shows the pull; you
-- don't drag it. On the kit's colors: a dark track with a thin pale edge, filling mint, with a short cream-white flash
-- as the pull reaches 100%. Its own screen, below Roblox's top bar, so the phones' Lock button (ShotController) lines
-- up beside it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local PhoneHud = require(script.Parent.PhoneHud)
local SpinSelector = require(script.Parent.SpinSelector)
local Ui = require(script.Parent.Ui)

local PowerMeter = {}

-- The meter, once it's built: its screen, its track, its fill, its flash and its % readout
local meter: { gui: ScreenGui, track: Frame, fill: Frame, flash: Frame, percent: TextLabel }? = nil
-- Whether you can shoot (set), and whether the shot camera is holding the controls back (setPaused)
local shown, paused = false, false
-- The last pull shown, so the flash plays once each time the pull climbs to 100%
local lastShare = 0
local flashTween: Tween? = nil

local function refresh()
	if meter then
		meter.gui.Enabled = shown and not paused
	end
end

function PowerMeter.build(playerGui: Instance)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PowerMeter"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	-- Centered in the space the view keeps clear on the left. Active, so pressing it doesn't start a pull. Square
	-- corners, like every kit piece.
	local track = Instance.new("Frame")
	track.AnchorPoint = Vector2.new(0.5, 0.5)
	track.Position = UDim2.new(0, Theme.Ui.MeterReserve / 2, 0.5, 0)
	track.Size = UDim2.new(0, Theme.Ui.MeterTrack, Theme.Ui.MeterHeight, 0)
	track.BackgroundColor3 = Theme.Colors.MeterTrack
	track.BorderSizePixel = 0
	track.Active = true
	track.Parent = gui
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = Theme.Colors.MeterEdge
	edge.Thickness = Theme.Ui.MeterEdge
	edge.Parent = track
	-- Fills up from the bottom as you pull
	local fill = Instance.new("Frame")
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.Size = UDim2.fromScale(1, 0)
	fill.BackgroundColor3 = Theme.Colors.MeterFill
	fill.BorderSizePixel = 0
	fill.Parent = track
	-- Over the whole track, see-through until the pull reaches 100%
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Theme.Colors.MeterFlash
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.ZIndex = 2
	flash.Parent = track
	local percent = Ui.label("0%", gui)
	percent.AnchorPoint = Vector2.new(0.5, 0)
	percent.Position = UDim2.new(0, Theme.Ui.MeterReserve / 2, 0.5 + Theme.Ui.MeterHeight / 2, Theme.Ui.Padding)
	percent.Size = UDim2.fromOffset(Theme.Ui.MeterReserve - Theme.Ui.Padding, Theme.Ui.LargeTextSize + Theme.Ui.Padding)
	percent.TextSize = Theme.Ui.LargeTextSize
	percent.BackgroundTransparency = 0
	percent.BackgroundColor3 = Theme.Colors.MeterTrack
	percent.TextColor3 = Theme.Colors.DarkText
	-- The spin selector sits over the meter and shows whenever it does
	SpinSelector.build(gui, 0.5 - Theme.Ui.MeterHeight / 2)
	gui.Parent = playerGui
	meter = { gui = gui, track = track, fill = fill, flash = flash, percent = percent }
	-- On a phone the meter keeps its top, under the spin ball, and is shorter, so its % clears the gear. Its height is
	-- divided by the UI scale, which would grow it both ways over them.
	PhoneHud.follow(function(phone)
		local height = if phone then phone.meterHeight else Theme.Ui.MeterHeight
		local middle = 0.5 + (height - Theme.Ui.MeterHeight) / 2
		local tall = if phone then height / phone.uiScale else height
		track.Position = UDim2.new(0, Theme.Ui.MeterReserve / 2, middle, 0)
		track.Size = UDim2.new(0, Theme.Ui.MeterTrack, tall, 0)
		percent.Position = UDim2.new(0, Theme.Ui.MeterReserve / 2, middle + height / 2, Theme.Ui.Padding)
	end)
end

-- A short cream-white flash over the meter, fading out
local function playFlash(flash: Frame)
	if flashTween then
		flashTween:Cancel()
	end
	flash.BackgroundTransparency = Theme.Ui.MeterFlashTransparency
	local tween = TweenService:Create(
		flash,
		TweenInfo.new(Theme.Ui.MeterFlashSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = 1 }
	)
	tween:Play()
	flashTween = tween
end

-- The top of the orange stretch while an ability raises it past Power Shot's (development: 200% Shot); nil for
-- Power Shot's own
local overTop: number? = nil
function PowerMeter.setOverTop(top: number?)
	overTop = top
end

-- Shows the pull, 0 to 1, or hides the meter with nil while you can't shoot. With Power Shot it goes past 1: the meter
-- stays full and an orange fill rises again from the bottom, up to Config.Items.PowerShotMax. Orange is only for that
-- extra stretch.
function PowerMeter.set(share: number?)
	if not meter then
		return
	end
	shown = share ~= nil
	refresh()
	-- An open spin selector closes once you can't shoot, so it never comes back open on a later turn
	if share == nil or share > 0 then
		SpinSelector.close()
	end
	if share then
		local over = share > 1
		meter.track.BackgroundColor3 = if over then Theme.Colors.MeterFill else Theme.Colors.MeterTrack
		meter.fill.BackgroundColor3 = if over then Theme.Colors.PowerOver else Theme.Colors.MeterFill
		local height = if over then (share - 1) / ((overTop or Config.Items.PowerShotMax) - 1) else share
		meter.fill.Size = UDim2.fromScale(1, math.clamp(height, 0, 1))
		meter.percent.Text = `{math.round(share * 100)}%`
		if share >= 1 and lastShare < 1 then
			playFlash(meter.flash)
		end
	end
	lastShare = share or 0
end

-- Hides the meter and the spin ball on it while the shot camera shows the table from low down, like the aim line and
-- the hints, and brings them back as they were
function PowerMeter.setPaused(on: boolean)
	paused = on
	if on then
		SpinSelector.close()
	end
	refresh()
end

return PowerMeter
