--!strict
-- The opening, once per join (Config.Intro, Theme.Intro):
--
-- 1. Loading: a near-black screen with the POOL! word, a bar following the city's build (City's "Progress"
--    attribute) and Skip. The city builds behind it.
-- 2. The flight, once the city is ready (or after LoadTimeout): down a city street, up beside the tower and out over
--    the rooftop to an angled view of the deck with the sunset sky above it (Shared/IntroPath). The loading screen
--    fades as it starts.
-- 3. The menu over that view: the POOL! title sweeping in letter by letter, a cream card under it while it's
--    Christmas, and a Play button (Enter works too).
-- 4. Play: the menu slides away, the camera eases down to behind the character, and the game is handed back.
--
-- Skip, any time before the menu, leaves out the flight: the menu comes as soon as the city is built. With the
-- Reduced motion shot camera (Settings) there's no flight: a slow drift toward the rooftop, then the menu, and the
-- title fades in rather than sweeping.
--
-- Until Play this screen owns the camera (Scriptable, set every frame after Roblox's own camera), keeps the mouse
-- free, holds the character still (the PlayerModule's controls), turns the table prompts off and swallows the
-- game's keys (F, Space, 1, 2, the lobby's Z X C V, E, Shift Lock's Shift), so no table view, shot camera or Shift
-- Lock can take the camera mid-opening; every other ScreenGui is hidden and put back at Play.
--
-- Nothing can leave a player stuck in it: each phase runs protected and an error hands the game back at once, a
-- deadline (Config.Intro.Deadline) hands it back if the menu never comes, and Play waits for a character only so
-- long (CharacterWait) before handing back without the camera's ease.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local IntroPath = require(ReplicatedStorage.Shared.IntroPath)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Card = require(script.Parent.Card)
local Season = require(script.Parent.Season)
local Settings = require(script.Parent.Settings)
local Ui = require(script.Parent.Ui)

local Intro = {}

local SINK_ACTION = "IntroSink"
local PLAY_ACTION = "IntroPlay"
local CAMERA_STEP = "IntroCamera"
-- Above every binding the game makes (ContextActionService's Default is 2000)
local SINK_PRIORITY = 3000
local SUNK_KEYS = {
	Enum.KeyCode.F,
	Enum.KeyCode.Space,
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Z,
	Enum.KeyCode.X,
	Enum.KeyCode.C,
	Enum.KeyCode.V,
	Enum.KeyCode.E,
	Enum.KeyCode.R,
	Enum.KeyCode.K,
	Enum.KeyCode.LeftShift,
	Enum.KeyCode.RightShift,
}

local running = false
local finished = false
local doneListeners: { () -> () } = {}

-- Whether the opening is still on (the game's own screens and keys can wait for it)
function Intro.active(): boolean
	return running
end

-- Calls `listener` once the opening hands the game back (at once if it already has, or never ran)
function Intro.onDone(listener: () -> ())
	if finished then
		task.spawn(listener)
	else
		table.insert(doneListeners, listener)
	end
end

local function smoother(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * x * (x * (x * 6 - 15) + 10)
end

local function vector(p: IntroPath.Point): Vector3
	return Vector3.new(p.x, p.y, p.z)
end

local function poseAt(t: number): CFrame
	local at, look = IntroPath.at(t)
	return CFrame.lookAt(vector(at), vector(look))
end

local function controls(): any?
	local player = Players.LocalPlayer
	local scripts = player:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	if not (module and module:IsA("ModuleScript")) then
		return nil
	end
	local ok, playerModule = pcall(require, module)
	if not ok then
		return nil
	end
	local got, result = pcall(function()
		return (playerModule :: any):GetControls()
	end)
	return if got then result else nil
end

function Intro.start()
	if running or finished or not Config.Intro.Enabled then
		finished = true
		return
	end
	running = true
	local intro = Config.Intro
	local look = Theme.Intro
	local sizes = look.Layout
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local camera = workspace.CurrentCamera
	local connections: { RBXScriptConnection } = {}
	local reduced = Settings.get().shotCamera == "reduced"

	-- Every other ScreenGui hides until Play. A screen its owner turns on meanwhile is turned on at Play; one it
	-- turns off after that can't be seen (it's already off), so it comes back on at Play too, and the owners that
	-- switch screens as the game changes (the F reminder, the HUD) put it right on their next check
	local wanted: { [ScreenGui]: boolean } = {}
	local function hold(gui: Instance)
		if not gui:IsA("ScreenGui") or gui.Name == "Intro" or wanted[gui] ~= nil then
			return
		end
		wanted[gui] = gui.Enabled
		gui.Enabled = false
		table.insert(
			connections,
			gui:GetPropertyChangedSignal("Enabled"):Connect(function()
				if running and gui.Enabled then
					wanted[gui] = true
					gui.Enabled = false
				end
			end)
		)
	end
	for _, gui in playerGui:GetChildren() do
		hold(gui)
	end
	table.insert(connections, playerGui.ChildAdded:Connect(hold))

	-- The game's keys do nothing until Play
	ContextActionService:BindActionAtPriority(SINK_ACTION, function()
		return Enum.ContextActionResult.Sink
	end, false, SINK_PRIORITY, table.unpack(SUNK_KEYS))
	ProximityPromptService.Enabled = false
	local held = controls()
	if held then
		pcall(function()
			held:Disable()
		end)
	end

	-- The screen --------------------------------------------------------------------------------------------------
	local gui = Instance.new("ScreenGui")
	gui.Name = "Intro"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = look.DisplayOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	local function scale(): number
		return camera.ViewportSize.Y / Theme.Menu.DesignHeight
	end

	local loading = Instance.new("Frame")
	loading.Name = "Loading"
	loading.Size = UDim2.fromScale(1, 1)
	loading.BackgroundColor3 = look.Loading
	loading.BorderSizePixel = 0
	loading.ZIndex = 10
	loading.Parent = gui
	local word = Instance.new("TextLabel")
	word.BackgroundTransparency = 1
	word.AnchorPoint = Vector2.new(0.5, 0.5)
	word.Position = UDim2.fromScale(0.5, sizes.LoadingWordTop)
	word.FontFace = Theme.DisplayFont
	word.Text = "POOL!"
	word.TextColor3 = look.TitleColor
	word.ZIndex = 11
	word.Parent = loading
	local track = Instance.new("Frame")
	track.AnchorPoint = Vector2.new(0.5, 0)
	track.BackgroundColor3 = look.LoadingTrack
	track.BorderSizePixel = 0
	track.ZIndex = 11
	track.Parent = loading
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(0, 1)
	bar.BackgroundColor3 = look.TitleColor
	bar.BorderSizePixel = 0
	bar.ZIndex = 12
	bar.Parent = track
	local status = Instance.new("TextLabel")
	status.BackgroundTransparency = 1
	status.AnchorPoint = Vector2.new(0.5, 0)
	status.FontFace = Theme.Font
	status.Text = look.LoadingText
	status.TextColor3 = look.LoadingTextColor
	status.ZIndex = 11
	status.Parent = loading

	local skip = Ui.kitButton(look.SkipText, nil, gui)
	skip.holder.Name = "Skip"
	skip.holder.AnchorPoint = Vector2.new(1, 0)
	skip.holder.ZIndex = 20
	for _, child in skip.holder:GetDescendants() do
		if child:IsA("GuiObject") then
			child.ZIndex += 20
		end
	end

	-- The title: one label a letter, so each can sweep in
	local title = Instance.new("Frame")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, look.TitleTop)
	title.Visible = false
	title.Parent = gui
	local letters: { TextLabel } = {}
	local shadows: { TextLabel } = {}
	for _, char in { "P", "O", "O", "L", "!" } do
		local shadow = Instance.new("TextLabel")
		shadow.BackgroundTransparency = 1
		shadow.FontFace = Theme.DisplayFont
		shadow.Text = char
		shadow.TextColor3 = look.TitleShadowColor
		shadow.TextTransparency = 1
		shadow.ZIndex = 1
		shadow.Parent = title
		table.insert(shadows, shadow)
		local letter = Instance.new("TextLabel")
		letter.BackgroundTransparency = 1
		letter.FontFace = Theme.DisplayFont
		letter.Text = char
		letter.TextColor3 = look.TitleColor
		letter.TextTransparency = 1
		letter.ZIndex = 2
		letter.Parent = title
		local stroke = Instance.new("UIStroke")
		stroke.Color = look.TitleStrokeColor
		stroke.Transparency = 1
		stroke.Parent = letter
		table.insert(letters, letter)
	end
	-- The season's line: ink on a cream kit card (text over the world sits on a card)
	local tag = Instance.new("CanvasGroup")
	tag.Name = "Subtitle"
	tag.AnchorPoint = Vector2.new(0.5, 0)
	tag.GroupTransparency = 1
	tag.Visible = false
	tag.Parent = gui
	local tagCard = Instance.new("Frame")
	tagCard.Size = UDim2.fromScale(1, 1)
	tagCard.Parent = tag
	Card.style(tagCard, false, true)
	local subtitle = Instance.new("TextLabel")
	subtitle.BackgroundTransparency = 1
	subtitle.Size = UDim2.fromScale(1, 1)
	subtitle.FontFace = Theme.Font
	subtitle.Text = look.Subtitle
	subtitle.TextColor3 = Theme.Kit.Colors.Ink
	subtitle.ZIndex = 3
	subtitle.Parent = tag
	local christmas = Season.wanted() == "Christmas"

	local play = Ui.kitButton(look.PlayText, Theme.Menu.Mint, gui)
	play.holder.Name = "Play"
	play.holder.AnchorPoint = Vector2.new(0.5, 1)
	play.holder.Visible = false
	play.button.TextColor3 = Theme.Kit.Colors.Ink
	play.button.FontFace = Theme.DisplayFont
	-- On the holder, not the button: the button clips its children and tints them with its gradient
	local hint = Ui.keyTab(look.PlayHint, play.holder, 0, 0)
	hint.Name = "Hint"

	-- Every size from the screen's height
	local function layout()
		local k = scale()
		word.TextSize = look.LoadingWordSize * k
		word.Size =
			UDim2.fromOffset(look.LoadingWordSize * sizes.WordBox.X * k, look.LoadingWordSize * sizes.WordBox.Y * k)
		track.Position = UDim2.fromScale(0.5, sizes.LoadingBarTop)
		track.Size = UDim2.fromOffset(look.LoadingBar.Width * k, look.LoadingBar.Height * k)
		status.Position = UDim2.new(0.5, 0, sizes.LoadingBarTop, (look.LoadingBar.Height + sizes.StatusGap) * k)
		status.TextSize = look.LoadingTextSize * k
		status.Size = UDim2.fromOffset(sizes.StatusWidth * k, look.LoadingTextSize * sizes.LineHeight * k)
		skip.holder.Size = UDim2.fromOffset(look.SkipSize.X * k, look.SkipSize.Y * k)
		skip.holder.Position = UDim2.new(1, -look.Margin * k, 0, look.SkipTop * k)
		skip.button.TextSize = look.SkipTextSize * k
		local size = look.TitleSize * k
		local height = size * sizes.LetterHeight
		local x = 0
		local widths: { number } = {}
		for n, letter in letters do
			local w = size * look.LetterWidths[n]
			widths[n] = w
			letter.TextSize = size
			letter.Size = UDim2.fromOffset(w, height)
			shadows[n].TextSize = size
			shadows[n].Size = letter.Size
			x += w + (if n < #letters then look.LetterGap * k else 0)
		end
		title.Size = UDim2.fromOffset(x, height)
		local at = 0
		for n, letter in letters do
			letter:SetAttribute("Home", at)
			letter.Position = UDim2.fromOffset(at, 0)
			shadows[n].Position = UDim2.fromOffset(at + look.TitleShadow.Offset * k, look.TitleShadow.Offset * k)
			local stroke = letter:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Thickness = look.TitleStroke * k
			end
			at += widths[n] + look.LetterGap * k
		end
		subtitle.TextSize = look.SubtitleSize * k
		tag.Size = UDim2.fromOffset(look.SubtitleCard.X * k, look.SubtitleCard.Y * k)
		tag.Position = UDim2.new(0.5, 0, look.TitleTop, height / 2 + look.SubtitleGap * k)
		play.holder.Size = UDim2.fromOffset(look.PlaySize.X * k, look.PlaySize.Y * k)
		play.holder.Position = UDim2.new(0.5, 0, 1, -look.PlayBottom * k)
		play.button.TextSize = look.PlayTextSize * k
		hint.Size = UDim2.fromOffset(look.HintSize.X * k, look.HintSize.Y * k)
		hint.TextSize = look.HintTextSize * k
	end
	layout()
	table.insert(connections, camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout))

	-- The camera ---------------------------------------------------------------------------------------------------
	local pose = poseAt(0)
	RunService:BindToRenderStep(CAMERA_STEP, Enum.RenderPriority.Last.Value, function()
		local now = workspace.CurrentCamera
		if now then
			now.CameraType = Enum.CameraType.Scriptable
			now.CFrame = pose
		end
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	end)

	-- Handing back ------------------------------------------------------------------------------------------------
	local phase = "loading"
	local function finish()
		if not running then
			return
		end
		running = false
		finished = true
		phase = "done"
		RunService:UnbindFromRenderStep(CAMERA_STEP)
		ContextActionService:UnbindAction(SINK_ACTION)
		ContextActionService:UnbindAction(PLAY_ACTION)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		for each, enabled in wanted do
			if each.Parent then
				each.Enabled = enabled
			end
		end
		ProximityPromptService.Enabled = true
		if held then
			pcall(function()
				held:Enable()
			end)
		end
		local now = workspace.CurrentCamera
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if now then
			if humanoid then
				now.CameraSubject = humanoid
			end
			now.CameraType = Enum.CameraType.Custom
		end
		gui:Destroy()
		for _, listener in doneListeners do
			task.spawn(listener)
		end
		table.clear(doneListeners)
	end

	-- Runs `body` protected: any error hands the game back rather than leaving the player in the opening
	local function guarded(body: () -> ())
		local problem: string? = nil
		local ok = xpcall(body, function(message: any)
			problem = debug.traceback(tostring(message))
			return nil
		end)
		if not ok then
			warn("Intro: handing back after an error: " .. tostring(problem))
			finish()
		end
	end

	-- The menu never came (a stall nobody foresaw): hand back
	task.delay(intro.Deadline, function()
		if running and phase ~= "menu" and phase ~= "leaving" then
			warn("Intro: handing back at the deadline, still in " .. phase)
			finish()
		end
	end)

	-- The phases --------------------------------------------------------------------------------------------------
	local skipped = false
	-- Skip leaves out the flight. While the city is still building, the loading screen stays until it's done, so
	-- nobody lands on a half-built city, and then the menu comes straight away
	skip.button.Activated:Connect(function()
		skipped = true
		skip.holder.Visible = false
		if phase == "loading" then
			status.Text = look.SkippedText
		end
	end)

	local function fade(item: Instance, property: string, to: number, seconds: number)
		TweenService:Create(
			item,
			TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				[property] = to,
			} :: any
		):Play()
	end

	local function showTitle()
		title.Visible = true
		local k = scale()
		for n, letter in letters do
			local home = letter:GetAttribute("Home") :: number
			local stroke = letter:FindFirstChildOfClass("UIStroke")
			local shadow = shadows[n]
			local lag = (n - 1) * look.LetterStagger
			local bang = n == #letters
			if reduced then
				task.delay(lag, function()
					fade(letter, "TextTransparency", 0, look.LetterSeconds)
					fade(shadow, "TextTransparency", look.TitleShadow.Transparency, look.LetterSeconds)
					if stroke then
						fade(stroke, "Transparency", 0, look.LetterSeconds)
					end
				end)
				continue
			end
			-- Sweep in from the left, or drop in from above for the "!", with an overshoot that settles
			letter.Position = if bang
				then UDim2.fromOffset(home, -look.BangDrop * k)
				else UDim2.fromOffset(home - look.LetterTravel * k, 0)
			letter.Rotation = if bang then look.BangTilt else 0
			task.delay(lag, function()
				local seconds = if bang then look.BangSeconds else look.LetterSeconds
				local info = TweenInfo.new(seconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
				TweenService:Create(letter, info, { Position = UDim2.fromOffset(home, 0), Rotation = 0 }):Play()
				fade(letter, "TextTransparency", 0, seconds * look.LetterFadeShare)
				fade(shadow, "TextTransparency", look.TitleShadow.Transparency, seconds)
				if stroke then
					fade(stroke, "Transparency", 0, seconds * look.LetterFadeShare)
				end
			end)
		end
		if christmas then
			task.delay(look.TitleSettleSeconds, function()
				if running then
					tag.Visible = true
					fade(tag, "GroupTransparency", 0, look.ButtonSeconds)
				end
			end)
		end
	end

	local function showPlay()
		play.holder.Visible = true
		local home = play.holder.Position
		if not reduced then
			play.holder.Position = home + UDim2.fromOffset(0, look.PlayRise * scale())
			TweenService:Create(
				play.holder,
				TweenInfo.new(look.ButtonSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Position = home }
			):Play()
		end
	end

	-- Play: the menu goes, the camera eases down behind the character, then the game has it back
	local function enter()
		if phase ~= "menu" then
			return
		end
		phase = "leaving"
		guarded(function()
			play.flash()
			local out = TweenInfo.new(look.OutSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			for n, letter in letters do
				TweenService:Create(letter, out, { TextTransparency = 1 }):Play()
				TweenService:Create(shadows[n], out, { TextTransparency = 1 }):Play()
				local stroke = letter:FindFirstChildOfClass("UIStroke")
				if stroke then
					TweenService:Create(stroke, out, { Transparency = 1 }):Play()
				end
			end
			TweenService:Create(tag, out, { GroupTransparency = 1 }):Play()
			TweenService:Create(
				play.holder,
				out,
				{ Position = play.holder.Position + UDim2.fromOffset(0, look.PlayDrop * scale()) }
			):Play()
			-- The character, if it comes in time; without one, hand back where the camera is
			local since = os.clock()
			local character = player.Character
			while not character and os.clock() - since < intro.CharacterWait do
				task.wait()
				character = player.Character
			end
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				local from = pose
				local behind = root.CFrame * CFrame.new(0, look.HandBack.Height, look.HandBack.Distance)
				local target =
					CFrame.lookAt(behind.Position, root.Position + Vector3.new(0, look.HandBack.LookHeight, 0))
				local seconds = if reduced or not Settings.get().cameraGlide then 0 else intro.HandBackSeconds
				local start = os.clock()
				while seconds > 0 and os.clock() - start < seconds do
					pose = from:Lerp(target, smoother((os.clock() - start) / seconds))
					RunService.RenderStepped:Wait()
				end
				pose = target
			end
		end)
		finish()
	end
	play.button.Activated:Connect(function()
		task.spawn(enter)
	end)
	ContextActionService:BindActionAtPriority(PLAY_ACTION, function(_, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin then
			task.spawn(enter)
		end
		return Enum.ContextActionResult.Sink
	end, false, SINK_PRIORITY + 1, Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter)

	task.spawn(guarded, function()
		-- 1. Loading, until the city is built or the time runs out
		local started = os.clock()
		while os.clock() - started < intro.LoadTimeout do
			local city = workspace:FindFirstChild("City")
			local progress = if city then (city:GetAttribute("Progress") :: number?) or 0 else 0
			bar.Size = UDim2.fromScale(math.clamp(progress, 0, 1), 1)
			if city and city:GetAttribute("Ready") then
				break
			end
			task.wait()
		end
		if not running then
			return
		end
		-- The player's camera setting may have come from the server while the city built
		reduced = Settings.get().shotCamera == "reduced"
		fade(loading, "BackgroundTransparency", 1, look.FadeSeconds)
		for _, item in { word, status } do
			fade(item, "TextTransparency", 1, look.FadeSeconds * look.LoadingFadeShare)
		end
		for _, item in { track, bar } do
			fade(item, "BackgroundTransparency", 1, look.FadeSeconds * look.LoadingFadeShare)
		end
		task.delay(look.FadeSeconds, function()
			loading.Visible = false
		end)
		-- 2. The flight, or the reduced drift, until it ends or Skip
		phase = "flight"
		local total = IntroPath.duration()
		local final = poseAt(total)
		local flightStart = os.clock()
		if reduced then
			while not skipped and os.clock() - flightStart < intro.ReducedSeconds do
				local u = smoother((os.clock() - flightStart) / intro.ReducedSeconds)
				pose = final * CFrame.new(0, 0, look.ReducedDrift * (1 - u))
				RunService.RenderStepped:Wait()
			end
		else
			while not skipped and os.clock() - flightStart < total do
				pose = poseAt(os.clock() - flightStart)
				RunService.RenderStepped:Wait()
			end
		end
		if not running then
			return
		end
		pose = final
		loading.Visible = false
		skip.holder.Visible = false
		-- 3. The menu
		phase = "menu"
		showTitle()
		task.delay(look.TitleSettleSeconds + intro.PlayDelay, function()
			if running and phase == "menu" then
				showPlay()
			end
		end)
	end)
end

return Intro
