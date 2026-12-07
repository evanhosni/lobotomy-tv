#!/usr/bin/env bash
#
# Build the arm64 Debian 13 development VM that stands in for the Pi.
#
# Creates a UTM QEMU virtual machine, installs Debian into it unattended from
# a rebuilt netinst ISO carrying preseed.cfg, and waits for it to come up on
# SSH. Safe to re-run: it refuses to clobber an existing VM of the same name.
#
# Requires: UTM.app, xorriso, an SSH key at ~/.ssh/id_ed25519.pub.
#
# Two UTM constraints shape the approach here:
#   * QEMU is sandboxed and cannot read files named in additional arguments,
#     so -kernel/-initrd direct boot is unavailable and the preseed has to
#     travel inside the ISO.
#   * UTM deletes files in a VM bundle's Data/ directory that no drive
#     references, so the ISO is only staged there after its drive entry
#     exists.

set -euo pipefail

VM_NAME="${VM_NAME:-lobotomy-tv}"
VM_MEMORY_MIB="${VM_MEMORY_MIB:-4096}"
VM_CPUS="${VM_CPUS:-4}"
VM_DISK_MIB="${VM_DISK_MIB:-32768}"
SSH_PUBKEY="${SSH_PUBKEY:-$HOME/.ssh/id_ed25519.pub}"
TIMEZONE="${TIMEZONE:-$(readlink /etc/localtime | sed 's#.*/zoneinfo/##')}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="${WORK_DIR:-${TMPDIR:-/tmp}/lobotomy-tv-vm}"
UTM_DOCS="$HOME/Library/Containers/com.utmapp.UTM/Data/Documents"
DEBIAN_CD_URL="https://cdimage.debian.org/debian-cd/current/arm64/iso-cd"

say() { printf '==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

[ -d /Applications/UTM.app ] || die "UTM is not installed (brew install --cask utm)"
command -v xorriso >/dev/null || die "xorriso is not installed (brew install xorriso)"
[ -f "$SSH_PUBKEY" ] || die "no SSH public key at $SSH_PUBKEY"
[ -e "$UTM_DOCS/$VM_NAME.utm" ] && die "a VM named $VM_NAME already exists; delete it first"

mkdir -p "$WORK_DIR"
cd "$WORK_DIR"

say "Resolving the current Debian arm64 netinst image"
ISO_NAME=$(curl -fsSL "$DEBIAN_CD_URL/" \
  | sed -n 's/.*href="\(debian-[0-9.]*-arm64-netinst\.iso\)".*/\1/p' | head -1)
[ -n "$ISO_NAME" ] || die "could not find a netinst image at $DEBIAN_CD_URL"
say "Found $ISO_NAME"

curl -fsSL -o SHA256SUMS "$DEBIAN_CD_URL/SHA256SUMS"
if [ ! -f "$ISO_NAME" ]; then
  say "Downloading $ISO_NAME"
  curl -fL -o "$ISO_NAME" "$DEBIAN_CD_URL/$ISO_NAME"
fi

say "Verifying the image against Debian's SHA256SUMS"
EXPECTED=$(awk -v n="$ISO_NAME" '$2 == n { print $1 }' SHA256SUMS)
ACTUAL=$(shasum -a 256 "$ISO_NAME" | awk '{print $1}')
[ -n "$EXPECTED" ] || die "$ISO_NAME is not listed in SHA256SUMS"
[ "$EXPECTED" = "$ACTUAL" ] || die "checksum mismatch for $ISO_NAME"

say "Rendering preseed.cfg"
VM_PASSWORD="${VM_PASSWORD:-$(openssl rand -base64 12 | tr -d '/+=' | head -c 16)}"
sed -e "s|@@USER_PASSWORD@@|$VM_PASSWORD|g" \
    -e "s|@@TIMEZONE@@|$TIMEZONE|g" \
    -e "s|@@SSH_AUTHORIZED_KEY@@|$(cat "$SSH_PUBKEY")|g" \
    "$SCRIPT_DIR/preseed.cfg" > preseed.cfg

say "Appending the preseed to the installer initrd"
# The installer reads /preseed.cfg from the initrd root before asking
# anything, so appending a second gzip member is all that is needed.
rm -rf extracted && mkdir extracted && (cd extracted && bsdtar -xf "../$ISO_NAME" install.a64/initrd.gz)
cp extracted/install.a64/initrd.gz initrd-preseed.gz
chmod u+w initrd-preseed.gz
echo preseed.cfg | cpio -o -H newc 2>/dev/null | gzip -9 >> initrd-preseed.gz

say "Rebuilding the ISO around it"
# Replacing the menu as well, so the installer starts on its own instead of
# waiting on GRUB for a keypress that nothing is there to give it.
cat > grub.cfg <<'GRUBCFG'
set default=0
set timeout=3
terminal_output console

menuentry 'Automated install' {
    set background_color=black
    linux    /install.a64/vmlinuz auto=true priority=critical ---
    initrd   /install.a64/initrd.gz
}
GRUBCFG
rm -f preseeded.iso
xorriso -indev "$ISO_NAME" -outdev preseeded.iso \
        -boot_image any replay -compliance no_emul_toc \
        -map initrd-preseed.gz /install.a64/initrd.gz \
        -map grub.cfg /boot/grub/grub.cfg \
        -commit >/dev/null 2>&1

say "Creating the UTM virtual machine"
# Sound, display and network are set here; the ISO cannot be, because UTM
# exposes no way to script removable media.
VM_ID=$(osascript <<APPLESCRIPT
tell application "UTM"
  set vm to make new virtual machine with properties {backend:qemu, configuration:{name:"$VM_NAME", architecture:"aarch64", machine:"virt", memory:$VM_MEMORY_MIB, cpu cores:$VM_CPUS, hypervisor:true, uefi:true, rng device:true, balloon device:true, drives:{{guest size:$VM_DISK_MIB, interface:VirtIO}, {removable:true, interface:USB}}, network interfaces:{{mode:shared}}, displays:{{hardware:"virtio-ramfb-gl", dynamic resolution:true}}, sound devices:{{hardware:"intel-hda"}}}}
  return id of vm
end tell
APPLESCRIPT
)
BUNDLE="$UTM_DOCS/$VM_NAME.utm"
say "Created $VM_NAME ($VM_ID)"

say "Attaching the installer ISO"
cp preseeded.iso "$BUNDLE/Data/installer.iso"
/usr/libexec/PlistBuddy -c "Add :Drive:1:ImageName string installer.iso" "$BUNDLE/config.plist"
osascript -e "tell application \"UTM\" to reload configuration of virtual machine id \"$VM_ID\""

say "Booting the installer"
osascript -e "tell application \"UTM\" to start virtual machine id \"$VM_ID\""

# Nothing watches the install: UTM's screen capture shows nothing useful for
# either display device, and its pty serial port stays silent. Reaching SSH
# is the signal that it worked.
say "Waiting for the install to finish (this takes a while)"
VM_IP=""
for _ in $(seq 1 120); do
  VM_IP=$(arp -an | awk '/bridge/ && /56:/ { gsub(/[()]/, "", $2); print $2 }' | head -1)
  if [ -n "$VM_IP" ] && nc -z -G 2 "$VM_IP" 22 2>/dev/null; then break; fi
  sleep 15
done
[ -n "$VM_IP" ] || die "the VM never appeared on the network"

cat <<EOF

$VM_NAME is up.

  id        $VM_ID
  address   $VM_IP
  login     ssh ev@$VM_IP
  password  $VM_PASSWORD

The host's SSH key is already authorized and ev has passwordless sudo, so
the password is only ever needed at the console. Detach the installer and
snapshot this state before layering the desktop on top:

  /usr/libexec/PlistBuddy -c "Delete :Drive:1:ImageName" "$BUNDLE/config.plist"
  rm -f "$BUNDLE/Data/installer.iso"
  osascript -e 'tell application "UTM" to create snapshot virtual machine id "$VM_ID" named "clean-install"'
EOF
