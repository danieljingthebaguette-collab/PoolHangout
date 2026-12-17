--!strict
-- Plays a pose from Theme.Cosmetics.Poses on an R6 character, on this screen: each joint's turn eased between the
-- pose's keyframes over its time, written on top of the animation's own pose (Motor6D.Transform, before PreSimulation
-- like Client/ShotPose), never C0. The reusable playback for emotes and victories; nothing here touches a shot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Theme = require(ReplicatedStorage.Shared.Theme)

local CharacterPose = {}

type Keyframe = { at: number, joints: { [string]: { number } } }
-- A joint being posed: the animation's own pose under ours, and the Transform last written. A joint no animation
-- rewrites still holds what we wrote, so the pose goes on its base, not on itself, and never stacks up
type Joint = { motor: Motor6D, base: CFrame, written: CFrame? }
type Playing = { keys: { Keyframe }, started: number, seconds: number, joints: { [string]: Joint } }

local playing: { [Model]: Playing } = {}
local connection: RBXScriptConnection? = nil

local function turn(degrees: { number }?): CFrame
	if not degrees then
		return CFrame.identity
	end
	return CFrame.Angles(math.rad(degrees[1]), math.rad(degrees[2]), math.rad(degrees[3]))
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

local function step()
	local now = os.clock()
	for character, play in playing do
		local t = (now - play.started) / play.seconds
		if t >= 1 or not character.Parent then
			for _, joint in play.joints do
				if joint.written and joint.motor.Transform == joint.written then
					joint.motor.Transform = joint.base
				end
			end
			playing[character] = nil
			continue
		end
		-- The keyframes either side of t
		local before, after = play.keys[1], play.keys[#play.keys]
		for i = 1, #play.keys - 1 do
			if t >= play.keys[i].at and t <= play.keys[i + 1].at then
				before, after = play.keys[i], play.keys[i + 1]
				break
			end
		end
		local span = math.max(after.at - before.at, 1e-6)
		local share = smooth(math.clamp((t - before.at) / span, 0, 1))
		for name, joint in play.joints do
			local from, to = turn(before.joints[name]), turn(after.joints[name])
			-- Whole turns (a spin) go through each quarter, since a lerp between equal ends would stand still
			local a, b = before.joints[name], after.joints[name]
			local offset
			if a and b and math.abs(b[3] - a[3]) >= 90 then
				local z = a[3] + (b[3] - a[3]) * share
				offset = CFrame.Angles(math.rad(a[1]), math.rad(a[2]), math.rad(z))
			else
				offset = from:Lerp(to, share)
			end
			local motor = joint.motor
			if motor.Transform ~= joint.written then
				-- An animation wrote it this frame: that's the base now
				joint.base = motor.Transform
			end
			motor.Transform = offset * joint.base
			joint.written = motor.Transform
		end
	end
	if next(playing) == nil and connection then
		connection:Disconnect()
		connection = nil
	end
end

-- Plays pose `name` on `character` for `seconds`, replacing any pose already playing on it. False if the character
-- isn't an R6 rig or the pose doesn't exist.
function CharacterPose.play(character: Model, name: string, seconds: number): boolean
	local keys = (Theme.Cosmetics.Poses :: any)[name] :: { Keyframe }?
	if not keys or seconds <= 0 then
		return false
	end
	local joints: { [string]: Motor6D } = {}
	for _, item in character:GetDescendants() do
		if item:IsA("Motor6D") then
			joints[item.Name] = item
		end
	end
	if not joints["Right Shoulder"] then
		return false
	end
	-- Only the joints this pose moves
	local used: { [string]: Joint } = {}
	for _, key in keys do
		for jointName in key.joints do
			local motor = joints[jointName]
			if motor and not used[jointName] then
				used[jointName] = { motor = motor, base = motor.Transform, written = nil }
			end
		end
	end
	CharacterPose.stop(character)
	playing[character] = { keys = keys, started = os.clock(), seconds = seconds, joints = used }
	if not connection then
		connection = RunService.PreSimulation:Connect(step)
	end
	return true
end

-- Whether a pose is playing on `character`
function CharacterPose.isPlaying(character: Model): boolean
	return playing[character] ~= nil
end

-- Stops the pose on `character`, putting each joint back as the animation left it
function CharacterPose.stop(character: Model)
	local play = playing[character]
	if play then
		for _, joint in play.joints do
			if joint.written and joint.motor.Transform == joint.written then
				joint.motor.Transform = joint.base
			end
		end
	end
	playing[character] = nil
end

return CharacterPose
