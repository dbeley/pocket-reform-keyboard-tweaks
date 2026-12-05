#!/bin/sh
# Build the patched MNT Pocket Reform keyboard firmware.
#
# Clones MNT's repository at the pinned commit into build/upstream, applies
# patches/ on top, fetches the Pico SDK, and leaves the flashable image at
# build/pocket-hid.uf2.
#
# Requirements: git, cmake, a host C/C++ compiler (the SDK builds picotool as a
# sub-project), arm-none-eabi-gcc, python3, gcab, pkg-config and libusb headers.
# On NixOS:
#
#   nix shell nixpkgs#cmake nixpkgs#gcc-arm-embedded nixpkgs#gcc nixpkgs#python3 \
#             nixpkgs#git nixpkgs#gnumake nixpkgs#pkg-config nixpkgs#libusb1 \
#             nixpkgs#gcab -c ./build.sh
#
# Note: nixpkgs' pico-sdk cannot be used here. It ships empty stub directories
# for its submodules, so lib/tinyusb/src/tusb.h is missing and the build dies on
# the first TinyUSB include. This script clones the release with its submodules
# instead; PICO_SDK_PATH overrides that if you already have a usable one.

set -eu

UPSTREAM_URL=${UPSTREAM_URL:-https://source.mnt.re/reform/pocket-reform.git}
UPSTREAM_TAG=${UPSTREAM_TAG:-20261204}
UPSTREAM_COMMIT=${UPSTREAM_COMMIT:-2f30cf038a4ec983b98c2dbde2a840ac66c0af88}
PICO_SDK_VERSION=${PICO_SDK_VERSION:-2.3.1}
PICO_SDK_URL=${PICO_SDK_URL:-https://github.com/raspberrypi/pico-sdk}

root=$(cd "$(dirname "$0")" && pwd)
work=$root/build
upstream=$work/upstream
fw=$upstream/pocket-reform-keyboard-fw/pocket-hid
sdk=${PICO_SDK_PATH:-$work/pico-sdk}

# --- upstream, at exactly the commit the patches were made against ----------

if [ ! -d "$upstream/.git" ]; then
    git init -q "$upstream"
    git -C "$upstream" remote add origin "$UPSTREAM_URL"
fi
if ! git -C "$upstream" cat-file -e "$UPSTREAM_COMMIT^{commit}" 2>/dev/null; then
    git -C "$upstream" fetch -q --depth 1 origin "refs/tags/$UPSTREAM_TAG" \
        || git -C "$upstream" fetch -q origin
fi
git -C "$upstream" checkout -q --force "$UPSTREAM_COMMIT"
git -C "$upstream" clean -qfdx

# The patches are only meaningful against this commit; refuse to build
# something else quietly.
head=$(git -C "$upstream" rev-parse HEAD)
if [ "$head" != "$UPSTREAM_COMMIT" ]; then
    echo "checked out $head, expected $UPSTREAM_COMMIT" >&2
    exit 1
fi

# --- the patches ------------------------------------------------------------

for patch in "$root"/patches/*.patch; do
    echo "applying $(basename "$patch")"
    git -C "$upstream" apply --check "$patch"
    git -C "$upstream" apply "$patch"
done

# --- pico sdk ---------------------------------------------------------------

if [ ! -f "$sdk/lib/tinyusb/src/tusb.h" ]; then
    echo "cloning pico-sdk $PICO_SDK_VERSION into $sdk"
    rm -rf "$sdk"
    git clone -q --depth 1 --branch "$PICO_SDK_VERSION" \
        --recurse-submodules --shallow-submodules "$PICO_SDK_URL" "$sdk"
fi

# --- build ------------------------------------------------------------------

cmake -G "Unix Makefiles" -B "$fw/build" -S "$fw" \
    -DKBD_MODE=KBD_MODE_LAPTOP -DPICO_SDK_PATH="$sdk"
cmake --build "$fw/build" -j "$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"

cp "$fw/build/pocket-hid.uf2" "$work/pocket-hid.uf2"
echo
echo "flashable image: $work/pocket-hid.uf2"
sha256sum "$work/pocket-hid.uf2" 2>/dev/null || true
