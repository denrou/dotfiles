-- Open a link or a local file shown in the focused pane, from the keyboard (leader f, like Vimium).
-- Claude Code opens a link only on Cmd+click and shows a markdown link without its
-- address: the VT form of the screen keeps it, in the OSC 8 link.

local term = "com.superlogical.terminal"
-- The format call fails past about 960 KiB, and a link far up a shell's history is noise.
local tail = 256 * 1024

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

local function tilde(path, home)
	if path:sub(1, #home + 1) == home .. "/" then return "~" .. path:sub(#home + 1) end
	return path
end

local function read_screen(block_id)
	local r, err = rex.block.call(term, "format",
		{ block_id = block_id, format = "vt", unwrap = true, max_bytes = tail })
	if r == nil then error(err, 0) end
	if r.id == nil then return r.content end
	-- A read can stop short of the end, which holds the newest lines: read until eof.
	local parts, offset = {}, math.max(0, r.total - tail)
	repeat
		local rest, err2 = rex.block.call(term, "blob_read",
			{ block_id = block_id, id = r.id, offset = offset, max_bytes = 983040 })
		if rest == nil then error(err2, 0) end
		table.insert(parts, rest.data)
		offset = offset + #rest.data
	until rest.eof or rest.data == ""
	return table.concat(parts)
end

-- Links and existing files, in screen order.
local function candidates(vt, base, home)
	-- A color sits right against the text it colors: strip colors, OSC 8 links stay.
	vt = vt:gsub("\27%[[%d;:?<=>]*[ -/]*[@-~]", "")
	local found, linked, checked = {}, {}, {}

	local function add_file(pos, path, line)
		path = path:gsub("/+", "/"):gsub("/%./", "/")
		if checked[path] == nil then checked[path] = is_file(path) end
		if checked[path] then table.insert(found, { pos = pos, path = path, line = line }) end
	end

	for pos, url in vt:gmatch("\27%]8;[^;\7\27]*;()(https?://[^\7\27]+)") do
		linked[pos] = true
		table.insert(found, { pos = pos, url = url, linked = true })
	end
	for pos, url in vt:gmatch("()(https?://[^%s\7\27\"'<>()%[%]{}`|\128-\255]+)") do
		if not linked[pos] then
			table.insert(found, { pos = pos, url = (url:gsub("[.,;:!?*]+$", "")) })
		end
	end
	-- Claude Code gives a markdown link to a file a percent-encoded file:// address.
	for pos, path in vt:gmatch("\27%]8;[^;\7\27]*;()file://[^/\7\27]*(/[^\7\27]*)") do
		add_file(pos, (path:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)), "")
	end
	for pos, path, line in vt:gmatch("()([~%w_%.%-/]+):?(%d*)") do
		path = path:gsub("%.+$", "")
		if path:find("[/%.]") then
			if path:sub(1, 2) == "~/" then
				path = home .. path:sub(2)
			elseif path:sub(1, 1) ~= "/" then
				path = base .. "/" .. path
			end
			add_file(pos, path, line)
		end
	end
	table.sort(found, function(a, b) return a.pos < b.pos end)

	-- Claude Code cuts a long address on screen and keeps it whole only in its OSC 8 link:
	-- drop visible text that starts one, never a link of its own.
	local kept = {}
	for _, c in ipairs(found) do
		local piece = false
		if c.url and not c.linked then
			for _, other in ipairs(found) do
				if other.linked and #other.url > #c.url and other.url:sub(1, #c.url) == c.url then
					piece = true
					break
				end
			end
		end
		if not piece then table.insert(kept, c) end
	end
	return kept
end

rex.action{
	name = "open_on_screen",
	title = "Open Link or File on Screen…",
	run = function(ctx)
		local vt = read_screen(ctx.block_id)
		local proc = rex.block.call(term, "process", { block_id = ctx.block_id }) or {}
		local home = proc.home or os.getenv("HOME")
		-- Claude Code writes paths relative to the directory it runs in.
		local base = (proc.foreground and proc.foreground.cwd) or (proc.child and proc.child.cwd) or home

		-- Newest first: the latest answer is at the bottom of the screen.
		local found, items, chosen = candidates(vt, base, home), {}, {}
		for i = #found, 1, -1 do
			local c = found[i]
			local id = c.url or (c.path .. ":" .. c.line)
			if not chosen[id] and #items < 2000 then -- rex.ui.pick's limit
				chosen[id] = c
				if c.url then
					table.insert(items, { id = id, title = c.url, icon = "link" })
				else
					local rel = c.path:sub(1, #base + 1) == base .. "/" and c.path:sub(#base + 2) or tilde(c.path, home)
					table.insert(items, {
						id = id,
						title = rel .. (c.line ~= "" and ":" .. c.line or ""),
						-- Shows which copy opens when the same file is in several checkouts.
						subtitle = tilde(c.path:match("^(.*)/"), home),
						icon = "document",
					})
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
		local name = c.path:match("[^/]+$")
		if #name > 128 then -- new_window's limit; drop a character the cut split
			name = name:sub(1, 128):gsub("[\192-\255][\128-\191]*$", "")
		end
		local _, err = rex.session.new_window{
			window_label = name,
			layout = rex.layout.block{
				flavor = "com.superlogical.terminal.shell",
				options = { command = cmd, cwd = base },
			},
		}
		if err then error(err, 0) end
	end,
}
