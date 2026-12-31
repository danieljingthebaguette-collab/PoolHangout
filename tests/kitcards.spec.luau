--!strict
-- Card.style puts the kit's 8 Bracket frames and its Dots label straight on the card, so a UIListLayout or
-- UIGridLayout on that same card stacks them as rows and pushes the card's own contents out of sight (the economy
-- pointer, 2026-12-27; the Next up card, 2026-12-31). Checked in every client file's source: a frame given
-- Card.style never gets a list or grid layout, or Panel.stack, as its direct child. The layout goes in a child frame.
local fs = require("@lune/fs")

local function source(path: string): string
	return (string.gsub(fs.readFile(path), "\r\n", "\n"))
end

-- Each function body, split at top-level `function` lines and at nested `local function`, so a name reused in
-- another function doesn't count
local function chunks(text: string): { string }
	local out = {}
	local current = {}
	for line in string.gmatch(text .. "\n", "(.-)\n") do
		if string.match(line, "^%s*local function ") or string.match(line, "^function ") then
			table.insert(out, table.concat(current, "\n"))
			current = {}
		end
		table.insert(current, line)
	end
	table.insert(out, table.concat(current, "\n"))
	return out
end

local function problems(text: string): { string }
	local found = {}
	for _, chunk in chunks(text) do
		local styled = {}
		for name in string.gmatch(chunk, "Card%.style%(%s*([%w_]+)") do
			styled[name] = true
		end
		local layouts = {}
		for name in string.gmatch(chunk, 'local ([%w_]+)%s*=%s*Instance%.new%("UI[LG][ir][sd]%w*Layout"%)') do
			layouts[name] = true
		end
		for name in pairs(styled) do
			if string.find(chunk, "Panel.stack(" .. name .. ",", 1, true) then
				table.insert(found, "Panel.stack(" .. name .. ")")
			end
			for layout in pairs(layouts) do
				if string.find(chunk, layout .. ".Parent = " .. name .. "\n", 1, true) then
					table.insert(found, layout .. ".Parent = " .. name)
				end
			end
		end
	end
	return found
end

return function(test, check)
	test("no kit card has a list or grid layout beside its brackets and dots", function()
		local bad = {}
		for _, name in fs.readDir("src/Client") do
			if string.sub(name, -6) == ".luau" then
				for _, problem in problems(source("src/Client/" .. name)) do
					table.insert(bad, name .. ": " .. problem)
				end
			end
		end
		check.equal(table.concat(bad, "; "), "")
	end)

	test("the check catches the bug it's for", function()
		local broken = 'local function build()\n\tlocal card = Instance.new("Frame")\n\tCard.style(card, false, true)\n'
			.. '\tPanel.stack(card, 6)\n\tlocal list = Instance.new("UIListLayout")\n\tlist.Parent = card\nend\n'
		check.equal(#problems(broken), 2)
		local fixed = 'local function build()\n\tlocal card = Instance.new("Frame")\n\tCard.style(card, false, true)\n'
			.. '\tlocal content = Instance.new("Frame")\n\tcontent.Parent = card\n\tPanel.stack(content, 6)\nend\n'
		check.equal(#problems(fixed), 0)
	end)
end
