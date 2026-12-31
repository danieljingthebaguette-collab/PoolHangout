--!strict
-- A cue in the right hand of everyone playing at a table, on every screen, in their equipped cue's colours, from each
-- table's turn messages. It stands beside them like a pool player waiting. The shooter's is put away while it's their turn, when
-- the table's own cue (Client/Cue) is the one that counts, and every one is away on a screen in the top-down view, so
-- none crosses the felt. Each cue is part of its character on this screen, so whatever hides or fades the character
-- (ShotPose) does the same to it. Nothing collides, and nothing here touches the table's cue.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Seat = require(ReplicatedStorage.Shared.Seat)
local Theme = require(ReplicatedStorage.Shared.Theme)
local CosmeticLooks = require(script.Parent.CosmeticLooks)

local HandCues = {}

local look = Theme.HandCue

type Held = { model: Model, character: Model, skin: string }

-- Each table's players and whose turn it is, and each player's cue
local games: { [Model]: { seats: { Seat.Seat }, shooter: Instance? } } = {}
local held: { [Seat.Seat]: Held } = {}
local topDown = false
local stale = true

-- A cue in `arm`'s hand: its pieces end to end from the butt up, named as the table cue's are so CosmeticLooks paints
-- them, joined to the arm so it moves with it
local function newCue(character: Model, arm: BasePart): Model
	local model = Instance.new("Model")
	model.Name = "HandCue"
	local up = -look.BelowHand
	for _, piece in look.Pieces do
		local part = Instance.new("Part")
		part.Name = piece.Name
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(piece.Length, piece.Thickness, piece.Thickness)
		part.Color = piece.Color
		part.Material = Enum.Material.SmoothPlastic
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		-- A cylinder lies along its X axis, so it's stood on end at the hand, leaning a little forward
		local weld = Instance.new("Weld")
		weld.Part0 = arm
		weld.Part1 = part
		weld.C0 = CFrame.new(0, -arm.Size.Y / 2, 0)
			* CFrame.Angles(math.rad(-look.Lean), 0, 0)
			* CFrame.new(0, up + piece.Length / 2, 0)
			* CFrame.Angles(0, 0, math.pi / 2)
		weld.Parent = part
		part.CFrame = arm.CFrame * weld.C0
		part.Parent = model
		up += piece.Length
	end
	model.Parent = character
	return model
end

local function drop(seat: Seat.Seat)
	local cue = held[seat]
	if cue then
		held[seat] = nil
		cue.model:Destroy()
	end
end

-- Gives out and puts away cues to match the games on now
local function refresh()
	local wanted: { [Seat.Seat]: boolean } = {}
	-- A table that's gone (a tutorial room closing) may never send its game's end
	for model in games do
		if not model.Parent then
			games[model] = nil
		end
	end
	if not topDown then
		for _, playing in games do
			for _, seat in playing.seats do
				if seat ~= playing.shooter then
					wanted[seat] = true
				end
			end
		end
	end
	for seat in table.clone(held) do
		if not wanted[seat] then
			drop(seat)
		end
	end
	for seat in wanted do
		local character = Seat.character(seat)
		local arm = character and character:FindFirstChild("Right Arm")
		local cue: Held? = held[seat]
		-- A new body after a respawn needs a new cue
		if cue and (cue.character ~= character or cue.model.Parent ~= character) then
			drop(seat)
			cue = nil
		end
		if not (character and arm and arm:IsA("BasePart")) then
			continue
		end
		local skin = CosmeticLooks.shown(seat, "cue")
		local now: Held = cue or { model = newCue(character, arm), character = character, skin = "" }
		held[seat] = now
		if now.skin ~= skin then
			now.skin = skin
			CosmeticLooks.paintCue(now.model, skin)
		end
	end
end

function HandCues.setHidden(inView: boolean)
	if topDown ~= inView then
		topDown = inView
		stale = true
	end
end

function HandCues.start()
	Remotes.TurnStarted.OnClientEvent:Connect(
		function(
			model: Model?,
			shooter: Instance?,
			_ballInHand: boolean?,
			seats: { Seat.Seat | false }?,
			_onEight: boolean?,
			_groups: any,
			_down: any,
			_clockEndsAt: number?,
			waitingUntil: number?
		)
			if not model then
				return
			end
			-- Like the rings at their feet: from a game's first turn until it's decided
			if seats and (shooter or waitingUntil) then
				local list: { Seat.Seat } = {}
				for _, occupant in seats :: { Seat.Seat | false } do
					if occupant ~= false then
						table.insert(list, occupant :: Seat.Seat)
					end
				end
				games[model] = { seats = list, shooter = shooter }
			else
				games[model] = nil
			end
			stale = true
		end
	)
	-- At once on a change, and now and then for bodies that load late, respawn or leave
	local nextCheck = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if stale or now >= nextCheck then
			stale = false
			nextCheck = now + look.CheckSeconds
			refresh()
		end
	end)
end

return HandCues
