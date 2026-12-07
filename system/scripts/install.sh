#!/usr/bin/env bash
#
# Deploy the couch PC's configuration onto a target that already has
# Lobotomy TV built and installed (system/scripts/build.sh) and the Pi
# desktop in place (system/scripts/pi-desktop.sh).
#
# Installs Vesktop, copies system/configs into place and wires the launcher
# into the desktop session's autostart.
#
# Run this on the target as the desktop user, not on the Mac.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CONFIGS="$REPO_ROOT/system/configs"
VESKTOP_RELEASES="https://api.github.com/repos/Vencord/Vesktop/releases/latest"

say() { printf '==> %s\n' "$*"; }

[ "$(id -u)" -ne 0 ] || { echo "run this as the desktop user, not root" >&2; exit 1; }
# config.ini carries absolute icon paths, as the launcher resolves relative
# ones against the working directory rather than the config's directory.
[ "$HOME" = "/home/ev" ] || {
  echo "config.ini has /home/ev baked into its icon paths, but HOME is $HOME" >&2
  exit 1
}

say "Installing Vesktop"
VESKTOP_URL=$(curl -fsSL "$VESKTOP_RELEASES" \
  | sed -n 's/.*"browser_download_url": *"\(https:[^"]*_arm64\.deb\)".*/\1/p' | head -1)
[ -n "$VESKTOP_URL" ] || { echo "no arm64 .deb in the latest Vesktop release" >&2; exit 1; }
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
curl -fsSL -o "$TMP/vesktop.deb" "$VESKTOP_URL"
sudo apt-get install -y "$TMP/vesktop.deb"

say "Installing the launcher config"
install -d "$HOME/.config/lobotomy-tv"
install -m 644 "$CONFIGS/config.ini" "$HOME/.config/lobotomy-tv/config.ini"

say "Installing tile icons"
install -d "$HOME/icons"
install -m 644 "$CONFIGS/icons/"*.png "$HOME/icons/"

say "Installing the Discord launcher"
install -d "$HOME/.local/share/applications"
install -m 644 "$CONFIGS/discord.desktop" "$HOME/.local/share/applications/discord.desktop"
# discord.desktop asks for an icon named "discord", which nothing else
# provides; Vesktop installs its own under the name "vesktop".
install -d "$HOME/.local/share/icons/hicolor/256x256/apps"
install -m 644 "$CONFIGS/icons/discord.png" \
  "$HOME/.local/share/icons/hicolor/256x256/apps/discord.png"
update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true

say "Wiring the launcher into autostart"
install -d "$HOME/.local/bin"
install -m 755 "$REPO_ROOT/system/scripts/lobotomy-tv-session" "$HOME/.local/bin/"
install -d "$HOME/.config/autostart"
install -m 644 "$CONFIGS/lobotomy-tv-autostart.desktop" \
  "$HOME/.config/autostart/lobotomy-tv.desktop"

say "Done. Audio server:"
pactl info 2>/dev/null | grep "Server Name" || echo "    (no session bus yet; check after logging in)"
