-- Open a link or a local file shown in the focused pane, from the keyboard (ctrl+b f, like Vimium).
-- Claude Code opens a link only on Cmd+click and shows a markdown link without its
-- address: the VT form of the screen keeps it, in the OSC 8 link.

local term = "com.superlogical.terminal"

local function opens(path)
	local f = io.open(path, "r")
	if f == nil then return false end
	f:close()
	return true
end

-- A directory opens too: only a file refuses a trailing slash.
local function is_file(path)
	return opens(path) and not opens(path .. "/")
end

local function display(path, base, home)
	if path:sub(1, #base + 1) == base .. "/" then return path:sub(#base + 2) end
	if path:sub(1, #home + 1) == home .. "/" then return "~" .. path:sub(#home + 1) end
	return path
end

-- Links and existing files, in screen order.
local function candidates(vt, base, home)
	local found = {}
	for pos, url in vt:gmatch("()(https?://[^%s\7\27\"'<>()%[%]{}]+)") do
		table.insert(found, { pos = pos, url = (url:gsub("[.,;:!?]+$", "")) })
	end
	-- Also catches the file:// address Claude Code gives a markdown link to a file.
	local checked = {}
	for pos, path, line in vt:gmatch("()([~%w_%.%-/]+):?(%d*)") do
		path = path:gsub("%.+$", "")
		if path:find("[/%.]") then
			if path:sub(1, 2) == "~/" then
				path = home .. path:sub(2)
			elseif path:sub(1, 1) ~= "/" then
				path = base .. "/" .. path
			end
			path = path:gsub("/+", "/"):gsub("/%./", "/")
			if checked[path] == nil then checked[path] = is_file(path) end
			if checked[path] then table.insert(found, { pos = pos, path = path, line = line }) end
		end
	end
	table.sort(found, function(a, b) return a.pos < b.pos end)
	return found
end

rex.action{
	name = "open_on_screen",
	title = "Open Link or File on Screen…",
	run = function(ctx)
		local vt, err = rex.block.call(term, "format", { block_id = ctx.block_id, format = "vt", unwrap = true })
		if vt == nil then error(err, 0) end
		local proc = rex.block.call(term, "process", { block_id = ctx.block_id }) or {}
		local home = proc.home or os.getenv("HOME")
		-- Claude Code writes paths relative to the directory it runs in.
		local base = (proc.foreground and proc.foreground.cwd) or (proc.child and proc.child.cwd) or home

		-- Newest first: the latest answer is at the bottom of the screen.
		local found, entries, seen = candidates(vt.content, base, home), {}, {}
		for i = #found, 1, -1 do
			local c = found[i]
			c.id = c.url or (c.path .. ":" .. c.line)
			if not seen[c.id] then
				seen[c.id] = true
				table.insert(entries, c)
			end
		end

		local items, chosen = {}, {}
		for _, c in ipairs(entries) do
			-- Claude Code cuts a long address itself and keeps it whole only in the OSC 8 link.
			local piece = false
			for _, other in ipairs(entries) do
				if c.url and other.url and #other.url > #c.url and other.url:sub(1, #c.url) == c.url then
					piece = true
					break
				end
			end
			if not piece and #items < 2000 then -- rex.ui.pick's limit
				chosen[c.id] = c
				if c.url then
					table.insert(items, { id = c.id, title = c.url, icon = "link" })
				else
					local where = display(c.path, base, home) .. (c.line ~= "" and ":" .. c.line or "")
					table.insert(items, { id = c.id, title = where, icon = "document" })
				end
			end
		end

		local id = rex.ui.pick{
			title = #items > 0 and "Open link or file" or "No link or file on screen",
			placeholder = "Filter",
			items = items,
		}
		if id == nil then return end
		local c = chosen[id]
		if c.url then
			rex.client.queue("client.url.open", { url = c.url })
			return
		end
		local cmd = { "nvim", c.path }
		if c.line ~= "" then cmd = { "nvim", "+" .. c.line, c.path } end
		local _, err3 = rex.session.new_window{
			window_label = c.path:match("[^/]+$"),
			layout = rex.layout.block{
				flavor = "com.superlogical.terminal.shell",
				options = { command = cmd, cwd = base },
			},
		}
		if err3 then error(err3, 0) end
	end,
}
