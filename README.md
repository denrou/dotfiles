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
- `bin/dev-status-refresh` — have the attention job sort the list again now (`attention kick`),
  after a command that changed a count (`gh merges`, the `prs` and `notifications` aliases below).
- `bin/dev-status-claude-hook` — the same from Claude sessions, as a Claude Code hook: after a PR
  reviewed, merged, closed or marked ready with `gh`.
- `bin/claude-agent-notify` — when a session of `claude agents` ends its turn or waits on a
  permission or a question, as a Claude Code hook, the attention job sorts the list again and
  notifies me if the session needs me. Foreground sessions are skipped. It also clears the park mark
  the menu leaves in `~/.cache/claude-agents/seen/`.
- `bin/update-slack-status` — set the Slack status from the calendar, every minute
  (`launchd/com.user.slack-status.plist`).
- `bin/otelcol-cntr-ds` and `otelcol/config.yaml` — an OpenTelemetry Collector that ships the logs
  of the `com.user.*` agents to my Centreon Log Management tenant, `cntr-ds`
  (`launchd/com.user.otelcol.plist`, its own log in `~/Library/Logs/otelcol.log`). Each record
  carries the job as `service.name`, its file as `log.file.path`, and `log.iostream` (`stdout` or
  `stderr`) when the job writes the two to separate files. A Claude run's report is one record,
  dated by its `===` header, with its severity read from its last line (`partial` is WARN; `error`,
  `<step> failed` or the usage limit is ERROR); an event line is dated by its own timestamp; on
  stderr, warnings are WARN, brew's progress is INFO, anything else is ERROR. It reads only the files listed in the config,
  sorted by those three shapes: a new agent's logs are added to the list of their shape by hand.
  The wrapper reads the API key from the
  keychain at start; without it, it logs how to add it and stops. Once the key is created in the
  Pulse UI:

  ```bash
  security add-generic-password -s cntr-ds-otlp -a "$USER" -w
  launchctl kickstart gui/$(id -u)/com.user.otelcol
  ```

- `swiftbar/attention.1m.sh` — the menu of the attention job of denrou/work-tooling, which sorts
  pull requests, GitHub notifications, the verdicts of `gh babysit`, Claude sessions and Slack into
  what needs me, what is in hand, the sessions idle until a wakeup or a task of their own, and what
  waits on others: a bell with the first count, a gear with the second, the list below. A click opens an item (a GitHub notification through
  `gh-notifications open`, which marks it read), Option-click parks it until it changes, and a
  session that asks or answered is parked on a click. The job sends the notifications, under this
  plugin's name: one when something comes to me, a silent one when the automation takes something
  up.

## Install

```bash
./install.sh
```

Symlinks `.zshrc` into `~`, `hammerspoon/init.lua` into `~/.hammerspoon`, every `rex/*` into
`~/.config/rex`, every `bin/*` into
`~/.local/bin` and every `swiftbar/*` into `~/.config/swiftbar` (the plugin directory set in
SwiftBar's preferences), and prunes symlinks whose target left the repo. The launchd agents are
copied into `~/Library/LaunchAgents` instead, because launchd does not reliably follow a symlinked
agent, and reloaded when they change. It installs the OpenTelemetry Collector into `~/.local/bin`
from a release pinned in the script (no Homebrew formula; it checks the release's checksum) and
copies its config into `~/.config/otelcol`, then restarts the collector when either changed: to
upgrade, bump `OTELCOL_VERSION` and `OTELCOL_SHA256`. Then, from a terminal, it installs what
`Brewfile` lists and is missing, without upgrading anything; the casks that run a `.pkg` (`fuse-t`,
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
