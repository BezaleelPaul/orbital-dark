# ORBITAL DARK

A single visual identity for the three screens you see before your desktop
appears: the boot splash, the login screen, and the Plasma session splash.

Everything is built from one source image — no stock icons, no downloaded
theme parts — and every screen is plain, inspectable text (QML and Plymouth
script) rather than a binary theme bundle.

![Plasma splash](previews/plasma-splash.png)
![Login screen](previews/sddm-greeter.png)

## The three screens

| Screen | Technology | What it shows |
|---|---|---|
| Boot | Plymouth `script` module | orbital emblem, comet loader, `BEZALEEL`, `PREPARING YOUR WORKSPACE...` |
| Login | SDDM + QtQuick 6 | emblem, wordmark, time-aware greeting, account card, password, session picker, power controls |
| Session start | Plasma Look-and-Feel splash | the full type lockup with a progressive reveal and a light sweep |

All three share the same background crop, emblem, palette and typography, so
the transition from firmware to desktop is one continuous image.

## Type sequence

The Plasma splash reveals, in order:

1. **GOOD MORNING** / **GOOD AFTERNOON** / **GOOD EVENING** — chosen from the
   system clock at the moment the splash starts
2. **BEZALEEL** with a subtle glow
3. A time-of-day line:
   - morning — *ANOTHER DAY. ANOTHER OPPORTUNITY.*
   - afternoon — *STAY CURIOUS. KEEP BUILDING.*
   - evening — *EVERY GREAT IDEA STARTS SOMEWHERE.*
4. **WELCOME BACK.**
5. **TIME TO BUILD SOMETHING EXTRAORDINARY.**
6. **PREPARING YOUR WORKSPACE...**

The greeting boundaries are 05:00–11:59 morning, 12:00–16:59 afternoon, and
17:00–04:59 evening.

Every string is real text rendered by the theme — none of it is baked into the
background image.

## Palette

| Role | Value |
|---|---|
| Background | `#08070D` |
| Primary | `#A66BFF` |
| Lavender | `#C8A8FF` |
| Highlight | `#E7D7FF` |
| Text | `#F5F0FF` |
| Muted | `#A99BBF` |

## Install

```sh
scripts/install.sh --plasma      # session splash, user level, no sudo
scripts/install.sh --sddm        # login screen, sudo
scripts/install.sh --plymouth    # boot splash + initramfs, sudo
```

Preview each one before committing to a reboot or logout:

```sh
ksplashqml --test --nofork ~/.local/share/plasma/look-and-feel/org.orbital.dark
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/org.orbital.dark
```

Read `docs/INSTALLATION.md` first. `docs/ROLLBACK.md` has the recovery steps,
including how to get back in if the greeter fails.
`docs/SYSTEM-CHANGES.md` records every file this project adds or modifies on the
machine, and what it deliberately leaves alone.

Nothing here installs a package: every library the themes need was already
present. `docs/DEPENDENCIES.md` lists the runtime and authoring requirements
with Ubuntu package names, and `scripts/check-deps.sh` verifies them.

## Validate

```sh
scripts/validate.sh              # source tree
scripts/validate.sh --installed  # plus installed state
```

The Plymouth check runs `script_parse_file()` from the real `script.so`, which
is the same parser the boot process uses. A theme that fails that check is not
installed — a parse error at boot is fatal.

## Rebuild the art

```sh
python3 build/build-assets.py
```

Reads `~/Downloads/Neon Orbital Dawn.png` (read-only) and regenerates every
derived asset: background crop, scrim, stars, light sweep, emblem, orbit paths,
wordmark glow, icons, and the Plymouth wallpaper composite. Provenance is
written to `assets/background/source-info.txt`. The source image is never
modified.

## Layout

```
assets/            generated art, by kind (background, overlays, orbit, icons)
build/             asset generator, validators, preview compositor
plasma/theme/      Look-and-Feel package: contents/splash + previews
sddm/theme/        greeter theme: Main.qml, PowerButton.qml, assets
plymouth/theme/    script module theme: .plymouth descriptor + .script + sprites
scripts/           install.sh, uninstall.sh, validate.sh
docs/              compatibility report, installation, rollback, troubleshooting
previews/          rendered stills of each screen
backups/           timestamped backups created by install.sh
```

## Notes on this machine

Built and validated against Ubuntu 26.04.1 LTS, KDE Plasma 6.6.7, Qt 6.10.2,
SDDM 0.21 and Plymouth with the `script` module, on Intel HD 620 at 1920×1080.
Details, including what was *not* verified, are in
`docs/SYSTEM-COMPATIBILITY.md`.

Design rationale and the exact animation timings are in `docs/DESIGN.md`.

## Licence

MIT. The background image is the user's own asset and is not redistributed by
this repository beyond the derived crops used by the themes.
