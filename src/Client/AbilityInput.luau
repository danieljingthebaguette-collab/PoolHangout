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
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local PhysicsTestAccess = require(ReplicatedStorage.Shared.PhysicsTestAccess)
local Placement = require(ReplicatedStorage.Shared.Placement)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Simulate = require(ReplicatedStorage.Shared.Physics.Simulate)
local TableSpace = require(ReplicatedStorage.Shared.TableSpace)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Device = require(script.Parent.Device)
local ItemEffects = require(script.Parent.ItemEffects)
local ItemSlots = require(script.Parent.ItemSlots)
local PhoneHud = require(script.Parent.PhoneHud)
local PowerMeter = require(script.Parent.PowerMeter)
local ShotClock = require(script.Parent.ShotClock)
local Tutorial = require(script.Parent.Tutorial)

local look = Theme.AbilityLooks
-- How long to wait for the server to answer an activation before giving up on it here
local ANSWER_SECONDS = 2
-- The control hints: selected (the same key deselects), and placing
local HINTS = {
	selected = { { { "Activate", "Click" }, { "Back", "1" } }, { { "Activate", "Click" }, { "Back", "2" } } },
	placing = { { "Place", "Click" }, { "Cancel", "Right-click" } },
	-- A Barrier also turns; right-click still cancels
	turning = { { "Place", "Click" }, { "Turn", "Wheel or R" } },
}
-- The same by touch: the preview follows the finger and lifting it places. Client/TouchControls has the buttons.
local TOUCH_HINTS = {
	selected = { { "Activate", "Tap" }, { "Back", "Tap Cancel" } },
	placing = { { "Place", "Drag + let go" }, { "Cancel", "Tap Cancel" } },
	turning = { { "Place", "Drag + let go" }, { "Turn", "Tap Turn" } },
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
	-- Whether `cancel` has something to back out of now: not while the server answers or the use bar fills
	canCancel: () -> boolean,
	-- Each frame while busy, with the mouse's point on the table and the pads already there: the placement preview
	render: (x: number, y: number, pads: { Simulate.Pad }) -> (),
	-- The control hints while busy, in ShotController's { label, key } rows, or nil for none
	hints: () -> { { string } }?,
	-- Whether what's being placed turns (a Barrier), and turning it a step: the phones' Turn button
	turns: () -> boolean,
	turnStep: () -> (),
	-- Whether what's being placed goes on a ball (Ratio), so a fingertip near one means that ball
	wantsBall: () -> boolean,
	-- The most power this screen's pull may reach from abilities on this shot (200% Shot), 1 with none
	powerCap: () -> number,
	-- A short red note above the squares while nothing is being placed, like why the cue ball in hand stopped; nil
	-- hides it
	note: (text: string?) -> (),
	-- Leaving the view or the turn: backs out of everything
	reset: () -> (),
	destroy: () -> (),
}

type State = "idle" | "selected" | "asked" | "animating" | "placing"

local AbilityInput = {}

-- Whether the mouse is over a button (the tip card's Next, a panel): a click there is that button's, never an ability's
local function overButton(): boolean
	-- A finger that went down on a button never reaches here (TouchControls), and there's no pointer to look under
	if Device.isTouch() then
		return false
	end
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return false
	end
	local at = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
	for _, object in playerGui:GetGuiObjectsAtPosition(at.X, at.Y) do
		if object:IsA("GuiButton") and object.Active then
			return true
		end
	end
	return false
end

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
	-- The ability this screen is placing, a Barrier's turn step, and what the last ItemsChanged put on this table
	local placingItem: string? = nil
	local turn = 0
	local tableShown: any = nil
	-- This shot's power cap from an ability, until the next shot
	local cap = 1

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
	-- Why the held cue ball won't go where the mouse is (ball in hand), or nil
	local inHandNote: string? = nil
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

	-- Ratio's marker (development): it sweeps 0 → 1 → 0 once every SweepSeconds from when placing starts
	local markStarted = 0
	local function markRatio(): number
		local phase = ((os.clock() - markStarted) / Config.Abilities.Ratio.SweepSeconds) % 1
		return 1 - math.abs(2 * phase - 1)
	end

	local function setState(new: State)
		if new == "placing" and state ~= "placing" then
			markStarted = os.clock()
		end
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
					placingItem = item
					turn = 0
					setState("animating")
					if item == "shot200" then
						cap = Config.Abilities.DoubleShot.Max
						PowerMeter.setOverTop(cap)
					end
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
	table.insert(
		connections,
		Remotes.ItemsChanged.OnClientEvent:Connect(function(model: Model?, _bars: any, _pops: any, effects: any)
			if model == tableModel then
				tableShown = effects
			end
		end)
	)
	-- A Barrier being placed turns a step with the mouse wheel or R
	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(event: InputObject)
			if
				state == "placing"
				and placingItem == "barriers"
				and event.UserInputType == Enum.UserInputType.MouseWheel
			then
				turn = (turn + (if event.Position.Z > 0 then 1 else -1)) % Config.Abilities.Barrier.Turns
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(event: InputObject, processed: boolean)
			if
				not processed
				and state == "placing"
				and placingItem == "barriers"
				and event.KeyCode == Enum.KeyCode.R
			then
				turn = (turn + 1) % Config.Abilities.Barrier.Turns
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
				cap = 1
				PowerMeter.setOverTop(nil)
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
			-- Outside placing, the same red line carries the cue ball's note (Input.note)
			if state ~= "placing" then
				why.Text = inHandNote or ""
				why.Visible = inHandNote ~= nil
			end
			holder.Visible = shown ~= nil or why.Visible
			back.Visible = shown ~= nil
			name.Visible = shown ~= nil
			if shown then
				local span = math.max(shown.ends - shown.starts, 1e-3)
				fill.Size = UDim2.fromScale(math.clamp((now - shown.starts) / span, 0, 1), 1)
				name.Text = shown.name
			end
			if not holder.Visible then
				return
			end
			local camera = workspace.CurrentCamera
			local height = camera.ViewportSize.Y
			-- On a phone, as readable as the badge over the squares, rather than shrinking with the screen's height
			local phone = PhoneHud.get()
			local size = if phone then phone.badge * phone.slots * phone.uiScale else height / 1080
			scale.Scale = size
			local up = ItemSlots.reserve(height) + look.UseRise * size
			if phone then
				-- Right over the hints, on the rail rather than the felt: the squares aren't under it there. The band counts
				-- from the screen's real bottom, and this screen already ends above the home bar.
				up = phone.bottomBand - math.max(height - Device.safeArea().Max.Y, 0)
			end
			holder.Position = UDim2.new(0.5, 0, 1, -up)
		end)
	)

	local input: Input
	input = {
		select = function(pressed: number)
			if state == "selected" and slot == pressed then
				setState("idle")
				-- The ability course's select lessons (only this screen knows these states)
				Tutorial.report("abilityDeselected")
			elseif state == "idle" or state == "selected" then
				setState("selected")
				slot = pressed
				Tutorial.report("abilitySelected")
			end
		end,
		selected = function(): number?
			return if state == "selected" then slot else nil
		end,
		busy = function(): boolean
			return state ~= "idle" or (animation ~= nil and animation.mine)
		end,
		click = function(x: number, y: number): boolean
			if state ~= "idle" and overButton() then
				return true
			end
			if state == "selected" then
				Remotes.ActivateAbility:FireServer(slot)
				askedAt = os.clock()
				setState("asked")
				return true
			elseif state == "placing" then
				refusal = nil
				-- Ratio sends where its marker stopped in place of a Barrier's turn
				local sent = if Items.TARGETS[placingItem or ""] == "mark" then markRatio() else turn
				Remotes.PlaceAbility:FireServer({ x = x, y = y, turn = sent })
				return true
			end
			return state ~= "idle"
		end,
		cancel = function(): boolean
			if state == "selected" then
				setState("idle")
				-- The phones' Cancel button puts an ability back as well as its square does, so the lesson counts it
				if Device.isTouch() then
					Tutorial.report("abilityDeselected")
				end
				return true
			elseif state == "placing" then
				Remotes.CancelAbility:FireServer()
				return true
			end
			return false
		end,
		canCancel = function(): boolean
			return state == "selected" or state == "placing"
		end,
		render = function(x: number, y: number, pads: { Simulate.Pad })
			if state ~= "placing" then
				hidePreview()
				return
			end
			local tableParams = PhysicsTestAccess.params().Table
			local r = tableParams.BallRadius
			local kind = Items.TARGETS[placingItem or ""]
			-- The checks the server makes, from what this screen knows: the effects it was last sent, and the balls'
			-- parts where they rest. The server's answer is the one that counts.
			local spot: any, cframe: CFrame?, size = nil, nil, Vector3.zero
			if kind == "mark" then
				-- Ratio: a ring on the ball the click would mark, and the marker's place as a ratio like "7:3". A
				-- placeholder for the visual pass (VISUAL_HANDOFF.md)
				local folder = tableModel:FindFirstChild("Balls")
				local children: { Instance } = if folder then folder:GetChildren() else {}
				local balls = {}
				for _, part in children do
					local id = tonumber(string.match(part.Name, "^Ball(%d+)$") or "")
					if id and part:IsA("BasePart") and part.Transparency < 1 then
						local bx, by = TableSpace.toTable(felt, part.Position)
						table.insert(balls, { id = id, x = bx, y = by })
					end
				end
				local ratio = markRatio()
				local mark, whyNot = Items.markSpot(balls :: any, tableParams, { x = x, y = y, turn = ratio })
				local tenths = math.round(ratio * 10)
				local sweet = math.abs(ratio - Config.Abilities.Ratio.Sweet) <= Config.Abilities.Ratio.Window
				spot = { valid = mark ~= nil, why = whyNot }
				local target: { id: number, x: number, y: number }? = nil
				for _, ball in balls do
					if (ball.x - x) ^ 2 + (ball.y - y) ^ 2 <= (Config.Abilities.Ratio.PickRadius * r) ^ 2 then
						if
							not target or (ball.x - x) ^ 2 + (ball.y - y) ^ 2 < (target.x - x) ^ 2 + (target.y - y) ^ 2
						then
							target = ball
						end
					end
				end
				if target then
					cframe = TableSpace.toWorld(felt, target.x, target.y, look.AreaHeight * r)
						* CFrame.Angles(0, 0, math.pi / 2)
					size = Vector3.new(0.02, 3 * r, 3 * r)
				end
				preview.Shape = Enum.PartType.Cylinder
				why.Text = if refusal
					then refusal
					elseif whyNot and target then whyNot
					else `Ratio {tenths}:{10 - tenths}{if sweet then "  ★" else ""}`
				why.Visible = true
				if cframe then
					preview.Size = size
					preview.CFrame = cframe
					preview.Color = if mark and sweet
						then look.UseBarFill
						elseif mark then look.Preview
						else look.PreviewBad
					preview.Transparency = look.PreviewTransparency
				else
					preview.Transparency = 1
				end
				return
			elseif kind == "free" or kind == "area" then
				-- The effects message doesn't say whose each one is, so the per-side limit is left to the server: every
				-- barrier on the table counts as in the way, none as this side's
				local items: any = { barriers = {}, vortices = {}, spaces = {} }
				for _, barrier in (tableShown and tableShown.barriers) or {} do
					table.insert(
						items.barriers,
						{ side = "", ax = barrier.ax, ay = barrier.ay, bx = barrier.bx, by = barrier.by }
					)
				end
				local side: any = "A"
				if kind == "free" then
					local balls = {}
					local folder = tableModel:FindFirstChild("Balls")
					local children: { Instance } = if folder then folder:GetChildren() else {}
					for _, part in children do
						if part:IsA("BasePart") and part.Transparency < 1 and part.Name ~= "Ball0" then
							local bx, by = TableSpace.toTable(felt, part.Position)
							table.insert(balls, { x = bx, y = by })
						end
					end
					spot = Items.barrierSpot(items, side, tableParams, x, y, turn, balls)
					if spot then
						cframe, size = ItemEffects.barrierPose(felt, tableParams, spot, look.BarrierHeight * r)
					end
				else
					spot = Items.areaSpot(items, side, placingItem :: string, tableParams, x, y)
					if spot then
						local reach = if placingItem == "vortex"
							then Config.Abilities.Vortex.Radius
							else Config.Abilities.FreezeSpace.Radius
						cframe = TableSpace.toWorld(felt, spot.x, spot.y, look.AreaHeight * r)
							* CFrame.Angles(0, 0, math.pi / 2)
						size = Vector3.new(0.02, 2 * reach * r, 2 * reach * r)
					end
				end
				preview.Shape = if kind == "area" then Enum.PartType.Cylinder else Enum.PartType.Block
			else
				spot = Placement.cushion(tableParams, x, y, pads :: any)
				if spot then
					cframe, size = ItemEffects.padPose(felt, tableParams, spot, look.PreviewHeight * r)
				end
				preview.Shape = Enum.PartType.Block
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
		turns = function(): boolean
			return state == "placing" and placingItem == "barriers"
		end,
		turnStep = function()
			if input.turns() then
				turn = (turn + 1) % Config.Abilities.Barrier.Turns
			end
		end,
		wantsBall = function(): boolean
			return state == "placing" and Items.TARGETS[placingItem or ""] == "mark"
		end,
		powerCap = function(): number
			return cap
		end,
		note = function(text: string?)
			inHandNote = text
		end,
		hints = function(): { { string } }?
			if Device.isTouch() then
				return if state == "selected"
					then TOUCH_HINTS.selected
					elseif state ~= "placing" then nil
					elseif input.turns() then TOUCH_HINTS.turning
					else TOUCH_HINTS.placing
			end
			if state == "selected" then
				return HINTS.selected[slot or 1]
			elseif state == "placing" then
				return if placingItem == "barriers" then HINTS.turning else HINTS.placing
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
			PowerMeter.setOverTop(nil)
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
