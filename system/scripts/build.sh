#!/usr/bin/env bash
#
# Build Lobotomy TV from source on a Debian-based arm64 target and install it.
#
# Follows docs/compilation.md, then packages the result with CPack so the
# install is a .deb apt can remove again, rather than a loose `make install`.
#
# Run this on the target (the VM now, the Pi later), from a clone of the repo.
# Pass --rpi on the Raspberry Pi to pick up the Pi-centric build defaults.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILD_DIR="$REPO_ROOT/build"
CMAKE_ARGS=(-DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
            -DPACKAGE=DEB -DCPACK_DEBIAN_PACKAGE_ARCHITECTURE=arm64)

for arg in "$@"; do
  case "$arg" in
    --rpi) CMAKE_ARGS+=(-DRPI=1) ;;
    *) echo "unknown option: $arg" >&2; exit 1 ;;
  esac
done

say() { printf '==> %s\n' "$*"; }

say "Installing build dependencies"
sudo apt-get update -qq
sudo apt-get install -y --no-install-recommends \
  build-essential cmake pkg-config \
  libsdl2-dev libsdl2-image-dev libsdl2-ttf-dev libinih-dev

say "Configuring"
rm -rf "$BUILD_DIR"
cmake -S "$REPO_ROOT" -B "$BUILD_DIR" "${CMAKE_ARGS[@]}"

say "Building"
cmake --build "$BUILD_DIR" -j"$(nproc)"

say "Packaging"
( cd "$BUILD_DIR" && cpack )
DEB=$(ls -1 "$BUILD_DIR"/lobotomy-tv_*.deb | head -1)

say "Installing $(basename "$DEB")"
sudo apt-get install -y "$DEB"

say "Installed:"
command -v lobotomy-tv
