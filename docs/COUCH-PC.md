# Lobotomy TV — couch PC

## What this is

Lobotomy TV is the TV home screen for a Raspberry Pi 5 living-room box. It is a rebranded,
history-free derivative of [Flex Launcher](https://github.com/complexlogic/flex-launcher)
(Unlicense / public domain), carried in this repo together with all of the system
configuration the box needs, so that a Pi — or a VM standing in for one — can be brought up
from a single clone.

Everything that differs from stock upstream lives in two places:

- the rename of the app to `Lobotomy TV` / binary `lobotomy-tv`
- the `system/` tree

## Naming

| Thing | Value |
| --- | --- |
| Project name | `Lobotomy TV` |
| Binary | `lobotomy-tv` |
| User config dir | `~/.config/lobotomy-tv` |
| System config/assets | `/usr/share/lobotomy-tv` |
| Desktop entry | `/usr/share/applications/lobotomy-tv.desktop` |
| Debug log | `~/.local/share/lobotomy-tv/lobotomy-tv.log` |

The binary name is set in one place, `EXECUTABLE_TITLE` in `CMakeLists.txt`; every path
above is derived from it via `config/launcher_config.h.in`.

## Repo layout

```
src/              launcher source
config/           CMake-configured templates (config.ini.in, .desktop.in, PKGBUILD.in)
assets/           bundled fonts and the stock tile icons
system/configs/   deployed to the target as-is: config.ini, .desktop files, tile icons
system/configs/icons/  source PNGs for the menu tiles
system/scripts/   VM setup, dependency install, build, deploy
docs/             this file, plus the upstream configuration/compilation reference
```

## Target platform

The Pi runs Raspberry Pi OS (Trixie base, labwc/Wayland desktop) on arm64. Development
happens first in an arm64 Debian 13 "Trixie" VM on an Apple-silicon Mac under UTM, built to
mirror that desktop as closely as possible. The same repo deploys to both.

## Bringing a target up

In order, on a fresh Debian 13 arm64 machine:

```bash
system/scripts/pi-desktop.sh   # Pi desktop, Chromium, PipeWire, autologin
system/scripts/build.sh        # build and install lobotomy-tv as a .deb
system/scripts/install.sh      # Vesktop, config, icons, autostart
```

The VM itself is built by `system/scripts/vm-create.sh` on the Mac, which installs Debian
unattended from `preseed.cfg` and leaves the machine reachable over SSH as `ev`.

Dependencies and build steps are in [compilation.md](compilation.md); `build.sh` follows
them and packages the result with CPack so the install is a .deb apt can remove again.

## Where the VM differs from the Pi

- **Graphics.** UTM's virgl cannot present SDL frames at all — the launcher's window is
  composited over the desktop but every frame is black, and a twenty-line SDL program that
  only clears the screen reproduces it. Chromium fails on the same stack for its own
  reason, refusing to create an ES 3.0 context. `system/scripts/lobotomy-tv-session` forces
  llvmpipe when it finds a virtio GPU, which fixes both; the Pi never takes that branch, so
  video decode there still goes through the GPU.
- **Resolution.** The VM's output follows the UTM window, and at 1280x800 the launcher drops
  a tile. Size the window to 1920x1080, or run
  `wlr-randr --output Virtual-1 --custom-mode 1920x1080@60`, to match what the TV will do.
- **Steam Link.** `steamlink` is a Pi-only package and is not installable in the VM, so that
  tile is a placeholder until the Pi arrives.
- **Keyboard.** UTM's scripted key injection does not reach the guest, and `wtype`'s virtual
  keymap mistranslates keys under XWayland. Write to `/dev/uinput` instead when driving the
  launcher without a real keyboard.

## Snapshots

The UTM machine carries two restore points: `clean-install` (minimal Debian, SSH, no
desktop) and `pi-desktop` (the Pi desktop layered on, before Lobotomy TV).

## Inherited docs

`configuration.md`, `setup.md`, `setup_linux.md` and `setup_windows.md` come from upstream
and are rebranded but otherwise unedited — they describe the launcher's own settings and are
still accurate. Upstream's `download.md` was dropped: it pointed at upstream's binary
releases, and this repo publishes none. Build from source instead.
