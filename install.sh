#!/usr/bin/env bash
# Symlink the shell, Hammerspoon and Rex configs, personal scripts and SwiftBar plugins
# into place, install the OpenTelemetry Collector and its config, copy the launchd agents,
# install what the Brewfile lists.
# Idempotent; never overwrites a real file.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HOME/.local/bin"
# SwiftBar's plugin directory, set in its preferences.
SWIFTBAR="$HOME/.config/swiftbar"
REX="$HOME/.config/rex"

link() {
  local src="$1" dst="$2"
  if [ -L "$dst" ]; then
    [ "$(readlink "$dst")" = "$src" ] && { echo "ok      $dst"; return; }
    ln -sfn "$src" "$dst"; echo "relink  $dst"; return
  fi
  if [ -e "$dst" ]; then
    echo "SKIP    $dst exists and is not a symlink — move it aside, then re-run" >&2; return
  fi
  mkdir -p "$(dirname "$dst")"
  ln -s "$src" "$dst"; echo "link    $dst"
}

link "$REPO/.zshrc" "$HOME/.zshrc"
link "$REPO/hammerspoon/init.lua" "$HOME/.hammerspoon/init.lua"

for f in "$REPO"/bin/*; do
  [ -e "$f" ] || continue
  link "$f" "$BIN/$(basename "$f")"
done

for f in "$REPO"/swiftbar/*; do
  [ -e "$f" ] || continue
  link "$f" "$SWIFTBAR/$(basename "$f")"
done

for f in "$REPO"/rex/*; do
  [[ -e "$f" ]] || continue
  link "$f" "$REX/$(basename "$f")"
done

# The OpenTelemetry Collector of launchd/com.user.otelcol.plist. No Homebrew formula, so a pinned
# release; to upgrade, bump both lines, the checksum being the release's
# otelcol-contrib_<version>_darwin_arm64.tar.gz.sha256.
OTELCOL_VERSION="0.166.0"
OTELCOL_SHA256="b7d9e47c0a09572eebc314ddebcea8773608bd3910d06164c57eb46bbc09adad"
OTELCOL="${BIN}/otelcol-contrib"
OTELCOL_CONFIG="${HOME}/.config/otelcol/config.yaml"
otelcol_changed=""

install_otelcol() {
  local tarball="otelcol-contrib_${OTELCOL_VERSION}_darwin_arm64.tar.gz"
  local tmp rc=0
  tmp="$(mktemp -d)"
  # Chained with && on purpose: called from an if, set -e does not apply in here.
  curl -fsSL -o "${tmp}/${tarball}" \
    "https://github.com/open-telemetry/opentelemetry-collector-releases/releases/download/v${OTELCOL_VERSION}/${tarball}" &&
    echo "${OTELCOL_SHA256}  ${tmp}/${tarball}" | shasum -a 256 -c --status &&
    tar -xzf "${tmp}/${tarball}" -C "${tmp}" otelcol-contrib &&
    install -d "${BIN}" &&
    install -m 755 "${tmp}/otelcol-contrib" "${OTELCOL}" ||
    rc=$?
  rm -rf "${tmp}"
  return "${rc}"
}

if [[ "$(uname -m)" != "arm64" ]]; then
  echo "SKIP    ${OTELCOL}: the pinned release is darwin_arm64 only" >&2
elif [[ "$("${OTELCOL}" --version 2> /dev/null)" == "otelcol-contrib version ${OTELCOL_VERSION}" ]]; then
  echo "ok      ${OTELCOL} ${OTELCOL_VERSION}"
elif install_otelcol; then
  echo "install ${OTELCOL} ${OTELCOL_VERSION}"
  otelcol_changed=1
else
  echo "WARN    ${OTELCOL}: download or checksum of ${OTELCOL_VERSION} failed; re-run to retry" >&2
fi

# Copied, not linked, so that a change is noticed here and the collector restarted below.
if ! cmp -s "${REPO}/otelcol/config.yaml" "${OTELCOL_CONFIG}" 2> /dev/null; then
  install -d "$(dirname "${OTELCOL_CONFIG}")"
  install -m 644 "${REPO}/otelcol/config.yaml" "${OTELCOL_CONFIG}"
  echo "copy    ${OTELCOL_CONFIG}"
  otelcol_changed=1
else
  echo "ok      ${OTELCOL_CONFIG}"
fi

# launchd does not reliably follow symlinked agents: copy each plist, then (re)load it.
for src in "$REPO"/launchd/*.plist; do
  [ -e "$src" ] || continue
  PLIST="$HOME/Library/LaunchAgents/$(basename "$src")"
  if ! cmp -s "$src" "$PLIST" 2>/dev/null; then
    cp "$src" "$PLIST"
    launchctl unload "$PLIST" 2>/dev/null || true
    launchctl load "$PLIST"
    echo "copy    $PLIST (reloaded)"
    # Just started with the current binary and config: no restart needed below.
    if [[ "$(basename "$src")" == "com.user.otelcol.plist" ]]; then
      otelcol_changed=""
    fi
  else
    echo "ok      $PLIST"
  fi
done

if [[ -n "${otelcol_changed}" ]] && launchctl print "gui/$(id -u)/com.user.otelcol" > /dev/null 2>&1; then
  launchctl kickstart -k "gui/$(id -u)/com.user.otelcol"
  echo "restart com.user.otelcol (new binary or config)"
fi

# Prune symlinks left behind by files removed from the repo: only symlinks, only
# those pointing into this repo, only when the target is gone.
for l in "$BIN"/* "$SWIFTBAR"/* "$REX"/*; do
  [[ -L "$l" ]] || continue
  target="$(readlink "$l")"
  case "$target" in "$REPO"/*) ;; *) continue ;; esac
  [[ -e "$target" ]] && continue
  rm "$l"; echo "prune   $l (target gone)"
done

# Homebrew itself is installed by hand: its installer asks for an admin password. So do the
# casks that run a .pkg, so the bundle installs only from a terminal, never from a Claude session.
# --no-upgrade: upgrades are bin/brew-upgrade's job, every 4 hours.
BREW="$(command -v brew || echo /opt/homebrew/bin/brew)"
if [[ ! -x "$BREW" ]]; then
  echo "SKIP    Brewfile: install Homebrew from https://brew.sh, then re-run" >&2
elif "$BREW" bundle check --file "$REPO/Brewfile" --no-upgrade > /dev/null 2>&1; then
  echo "ok      Brewfile"
elif [[ ! -t 0 ]]; then
  echo "SKIP    Brewfile: packages missing, re-run from a terminal to install them" >&2
elif ! "$BREW" bundle install --file "$REPO/Brewfile" --no-upgrade; then
  echo "WARN    Brewfile: some packages failed, see above; re-run to retry" >&2
fi

echo "done"
