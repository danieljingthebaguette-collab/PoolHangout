--!strict
-- The release gate (docs/RELEASE.md): one line per launch item, read from Config and the sources.
--     lune run tests/releasegate
--   PASS     ready for launch as it is
--   BLOCK    must change before launch; the gate exits 1 while any line says BLOCK
--   DANIEL   waits on Daniel's decision (docs/DECISIONS.md, the row named); doesn't fail the gate by itself
-- Not a .spec file, so the suite stays green during development. It changes nothing.
local fs = require("@lune/fs")
local process = require("@lune/process")
local Config = require("../src/Shared/Config")

local blocks = 0
local daniel = 0

local function line(status: "PASS" | "BLOCK" | "DANIEL", item: string, detail: string, row: string?)
	if status == "BLOCK" then
		blocks += 1
	elseif status == "DANIEL" then
		daniel += 1
	end
	local cite = if row then ` [DECISIONS.md {row}]` else ""
	print(`{status}\t{item}: {detail}{cite}`)
end

local function code(path: string): string
	return (string.gsub(fs.readFile(path), "\r\n", "\n"))
end

-- Every .luau under `dir`, recursively
local function files(dir: string, into: { string }): { string }
	for _, entry in fs.readDir(dir) do
		local path = dir .. "/" .. entry
		if fs.isDir(path) then
			files(path, into)
		elseif string.sub(entry, -5) == ".luau" then
			table.insert(into, path)
		end
	end
	table.sort(into)
	return into
end

local debugFlags = Config.Debug :: any
local coins = Config.Progress.Coins :: any
local live = debugFlags.PhysicsTest and debugFlags.PhysicsTestLive

print("Pool! release gate")

-- The owner's tools and Coach in a published server
line(
	if live then "BLOCK" else "PASS",
	"Debug.PhysicsTestLive",
	if live
		then "on: the owner's test panel, live sliders and Give buttons work on a published server"
		else "off: the test tools work only in Studio",
	"row 3"
)
do
	local tables = code("src/Server/TableService.luau")
	local guarded = string.find(tables, "coachTable() and PhysicsTestAccess.canTest(player)", 1, true) ~= nil
	local _, uses = string.gsub(tables, "coachTable%(%)", "")
	if not guarded or uses ~= 3 then
		line(
			"BLOCK",
			"Coach outside the tutorial",
			"TableService's Coach seat is no longer only behind PhysicsTestAccess.canTest"
		)
	elseif debugFlags.Coach and live then
		line(
			"BLOCK",
			"Debug.Coach",
			"Coach takes a seat for the owner on a published server while PhysicsTestLive is on",
			"row 3"
		)
	else
		line("PASS", "Debug.Coach", "Coach plays outside the tutorial only in Studio")
	end
end

-- Studio-only switches
line(
	if debugFlags.LightClients then "BLOCK" else "PASS",
	"Debug.LightClients",
	if debugFlags.LightClients then "on: a multi-client test aid was left on" else "off"
)
line(
	if debugFlags.TestStore then "PASS" else "BLOCK",
	"Debug.TestStore",
	if debugFlags.TestStore
		then "on: Studio playtests save to the in-memory store, never real records"
		else "off: Studio playtests would touch real players' records"
)
do
	local tables = code("src/Server/TableService.luau")
	local gated = string.find(tables, "RunService:IsStudio() and Config.Debug.SoloTables", 1, true) ~= nil
	local _, uses = string.gsub(tables, "Config%.Debug%.SoloTables", "")
	line(
		if gated and uses == 1 then "PASS" else "BLOCK",
		"Debug.SoloTables",
		if gated and uses == 1
			then "Studio only (read once, behind RunService:IsStudio())"
			else "read outside the Studio check"
	)
end

-- The launch choices waiting on Daniel
line(
	if Config.Tutorial.TestersOnly then "DANIEL" else "PASS",
	"Tutorial.TestersOnly",
	if Config.Tutorial.TestersOnly
		then "true: with PhysicsTestLive off, no new player gets the tutorial"
		else "false: every new player gets it",
	"row 1"
)
line(
	if Config.Season.Theme == "Standard" then "PASS" else "DANIEL",
	"Season.Theme",
	`"{Config.Season.Theme}"{if Config.Season.Theme == "Christmas" then ": it never switches by date" else ""}`,
	"row 2"
)
line("DANIEL", "Environment.Look", `default "{Config.Environment.Look}"`, "row 10")

-- The economy proposals (P15): built and off until Daniel approves each
do
	local boxes = Config.Progress.Boxes :: any
	local on = {}
	for _, entry in
		{
			{ "Coins.FewShotsPay", coins.FewShotsPay == true, "row 23" },
			{ "Coins.LossBonus", (coins.LossBonus or 0) > 0, "row 23" },
			{ "Coins.TeamPots", coins.TeamPots == true, "row 24" },
			{
				"Coins.NewPlayerGames/NewPlayerBonus",
				(coins.NewPlayerGames or 0) > 0 or (coins.NewPlayerBonus or 0) > 0,
				"row 25",
			},
			{ "Boxes.FirstBoxAt", (boxes.FirstBoxAt or 0) > 0, "row 26" },
		} :: { { any } }
	do
		if entry[2] then
			table.insert(on, `{entry[1]} ({entry[3]})`)
		end
	end
	if #on == 0 then
		line(
			"PASS",
			"Economy proposals",
			"FewShotsPay, LossBonus, TeamPots, NewPlayer*, FirstBoxAt all off (as approved so far)"
		)
	else
		line("DANIEL", "Economy proposals", `on without a recorded approval: {table.concat(on, ", ")}`, "rows 23-26")
	end
end
line(
	if coins.PersistForfeits then "PASS" else "DANIEL",
	"Coins.PersistForfeits",
	if coins.PersistForfeits then "on" else "off: the 3-a-day forfeit cap resets on a new server",
	"row 6"
)
line(
	if coins.PersistRepeats then "PASS" else "DANIEL",
	"Coins.PersistRepeats",
	if coins.PersistRepeats then "on" else "off: the repeat rule resets on a new server",
	"row 7"
)
line("DANIEL", "Economy amounts", "every Coins amount, price, rarity and box chance is a placeholder", "row 4")

-- The Studio-only tools, proved by their own specs
for _, spec in { { "fixtures", "Server/Fixtures (acceptance fixtures)" }, { "testinput", "Client/Device TestInput" } } do
	local result = process.exec("lune", { "run", "tests/run", spec[1] })
	local summary = string.match(result.stdout, "(%d+ passed, %d+ failed)") or "no result"
	line(
		if result.ok then "PASS" else "BLOCK",
		spec[2],
		if result.ok then `guarded to Studio (tests/{spec[1]}.spec: {summary})` else `its guard spec fails: {summary}`
	)
end

-- No Robux purchases (GAME_SPEC: nothing is for sale)
do
	local found = {}
	for _, path in files("src", {}) do
		local text = code(path)
		for _, api in { "PromptProductPurchase", "PromptGamePassPurchase", "ProcessReceipt", "PromptPurchase" } do
			if string.find(text, api, 1, true) then
				table.insert(found, `{api} in {path}`)
			end
		end
	end
	line(
		if #found == 0 then "PASS" else "BLOCK",
		"Robux purchases",
		if #found == 0 then "no purchase API anywhere in src" else table.concat(found, "; ")
	)
end

-- Every asset id, with its file, so the rights to each can be confirmed
do
	local assets: { { id: string, path: string, count: number } } = {}
	for _, path in files("src", {}) do
		local text = code(path)
		local here: { [string]: number } = {}
		for id in string.gmatch(text, "rbxassetid://(%d+)") do
			here[id] = (here[id] or 0) + 1
		end
		for id, count in here do
			table.insert(assets, { id = id, path = path, count = count })
		end
	end
	table.sort(assets, function(a, b)
		return if a.path == b.path then a.id < b.id else a.path < b.path
	end)
	local unique: { [string]: boolean } = {}
	for _, asset in assets do
		unique[asset.id] = true
	end
	local n = 0
	for _ in unique do
		n += 1
	end
	line("DANIEL", "Asset rights", `{n} asset ids to confirm (free, properly licensed or our own uploads):`)
	for _, asset in assets do
		print(`\t\trbxassetid://{asset.id}\t{asset.path}{if asset.count > 1 then ` (x{asset.count})` else ""}`)
	end
end

-- The build stamp matches the source and this commit
do
	local verify = process.exec("bash", { "tools/Stamp.sh", "--verify" })
	local info = code("src/Shared/BuildInfo.luau")
	local base = string.match(info, 'id = "%S+ (%x+)') or "?"
	local ancestor = process.exec("git", { "merge-base", "--is-ancestor", base, "HEAD" })
	local head = string.gsub(process.exec("git", { "rev-parse", "--short", "HEAD" }).stdout, "%s+", "")
	-- Stamp.sh writes "+N" after the commit when N files under src/ weren't committed as it ran
	local dirty = tonumber(string.match(info, 'id = "%S+ %x+%+(%d+)') or "0") or 0
	-- tools/RCProd.sh: the commit plus the production flag set, and nothing else. Allowed only when the one change
	-- under src/ is Config.luau's PhysicsTestLive line going from true to false (RC_PRODUCTION=1, set by RCProd)
	local production = false
	if process.env.RC_PRODUCTION == "1" and dirty == 1 then
		local changed = process.exec("git", { "status", "--porcelain", "--", "src" }).stdout
		changed = string.gsub(changed, "[^\n]*src/Shared/BuildInfo%.luau\n?", "")
		local diff = process.exec("git", { "diff", "-U0", "--", "src/Shared/Config.luau" }).stdout
		local minus, plus = {}, {}
		for text in string.gmatch(diff, "\n%-([^\n]*)") do
			if string.sub(text, 1, 2) ~= "--" then
				table.insert(minus, (string.gsub(text, "%s+", " ")))
			end
		end
		for text in string.gmatch(diff, "\n%+([^\n]*)") do
			if string.sub(text, 1, 2) ~= "++" then
				table.insert(plus, (string.gsub(text, "%s+", " ")))
			end
		end
		production = string.match(changed, "^%s*M src/Shared/Config%.luau%s*$") ~= nil
			and #minus == 1
			and #plus == 1
			and string.find(minus[1], "PhysicsTestLive = true,", 1, true) ~= nil
			and string.find(plus[1], "PhysicsTestLive = false,", 1, true) ~= nil
	end
	local ok = verify.ok and ancestor.ok and (dirty == 0 or production)
	line(
		if ok then "PASS" else "BLOCK",
		"BuildInfo",
		if ok and production
			then `matches src/: {base} plus the production flag set, Debug.PhysicsTestLive false and nothing else (tools/RCProd.sh)`
			elseif ok then `matches src/ (stamped on {base}, an ancestor of HEAD {head})`
			elseif
				not verify.ok and dirty > 0
			then `stamped from a tree with {dirty} uncommitted files on {base}, so it doesn't match this commit's src/: the release build is stamped from a clean, frozen commit (Daniel's uncommitted edits: DECISIONS.md row 14)`
			elseif not verify.ok then "out of date with src/: run bash tools/Stamp.sh"
			elseif
				dirty > 0
			then `stamped with {dirty} uncommitted files on {base}: restamp from the clean release commit`
			else `stamped on {base}, which isn't in this branch's history (HEAD {head})`
	)
end

print(
	`\n{blocks} BLOCK, {daniel} DANIEL. {if blocks > 0 then "Not ready: fix every BLOCK line." else "No blockers left."}`
)
process.exit(if blocks > 0 then 1 else 0)
