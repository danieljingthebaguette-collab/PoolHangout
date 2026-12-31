--!strict
-- The UI's shared motion (Theme.Motion, curves in MotionMaths): a spring open and quick close for cards, a press
-- bounce, a fade-in for rows one after another, count-ups and eased bar fills. Each motion belongs to one instance:
-- starting another on it finishes the first at its end values, so motions never fight, and a destroyed instance drops
-- its motion. `finishWithin` jumps everything inside a card to its end, so a click skips it. With the Reduced motion
-- camera setting every motion lands at once (or keeps nothing faded or shrunk). One Heartbeat connection drives them all, only while any run.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)
local MotionMaths = require(script.Parent.MotionMaths)

local Motion = {}

local look = Theme.Motion

type Run = {
	key: Instance,
	started: number,
	delay: number,
	seconds: number,
	step: (t: number) -> (),
	done: (() -> ())?,
	gone: RBXScriptConnection,
}

local running: { [Instance]: Run } = {}
local beat: RBXScriptConnection? = nil

-- Whether motion is cut down: the Reduced motion shot camera also stops the menus' motion. Panel tells it how to
-- read the setting as it loads (Settings needs Ui, which needs this, so this can't require Settings itself).
local reducedCheck: () -> boolean = function()
	return false
end
function Motion.reduced(): boolean
	return reducedCheck()
end
function Motion.setReducedCheck(check: () -> boolean)
	reducedCheck = check
end

local function drop(run: Run)
	if running[run.key] == run then
		running[run.key] = nil
	end
	run.gone:Disconnect()
	if next(running) == nil and beat then
		beat:Disconnect()
		beat = nil
	end
end

-- A step or done that errors is dropped with one warning, so it can't stop every other motion (REVIEW-U17-U18 #7)
local warned = false
local function safely(fn: (...any) -> (), ...: any): boolean
	local ok: boolean, problem: any
	ok, problem = pcall(fn, ...)
	if not ok and not warned then
		warned = true
		warn(`Motion step failed: {problem}`)
	end
	return ok
end

-- Ends a run at its last frame and calls what waits on it
local function finish(run: Run)
	drop(run)
	if safely(run.step, 1) and run.done then
		safely(run.done)
	end
end

local function frame()
	local now = os.clock()
	for _, run in table.clone(running) do
		if running[run.key] ~= run then
			continue
		end
		local t = (now - run.started - run.delay) / run.seconds
		if t >= 1 then
			finish(run)
		elseif t >= 0 and not safely(run.step, t) then
			drop(run)
		end
	end
end

-- Runs `step(t)` every frame on `key` for `seconds` after `delay`, t going from 0 to exactly 1, then `done`. Finishes
-- any motion already on `key` first. With Reduced motion, or no time, it lands at once.
function Motion.run(key: Instance, seconds: number, step: (t: number) -> (), done: (() -> ())?, delay: number?)
	local old = running[key]
	if old then
		finish(old)
	end
	if Motion.reduced() or seconds <= 0 then
		step(1)
		if done then
			done()
		end
		return
	end
	local run: Run
	run = {
		key = key,
		started = os.clock(),
		delay = delay or 0,
		seconds = seconds,
		step = step,
		done = done,
		gone = key.Destroying:Connect(function()
			drop(run)
		end),
	}
	running[key] = run
	if (delay or 0) <= 0 then
		step(0)
	end
	if not beat then
		beat = RunService.Heartbeat:Connect(frame)
	end
end

-- Jumps the motion on `key` to its end, if one runs
function Motion.finish(key: Instance)
	local run = running[key]
	if run then
		finish(run)
	end
end

-- Jumps every motion on `root` or inside it to its end: a click on a card skips its reveals and count-ups
function Motion.finishWithin(root: Instance)
	for key, run in table.clone(running) do
		if running[key] == run and (key == root or key:IsDescendantOf(root)) then
			finish(run)
		end
	end
end

-- A card opening: visible at once, fading in while it springs from Theme.Motion.OpenFrom of its size to just past it
-- and back. `setScale` multiplies the card's own scale (Panel keeps its UI scale under it).
function Motion.open(card: CanvasGroup, setScale: (factor: number) -> (), done: (() -> ())?)
	Motion.finish(card)
	card.Visible = true
	Motion.run(card, look.OpenSeconds, function(t: number)
		setScale(MotionMaths.lerp(look.OpenFrom, 1, MotionMaths.back(t, look.OpenOvershoot)))
		card.GroupTransparency = 1 - MotionMaths.out(t / look.OpenFadeShare)
	end, done)
end

-- A card closing: a quick fade as it shrinks a little, then hidden at its full size, ready to open again
function Motion.close(card: CanvasGroup, setScale: (factor: number) -> (), done: (() -> ())?)
	Motion.run(card, look.CloseSeconds, function(t: number)
		local e = MotionMaths.out(t)
		if t >= 1 then
			card.Visible = false
			setScale(1)
			card.GroupTransparency = 1
			return
		end
		setScale(MotionMaths.lerp(1, look.CloseTo, e))
		card.GroupTransparency = e
	end, done)
end

-- A button's scale going down as it's held (`down`) or springing back to its size on release. The button stays
-- clickable throughout: only how it's drawn changes.
function Motion.press(scale: UIScale, down: boolean)
	Motion.finish(scale)
	if Motion.reduced() then
		-- The pressed fill still shows it; nothing changes size
		scale.Scale = 1
		return
	end
	local from = scale.Scale
	if down then
		Motion.run(scale, look.PressSeconds, function(t: number)
			scale.Scale = MotionMaths.lerp(from, look.PressScale, MotionMaths.out(t))
		end)
	elseif from ~= 1 then
		Motion.run(scale, look.ReleaseSeconds, function(t: number)
			scale.Scale = if t >= 1 then 1 else MotionMaths.lerp(from, 1, MotionMaths.back(t, look.ReleaseOvershoot))
		end)
	end
end

-- Every transparency on `item` and inside it, with the value each has now, to fade back to
type Faded = { target: Instance, property: string, value: number }
local function transparencies(item: GuiObject): { Faded }
	local found: { Faded } = {}
	local function put(target: Instance, property: string, value: number)
		table.insert(found, { target = target, property = property, value = value })
	end
	local function add(target: Instance)
		if target:IsA("GuiObject") then
			put(target, "BackgroundTransparency", target.BackgroundTransparency)
		end
		if target:IsA("TextLabel") or target:IsA("TextButton") or target:IsA("TextBox") then
			put(target, "TextTransparency", target.TextTransparency)
			put(target, "TextStrokeTransparency", target.TextStrokeTransparency)
		elseif target:IsA("ImageLabel") or target:IsA("ImageButton") then
			put(target, "ImageTransparency", target.ImageTransparency)
		elseif target:IsA("UIStroke") then
			put(target, "Transparency", target.Transparency)
		end
	end
	add(item)
	for _, child in item:GetDescendants() do
		add(child)
	end
	return found
end

-- Fades `items` in one after another where they already sit (nothing moves, so a list's layout never shifts), each
-- back to the transparencies it has now, starting after `delay`
function Motion.reveal(items: { GuiObject }, delay: number?)
	for i, item in items do
		Motion.finish(item)
		local faded = transparencies(item)
		local wait = (delay or 0) + MotionMaths.stagger(i, #items, look.RevealStep, look.RevealLongest)
		local function show(e: number)
			for _, entry in faded do
				local target = entry.target :: any
				target[entry.property] = MotionMaths.lerp(1, entry.value, e)
			end
		end
		if not Motion.reduced() then
			show(0)
		end
		Motion.run(item, look.RevealSeconds, function(t: number)
			show(MotionMaths.out(t))
		end, nil, wait)
	end
end

-- Counts `label` up: `render(share)` gives its text at an eased share of the way, 0 to exactly 1 (MotionMaths.count
-- turns a share into a whole number)
function Motion.count(label: TextLabel, render: (share: number) -> string, delay: number?)
	Motion.finish(label)
	label.Text = render(0)
	Motion.run(label, look.CountSeconds, function(t: number)
		label.Text = render(t)
	end, nil, delay)
end

-- Fills `bar` from `from` to `to` of its width, eased out
function Motion.fill(bar: GuiObject, from: number, to: number, seconds: number?, delay: number?)
	Motion.finish(bar)
	local height = bar.Size.Y
	bar.Size = UDim2.new(from, 0, height.Scale, height.Offset)
	Motion.run(bar, seconds or look.FillSeconds, function(t: number)
		bar.Size = UDim2.new(MotionMaths.lerp(from, to, MotionMaths.out(t)), 0, height.Scale, height.Offset)
	end, nil, delay)
end

-- A tag popping in: `scale` from Theme.Motion.PopFrom to its size with a bouncy spring, after `delay`
function Motion.pop(scale: UIScale, delay: number?, seconds: number?)
	Motion.finish(scale)
	if not Motion.reduced() then
		scale.Scale = look.PopFrom
	end
	Motion.run(scale, seconds or look.PopSeconds, function(t: number)
		scale.Scale = if t >= 1 then 1 else MotionMaths.lerp(look.PopFrom, 1, MotionMaths.back(t, look.PopOvershoot))
	end, nil, delay)
end

return Motion
