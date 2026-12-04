-- Rex key bindings, migrated from ~/.wezterm.lua.

-- Deliberate: not tmux's ctrl+b, which Claude Code takes to send a command to the
-- background, and vim, less and copy mode to page up.
local leader = "ctrl+space"

-- Leader actions. WezTerm's second leader, the Keychron § key, is left out: Rex
-- has no key name for §.
local leader_actions = {
	{ "\\", "pane.split", { direction = "right" } },
	{ "-", "pane.split", { direction = "down" } },
	{ "h", "pane.focus", { direction = "left" } },
	{ "j", "pane.focus", { direction = "down" } },
	{ "k", "pane.focus", { direction = "up" } },
	{ "l", "pane.focus", { direction = "right" } },
	{ "z", "pane.zoom" },
	{ "v", "pane.copy_mode.enter" },
	{ "x", "pane.close" },
	{ "c", "client.tab.new" },
	{ ",", "client.tab.rename" },
	{ "n", "client.tab.next" },
	{ "p", "client.tab.previous" },
	{ "r", "client.mode.enter", { name = "resize_pane" } },
	{ "shift+r", "client.config.reload" },
	{ "shift+p", "client.palette.toggle" },
}

for _, a in ipairs(leader_actions) do
	rex.bind(leader .. ">" .. a[1], a[2], a[3])
end

-- Shortcuts help in a floating panel, like WezTerm's leader ? overlay; q closes it.
rex.action{
	name = "keys_help",
	title = "Keyboard Shortcuts Help",
	run = function()
		local _, err = rex.session.new_layer{
			bounds = { 0.15, 0.08, 0.7, 0.84 },
			focus = true,
			layout = rex.layout.block{
				flavor = "com.superlogical.terminal.shell",
				options = { command = { os.getenv("HOME") .. "/.config/rex/keys-help" } },
			},
		}
		if err then
			rex.log("keys_help: " .. err)
		end
	end,
}
rex.bind(leader .. ">shift+/", "keys_help")

-- Links and local files on screen, from the keyboard (see open_on_screen.lua).
require("open_on_screen")
rex.bind(leader .. ">f", "open_on_screen")

-- Pressing the leader twice still sends it to the program, such as nvim's completion.
rex.bind(leader .. ">" .. leader, "pane.send_key", { key = leader })

-- Repeatable resize, mirroring tmux `bind -r H/J/K/L resize-pane`.
rex.bind("resize_pane/h", "pane.resize", { direction = "left", amount = 5 })
rex.bind("resize_pane/j", "pane.resize", { direction = "down", amount = 5 })
rex.bind("resize_pane/k", "pane.resize", { direction = "up", amount = 5 })
rex.bind("resize_pane/l", "pane.resize", { direction = "right", amount = 5 })
rex.bind("resize_pane/esc", "client.mode.exit")
rex.bind("resize_pane/enter", "client.mode.exit")

-- Deliberate: send the readline keys rather than Rex's shell-only defaults, so
-- these also work in non-shell inputs such as Claude Code.
rex.bind("cmd+left", "pane.send_key", { key = "ctrl+a" })
rex.bind("cmd+right", "pane.send_key", { key = "ctrl+e" })
rex.bind("alt+left", "pane.send_key", { key = "alt+b" })
rex.bind("alt+right", "pane.send_key", { key = "alt+f" })
rex.bind("alt+backspace", "pane.send_key", { key = "ctrl+w" })
rex.bind("alt+delete", "pane.send_key", { key = "alt+d" })
