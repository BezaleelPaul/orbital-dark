# Installation

ORBITAL DARK is three independent components. They share one palette, one
background and one emblem, but each installs into a different place and each
can be installed, validated and removed on its own.

| Component | Scope | Needs root | Touches |
|---|---|---|---|
| Plasma splash | user | no | `~/.local/share/plasma/look-and-feel/`, `~/.config/ksplashrc` |
| SDDM greeter | system | yes | `/usr/share/sddm/themes/`, `/etc/sddm.conf.d/` |
| Plymouth splash | system | yes | `/usr/share/plymouth/themes/`, `default.plymouth` alternative, initramfs |

Install in that order. Each step is independently reversible, and nothing here
touches GRUB, your display manager choice, your session, or your wallpaper.

## 0. Build and validate first

Everything under `assets/` is generated from `build/build-assets.py`, which
reads the original `Neon Orbital Dawn.png` read-only and writes derived art. The
generated art is already committed to the theme directories, so a normal
install does not need to rebuild.

To rebuild from source art:

```sh
python3 build/build-assets.py
```

This never writes to the source image. It writes `assets/background/source-info.txt`
recording the source path, size and MD5 (`0906e9836ab3de1f6290cf40e1859d40`).

Validate before installing anything:

```sh
python3 build/plymouth-check.py                        # Plymouth: structure, assets, API, real parser
python3 build/qml-check.py plasma/theme/org.orbital.dark/contents/splash/Splash.qml
kpackagetool6 --type Plasma/LookAndFeel --list         # after the Plasma step
```

`plymouth-check.py` runs the same `script_parse_file()` the boot process runs.
A parse failure at boot is fatal, so treat this as the gate.

## 1. Plasma splash (user level, no sudo)

The splash is a Look-and-Feel package. Installing it does **not** change your
global look and feel; only the splash is switched, through `ksplashrc`.

```sh
scripts/install.sh --plasma
```

What it does:

- copies `plasma/theme/org.orbital.dark` to
  `~/.local/share/plasma/look-and-feel/org.orbital.dark`
- backs up any existing package to `backups/lnf-org.orbital.dark-<timestamp>`
- backs up `~/.config/ksplashrc` and sets `[KSplash] Theme=org.orbital.dark`

The global `LookAndFeelPackage=org.ubuntustudio-classic-dark.desktop` in
`~/.config/kdeglobals` is left alone, so desktop styling, icons and colours are
unchanged.

**Preview without logging out:**

```sh
ksplashqml --test --nofork ~/.local/share/plasma/look-and-feel/org.orbital.dark
```

Press `Ctrl+C` to stop it. To see it at the next real session start, log out and
back in.

## 2. SDDM greeter (system level)

```sh
scripts/install.sh --sddm          # will ask for sudo
```

What it does:

- copies the theme to `/usr/share/sddm/themes/org.orbital.dark`
- writes `/etc/sddm.conf.d/zz-orbital-dark.conf`:

  ```ini
  [Theme]
  Current=org.orbital.dark
  ```

- backs up any pre-existing `zz-orbital-dark.conf` and records the previous
  `Current=` theme in `backups/sddm-previous-theme.txt`

The `zz-` prefix matters. SDDM reads `/etc/sddm.conf.d/*.conf` in lexical order
and later files win, so `zz-orbital-dark.conf` overrides the existing
`kde_settings.conf` and `lubuntu_settings.conf` without editing either.

The theme contains no credentials. The account list comes from SDDM's
`userModel`; the password goes straight to `sddm.login()`.

**Preview without logging out:**

```sh
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/org.orbital.dark
```

This runs the real greeter engine in a window against your real user and session
lists. It cannot actually log you in, which is the point.

> In test mode SDDM reports every power capability as unavailable, so the
> suspend/restart/shutdown buttons render at their disabled opacity. On a real
> seat they are full strength.

### Keep a working login path

Before installing, confirm a second theme exists so you are never locked out:

```sh
ls /usr/share/sddm/themes/
```

`breeze`, `lubuntu` and `ubuntustudio` are all present on this machine. If SDDM
ever fails to load a theme it falls back to its built-in greeter, and the
recovery steps in `ROLLBACK.md` take about ten seconds from a TTY.

## 3. Plymouth boot splash (system level)

```sh
scripts/install.sh --plymouth      # will ask for sudo
```

What it does:

- copies the theme to `/usr/share/plymouth/themes/org.orbital.dark`
- registers it as a `default.plymouth` alternative at priority 200
  (the current `ubuntustudio-logo` alternative is priority 150)
- selects it
- records the previous alternative in `backups/plymouth-previous.txt`
- runs `update-initramfs -u -k all` so the theme, its plugin, `label-pango.so`
  and the Ubuntu fonts land inside the initramfs

`plymouth-set-default-theme` does not exist on this system. `update-alternatives`
is the supported mechanism and is what the initramfs hook reads.

`update-initramfs` is the only slow step (roughly 30–60 s). It is also the only
step that can leave the machine unbootable, which is why it runs last and why
the previous alternative is recorded first.

**Size impact:** the theme is about 2.2 MB, dominated by `wallpaper.png`
(1.8 MB). `/boot` is on `/` with 13 GB free.

Plymouth cannot be previewed live on this system: only the `drm` and
`frame-buffer` renderers are installed, and there is no X11 renderer, so it will
not draw inside your session. `previews/plymouth-boot.png` and
`plymouth-password.png` are asset-accurate composites produced by
`build/plymouth-preview.py`, which reads the geometry constants straight out of
the installed script.

## Verify after installing

```sh
scripts/validate.sh
```

This re-runs the Plymouth parser, the QML lint, the package listing, the SDDM
config precedence check and confirms every asset referenced by each theme
exists.

## Everything at once

```sh
scripts/install.sh --all
```

Runs plasma, then sddm, then plymouth, stopping at the first failure. Add
`--dry-run` to print the actions without changing anything.
