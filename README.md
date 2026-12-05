# Pocket Reform keyboard firmware — personal tweaks

Three small changes to MNT Research's Pocket Reform keyboard firmware, kept as
patches against a pinned upstream commit so the fork cannot drift or forget what
it contains.

**Unofficial.** This is not MNT Research's work and is not supported by them. It
is a modified build of their GPL firmware; the MNT name and logos are their
trademarks and are not used here.

* Upstream: <https://source.mnt.re/reform/pocket-reform> (`pocket-reform-keyboard-fw/pocket-hid`)
* Pinned commit: `2f30cf038a4ec983b98c2dbde2a840ac66c0af88` (tag `20261204`)
* Pico SDK: 2.3.1

## Changes from upstream (2026-12-05)

| Patch | What it does |
|---|---|
| `0001-keyboard-right-hand-modifiers-arrows-on-HYPER-HJKL` | The old arrow cluster on the bottom row becomes RAlt / RGUI / RCtrl, and the RAlt on row 4 becomes RShift. Arrows move to HYPER + HJK**L**. |
| `0002-keyboard-shift-backspace-is-delete` | Shift (either side) + Backspace reports Delete. |
| `0003-scripts-use-usr-bin-env-python3-in-firmware_packager` | The cab packaging step no longer hardcodes `/usr/bin/python3`, which does not exist on NixOS or any other non-FHS host. This one is a bug fix and is worth sending upstream. |

The first two replace a QMK keymap ([`qmk-config`](https://github.com/dbeley/qmk-config))
that had home-row mods, chordal hold, flow tap and Miryoku layers. None of that
exists here: this firmware has two flat layers of plain HID usages and one
Hyper key. If you want the ergonomics, use the QMK port
([`sleeplessval/qmk-pocket-reform`](https://codeberg.org/sleeplessval/qmk-pocket-reform))
instead — it also has a watchdog and bounded UART reads, which this firmware
already had and QMK did not.

What MNT's firmware gives you that the patched build keeps: a 1 s hardware
watchdog (`main.c:147`, prints "Reset by watchdog." on the OLED), UART receive
handled in an interrupt with a 100 ms bound on the reply wait (`remote.c:56`,
`remote.c:114`), the OLED menu on HYPER+Enter, and host control of the backlight
over HID (`xLRGB`, `xLBRT`, ... — see `main.c:666`).

## Building

```sh
./build.sh
```

It clones upstream at the pinned commit into `build/upstream`, applies
`patches/`, clones the Pico SDK into `build/pico-sdk`, and writes
`build/pocket-hid.uf2`.

On NixOS there is nothing to assemble by hand:

```sh
nix develop -c ./build.sh     # or: nix develop, then ./build.sh
nix run                       # same thing, without a shell to keep open
```

`flake.nix` provides the cross compiler, host compiler, cmake, python3, gcab,
pkg-config, libusb and picotool.

Two builds with `nix develop` are byte-identical: the shell inherits
`SOURCE_DATE_EPOCH`, so the build date the SDK embeds in its `binary_info` block
is pinned to 1980-01-01. `nix run` and CI don't set it, so their images differ
from the shell's in that one string (and from each other's, across days) — 14
bytes out of ~53 kB. Different compilers differ more. Compare behaviour, not
checksums.

nixpkgs' `pico-sdk` is deliberately **not** used: it ships empty stub
directories for its submodules, so `lib/tinyusb/src/tusb.h` is missing and the
build fails on the first TinyUSB include. Hence the local clone.

GitHub Actions runs the same script on every push and uploads the image as an
artifact.

## Flashing

Have a USB keyboard and a USB-C cable within reach before you start; if the
build is bad, the Pocket Reform's own keyboard will not be usable to fix it.

1. `sudo -v && sleep 20` (prime sudo while the keyboard still works)
2. HYPER+Enter, then `x`, then confirm on the OLED: "Entered firmware update mode"
3. `sudo -v && sleep 20 && sudo nix shell nixpkgs#picotool -c picotool load -x -v build/pocket-hid.uf2`
4. When it reboots, it prints "Reset by watchdog." — hold HYPER+Enter to power the
   machine back up.

Recovery if the keyboard comes up dead (from `pocket-reform-keyboard-fw/pocket-hid/HACKING.md`):

* tap RESET (small button under the OLED, next to PROG), then hold HYPER+Enter;
* or hold PROG, tap RESET, release PROG — that enters bootloader mode and
  `picotool load` works again;
* or switch off the battery disable switch on the left of the screen and back on.

## Licence

`patches/` is GPL-3.0-or-later, as a derivative of MNT Research's firmware
(`SPDX-License-Identifier: GPL-3.0-or-later`, Copyright 2021-2025 MNT Research
GmbH). Upstream's own terms, from its `README.md`: schematics and PCBs are
CERN-OHL-S v2, documentation and artwork CC-BY-SA 4.0, firmware GPL-3.0 unless a
file says otherwise. The MNT and MNT REFORM logos are trademarks of MNT Research
GmbH and are not covered by any of those licences.
