#!/usr/bin/env bash
#
# Lay the Raspberry Pi OS desktop over a plain Debian 13 (Trixie) arm64
# system, so the development VM matches what Lobotomy TV will actually run
# on: labwc on Wayland, Raspberry Pi's Chromium, and PipeWire.
#
# Run this on the target (the VM now, the Pi later), not on the Mac.

set -euo pipefail

RPI_ARCHIVE="http://archive.raspberrypi.com/debian"
RPI_KEYRING_POOL="https://archive.raspberrypi.com/debian/pool/main/r/raspberrypi-archive-keyring"
KEYRING="/usr/share/keyrings/raspberrypi-archive-keyring.pgp"
SUITE="${SUITE:-trixie}"
DESKTOP_USER="${DESKTOP_USER:-$USER}"

say() { printf '==> %s\n' "$*"; }

[ "$(id -u)" -ne 0 ] || { echo "run this as your own user, not root" >&2; exit 1; }

say "Installing the Raspberry Pi archive keyring"
# The key file published at archive.raspberrypi.com/debian/raspberrypi.gpg.key
# carries only a SHA-1 self-signature, which Debian 13's sqv rejects, so apt
# reports the repository as unsigned. The keyring *package* in the archive
# ships the same key with a modern binding signature and does verify, so the
# repository is bootstrapped from that instead.
sudo apt-get update -qq
sudo apt-get install -y -qq curl ca-certificates >/dev/null
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
KEYRING_DEB=$(curl -fsSL "$RPI_KEYRING_POOL/" \
  | sed -n 's/.*href="\(raspberrypi-archive-keyring_[^"]*_all\.deb\)".*/\1/p' | sort -V | tail -1)
[ -n "$KEYRING_DEB" ] || { echo "could not find the keyring package" >&2; exit 1; }
curl -fsSL -o "$TMP/$KEYRING_DEB" "$RPI_KEYRING_POOL/$KEYRING_DEB"
sudo dpkg -i "$TMP/$KEYRING_DEB" >/dev/null
[ -f "$KEYRING" ] || { echo "$KEYRING missing after install" >&2; exit 1; }

say "Adding the Raspberry Pi archive"
echo "deb [signed-by=$KEYRING] $RPI_ARCHIVE/ $SUITE main" \
  | sudo tee /etc/apt/sources.list.d/raspi.list >/dev/null
sudo apt-get update

say "Installing the Pi desktop, Chromium and PipeWire"
# rpd-wayland-core is the Pi OS desktop proper: labwc, wf-panel-pi and the
# Pi's own panel plugins. It pulls rpd-common, which brings lightdm,
# pi-greeter and the PipeWire stack with it.
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
  rpd-wayland-core rpd-theme rpd-wallpaper-trixie \
  chromium pipewire pipewire-pulse wireplumber

say "Enabling autologin for $DESKTOP_USER"
# A TV box has no keyboard at the greeter, so the session has to come up on
# its own for the launcher's autostart entry to fire.
sudo install -d /etc/lightdm/lightdm.conf.d
sudo tee /etc/lightdm/lightdm.conf.d/60-autologin.conf >/dev/null <<EOF
[Seat:*]
autologin-user=$DESKTOP_USER
autologin-user-timeout=0
user-session=labwc
EOF
sudo systemctl set-default graphical.target

say "Done. Reboot into the desktop, then check the audio server with:"
echo "    pactl info | grep 'Server Name'"
