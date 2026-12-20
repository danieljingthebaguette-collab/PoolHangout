--!strict
-- The storyboard's ability flow on this screen (development: Config.Abilities, docs/ABILITIES.md). 1 or 2 selects a
-- storyboard ability (its square is outlined) without using it, the same key deselects, and a left-click activates it.
-- Then its use animation, a slim bar over the ability squares, fills on every screen at the table while the server
-- stops the shot clock; for an ability with a place, a see-through outline then follows the mouse, snapped to the
-- nearest cushion, white where it may go and red where it may not, and a click asks the server to put it there. A
-- right-click backs out. ShotController owns the input and calls in here; this only draws and asks: the server
-- decides every step (Server/Match's activateAbility and placeAbility). Functional looks, Theme.AbilityLooks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Items = require(ReplicatedStorage.Shared.Items)
local PhysicsTestAccess = require(ReplicatedStorage.Shared.PhysicsTestAccess)
local Placement = require(ReplicatedStorage.Shared.Placement)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Simulate = require(ReplicatedStorage.Shared.Physics.Simulate)
local Theme = require(ReplicatedStorage.Shared.Theme)
local ItemEffects = require(script.Parent.ItemEffects)
local ItemSlots = require(script.Parent.ItemSlots)
local ShotClock = require(script.Parent.ShotClock)

local look = Theme.AbilityLooks
-- How long to wait for the server to answer an activation before giving up on it here
local ANSWER_SECONDS = 2
-- The control hints: selected (the same key deselects), and placing
local HINTS = {
	selected = { { { "Activate", "Click" }, { "Back", "1" } }, { { "Activate", "Click" }, { "Back", "2" } } },
	placing = { { "Place", "Click" }, { "Cancel", "Right-click" } },
}

export type Input = {
	-- 1 or 2 on a storyboard ability: selects it, or deselects it if it's selected already
	select: (slot: number) -> (),
	-- The selected slot, for its square's outline
	selected: () -> number?,
	-- Whether the flow has the mouse: selected, waiting for the server, animating or placing. The cue and aim hide.
	busy: () -> boolean,
	-- A left-click at (x, y) in table space. True when the flow took it, so it starts no pull.
	click: (x: number, y: number) -> boolean,
	-- A right-click or leaving: deselects, or backs out of placing. True when there was something to back out of.
	cancel: () -> boolean,
	-- Each frame while busy, with the mouse's point on the table and the pads already there: the placement preview
	render: (x: number, y: number, pads: { Simulate.Pad }) -> (),
	-- The control hints while busy, in ShotController's { label, key } rows, or nil for none
	hints: () -> { { string } }?,
	-- Leaving the view or the turn: backs out of everything
	reset: () -> (),
	destroy: () -> (),
}

type State = "idle" | "selected" | "asked" | "animating" | "placing"

local AbilityInput = {}

local function label(parent: Instance, size: number): TextLabel
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.FontFace = Theme.Font
	text.TextSize = size
	text.TextColor3 = look.UseText
	text.TextStrokeColor3 = look.UseTextStroke
	text.TextStrokeTransparency = 0
	text.AnchorPoint = Vector2.new(0.5, 1)
	text.Size = UDim2.fromOffset(look.UseBarWidth * 2, size)
	text.Parent = parent
	return text
end

-- `mySeat` is this player's seat at the table, or nil
function AbilityInput.new(tableModel: Model, felt: BasePart, mySeat: () -> number?): Input
	local state: State = "idle"
	local slot: number? = nil
	local askedAt = 0
	-- The use animation showing at this table: whose ability, and when it started and ends (server time)
	local animation: { name: string, starts: number, ends: number, waits: boolean, mine: boolean }? = nil
	-- Why the server turned the last place down, until the mouse moves on
	local refusal: string? = nil

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbilityUse"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 1
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Size = UDim2.fromOffset(look.UseBarWidth, look.UseBarHeight)
	holder.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local back = Instance.new("Frame")
	back.BackgroundColor3 = look.UseBarBack
	back.BorderSizePixel = 0
	back.Size = UDim2.fromScale(1, 1)
	back.Parent = holder
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = look.UseBarFill
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = back
	local name = label(holder, look.UseTextSize)
	name.Position = UDim2.new(0.5, 0, 0, -4)
	local why = label(holder, look.WhyTextSize)
	why.Position = UDim2.new(0.5, 0, 0, -8 - look.UseTextSize)
	why.TextColor3 = look.PreviewBad
	holder.Visible = false
	why.Visible = false
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")

	local preview = Instance.new("Part")
	preview.Name = "AbilityPreview"
	preview.Anchored = true
	preview.CanCollide = false
	preview.CanTouch = false
	preview.CanQuery = false
	preview.CastShadow = false
	preview.Material = Enum.Material.SmoothPlastic
	preview.Transparency = 1
	preview.Parent = tableModel

	local function hidePreview()
		preview.Transparency = 1
		why.Visible = false
	end

	local function setState(new: State)
		state = new
		if new ~= "selected" then
			slot = nil
		end
		if new ~= "placing" then
			hidePreview()
			refusal = nil
		end
	end

	local connections: { RBXScriptConnection } = {}
	table.insert(
		connections,
		Remotes.AbilityActivated.OnClientEvent:Connect(
			function(
				model: Model?,
				seat: number,
				item: string,
				waits: boolean,
				clockEnds: number,
				animationEnds: number
			)
				if model ~= tableModel then
					return
				end
				ShotClock.extend(clockEnds, animationEnds)
				local mine = seat == mySeat()
				animation = {
					name = Items.NAMES[item] or item,
					starts = workspace:GetServerTimeNow(),
					ends = animationEnds,
					waits = waits,
					mine = mine,
				}
				if mine then
					setState("animating")
				end
			end
		)
	)
	table.insert(
		connections,
		Remotes.AbilityPlaced.OnClientEvent:Connect(function(model: Model?, seat: number)
			if model == tableModel and seat == mySeat() then
				setState("idle")
			end
		end)
	)
	table.insert(
		connections,
		Remotes.AbilityCancelled.OnClientEvent:Connect(function(model: Model?, seat: number)
			if model == tableModel then
				animation = nil
				if seat == mySeat() then
					setState("idle")
				end
			end
		end)
	)
	table.insert(
		connections,
		Remotes.ItemRefused.OnClientEvent:Connect(function(model: Model?, refusedSlot: number?, text: string)
			if model ~= tableModel then
				return
			elseif state == "placing" and refusedSlot == nil then
				refusal = text
			elseif state == "asked" then
				setState("idle")
			end
		end)
	)
	-- A new shot starts clean: a selection goes, and the server has already settled a placement still waiting
	table.insert(
		connections,
		Remotes.TurnStarted.OnClientEvent:Connect(function(model: Model?)
			if model == tableModel then
				animation = nil
				setState("idle")
			end
		end)
	)
	-- The use bar fills on every screen at the table; when it's done, the activator's screen starts placing
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function()
			local now = workspace:GetServerTimeNow()
			if state == "asked" and os.clock() - askedAt > ANSWER_SECONDS then
				setState("idle")
			end
			local shown = animation
			if shown and now >= shown.ends then
				animation = nil
				if shown.mine and state == "animating" then
					setState(if shown.waits then "placing" else "idle")
				end
				shown = nil
			end
			holder.Visible = shown ~= nil or (state == "placing" and why.Visible)
			back.Visible = shown ~= nil
			name.Visible = shown ~= nil
			if shown then
				local span = math.max(shown.ends - shown.starts, 1e-3)
				fill.Size = UDim2.fromScale(math.clamp((now - shown.starts) / span, 0, 1), 1)
				name.Text = shown.name
			end
			local camera = workspace.CurrentCamera
			local height = camera.ViewportSize.Y
			scale.Scale = height / 1080
			holder.Position = UDim2.new(0.5, 0, 1, -(ItemSlots.reserve(height) + look.UseRise * height / 1080))
		end)
	)

	local input: Input
	input = {
		select = function(pressed: number)
			if state == "selected" and slot == pressed then
				setState("idle")
			elseif state == "idle" or state == "selected" then
				setState("selected")
				slot = pressed
			end
		end,
		selected = function(): number?
			return if state == "selected" then slot else nil
		end,
		busy = function(): boolean
			return state ~= "idle" or (animation ~= nil and animation.mine)
		end,
		click = function(x: number, y: number): boolean
			if state == "selected" then
				Remotes.ActivateAbility:FireServer(slot)
				askedAt = os.clock()
				setState("asked")
				return true
			elseif state == "placing" then
				refusal = nil
				Remotes.PlaceAbility:FireServer({ x = x, y = y })
				return true
			end
			return state ~= "idle"
		end,
		cancel = function(): boolean
			if state == "selected" then
				setState("idle")
				return true
			elseif state == "placing" then
				Remotes.CancelAbility:FireServer()
				return true
			end
			return false
		end,
		render = function(x: number, y: number, pads: { Simulate.Pad })
			if state ~= "placing" then
				hidePreview()
				return
			end
			local tableParams = PhysicsTestAccess.params().Table
			local spot = Placement.cushion(tableParams, x, y, pads :: any)
			local cframe, size = nil, Vector3.zero
			if spot then
				cframe, size = ItemEffects.padPose(felt, tableParams, spot, look.PreviewHeight * tableParams.BallRadius)
			end
			if not (spot and cframe) then
				hidePreview()
				return
			end
			preview.Size = size
			preview.CFrame = cframe
			preview.Color = if spot.valid then look.Preview else look.PreviewBad
			preview.Transparency = look.PreviewTransparency
			local text = if not spot.valid then spot.why else refusal
			why.Text = text or ""
			why.Visible = text ~= nil
		end,
		hints = function(): { { string } }?
			if state == "selected" then
				return HINTS.selected[slot or 1]
			elseif state == "placing" then
				return HINTS.placing
			end
			return nil
		end,
		reset = function()
			if state == "placing" then
				Remotes.CancelAbility:FireServer()
			end
			if state ~= "animating" then
				setState("idle")
			end
		end,
		destroy = function()
			input.reset()
			for _, connection in connections do
				connection:Disconnect()
			end
			gui:Destroy()
			preview:Destroy()
		end,
	}
	return input
end

return AbilityInput
