<p align="center">
    <img src="docs/lobotomy-tv.svg" alt="Logo" width="150" height="150">
</p>

# Lobotomy TV

Lobotomy TV is a customizable application launcher and front end designed with a TV-friendly [10 foot user interface](https://en.wikipedia.org/wiki/10-foot_user_interface), intending to mimic the look and feel of a streaming box or game console. It is navigable entirely with a TV remote or a gamepad — no keyboard or mouse required.

It runs as the home screen of a Raspberry Pi 5 living-room box. The repo carries both the launcher source and the system configuration (tiles, icons, autostart entries, setup scripts) so a Pi or a VM can be brought up from a single clone.

Lobotomy TV is derived from [Flex Launcher](https://github.com/complexlogic/flex-launcher) by complexlogic, which is released into the public domain under the Unlicense.

## Repo layout

| Path | Contents |
| --- | --- |
| `src/`, `config/`, `assets/` | Launcher source, CMake config templates, bundled fonts and icons |
| `system/configs/` | Files deployed to the Pi/VM as-is: `config.ini`, `.desktop` files, tile icons |
| `system/scripts/` | VM setup, dependency install, build and deploy scripts |
| `docs/COUCH-PC.md` | What this fork is for, and how to build and deploy it |
| `docs/` (rest) | Launcher configuration reference, inherited from upstream |

## Building

See [docs/compilation.md](docs/compilation.md) for the dependency list and build steps, or run `system/scripts/build.sh` on a Debian-based target.

## Configuration

Lobotomy TV uses an INI file to configure the menus and settings. On startup it searches for `config.ini` in the following locations, in order:

1. The current directory
2. The directory containing the `lobotomy-tv` executable
3. `~/.config/lobotomy-tv`
4. `/usr/share/lobotomy-tv`

A non-standard location can be passed explicitly:

```bash
lobotomy-tv -c /path/to/config.ini
```

The working config for this box lives in `system/configs/config.ini` and is installed to `~/.config/lobotomy-tv`. See [docs/configuration.md](docs/configuration.md) for every available setting.

## Debugging

```bash
lobotomy-tv -d
```

This writes a logfile named `lobotomy-tv.log` to `~/.local/share/lobotomy-tv`.

## Remote control

Lobotomy TV does not decode IR or CEC signals itself. If you control the box with a TV remote, those signals must be decoded by the OS or another program and mapped to keyboard presses.

## Acknowledgements

Lobotomy TV is made possible by the following projects:

- [SDL](https://www.libsdl.org/)
- [inih](https://github.com/benhoyt/inih)
- [Nanosvg](https://github.com/memononen/nanosvg)
- [Flex Launcher](https://github.com/complexlogic/flex-launcher), the upstream this is built from

## License

Public domain, under the [Unlicense](UNLICENSE).
