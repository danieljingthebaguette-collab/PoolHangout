--!strict
-- The Play panel: the lobby's main action (LobbyButtons, P). Quick Play 1v1 or 2v2 asks the server for the best table of
-- that mode, and under a "Tables" band each table has a row: "Table 7 · 1v1", its state on a dark tag (Rules/QuickPlay's
-- describe), a square per seat and a dark Join button, dimmed while a game or its start is on or the table is full. The
-- server picks and checks the table (Remotes.PlayRequest) and walks the player to their seat; it only answers to turn
-- a request down, and then the panel opens again with the reason at its top for a few seconds. Pressing a button
-- closes the panel; its close button, Esc and P close it too. The rows read each table's display-only attributes
-- (Mode, Status, Joined, Seats, PlayerIds) and follow them only while the panel is open.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Config = require(ReplicatedStorage.Shared.Config)
local PhysicsTestAccess = require(ReplicatedStorage.Shared.PhysicsTestAccess)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local QuickPlay = require(ReplicatedStorage.Shared.Rules.QuickPlay)
local Panel = require(script.Parent.Panel)
local Ui = require(script.Parent.Ui)

local PlayPanel = {}

local menu = Theme.Menu
local kit = Theme.Kit

local page: Panel.Panel? = nil
local atTable = false
-- While the panel is open: the attribute listeners, and the rows they repaint
local live: { RBXScriptConnection } = {}
local rows: { Instance } = {}
-- Headshots already fetched, by UserId
local thumbnails: { [number]: string } = {}

local STATUSES: { [string]: QuickPlay.Status } =
	{ open = "open", starting = "starting", playing = "playing", seat = "seat" }

-- The table's state for QuickPlay.describe, from its display-only attributes
local function info(model: Model, number: number): QuickPlay.TableInfo
	local status: QuickPlay.Status = STATUSES[tostring(model:GetAttribute("Status"))] or "playing"
	return {
		name = model.Name,
		number = number,
		mode = tostring(model:GetAttribute("Mode") or "1v1"),
		status = status,
		joined = tonumber(model:GetAttribute("Joined")) or 0,
		seats = tonumber(model:GetAttribute("Seats")) or 2,
		x = 0,
		z = 0,
	}
end

local function request(choice: string)
	if page then
		page.close()
	end
	Remotes.PlayRequest:FireServer(choice)
end

-- One seat's square on tan: the player's headshot, or an ink silhouette for an empty seat, Coach (no headshot) and
-- while a headshot loads
local function seat(parent: Instance, userId: number, order: number)
	local image = Instance.new("ImageLabel")
	image.Name = "Seat"
	image.LayoutOrder = order
	image.Size = UDim2.fromOffset(menu.PlaySeat, menu.PlaySeat)
	image.BackgroundColor3 = kit.Colors.Tan
	image.BorderSizePixel = 0
	image.Parent = parent
	local figure = Ui.silhouette(image, kit.Colors.Ink)
	local function show(id: string)
		image.Image = id
		for _, shape in figure do
			shape.Visible = false
		end
	end
	if userId <= 0 then
		return
	end
	local known = thumbnails[userId]
	if known then
		show(known)
		return
	end
	task.spawn(function()
		local ok, id = pcall(
			Players.GetUserThumbnailAsync,
			Players,
			userId,
			Enum.ThumbnailType.HeadShot,
			Enum.ThumbnailSize.Size48x48
		)
		if ok and typeof(id) == "string" then
			thumbnails[userId] = id
			if image.Parent then
				show(id)
			end
		end
	end)
end

-- A table's row, kept current from its attributes while the panel is open: its name and mode over a dark state tag,
-- a square per seat with the count beside them, and a dark Join button. Tables that can be joined sort first.
local function tableRow(parent: Instance, model: Model, number: number)
	local most = math.max(tonumber(model:GetAttribute("Seats")) or 2, 2)
	local seatsWidth = 4 * menu.PlaySeat + 3 * menu.PlaySeatGap -- room for the most seats, so the columns line up
	local controlWidth = seatsWidth + menu.Gap + menu.PlayCountWidth + menu.Gap + menu.PlayJoin.X
	local row = Panel.row(`Table {number}`, "", parent, 10 + number, controlWidth)
	row.rule.BackgroundColor3 = menu.PlayRule
	row.line.Visible = false
	table.insert(rows, row.frame)

	-- The state, as a dark tag with cream capitals where the grey line would be
	local tag = Panel.text("", row.frame, menu.PlayTagTextSize, kit.Colors.Cream)
	tag.Name = "State"
	tag.Position = UDim2.new(0, menu.RowInset, 0.5, menu.RowLineGap)
	tag.Size = UDim2.fromOffset(0, menu.PlayTagHeight)
	tag.AutomaticSize = Enum.AutomaticSize.X
	tag.BackgroundTransparency = 0
	tag.BackgroundColor3 = kit.Colors.Dark
	local tagPad = Instance.new("UIPadding")
	tagPad.PaddingLeft = UDim.new(0, menu.PlayTagPadding)
	tagPad.PaddingRight = tagPad.PaddingLeft
	tagPad.Parent = tag

	local seats = Instance.new("Frame")
	seats.Name = "Seats"
	seats.AnchorPoint = Vector2.new(0, 0.5)
	seats.Position = UDim2.fromScale(0, 0.5)
	seats.Size = UDim2.fromOffset(seatsWidth, menu.PlaySeat)
	seats.BackgroundTransparency = 1
	seats.Parent = row.control
	local list = Panel.stack(seats, menu.PlaySeatGap, true)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	local count = Panel.text("", row.control, menu.PlayCountSize, kit.Colors.Ink)
	count.Name = "Count"
	count.AnchorPoint = Vector2.new(0, 0.5)
	count.Position = UDim2.new(0, seatsWidth + menu.Gap, 0.5, 0)
	count.Size = UDim2.fromOffset(menu.PlayCountWidth, menu.PlaySeat)
	count.TextXAlignment = Enum.TextXAlignment.Left

	-- In a CanvasGroup with room for the hover glow, so a Join that can't be used fades as one
	local glow = kit.HoverGlow
	local group = Instance.new("CanvasGroup")
	group.Name = "Join"
	group.AnchorPoint = Vector2.new(1, 0.5)
	group.Position = UDim2.new(1, glow, 0.5, 0)
	group.Size = UDim2.fromOffset(menu.PlayJoin.X + 2 * glow, Panel.touch(menu.PlayJoin.Y) + 2 * glow)
	group.BackgroundTransparency = 1
	group.Parent = row.control
	local join = Ui.kitButton("Join", nil, group)
	join.holder.Position = UDim2.fromOffset(glow, glow)
	join.holder.Size = UDim2.fromOffset(menu.PlayJoin.X, Panel.touch(menu.PlayJoin.Y))
	join.button.TextSize = menu.PlayJoinTextSize
	join.button.Activated:Connect(function()
		request(model.Name)
	end)

	local function paint()
		local now = info(model, number)
		row.title.Text = `Table {number} · {now.mode}`
		tag.Text = string.upper(QuickPlay.describe(now))
		count.Text = `{now.joined}/{now.seats}`
		local usable = now.status == "seat" or (now.status == "open" and now.joined < now.seats)
		join.button.Interactable = usable
		group.GroupTransparency = if usable then 0 else menu.PlayCantUse
		-- Joinable tables first, then by number (a default Daniel can change)
		row.frame.LayoutOrder = 10 + number + (if usable then 0 else 1000)
		for _, child in seats:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local ids = {}
		for _, text in string.split(tostring(model:GetAttribute("PlayerIds") or ""), ",") do
			local id = tonumber(text)
			if id then
				table.insert(ids, id)
			end
		end
		for i = 1, math.max(now.seats, 1) do
			if i <= most then
				seat(seats, ids[i] or 0, i)
			end
		end
	end
	for _, name in { "Mode", "Status", "Joined", "Seats", "PlayerIds" } do
		table.insert(live, model:GetAttributeChangedSignal(name):Connect(paint))
	end
	paint()
end

-- Builds the list afresh as the panel opens; each row sorts itself (joinable first, then by number)
local function fill(content: Instance)
	local folder = workspace:FindFirstChild("Tables")
	if not folder then
		return
	end
	local found: { { model: Model, number: number } } = {}
	for _, child in folder:GetChildren() do
		local number = tonumber(string.match(child.Name, "^Table(%d+)$"))
		if child:IsA("Model") and number then
			table.insert(found, { model = child, number = number })
		end
	end
	table.sort(found, function(a, b)
		return a.number < b.number
	end)
	for _, entry in found do
		tableRow(content, entry.model, entry.number)
	end
end

local function stopLive()
	for _, connection in live do
		connection:Disconnect()
	end
	table.clear(live)
end

-- Opens the panel, or closes it if it's open
function PlayPanel.toggle()
	if page then
		page.toggle()
	end
end

function PlayPanel.close()
	if page then
		page.close()
	end
end

-- At a table the panel has nothing to offer, so it closes
function PlayPanel.setAtTable(now: boolean)
	atTable = now
	if now then
		PlayPanel.close()
	end
end

function PlayPanel.build(playerGui: Instance)
	local made = Panel.new(playerGui, "Play", "Play", menu.PlayWidth)
	local content = made.content

	local quick = Instance.new("Frame")
	quick.Name = "QuickPlay"
	quick.LayoutOrder = 1
	quick.Size = UDim2.new(1, 0, 0, Panel.touch(menu.PlayQuickHeight))
	quick.BackgroundTransparency = 1
	quick.Parent = content
	Panel.stack(quick, menu.Gap, true).VerticalAlignment = Enum.VerticalAlignment.Center
	-- 1v1 is the main action: flat mint, wider and taller than 2v2
	local share = menu.PlayQuickShare
	local one = Ui.kitButton("Quick Play 1v1", menu.PlayMint, quick)
	local edge = one.button:FindFirstChildOfClass("UIStroke")
	if edge then
		edge.Color = menu.MintEdge
	end
	one.holder.LayoutOrder = 1
	one.holder.Size = UDim2.new(share, -menu.Gap * share, 0, Panel.touch(menu.PlayQuickHeight))
	one.button.TextSize = menu.PlayQuickTextSize
	one.button.Activated:Connect(function()
		request("1v1")
	end)
	local two = Ui.kitButton("Quick Play 2v2", kit.Colors.PastelBlue, quick)
	two.holder.LayoutOrder = 2
	two.holder.Size = UDim2.new(1 - share, -menu.Gap * (1 - share), 0, Panel.touch(menu.PlayQuickSecondHeight))
	two.button.TextSize = menu.PlayQuickSecondTextSize
	two.button.Activated:Connect(function()
		request("2v2")
	end)

	-- Why the last request was turned down, for a few seconds
	local note = Panel.text("", content, menu.PlayNoteSize, kit.Colors.Ink, true)
	note.Name = "Note"
	note.LayoutOrder = 2
	note.Size = UDim2.fromScale(1, 0)
	note.AutomaticSize = Enum.AutomaticSize.Y
	note.TextWrapped = true
	note.TextXAlignment = Enum.TextXAlignment.Left
	note.BackgroundTransparency = 0
	note.BackgroundColor3 = kit.Colors.Band
	note.Visible = false
	local inset = Instance.new("UIPadding")
	inset.PaddingLeft = UDim.new(0, menu.RowInset)
	inset.PaddingRight = inset.PaddingLeft
	inset.PaddingTop = UDim.new(0, menu.RowInset / 2)
	inset.PaddingBottom = inset.PaddingTop
	inset.Parent = note

	-- the Tables band after Training (3 to 5), before the rows (from 11)
	Panel.band("Tables", content, menu.PlayTrainingOrder + 3)

	-- Training, under Quick Play where it can be found: either tutorial course again with Coach, for practice (TutorialService: a replay
	-- records and pays nothing). Shown while the tutorial is open to this player (testers only until Daniel OKs it)
	if not Config.Tutorial.TestersOnly or PhysicsTestAccess.canTest(Players.LocalPlayer) then
		Panel.band("Training", content, menu.PlayTrainingOrder)
		local training = Instance.new("Frame")
		training.Name = "Training"
		training.LayoutOrder = menu.PlayTrainingOrder + 1
		training.Size = UDim2.new(1, 0, 0, Panel.touch(menu.PlayQuickSecondHeight))
		training.BackgroundTransparency = 1
		training.Parent = content
		Panel.stack(training, menu.Gap, true).VerticalAlignment = Enum.VerticalAlignment.Center
		local courses = menu.PlayTrainingCourses
		for i, entry in courses do
			local button = Ui.kitButton(entry[1], kit.Colors.PastelBlue, training)
			button.holder.Name = entry[2]
			button.holder.LayoutOrder = i
			button.holder.Size = UDim2.new(
				1 / #courses,
				-menu.Gap * (#courses - 1) / #courses,
				0,
				Panel.touch(menu.PlayQuickSecondHeight)
			)
			button.button.TextSize = menu.PlayQuickSecondTextSize
			button.button.Activated:Connect(function()
				made.close()
				Remotes.Tutorial:FireServer(entry[2])
			end)
		end
		local line = Panel.text(menu.PlayTrainingText, content, menu.PlayNoteSize, kit.Colors.Grey, true)
		line.LayoutOrder = menu.PlayTrainingOrder + 2
		line.Size = UDim2.fromScale(1, 0)
		line.AutomaticSize = Enum.AutomaticSize.Y
		line.TextWrapped = true
		line.TextXAlignment = Enum.TextXAlignment.Left
	end

	made.onOpen = function()
		stopLive()
		for _, row in rows do
			row:Destroy()
		end
		table.clear(rows)
		fill(content)
	end
	made.onClose = function()
		stopLive()
		note.Visible = false
	end

	local notes = 0
	Remotes.PlayRequest.OnClientEvent:Connect(function(why: unknown)
		if typeof(why) ~= "string" or atTable then
			return
		end
		made.open()
		note.Text = why
		note.Visible = true
		notes += 1
		local mine = notes
		task.delay(menu.PlayNoteSeconds, function()
			if notes == mine then
				note.Visible = false
			end
		end)
	end)
	page = made
end

return PlayPanel
