--!strict
-- The settings page: the gear bottom-left of the top-down view opens it, and so does the lobby's Settings button (V).
-- Music and sound volume, camera glide, the shot camera, screen shake, control hints, UI scale and show stats, each applied at once and
-- saved (Settings). A note says so when this session's changes can't be saved. On the kit (docs/STYLE.md: Panel):
-- section bands, and rows each with a bold title, a grey line saying what it does, and its toggle, slider or choice.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Panel = require(script.Parent.Panel)
local Settings = require(script.Parent.Settings)
local Slider = require(script.Parent.Slider)
local Ui = require(script.Parent.Ui)

local SettingsPanel = {}

local menu = Theme.Menu

-- The page, once it's built
local page: Panel.Panel? = nil

-- A row with the setting's name, its line and a kit toggle at its right; returns a function that shows its value
local function toggleRow(text: string, line: string, field: string, parent: Instance, order: number): () -> ()
	local row = Panel.row(text, line, parent, order, menu.ToggleWidth)
	local button, paint = Panel.toggle(row.control)
	local function show()
		paint((Settings.get() :: any)[field] == true)
	end
	button.Activated:Connect(function()
		Settings.set(field, not (Settings.get() :: any)[field])
	end)
	show()
	return show
end

-- A row with the setting's name and a pastel button showing its choice; pressing it moves to the next one, and the
-- row's line says what the choice does. Returns a function that shows its value.
local function choiceRow(
	text: string,
	field: string,
	parent: Instance,
	order: number,
	choices: { { value: string, label: string, line: string } }
): () -> ()
	local row = Panel.row(text, "", parent, order, menu.ChoiceWidth)
	local made = Ui.kitButton("", Theme.Kit.Colors.PastelBlue, row.control)
	made.holder.AnchorPoint = Vector2.new(1, 0.5)
	made.holder.Position = UDim2.fromScale(1, 0.5)
	made.holder.Size = UDim2.fromOffset(menu.ChoiceWidth, Panel.touch(menu.ChoiceHeight))
	made.button.TextSize = menu.ChoiceTextSize
	local function index(): number
		local now = (Settings.get() :: any)[field]
		for i, choice in choices do
			if choice.value == now then
				return i
			end
		end
		return 1
	end
	local function show()
		local choice = choices[index()]
		made.button.Text = `{choice.label}  ›`
		row.line.Text = choice.line
	end
	made.button.Activated:Connect(function()
		Settings.set(field, choices[index() % #choices + 1].value)
	end)
	show()
	return show
end

-- A slider row; returns a function that shows its value
local function sliderRow(
	text: string,
	line: string,
	field: string,
	parent: Instance,
	order: number,
	range: { min: number, max: number, step: number }
): () -> ()
	local control, show = Slider.kit({
		min = range.min,
		max = range.max,
		step = range.step,
		value = (Settings.get() :: any)[field],
		label = function(value: number): string
			return `{math.round(value * 100)}%`
		end,
		-- The UI scale rescales this very card, which would move the segments under a held mouse, so it's only set
		-- on letting go; while dragging, the slider just shows the value
		onChange = if field == "uiScale"
			then nil
			else function(value: number)
				Settings.set(field, value)
			end,
		onRelease = if field == "uiScale"
			then function(value: number)
				Settings.set(field, value)
			end
			else nil,
	})
	-- On a phone the segments keep their size inside a bar tall enough for a thumb
	local tall = Panel.touch(menu.SliderHeight)
	local spare = tall - menu.SliderHeight
	local bar, value = control:FindFirstChild("Segments") :: TextButton, control:FindFirstChild("Value") :: TextLabel
	if spare > 0 then
		control.Size = UDim2.fromOffset(control.Size.X.Offset, tall)
		value.Position = UDim2.fromOffset(0, spare / 2)
		bar.Size = UDim2.fromOffset(menu.SliderWidth, tall)
		local around = Instance.new("UIPadding")
		around.PaddingTop = UDim.new(0, spare / 2)
		around.PaddingBottom = around.PaddingTop
		around.Parent = bar
	end
	local row = Panel.row(text, line, parent, order, control.Size.X.Offset)
	control.AnchorPoint = Vector2.new(1, 0.5)
	control.Position = UDim2.fromScale(1, 0.5)
	control.Parent = row.control
	return function()
		show((Settings.get() :: any)[field])
	end
end

-- Opens the page, or closes it if it's open
function SettingsPanel.toggle()
	if page then
		page.toggle()
	end
end

-- Builds the gear on `gui`, the top-down view's own screen, and the page on its own screen
function SettingsPanel.build(gui: ScreenGui, playerGui: Instance)
	-- A dark kit button, so gold stays the turn's alone
	local gear = Ui.kitButton("⚙", nil, gui)
	gear.holder.AnchorPoint = Vector2.new(0, 1)
	gear.holder.Position = UDim2.new(0, Theme.Ui.Padding, 1, -Theme.Ui.Padding)
	gear.holder.Size = UDim2.fromOffset(Theme.Ui.ButtonHeight, Theme.Ui.ButtonHeight)
	gear.button.TextSize = Theme.Ui.LargeTextSize
	gear.button.Activated:Connect(SettingsPanel.toggle)

	local made = Panel.new(playerGui, "SettingsPage", "Settings", menu.SettingsWidth)
	local list = made.content
	local volume = { min = 0, max = 1, step = 0.01 }
	local s = Config.Settings
	Panel.band("Sound", list, 1)
	Panel.band("Camera", list, 4)
	Panel.band("Screen", list, 7)
	local shows = {
		sliderRow("Music", "Background music", "music", list, 2, volume),
		sliderRow("Sound", "Ball hits, rails and pockets", "sound", list, 3, volume),
		toggleRow("Camera glide", "Ease between views; off cuts instead", "cameraGlide", list, 5),
		choiceRow("Shot camera", "shotCamera", list, 6, {
			{ value = "cinematic", label = "Cinematic", line = "Swings down behind the shot" },
			{ value = "classic", label = "Classic", line = "Stays straight above the table" },
			{ value = "reduced", label = "Reduced motion", line = "One fixed view, and no menu fades" },
		}),
		toggleRow("Screen shake", "A small shake on big hits", "screenShake", list, 8),
		toggleRow("Control hints", "The controls at the right edge", "controlHints", list, 9),
		sliderRow(
			"UI scale",
			"Buttons, cards and menus",
			"uiScale",
			list,
			10,
			{ min = s.UiScaleMin, max = s.UiScaleMax, step = s.UiScaleStep }
		),
		toggleRow("Show stats", "Frame rate and ping, bottom left", "showStats", list, 11),
	}
	-- Only while changes can't be saved: a band-coloured box, so it reads as a note and not a setting
	local note = Panel.text(
		"Your saved settings couldn't load, so changes last this session only.",
		list,
		menu.RowLineSize,
		Theme.Kit.Colors.Ink,
		true
	)
	note.LayoutOrder = 12
	note.Size = UDim2.fromScale(1, 0)
	note.AutomaticSize = Enum.AutomaticSize.Y
	note.TextWrapped = true
	note.TextXAlignment = Enum.TextXAlignment.Left
	note.BackgroundTransparency = 0
	note.BackgroundColor3 = Theme.Kit.Colors.Band
	local inset = Instance.new("UIPadding")
	inset.PaddingLeft = UDim.new(0, menu.RowInset)
	inset.PaddingRight = inset.PaddingLeft
	inset.PaddingTop = UDim.new(0, menu.RowInset / 2)
	inset.PaddingBottom = inset.PaddingTop
	inset.Parent = note
	note.Visible = false
	Settings.onChanged(function()
		for _, show in shows do
			show()
		end
		note.Visible = Settings.answered() and not Settings.saving()
	end)
	page = made
end

return SettingsPanel
