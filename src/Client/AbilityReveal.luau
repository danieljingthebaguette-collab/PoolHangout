--!strict
-- The reveal after an ability unlock (docs/PROGRESSION.md), on the shared Client/RewardReveal. It only shows what the
-- server already decided (ProgressResult): a capsule shakes the same way whatever is inside, glows in the result's
-- rarity, opens, and the ability's card shows with its icon, name, rarity, line and "NEW!" (or the Coins given back
-- for a duplicate), then "Added to your collection" with Equip and Close. There's no spinning through other abilities
-- and no "almost", so it can't suggest a near miss. Skip (or a click anywhere) jumps to the card; with Reduced motion
-- it starts there. Sizes, colours and timings are in Theme.Menu.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Abilities = require(ReplicatedStorage.Shared.Progress.Abilities)
local ItemIcons = require(script.Parent.ItemIcons)
local Panel = require(script.Parent.Panel)
local Progress = require(script.Parent.Progress)
local RewardReveal = require(script.Parent.RewardReveal)
local Ui = require(script.Parent.Ui)

local AbilityReveal = {}

local menu = Theme.Menu
local colors = Theme.Kit.Colors

local gui: ScreenGui? = nil
local atTable = false

-- Shows the reveal for `result` (kind "roll" or "unlock")
function AbilityReveal.show(result: Progress.Result)
	local ability = Abilities.get(result.id)
	if not ability or not gui then
		return
	end
	local state = Progress.get()
	local canEquip = not result.duplicate
		and ability.live
		and not atTable
		and state ~= nil
		and #state.loadout < state.slots
		and not Progress.equipped(ability.id)
	local buttons: { RewardReveal.Button } = {}
	if canEquip then
		table.insert(buttons, {
			text = "Equip",
			main = true,
			action = function()
				local now = Progress.get()
				if now then
					local ids = table.clone(now.loadout)
					table.insert(ids, ability.id)
					Progress.equip(ids)
				end
			end,
		})
	end
	table.insert(buttons, { text = "Close", action = function() end })
	local reveal = RewardReveal.new(gui, {
		rarity = ability.rarity,
		picture = function(frame: Frame)
			ItemIcons.draw(ability.id, frame)
		end,
		status = if result.duplicate then `Already owned: {result.refund or 0} Coins back` else "NEW!",
		duplicate = result.duplicate == true,
		name = ability.name,
		kind = `{string.upper(ability.rarity)} · {ability.category}`,
		line = ability.line,
		footer = if result.duplicate then "It's in your collection." else "Added to your collection.",
		buttons = buttons,
	}, Progress.release)

	-- The capsule: the same for every result until it opens
	local capsule = Instance.new("Frame")
	capsule.Name = "Capsule"
	capsule.AnchorPoint = Vector2.new(0.5, 0.5)
	capsule.Position = UDim2.fromScale(0.5, 0.45)
	capsule.Size = UDim2.fromOffset(menu.RevealCapsule, menu.RevealCapsule)
	capsule.BackgroundColor3 = colors.Dark
	capsule.BorderSizePixel = 0
	capsule.Parent = reveal.stage
	Ui.roundCorners(capsule, UDim.new(0.2, 0))
	local glow = Instance.new("UIStroke")
	glow.Color = colors.Cream
	glow.Thickness = 4
	glow.Parent = capsule
	local mark = Panel.text("?", capsule, menu.RevealNameSize * 2, colors.Cream)
	mark.Size = UDim2.fromScale(1, 1)

	reveal.run(function()
		-- Shake: the same for every result
		local start = os.clock()
		while os.clock() - start < menu.RevealShakeSeconds do
			if not reveal.live() then
				return
			end
			local t = (os.clock() - start) / menu.RevealShakeSeconds
			capsule.Rotation = math.sin(t * math.pi * 10) * 8 * t
			task.wait()
		end
		capsule.Rotation = 0
		-- Glow in the result's rarity: the result is decided, this only shows it
		TweenService:Create(glow, TweenInfo.new(menu.RevealGlowSeconds), { Color = reveal.rarityColor, Thickness = 10 })
			:Play()
		if not reveal.wait(menu.RevealGlowSeconds) then
			return
		end
		-- Open: the capsule grows and fades as the card comes in
		local open = TweenInfo.new(menu.RevealOpenSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(capsule, open, {
			Size = UDim2.fromOffset(menu.RevealCapsule * 1.4, menu.RevealCapsule * 1.4),
			BackgroundTransparency = 1,
		}):Play()
		TweenService:Create(mark, open, { TextTransparency = 1 }):Play()
		reveal.wait(menu.RevealOpenSeconds)
	end)
end

function AbilityReveal.setAtTable(at: boolean)
	atTable = at
end

function AbilityReveal.build(playerGui: Instance)
	gui = RewardReveal.screen(playerGui, "AbilityReveal")
	Progress.onResult(function(result: Progress.Result)
		if result.kind == "roll" or result.kind == "unlock" then
			AbilityReveal.show(result)
		end
	end)
end

return AbilityReveal
