# dotfiles

My shell, Hammerspoon and Rex configs, the small scripts I keep in `~/.local/bin`, my SwiftBar
plugins, and the Homebrew packages I install. Claude Code rules and skills live in `claude-config`,
not here.

## Contents

- `Brewfile` — the Homebrew taps, formulae and casks, so a new Mac gets them back in one command.
- `.zshrc` — shell config. Secrets stay in `~/.zshenv`, which is deliberately not versioned: the
  repository is public.
- `hammerspoon/init.lua` — global keys: Cmd-G corrects the selected text with `bin/spellcheck`,
  Cmd-J/K/X move between and close browser tabs, Cmd-Alt-S swaps windows between the displays,
  Cmd-Alt-C and Cmd-Alt-N open the Claude agents and dev status SwiftBar menus.
- `rex/init.lua` — Rex key bindings, migrated from WezTerm: a `ctrl+space` prefix for panes, tabs
  and copy mode (`ctrl+space v`, vim keys), and the readline keys sent as such so they also work
  in Claude Code. The prefix is not tmux's `ctrl+b`, which Claude Code uses to send a command to the
  background and vim to page up. Run `rex config reload` after a change.
- `rex/keys-help` — the shortcuts help of `ctrl+space ?`, read live from `rex keymap`.
- `rex/open_on_screen.lua` — `ctrl+space f`, like Vimium: pick a link or a local file shown in the
  focused pane, then open it in the browser, or in nvim in a new tab at its line. It reads Claude
  Code's OSC 8 links, so a markdown link's hidden address and a long URL cut at the pane's width
  come back whole. Needs a Rex server with `rex.ui.pick` (0.1.0-preview.27 or later).
- `bin/gh-review` — `gh review <PR>`: check out a PR and start a background Claude review of it,
  with `--context` for what the reviewer should know.
- `bin/gh-fix` — `gh fix <PR>`: start a background Claude session running the `fix-pr` skill.
  `gh babysit`, in `work-tooling`, starts it on my stuck PRs twice a day.
- `bin/gh-merges` — approve and squash-merge a batch of PRs.
- `bin/gh-review-time` — hours from PR creation to a reviewer's first activity and first approval,
  over a period.
- `bin/spellcheck` — correct the spelling and grammar of a text through the Claude API.
- `bin/showmd` — live HTML preview of Markdown files with pandoc.
- `bin/brew-upgrade` — `brew upgrade` that logs each version change, every 4 hours
  (`launchd/com.user.brew-upgrade.plist`).
- `bin/update-dev-status` — PR, notification and Slack counters for the WezTerm status bar
  and the SwiftBar menu, every 5 minutes (`launchd/com.user.dev-status.plist`).
- `bin/dev-status-refresh` — rerun `update-dev-status` and the attention job now, after a command
  that changed a count (`gh merges`, the `prs` and `notifications` aliases below).
- `bin/dev-status-claude-hook` — the same from Claude sessions, as a Claude Code hook: after a PR
  reviewed, merged, closed or marked ready with `gh`.
- `bin/claude-agent-notify` — a SwiftBar notification when a session of `claude agents` ends its
  turn or waits on a permission or a question, as a Claude Code hook. Foreground sessions are
  skipped. It also refreshes `swiftbar/claude-agents.30s.sh` and the attention list, and clears
  the park mark that plugin leaves in `~/.cache/claude-agents/seen/`.
- `bin/update-slack-status` — set the Slack status from the calendar, every minute
  (`launchd/com.user.slack-status.plist`).
- `swiftbar/devstatus.1m.sh` — the SwiftBar menu of what waits on me, read from the
  `update-dev-status` payload: the counts, the PRs behind the PR count with their reason and a
  link, the unread GitHub notifications, each opened and marked read on a click by
  `gh-notifications open`, and a notification when a count goes up.
- `swiftbar/claude-agents.30s.sh` — the SwiftBar count of the `claude agents` sessions that need
  me: a question, or a result not checked yet. Clicking one I have read but cannot act on yet parks
  it out of the count until the session moves again.
- `swiftbar/attention.1m.sh` — the menu of the attention job of denrou/work-tooling, which sorts
  pull requests, GitHub notifications, the verdicts of `gh babysit`, Claude sessions and Slack into
  what needs me, what is in hand and what waits on others: a bell with the first count, a gear with
  the second, the list below. A click opens an item (a GitHub notification through
  `gh-notifications open`, which marks it read), Option-click parks it until it changes, and a
  session is parked on a click, as above. The job sends the notifications, under this plugin's
  name. Until it runs in live mode, `devstatus.1m.sh` and `claude-agents.30s.sh` stay beside it
  and notify.

## Install

```bash
./install.sh
```

Symlinks `.zshrc` into `~`, `hammerspoon/init.lua` into `~/.hammerspoon`, every `rex/*` into
`~/.config/rex`, every `bin/*` into
`~/.local/bin` and every `swiftbar/*` into `~/.config/swiftbar` (the plugin directory set in
SwiftBar's preferences), and prunes symlinks whose target left the repo. The launchd agents are
copied into `~/Library/LaunchAgents` instead, because launchd does not reliably follow a symlinked
agent, and reloaded when they change. Then, from a terminal, it installs what `Brewfile` lists and
is missing, without upgrading anything; the casks that run a `.pkg` (`fuse-t`,
`session-manager-plugin`) ask for an admin password. Run without a
terminal (from a Claude session), it only says that packages are missing. Safe to re-run.

On a new Mac, install [Homebrew](https://brew.sh) first: its installer needs an admin password, so
`install.sh` does not run it.

To refresh `Brewfile` after installing or removing a package, from a worktree (a package removed
but still listed comes back at the next run):

```bash
brew bundle dump --force --no-cargo --no-uv --no-npm --no-go --no-vscode
```

The Rust, Python and npm tools stay out on purpose: a dump records some of them without their
source (those installed from a local checkout), and `brew bundle install` would then fetch whatever
crates.io or PyPI publishes under the same name. Reinstall them from their repositories instead
(`cargo install --path`, `uv tool install`).

The other scheduled jobs on this Mac, the `work-*` agents and `gh babysit`, live in `work-tooling`,
whose `install.sh` links `gh-babysit` into `~/.local/bin` too. The `gh review`, `gh fix` and
`gh babysit` aliases call `~/.local/bin/gh-review`, `~/.local/bin/gh-fix` and `~/.local/bin/gh-babysit`,
so they keep working through the symlinks. The `prs` and `notifications` aliases refresh the status
bars after a command that changes a count (`--on-change` needs gh-notifications 0.3.0 or later):

```bash
gh alias set --clobber prs '!gh-prs "$@"; s=$?; case "$1" in merge|snooze|unsnooze|hide|unhide) ~/.local/bin/dev-status-refresh;; esac; exit $s'
gh alias set --clobber notifications '!gh-notifications --on-change ~/.local/bin/dev-status-refresh "$@"'
```

Claude sessions (a review or a merge through `gh`) go through this hook in
`~/.claude/settings.json`, under `hooks`:

```json
"PostToolUse": [
  {
    "matcher": "Bash",
    "hooks": [
      { "type": "command", "command": "~/.local/bin/dev-status-claude-hook", "timeout": 10 }
    ]
  }
]
```

The agent notifications go through these two hooks, in the same place. `idle_prompt` is left out
on purpose: it fires a minute after `Stop` and would notify the same turn twice.

```json
"Stop": [
  { "hooks": [{ "type": "command", "command": "~/.local/bin/claude-agent-notify", "timeout": 10 }] }
],
"Notification": [
  {
    "matcher": "permission_prompt|elicitation_dialog",
    "hooks": [{ "type": "command", "command": "~/.local/bin/claude-agent-notify", "timeout": 10 }]
  }
]
```
