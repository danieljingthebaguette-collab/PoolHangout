--!strict
-- The Profile panel, opened by clicking the lobby's level card (LevelCard). At the top the player's avatar, name and
-- level with its XP bar; then their lifetime games (only counts the save really keeps: nothing is estimated for an
-- older record, and personal records like a best run aren't saved yet, so they don't show); each owned ability's
-- mastery tier and how far the next is; the achievements, moved here from the Abilities panel; and the cosmetic
-- collection: how many of each kind are owned and which is equipped. It only shows what the server last sent
-- (Client/Progress, Client/CosmeticStore) and asks nothing. Close, Esc and joining a table close it. A first look on
-- the kit for the art pass: every size and colour is in Theme.ProgressUi.Profile and Theme.Menu.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Abilities = require(ReplicatedStorage.Shared.Progress.Abilities)
local Achievements = require(ReplicatedStorage.Shared.Progress.Achievements)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Progress.Cosmetics)
local Levels = require(ReplicatedStorage.Shared.Progress.Levels)
local Mastery = require(ReplicatedStorage.Shared.Progress.Mastery)
local CosmeticStore = require(script.Parent.CosmeticStore)
local ItemIcons = require(script.Parent.ItemIcons)
local Panel = require(script.Parent.Panel)
local Progress = require(script.Parent.Progress)
local Ui = require(script.Parent.Ui)

local ProfilePanel = {}

local menu = Theme.Menu
local colors = Theme.Kit.Colors
local progressUi = Theme.ProgressUi
local look = progressUi.Profile

local KIND_NAMES =
	{ cue = "Cues", balls = "Ball sets", effect = "Shot effects", victory = "Victories", emote = "Emotes" }

local page: Panel.Panel? = nil

local function paragraph(
	text: string,
	parent: Instance,
	order: number,
	size: number,
	color: Color3,
	regular: boolean?
): TextLabel
	local label = Panel.text(text, parent, size, color, regular)
	label.LayoutOrder = order
	label.Size = UDim2.fromScale(1, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	return label
end

local function box(parent: Instance, order: number, color: Color3?): Frame
	local frame = Instance.new("Frame")
	frame.LayoutOrder = order
	frame.Size = UDim2.fromScale(1, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundColor3 = color or colors.Band
	frame.BackgroundTransparency = if color then 0 else 1
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local function pad(frame: GuiObject, size: number)
	local inset = Instance.new("UIPadding")
	inset.PaddingLeft = UDim.new(0, size)
	inset.PaddingRight = inset.PaddingLeft
	inset.PaddingTop = inset.PaddingLeft
	inset.PaddingBottom = inset.PaddingLeft
	inset.Parent = frame
end

-- A dark track filling mint to `share`
local function bar(parent: Instance, order: number, width: number, share: number): Frame
	local track = Instance.new("Frame")
	track.LayoutOrder = order
	track.Size = UDim2.fromOffset(width, look.Bar)
	track.BackgroundColor3 = colors.Dark
	track.BorderSizePixel = 0
	track.Parent = parent
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
	fill.BackgroundColor3 = colors.Mint
	fill.BorderSizePixel = 0
	fill.Parent = track
	return track
end

-- A row of stat tiles: the number big in ink over its name in warm grey
local function tiles(parent: Instance, order: number, entries: { { string } })
	local row = Instance.new("Frame")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, look.TileHeight)
	row.BackgroundTransparency = 1
	row.Parent = parent
	local layout = Panel.stack(row, menu.Gap / 2, true)
	layout.FillDirection = Enum.FillDirection.Horizontal
	local share = 1 / #entries
	for i, entry in entries do
		local tile = Instance.new("Frame")
		tile.LayoutOrder = i
		tile.Size = UDim2.new(share, -menu.Gap / 2 * (#entries - 1) / #entries, 1, 0)
		tile.BackgroundColor3 = colors.Band
		tile.BorderSizePixel = 0
		tile.Parent = row
		local value = Panel.text(entry[1], tile, look.TileValueSize, colors.Ink)
		value.Name = "Value"
		value.Size = UDim2.new(1, 0, 0, look.TileValueSize + 4)
		value.Position = UDim2.fromOffset(0, look.TilePadding)
		local name = Panel.text(entry[2], tile, look.TileNameSize, colors.Grey, true)
		name.Size = UDim2.new(1, 0, 0, look.TileNameSize + 2)
		name.AnchorPoint = Vector2.new(0, 1)
		name.Position = UDim2.new(0, 0, 1, -look.TilePadding)
	end
end

-- One achievement's row (Shared/Progress/Achievements): a square that turns mint with an ink tick once earned, the
-- name over its goal, a bar filling mint with "3/10", and its Coins
local function achievementRow(
	entry: { id: string, value: number, goal: number, done: boolean },
	parent: Instance,
	order: number
)
	local achievement = Achievements.get(entry.id)
	if not achievement then
		return
	end
	local a = progressUi.Achievements
	local row = box(parent, order, if entry.done then a.DoneTint else colors.Band)
	row.Name = entry.id
	pad(row, menu.Gap / 2)
	local layout = Panel.stack(row, menu.AbilitiesIconGap, true)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	local tick = Panel.text(if entry.done then "✓" else "", row, a.TickSize, colors.Ink)
	tick.Name = "Tick"
	tick.LayoutOrder = 1
	tick.Size = UDim2.fromOffset(a.Tick, a.Tick)
	tick.BackgroundTransparency = 0
	tick.BackgroundColor3 = if entry.done then colors.Mint else colors.Band
	local tickEdge = Instance.new("UIStroke")
	tickEdge.Color = if entry.done then colors.MintEdge else colors.Tan
	tickEdge.Thickness = a.TickEdge
	tickEdge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	tickEdge.Parent = tick
	local words = Instance.new("Frame")
	words.LayoutOrder = 2
	words.Size = UDim2.new(1, -a.Tick - a.RewardWidth - 2 * menu.AbilitiesIconGap, 0, 0)
	words.AutomaticSize = Enum.AutomaticSize.Y
	words.BackgroundTransparency = 1
	words.Parent = row
	Panel.stack(words, 2)
	local name = paragraph(achievement.name, words, 1, a.NameSize, colors.Ink)
	name.Name = "Name"
	paragraph(achievement.text, words, 2, a.TextSize, colors.Grey, true)
	local progress = Instance.new("Frame")
	progress.LayoutOrder = 3
	progress.Size = UDim2.new(1, 0, 0, a.CountSize + 4)
	progress.BackgroundTransparency = 1
	progress.Parent = words
	local progressLayout = Panel.stack(progress, menu.Gap, true)
	progressLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	local share = if entry.done or entry.goal <= 0 then 1 else entry.value / entry.goal
	bar(progress, 1, a.BarWidth, share)
	local count = Panel.text(`{math.min(entry.value, entry.goal)}/{entry.goal}`, progress, a.CountSize, colors.Ink)
	count.LayoutOrder = 2
	count.AutomaticSize = Enum.AutomaticSize.X
	count.Size = UDim2.fromScale(0, 1)
	local reward = Instance.new("Frame")
	reward.LayoutOrder = 3
	reward.Size = UDim2.fromOffset(a.RewardWidth, a.Tick)
	reward.BackgroundTransparency = 1
	reward.Parent = row
	local rewardLayout = Panel.stack(reward, menu.Gap / 2, true)
	rewardLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	rewardLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	if not entry.done then
		local coin = Ui.coin(reward, a.Coin)
		coin.LayoutOrder = 1
	end
	local amount = Panel.text(
		if entry.done then "Earned" else `+{achievement.coins} Coins`,
		reward,
		a.RewardSize,
		if entry.done then colors.Grey else colors.Ink,
		entry.done
	)
	amount.LayoutOrder = 2
	amount.AutomaticSize = Enum.AutomaticSize.X
	amount.Size = UDim2.fromScale(0, 1)
end

-- One owned ability's mastery: its icon, name, tier ("Bronze", or "No tier yet") and a bar to the next tier
local function masteryRow(id: string, uses: number, parent: Instance, order: number)
	local ability = Abilities.get(id)
	if not ability then
		return
	end
	local row = box(parent, order, colors.Band)
	row.Name = id
	pad(row, menu.Gap / 2)
	local layout = Panel.stack(row, menu.AbilitiesIconGap, true)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	local square = Instance.new("Frame")
	square.LayoutOrder = 1
	square.Size = UDim2.fromOffset(look.MasteryIcon, look.MasteryIcon)
	square.BackgroundColor3 = colors.Dark
	square.BorderSizePixel = 0
	square.Parent = row
	local icon = Instance.new("Frame")
	icon.Position = UDim2.fromOffset(menu.AbilitiesIconInset, menu.AbilitiesIconInset)
	icon.Size = UDim2.new(1, -2 * menu.AbilitiesIconInset, 1, -2 * menu.AbilitiesIconInset)
	icon.BackgroundTransparency = 1
	icon.Parent = square
	ItemIcons.draw(id, icon)
	local words = Instance.new("Frame")
	words.LayoutOrder = 2
	words.Size = UDim2.new(1, -look.MasteryIcon - menu.AbilitiesIconGap, 0, 0)
	words.AutomaticSize = Enum.AutomaticSize.Y
	words.BackgroundTransparency = 1
	words.Parent = row
	Panel.stack(words, 2)
	local tier, into, needed = Mastery.tier(uses)
	local tierName = Config.Progress.Mastery.TierNames[tier]
	local title =
		paragraph(ability.name .. "  ·  " .. (tierName or look.NoTierText), words, 1, look.MasteryNameSize, colors.Ink)
	title.Name = "Name"
	local progress = Instance.new("Frame")
	progress.LayoutOrder = 2
	progress.Size = UDim2.new(1, 0, 0, look.MasteryTextSize + 4)
	progress.BackgroundTransparency = 1
	progress.Parent = words
	local progressLayout = Panel.stack(progress, menu.Gap, true)
	progressLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	bar(progress, 1, progressUi.Achievements.BarWidth, if needed > 0 then into / needed else 1)
	local count = Panel.text(
		if needed > 0 then `{into}/{needed} uses to the next tier` else look.TopTierText,
		progress,
		look.MasteryTextSize,
		colors.Grey,
		true
	)
	count.LayoutOrder = 2
	count.AutomaticSize = Enum.AutomaticSize.X
	count.Size = UDim2.fromScale(0, 1)
end

-- Joining a table closes the panel
function ProfilePanel.setAtTable(at: boolean)
	if at and page then
		page.close()
	end
end

function ProfilePanel.open()
	if page then
		page.open()
	end
end

function ProfilePanel.build(playerGui: Instance)
	local made = Panel.new(playerGui, "Profile", "Profile", menu.CollectionWidth)
	local player = Players.LocalPlayer

	-- The head: avatar, name, level and XP
	local head = box(made.content, 1, colors.Band)
	head.Name = "Head"
	pad(head, look.HeadPadding)
	local headLayout = Panel.stack(head, look.HeadPadding, true)
	headLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	local avatar = Instance.new("ImageLabel")
	avatar.Name = "Avatar"
	avatar.LayoutOrder = 1
	avatar.Size = UDim2.fromOffset(look.Avatar, look.Avatar)
	avatar.BackgroundColor3 = colors.Dark
	avatar.BorderSizePixel = 0
	avatar.Parent = head
	task.spawn(function()
		local ok, image = pcall(
			Players.GetUserThumbnailAsync,
			Players,
			player.UserId,
			Enum.ThumbnailType.HeadShot,
			Enum.ThumbnailSize.Size150x150
		)
		if ok then
			avatar.Image = image
		end
	end)
	local who = Instance.new("Frame")
	who.LayoutOrder = 2
	who.Size = UDim2.new(1, -look.Avatar - look.HeadPadding, 0, 0)
	who.AutomaticSize = Enum.AutomaticSize.Y
	who.BackgroundTransparency = 1
	who.Parent = head
	Panel.stack(who, 4)
	paragraph(player.DisplayName, who, 1, look.NameSize, colors.Ink)
	paragraph("@" .. player.Name, who, 2, look.UserSize, colors.Grey, true)
	local levelText = paragraph("", who, 3, look.LevelSize, colors.Ink)
	levelText.Name = "Level"
	local xpRow = Instance.new("Frame")
	xpRow.LayoutOrder = 4
	xpRow.Size = UDim2.new(1, 0, 0, look.XpTextSize + 4)
	xpRow.BackgroundTransparency = 1
	xpRow.Parent = who
	local xpLayout = Panel.stack(xpRow, menu.Gap, true)
	xpLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	-- The Coins the server last sent, with the coin
	local coinsRow = Instance.new("Frame")
	coinsRow.Name = "Coins"
	coinsRow.LayoutOrder = 5
	coinsRow.Size = UDim2.new(1, 0, 0, look.CoinsSize + 4)
	coinsRow.BackgroundTransparency = 1
	coinsRow.Parent = who
	local coinsLayout = Panel.stack(coinsRow, menu.Gap / 2, true)
	coinsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	Ui.coin(coinsRow, look.CoinsSize).LayoutOrder = 1
	local coinsText = Panel.text("", coinsRow, look.CoinsSize, colors.Ink)
	coinsText.LayoutOrder = 2
	coinsText.AutomaticSize = Enum.AutomaticSize.X
	coinsText.Size = UDim2.fromScale(0, 1)

	Panel.band("Games", made.content, 2)
	local games = box(made.content, 3)
	games.Name = "Games"
	Panel.stack(games, menu.Gap / 2)
	Panel.band("Ability mastery", made.content, 4)
	local mastery = box(made.content, 5)
	mastery.Name = "Mastery"
	Panel.stack(mastery, menu.Gap / 2)
	local achievementsBand = Panel.band("Achievements", made.content, 6)
	local achievements = box(made.content, 7)
	achievements.Name = "Achievements"
	Panel.stack(achievements, menu.Gap / 2)
	Panel.band("Collection", made.content, 8)
	local collection = box(made.content, 9)
	collection.Name = "Collection"
	Panel.stack(collection, menu.Gap / 2)

	local function refresh()
		local state = Progress.get()
		for _, frame in { xpRow, games, mastery, achievements, collection } do
			for _, child in frame:GetChildren() do
				if not child:IsA("UIListLayout") then
					child:Destroy()
				end
			end
		end
		if not state then
			levelText.Text = look.LoadingText
			coinsText.Text = ""
			return
		end
		coinsText.Text = `{state.coins} Coins`
		local level, into, needed = Levels.of(state.xp or 0)
		levelText.Text = `Level {level}`
		bar(xpRow, 1, look.XpBarWidth, if needed > 0 then into / needed else 1)
		local xpLabel = Panel.text(
			if needed > 0 then `{into} / {needed} XP` else progressUi.Level.MaxText,
			xpRow,
			look.XpTextSize,
			colors.Grey,
			true
		)
		xpLabel.LayoutOrder = 2
		xpLabel.AutomaticSize = Enum.AutomaticSize.X
		xpLabel.Size = UDim2.fromScale(0, 1)

		-- Games: what the record counts, with an empty state before the first
		local stats = state.stats
		if not stats or stats.games == 0 then
			paragraph(look.NoGamesText, games, 1, look.EmptySize, colors.Grey, true)
		else
			local rate = math.floor(stats.wins / stats.games * 100 + 0.5)
			tiles(games, 1, {
				{ tostring(stats.games), "Games finished" },
				{ tostring(stats.wins), "Wins" },
				{ `{rate}%`, "Win rate" },
			})
			tiles(games, 2, {
				{ tostring(stats.realGames), "Full games" },
				{ tostring(stats.realWins), "Full-game wins" },
				{ tostring(stats.pots), "Balls sunk" },
			})
			paragraph(look.GamesNote, games, 3, look.EmptySize, colors.Grey, true)
		end

		-- Mastery: each owned ability
		local order = 0
		for _, ability in Abilities.LIST do
			if table.find(state.abilities, ability.id) then
				order += 1
				masteryRow(ability.id, if state.mastery then state.mastery[ability.id] or 0 else 0, mastery, order)
			end
		end
		if order == 0 then
			paragraph(look.NoMasteryText, mastery, 1, look.EmptySize, colors.Grey, true)
		end

		-- Achievements, with how many are earned
		local entries = state.achievements
		achievementsBand.Visible = entries ~= nil and #entries > 0
		if entries and #entries > 0 then
			local done = 0
			for _, entry in entries do
				if entry.done then
					done += 1
				end
			end
			paragraph(`{done} of {#entries} earned`, achievements, 0, look.EmptySize, colors.Grey, true)
			for i, entry in entries do
				achievementRow(entry, achievements, i)
			end
		end

		-- The cosmetic collection: owned of each kind, with what's equipped
		local cosmetics = CosmeticStore.get()
		if not cosmetics then
			paragraph(look.LoadingText, collection, 1, look.EmptySize, colors.Grey, true)
			return
		end
		local ownedAll, total = 0, 0
		-- Cosmetics.collection: the same count the box reveal and the Next up goals use
		local ownedSet: { [string]: boolean } = {}
		for _, id in cosmetics.owned do
			ownedSet[id] = true
		end
		for i, kind in Cosmetics.KINDS do
			local owned, count = Cosmetics.collection(kind, ownedSet)
			ownedAll += owned
			total += count
			local equipped = Cosmetics.get(cosmetics.equipped[kind])
			local row = box(collection, i + 1, colors.Band)
			pad(row, menu.Gap / 2)
			local layout = Panel.stack(row, menu.Gap, true)
			layout.VerticalAlignment = Enum.VerticalAlignment.Center
			local name = Panel.text(KIND_NAMES[kind] or kind, row, look.MasteryNameSize, colors.Ink)
			name.LayoutOrder = 1
			name.TextXAlignment = Enum.TextXAlignment.Left
			name.Size = UDim2.fromOffset(look.KindWidth, look.MasteryNameSize + 4)
			bar(row, 2, look.KindBarWidth, owned / math.max(1, count))
			local counts = Panel.text(
				`{owned}/{count}` .. if equipped then `  ·  {equipped.name}` else "",
				row,
				look.MasteryTextSize,
				colors.Grey,
				true
			)
			counts.LayoutOrder = 3
			counts.AutomaticSize = Enum.AutomaticSize.X
			counts.Size = UDim2.fromOffset(0, look.MasteryNameSize + 4)
		end
		paragraph(`{ownedAll} of {total} cosmetics owned`, collection, 1, look.EmptySize, colors.Grey, true)
		-- Each collection, owned out of its items, on one line
		local sets: { string } = {}
		for _, set in Cosmetics.COLLECTIONS do
			local owned, count = 0, 0
			for _, cosmetic in Cosmetics.LIST do
				if cosmetic.collection == set then
					count += 1
					if cosmetic.source == "default" or table.find(cosmetics.owned, cosmetic.id) then
						owned += 1
					end
				end
			end
			table.insert(sets, `{set} {owned}/{count}`)
		end
		paragraph(look.SetsText .. table.concat(sets, look.SetsJoin), collection, 7, look.EmptySize, colors.Grey, true)
	end

	Progress.onChanged(function()
		if made.isOpen() then
			refresh()
		end
	end)
	CosmeticStore.onChanged(function()
		if made.isOpen() then
			refresh()
		end
	end)
	made.onOpen = refresh
	page = made
end

return ProfilePanel
