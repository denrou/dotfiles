#!/usr/bin/env bash
# Menu bar list of what needs me, as the attention job of denrou/work-tooling sorts it every 5
# minutes and after each command that changes something (`attention kick`): a bell with the count
# of what needs me, a gear with what is in hand, the list below it. A click opens an item, a GitHub
# notification through gh-notifications, which marks it read; Option-click parks it until it
# changes. A session has no page: a click parks it until it moves again. The job sends the
# notifications itself, under this plugin's name, and has it read the list again after each tick.
#
# <swiftbar.hideAbout>true</swiftbar.hideAbout>
# <swiftbar.hideRunInTerminal>true</swiftbar.hideRunInTerminal>
# <swiftbar.hideDisablePlugin>true</swiftbar.hideDisablePlugin>
set -uo pipefail
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/bin:/bin"

STATE="$HOME/.local/state/attention/state.json"
# Three missed ticks: past that the counts are not trustworthy.
STALE_AFTER=900
self="${SWIFTBAR_PLUGIN_PATH:-$0}"

# Deliberate: what reaches a command is checked first, since titles and reasons come from anyone
# on GitHub. A thread id is digits, a key the job's own form.
case "${1:-}" in
  open)
    [[ "${2:-}" =~ ^[0-9]+$ ]] || exit 0
    # SwiftBar drops a click's output, so an error comes back as a notification.
    if ! err="$(gh-notifications --on-change "$HOME/.local/bin/dev-status-refresh" \
      open "$2" 2>&1 >/dev/null)"; then
      open -g "$(jq -rn --arg b "${err:-gh-notifications failed}" '
        "swiftbar://notify?plugin=attention&title=\("Could not open the notification" | @uri)&body=\($b | @uri)"')"
    fi
    exit 0
    ;;
  park | unpark)
    [[ "${2:-}" =~ ^[a-z]+:[A-Za-z0-9_.#/@-]+$ ]] || exit 0
    if ! err="$(attention "$1" "$2" 2>&1 >/dev/null)"; then
      open -g "$(jq -rn --arg t "Could not $1 the item" --arg b "${err:-attention failed}" '
        "swiftbar://notify?plugin=attention&title=\($t | @uri)&body=\($b | @uri)"')"
    fi
    exit 0
    ;;
esac

now="$(date +%s)"
if ! jq -e --argjson now "$now" --argjson stale "$STALE_AFTER" \
  '(.epoch // 0) >= ($now - $stale)' "$STATE" >/dev/null 2>&1; then
  echo ":bell.slash: ? | symbolize=true"
  echo "---"
  echo "The attention list is stale or missing"
  echo "Tick now | bash=$HOME/.local/bin/attention param1=kick terminal=false refresh=true"
  echo "Log: ~/Library/Logs/attention.log | size=11"
  exit 0
fi

# Menu bar: what needs me, orange, and what is in hand, grey, zeros hidden.
# Only the icons are coloured: ansi=true would colour the numbers too, but turns off :symbol:.
# Deliberate: every icon gets its colour, since SwiftBar gives one without the colour before it.
jq -r '
  ([.items[] | select(.owner == "me")] | length) as $me
  | ([.items[] | select(.owner == "hand")] | length) as $hand
  | [ (if $me > 0 then {text: ":bell.badge.fill: \($me)", color: "#fe640b"} else {text: ":bell:"} end),
      (if $hand > 0 then {text: ":gearshape: \($hand)", color: "#9ca0b0"} else empty end) ] as $segs
  | ($segs | map(.text) | join("  ")) + " | symbolize=true"
    + ([range($segs | length) | select($segs[.].color) | " sfcolor\(. + 1)=\($segs[.].color)"] | join(""))
' "$STATE"

# The dropdown. Each colour pair is Catppuccin Latte for a light menu, then Mocha for a dark one.
# shellcheck disable=SC2016 # deliberate: jq variables, not the shell's
jq -r --arg self "$self" --arg attention "$HOME/.local/bin/attention" --argjson now "$now" '
  def clean: tostring | gsub("[|\r\n]"; " ");
  def tip: clean | gsub("\""; "'"'"'");
  # The list keeps the time to the fraction, date +%s does not: a moment ago is not -1 min.
  def ago: if . < 60 then "just now" elif . < 3600 then "\(. / 60 | floor) min ago"
    elif . < 86400 then "\(. / 3600 | floor) h ago" else "\(. / 86400 | floor) d ago" end;
  def icon: {pr: "arrow.triangle.pull", issue: "smallcircle.filled.circle", notification: "bell",
    session: "sparkle", slack: "at", source: "exclamationmark.triangle"}[.kind] // "circle";
  def colour: {me: " sfcolor=#fe640b,#fab387",
    idle: " sfcolor=#9ca0b0,#6c7086 color=#9ca0b0,#6c7086",
    others: " sfcolor=#9ca0b0,#6c7086 color=#9ca0b0,#6c7086",
    inbox: " sfcolor=#9ca0b0,#6c7086 color=#9ca0b0,#6c7086",
    parked: " sfcolor=#9ca0b0,#6c7086 color=#9ca0b0,#6c7086"}[.owner] // "";
  def safe_key: .key | test("^[a-z]+:[A-Za-z0-9_.#/@-]+$");
  def thread: (.notifications // [])[0] // "" | tostring;
  def run($verb): " bash=\"\($self)\" param1=\($verb) param2=\(.key) terminal=false refresh=true";
  # What a click does: a session that asks or answered is parked (one at work has nothing to
  # park), a thread opened and read, a page opened.
  def action:
    if .owner == "parked" then (if safe_key then run("unpark") else "" end)
    elif .kind == "session" then (if .owner == "me" and safe_key then run("park") else "" end)
    elif (thread | test("^[0-9]+$")) then
      " bash=\"\($self)\" param1=open param2=\(thread) terminal=false refresh=true"
    elif (.url // "" | test("^(https://|slack://)")) then " href=\(.url)"
    else "" end;
  def since: if .owner == "hand" and .since then " (since \($now - .since | ago | sub(" ago$"; "")))"
    else "" end;
  # A session has no title but its name: what it asks or answered says more.
  def text: if .kind == "session" then .detail // "" else .title // "" end;
  # The reference and the reason first, so the cut at 70 characters shortens the title. A line
  # starting with a dash would be a submenu entry for SwiftBar.
  def row:
    "\(.label | clean | sub("^[- ]+"; "")) · \(.why | clean)\(since)"
    + (text | clean | if . != "" then " · \(.)" else "" end)
    + " | sfimage=\(icon) length=70 size=13 symbolize=false emojize=false"
    + " tooltip=\"\(text | tip)\"" + colour + action;
  def park_row:
    if .owner != "parked" and .kind != "session" and safe_key then
      "Park \(.label | clean | sub("^[- ]+"; "")) until it changes | alternate=true sfimage=moon.zzz size=13"
      + " symbolize=false emojize=false" + run("park")
    else empty end;
  def section($owner; $heading):
    [.items[] | select(.owner == $owner)] as $rows
    | if ($rows | length) > 0 then
        "---", "\($heading) (\($rows | length)) | size=12", ($rows[] | row, park_row)
      else empty end;

  (if any(.items[]; .owner == "me") then empty else "---", "Nothing needs you | size=12" end),
  section("me"; "Needs you"),
  section("hand"; "In hand"),
  section("idle"; "Idle, back on their own"),
  section("others"; "Waiting on others"),
  section("inbox"; "Inbox"),
  section("parked"; "Parked, back when they change"),
  "---",
  (if (.failed // []) | length > 0 then
     "Not read: \(.failed | join(", ")) | sfimage=exclamationmark.triangle sfcolor=#fe640b,#fab387 size=12"
   else empty end),
  "Updated \($now - .epoch | ago), \(.mode) mode | size=11 color=#9ca0b0,#6c7086",
  "Option-click an item to park it until it changes | size=11 color=#9ca0b0,#6c7086",
  "Tick now | bash=\($attention) param1=kick terminal=false refresh=true"
' "$STATE"
