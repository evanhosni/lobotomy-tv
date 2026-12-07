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

## Build

Dependencies and build steps are in [compilation.md](compilation.md). On a Debian-based
target, `system/scripts/build.sh` wraps them.

## Inherited docs

`configuration.md`, `setup.md`, `setup_linux.md` and `setup_windows.md` come from upstream
and are rebranded but otherwise unedited — they describe the launcher's own settings and are
still accurate. Upstream's `download.md` was dropped: it pointed at upstream's binary
releases, and this repo publishes none. Build from source instead.
