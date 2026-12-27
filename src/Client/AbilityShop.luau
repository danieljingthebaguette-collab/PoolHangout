--!strict
-- The shop's Abilities tab (docs/PROGRESSION.md): unlocking abilities with Coins earned by playing. A random unlock,
-- with the exact chance of every ability it can give listed above its button (adding up to 100%), and each ability
-- to unlock directly at its price, or "Owned". Never Robux: nothing here costs real money.
--
-- It only asks the server (Progress), which checks the Coins, decides the result and answers; AbilityReveal shows it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Abilities = require(ReplicatedStorage.Shared.Progress.Abilities)
local ItemIcons = require(script.Parent.ItemIcons)
local Panel = require(script.Parent.Panel)
local Progress = require(script.Parent.Progress)
local Ui = require(script.Parent.Ui)

local AbilityShop = {}

local menu = Theme.Menu
local colors = Theme.Kit.Colors

local function label(text: string, parent: Instance, order: number, size: number, color: Color3, regular: boolean?)
	local made = Panel.text(text, parent, size, color, regular)
	made.LayoutOrder = order
	made.Size = UDim2.fromScale(1, 0)
	made.AutomaticSize = Enum.AutomaticSize.Y
	made.TextWrapped = true
	made.TextXAlignment = Enum.TextXAlignment.Left
	return made
end

local function frame(parent: Instance, order: number, filled: boolean): Frame
	local made = Instance.new("Frame")
	made.LayoutOrder = order
	made.Size = UDim2.fromScale(1, 0)
	made.AutomaticSize = Enum.AutomaticSize.Y
	made.BackgroundColor3 = colors.Band
	made.BackgroundTransparency = if filled then 0 else 1
	made.BorderSizePixel = 0
	made.Parent = parent
	if filled then
		local inset = Instance.new("UIPadding")
		inset.PaddingLeft = UDim.new(0, menu.Gap)
		inset.PaddingRight = inset.PaddingLeft
		inset.PaddingTop = inset.PaddingLeft
		inset.PaddingBottom = inset.PaddingLeft
		inset.Parent = made
	end
	return made
end

-- Asks before it spends, like the cosmetic shop (GAME_SPEC "The shop": every buy asks to confirm first): the first
-- click turns `idle` into `ask`, a second within Menu.ConfirmSeconds calls `send`, and otherwise it goes back
local function confirm(made: Ui.KitButton, idle: string, ask: string, send: () -> ())
	local asking: {}? = nil
	made.button.Activated:Connect(function()
		if asking then
			asking = nil
			made.button.Text = "…"
			send()
			return
		end
		local token = {}
		asking = token
		made.button.Text = ask
		task.delay(menu.ConfirmSeconds, function()
			if asking == token and made.button.Parent then
				asking = nil
				made.button.Text = idle
			end
		end)
	end)
end

-- A kit button that can't be pressed: dimmed, its words saying why
local function button(text: string, main: boolean, enabled: boolean, parent: Instance, size: Vector2): Ui.KitButton
	local made = if main and enabled then Panel.mainButton(text, parent) else Ui.kitButton(text, nil, parent)
	made.holder.Size = UDim2.fromOffset(size.X, size.Y)
	made.button.TextSize = menu.RowButtonTextSize
	made.button.Active = enabled
	made.button.AutoButtonColor = false
	if not enabled then
		made.button.TextTransparency = 0.4
	end
	return made
end

-- Builds the tab's content in `parent`, rebuilt whenever the player's state changes
function AbilityShop.build(parent: Frame)
	-- The server's last refusal, shown under the Coins until the next change
	local refusal = ""
	local function refresh(state: Progress.State?)
		parent:ClearAllChildren()
		Panel.stack(parent, menu.Gap)
		if not state then
			label("Loading…", parent, 1, menu.CoinsSize, colors.Grey, true)
			return
		end
		label(`{state.coins} Coins`, parent, 1, menu.CoinsSize, colors.Ink)
		if refusal ~= "" then
			label(refusal, parent, 2, menu.NoticeSize, colors.Red, true)
		end
		label(
			"Coins come from playing: finishing games, winning and sinking your balls. Nothing here costs Robux.",
			parent,
			2,
			menu.NoticeSize,
			colors.Grey,
			true
		)

		-- The random unlock, with every chance it has
		Panel.band("Random unlock", parent, 3)
		local roll = frame(parent, 4, true)
		Panel.stack(roll, menu.Gap / 2)
		if not state.rollAllowed then
			label("Random unlocks aren't available for you. Unlock abilities directly below.", roll, 1, menu.NoticeSize, colors.Grey, true)
		elseif #state.odds == 0 then
			label("You own every ability you can unlock now. More are coming.", roll, 1, menu.NoticeSize, colors.Grey, true)
		else
			label("Gives one ability you don't own yet, at these chances:", roll, 1, menu.ShopOddsSize, colors.Ink, true)
			for i, entry in state.odds do
				local ability = Abilities.get(entry.id)
				if ability then
					local percent = math.floor(entry.chance * 1000 + 0.5) / 10
					label(
						`{ability.name} ({ability.rarity}): {percent}%`,
						roll,
						1 + i,
						menu.ShopOddsSize,
						(menu.Rarity :: any)[ability.rarity],
						true
					)
				end
			end
			local enough = state.coins >= state.rollCost
			local made = button(
				if enough then `Unlock random · {state.rollCost} Coins` else `Needs {state.rollCost} Coins`,
				true,
				enough,
				roll,
				menu.ShopRollButton
			)
			made.holder.LayoutOrder = 100
			if enough then
				confirm(
					made,
					made.button.Text,
					`Unlock random for {state.rollCost}?`,
					Progress.roll
				)
			end
		end

		-- Direct unlocks
		Panel.band("Unlock directly", parent, 5)
		local list = frame(parent, 6, false)
		Panel.stack(list, menu.Gap / 2)
		local order = 0
		for _, ability in Abilities.LIST do
			local price = state.prices[ability.id]
			if not ability.live or ability.unlock ~= "shop" then
				continue
			end
			order += 1
			local row = frame(list, order, true)
			row.Name = ability.id
			local layout = Panel.stack(row, menu.AbilitiesIconGap, true)
			layout.VerticalAlignment = Enum.VerticalAlignment.Center
			local square = Instance.new("Frame")
			square.Size = UDim2.fromOffset(menu.AbilitiesIcon, menu.AbilitiesIcon)
			square.BackgroundColor3 = colors.Dark
			square.BorderSizePixel = 0
			square.Parent = row
			local icon = Instance.new("Frame")
			icon.Position = UDim2.fromOffset(menu.AbilitiesIconInset, menu.AbilitiesIconInset)
			icon.Size = UDim2.new(1, -2 * menu.AbilitiesIconInset, 1, -2 * menu.AbilitiesIconInset)
			icon.BackgroundTransparency = 1
			icon.Parent = square
			ItemIcons.draw(ability.id, icon)
			local words = Instance.new("Frame")
			words.LayoutOrder = 1
			words.Size = UDim2.new(1, -menu.AbilitiesIcon - menu.RowButton.X - 2 * menu.AbilitiesIconGap, 0, 0)
			words.AutomaticSize = Enum.AutomaticSize.Y
			words.BackgroundTransparency = 1
			words.Parent = row
			Panel.stack(words, 2)
			label(ability.name, words, 1, menu.AbilitiesNameSize, colors.Ink)
			label(
				`{ability.rarity} · {ability.category}`,
				words,
				2,
				menu.RarityTagSize,
				(menu.Rarity :: any)[ability.rarity]
			)
			label(ability.line, words, 3, menu.AbilitiesLineSize, colors.Grey, true)
			local owned = Progress.owns(ability.id)
			local cost = if type(price) == "number" then price else nil
			local enough = cost ~= nil and state.coins >= cost
			local made = button(
				if owned then "Owned" elseif cost then `{cost} Coins` else "Not sold",
				true,
				not owned and enough,
				row,
				menu.RowButton
			)
			made.holder.LayoutOrder = 2
			if not owned and enough and cost then
				confirm(made, made.button.Text, `Unlock for {cost}?`, function()
					Progress.unlock(ability.id)
				end)
			end
		end
		label(
			"More abilities are on the way: see them in your Abilities collection (Z).",
			parent,
			7,
			menu.NoticeSize,
			colors.Grey,
			true
		)
	end
	refresh(Progress.get())
	Progress.onChanged(function(state: Progress.State)
		refusal = ""
		refresh(state)
	end)
	-- A refused unlock or roll: say why, and put the buttons back from the latest state
	Progress.onResult(function(result: Progress.Result)
		if result.kind == "refused" then
			refusal = result.why or "Can't do that now"
			refresh(Progress.get())
		end
	end)
end

return AbilityShop
