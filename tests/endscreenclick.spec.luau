--!nocheck
-- U32: the end screen's Rematch really asks the server, nothing lies over its buttons, and neither the card opening
-- nor the rewards arriving after it moves the buttons under a click. The real EndScreen on tests/clientworld.
local World = require("./clientworld")

local PHONE = { moments = 1, level = 1, uiScale = 1, sideColumn = 100, lobby = 1, lobbyWidth = 100 }

local function newWorld(phone)
	local w = World.new()
	local fired = {}
	local function remote(name)
		return {
			OnClientEvent = w.signal(),
			FireServer = function(_, ...)
				table.insert(fired, { name = name, args = { ... } })
			end,
		}
	end
	local remotes = {}
	for _, name in { "GameOver", "Rematch", "TurnStarted", "PlayRequest", "BackToLobby" } do
		remotes[name] = remote(name)
	end
	w.stubs["Shared/Remotes"] = setmetatable(remotes, {
		__index = function(t, name)
			local made = remote(name)
			rawset(t, name, made)
			return made
		end,
	})
	local coins = {}
	w.stubs["Client/Progress"] = {
		onGoals = function() end,
		onCoins = function(fn)
			table.insert(coins, fn)
		end,
		goals = function()
			return {}
		end,
	}
	w.stubs["Client/Settings"] = {
		get = function()
			return { shotCamera = "cinematic", uiScale = 1, sound = 1, music = 1 }
		end,
		onChanged = function() end,
	}
	w.stubs["Client/PhoneHud"] = {
		get = function()
			return if phone then PHONE else nil
		end,
		follow = function(fn)
			fn(if phone then PHONE else nil)
			return function() end
		end,
		changed = w.signal(),
	}
	w.stubs["Client/UiScale"] = {
		get = function()
			return 1
		end,
		onChanged = function()
			return function() end
		end,
		setFactor = function() end,
		apply = function() end,
	}
	w.stubs["Client/Device"] = {
		isTouch = function()
			return false
		end,
		changed = w.signal(),
		safeArea = function()
			return { Min = { X = 0, Y = 0 }, Max = { X = 0, Y = 0 } }
		end,
	}
	local EndScreen = w.require("Client/EndScreen")
	EndScreen.start(w.playerGui)
	return w, EndScreen, remotes, fired, coins
end

local function find(root, name)
	for _, item in root:GetDescendants() do
		if item.Name == name then
			return item
		end
	end
	return nil
end

local function gameOver(w, remotes)
	local tableModel = w.make("Model")
	tableModel.Name = "Table1"
	tableModel.Parent = w.workspace
	local me = w.localPlayer
	me.DisplayName = "Ann"
	local coach = w.make("Model")
	coach.Name = "Coach"
	local rows = {
		{ player = me, side = "A", shots = 4, kept = 1, sunk = 1, bestRun = 1, fouls = 1, awards = {} },
		{ player = coach, side = "B", shots = 3, kept = 2, sunk = 2, bestRun = 2, fouls = 0, awards = {} },
	}
	remotes.GameOver.OnClientEvent:Fire(tableModel, "Coach wins: Ann sank the 8 too early", "B", rows, true, 10)
	return tableModel
end

return function(test, check)
	test("Rematch asks the server for a rematch, once, and nothing covers the buttons", function()
		local w, _, remotes, fired = newWorld()
		gameOver(w, remotes)
		w.advance(0.05)
		check.equal(table.concat(w.errors, "\n"), "")
		local card = assert(find(w.playerGui, "EndScreen"):FindFirstChild("EndScreen", true), "the card")
		local buttons = assert(find(card, "Buttons"), "the buttons")
		local rematch = assert(find(buttons, "Rematch"), "Rematch")
		local button = if rematch:IsA("GuiButton") then rematch else rematch:FindFirstChildWhichIsA("GuiButton", true)
		check.truthy(button and button.Visible ~= false and rematch.Visible ~= false, "Rematch shows")
		-- Nothing in the card draws over the buttons: only the card's own brackets and dots sit above its content,
		-- and no full-size overlay, veil or group is a sibling of the content over it
		local content = buttons.Parent
		for _, sibling in content:GetChildren() do
			if sibling ~= buttons and sibling:IsA("GuiObject") then
				check.truthy(sibling.LayoutOrder ~= buttons.LayoutOrder, `{sibling.Name} shares the buttons' slot`)
			end
		end
		for _, item in w.playerGui:GetDescendants() do
			if
				item:IsA("GuiObject")
				and item.Active
				and item.Visible ~= false
				and item ~= card
				and not item:IsDescendantOf(card)
			then
				local gui = item:FindFirstAncestorWhichIsA("ScreenGui")
				check.truthy(
					gui
						and gui.Name ~= "EndScreen"
						and (gui.DisplayOrder or 0) <= find(w.playerGui, "EndScreen").DisplayOrder,
					`{item.Name} in {gui and gui.Name} lies over the card`
				)
			end
		end
		button.Activated:Fire()
		local asked = 0
		for _, call in fired do
			if call.name == "Rematch" then
				asked += 1
				check.equal(call.args[1], true)
			end
		end
		check.equal(asked, 1)
	end)

	test("a press mid-opening, or rewards arriving after, never moves the buttons under the click", function()
		local w, _, remotes, _, coins = newWorld()
		gameOver(w, remotes)
		local card = find(find(w.playerGui, "EndScreen"), "EndScreen")
		local buttons = find(card, "Buttons")
		-- The top edge in pixels: the centre (AnchorPoint 0.5) less half the height, at the card's scale
		local function top()
			local scale = card:FindFirstChildOfClass("UIScale")
			return card.Position.Y.Offset - card.Size.Y.Offset * (if scale then scale.Scale else 1) / 2
		end
		w.advance(0.5)
		local before = top()
		-- Rewards land a moment after the card opens: the card may grow, but only downwards
		for _, fn in coins do
			fn(0, { "coach" }, 0, nil)
		end
		w.advance(1)
		check.near(top(), before, 1, "the card's top stays put as it grows")
		check.truthy(buttons.LayoutOrder < find(card, "CoinsRow").LayoutOrder, "the buttons sit above the rewards")
		-- The click that jumps the card's motions to their end acts on release, not on press
		local source = string.gsub(require("@lune/fs").readFile("src/Client/EndScreen.luau"), "\r\n", "\n")
		check.equal(string.find(source, "UserInputService.InputBegan:Connect", 1, true), nil)
		check.truthy(string.find(source, "UserInputService.InputEnded:Connect", 1, true))
		check.truthy(
			string.find(source, "noClose = true,\n%s*%-%-[^\n]*\n%s*pinTop = true,") ~= nil,
			"the card's top is pinned"
		)
	end)

	test("the three buttons fit inside the card's padding, with their gaps", function()
		local w = World.new()
		local Theme = w.require("Shared/Theme")
		local menu = Theme.Menu
		for _, width in { menu.EndButtonWidth, Theme.Phone.EndButtonWidth } do
			local row = 3 * width + 2 * (2 * menu.Gap)
			check.truthy(row <= menu.EndWidth - 2 * menu.Padding, `{row} wide in {menu.EndWidth - 2 * menu.Padding}`)
		end
	end)

	test(
		"only the stats sit above the buttons, with or without ribbons, before and after the rewards, PC and phone",
		function()
			for _, phone in { false, true } do
				for _, ribbons in { false, true } do
					local w, _, remotes, _, coins = newWorld(phone)
					local tableModel = w.make("Model")
					tableModel.Name = "Table1"
					tableModel.Parent = w.workspace
					local coach = w.make("Model")
					coach.Name = "Coach"
					local rows = {
						{
							player = w.localPlayer,
							side = "A",
							shots = 4,
							kept = 1,
							sunk = 1,
							bestRun = 1,
							fouls = 1,
							awards = {},
						},
						{
							player = coach,
							side = "B",
							shots = 9,
							kept = 6,
							sunk = 6,
							bestRun = 5,
							fouls = 0,
							awards = if ribbons then { "sharpshooter", "onARoll", "topPotter" } else {},
						},
					}
					remotes.GameOver.OnClientEvent:Fire(
						tableModel,
						"Coach wins: Tester sank the 8 too early",
						"B",
						rows,
						true,
						10
					)
					w.advance(0.05)
					local card = find(find(w.playerGui, "EndScreen"), "EndScreen")
					local buttons = find(card, "Buttons")
					local function above()
						local names = {}
						for _, sibling in buttons.Parent:GetChildren() do
							if
								sibling:IsA("GuiObject")
								and sibling.Visible ~= false
								and sibling.LayoutOrder < buttons.LayoutOrder
							then
								table.insert(names, sibling.Name)
							end
						end
						table.sort(names)
						return table.concat(names, ",")
					end
					local before = above()
					check.equal(before, if phone then "" else "Stats", `phone {phone}, ribbons {ribbons}`)
					if ribbons then
						check.truthy(find(card, "Awards") and find(card, "Awards").LayoutOrder > buttons.LayoutOrder)
					end
					for _, fn in coins do
						fn(0, { "coach" }, 0, nil)
					end
					w.advance(1)
					check.equal(above(), before, "the rewards arrive below")
					check.equal(table.concat(w.errors, "\n"), "")
				end
			end
		end
	)
end
