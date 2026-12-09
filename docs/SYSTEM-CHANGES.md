# System change record

Every modification this project made to the machine, in one place. Written to
be checked, not trusted: each section says how to verify it, and everything here
is reversible (see `ROLLBACK.md`).

Installed on Ubuntu 26.04.1 LTS, KDE Plasma 6.6.7, 9 December 2026.

## Summary

| # | Change | Scope | Reversible by |
|---|---|---|---|
| 1 | Plasma splash package | user | `rm -rf ~/.local/share/plasma/look-and-feel/org.orbital.dark` |
| 2 | `ksplashrc` selects the splash | user | restore `backups/ksplashrc-*` |
| 3 | SDDM theme directory | system | `rm -rf /usr/share/sddm/themes/org.orbital.dark` |
| 4 | SDDM theme override | system | `rm /etc/sddm.conf.d/zz-orbital-dark.conf` |
| 5 | Plymouth theme directory | system | `rm -rf /usr/share/plymouth/themes/org.orbital.dark` |
| 6 | `default.plymouth` alternative | system | `update-alternatives --set …` |
| 7 | Initramfs rebuilt (two kernels) | system | rebuild after step 6 |

Total new bytes on disk: about 7.8 MB (3.0 MB Plasma + 2.8 MB SDDM + 2.0 MB
Plymouth), plus the regenerated 87 MB initramfs images.

## 1. Plasma splash package (user, no root)

Created:

```
~/.local/share/plasma/look-and-feel/org.orbital.dark/
  metadata.json
  contents/previews/preview.png
  contents/previews/splash.png
  contents/splash/Splash.qml
  contents/splash/images/*.png        (12 files)
```

16 files, 3.0 MB.

A previous copy of this package existed from earlier work and was replaced. It
is preserved at `backups/lnf-org.orbital.dark-20261209-203720/`.

This is a user-level Look-and-Feel package. It does **not** change the global
look and feel — `kdeglobals` still says
`LookAndFeelPackage=org.ubuntustudio-classic-dark.desktop`, untouched.

Verify:

```sh
kpackagetool6 --type Plasma/LookAndFeel --list | grep orbital
grep ^LookAndFeelPackage ~/.config/kdeglobals
```

## 2. `~/.config/ksplashrc`

The file already contained the correct value before this work, so the installer
left its contents and mtime alone:

```ini
[KSplash]
Theme=org.orbital.dark
```

No other keys were written. A backup is taken automatically by
`scripts/install.sh --plasma` on any future run.

## 3. SDDM theme directory (system)

Created `/usr/share/sddm/themes/org.orbital.dark/` — 20 files, 2.8 MB:

```
Main.qml  PowerButton.qml  metadata.desktop  theme.conf  preview.png
background.png  scrim.png  stars-a.png  stars-b.png  sweep.png
emblem.png  glow.png  avatar-default.png
power.png  reboot.png  suspend.png
chevron-down.png  chevron-left.png  chevron-right.png  arrow-right.png
```

No existing theme directory was modified. `lubuntu`, `breeze`,
`ubuntustudio` and `Orchis` are all still present and intact, which is the
fallback path if anything goes wrong.

## 4. SDDM theme override (system)

Created exactly one file, 33 bytes:

```
/etc/sddm.conf.d/zz-orbital-dark.conf
```

```ini
[Theme]
Current=org.orbital.dark
```

SDDM reads `/etc/sddm.conf.d/*.conf` in lexical order and later files win. The
`zz-` prefix places this after the existing files, so nothing existing had to be
edited:

```
kde_settings.conf:      lubuntu
lubuntu_settings.conf:  lubuntu
zz-orbital-dark.conf:   org.orbital.dark   <- wins
```

`/etc/sddm.conf` is 0 bytes and was not touched.

Verify the effective theme exactly the way SDDM resolves it:

```sh
for f in $(ls /etc/sddm.conf.d/*.conf | sort); do
  v=$(sed -n 's/^[[:space:]]*Current[[:space:]]*=[[:space:]]*//p' "$f" | tail -1)
  [ -n "$v" ] && echo "$(basename $f): $v"
done
```

The last line printed is the theme that will load.

## 5. Plymouth theme directory (system)

Created `/usr/share/plymouth/themes/org.orbital.dark/` — 9 files, 2.0 MB:

```
org.orbital.dark.plymouth    theme descriptor (ModuleName=script)
org.orbital.dark.script      the animation and text script
wallpaper.png                1920x1080, stars and scrim pre-composited
emblem.png  glow.png  dot.png  bullet.png  entry.png  progress.png
```

The descriptor:

```ini
[Plymouth Theme]
Name=ORBITAL DARK
Description=Deep-space orbital boot splash for BEZALEEL.
ModuleName=script

[script]
ImageDir=/usr/share/plymouth/themes/org.orbital.dark
ScriptFile=/usr/share/plymouth/themes/org.orbital.dark/org.orbital.dark.script
```

## 6. `default.plymouth` alternative (system)

Before: `/usr/share/plymouth/themes/ubuntustudio-logo/ubuntustudio-logo.plymouth`
(priority 150, manual)

After: `/usr/share/plymouth/themes/org.orbital.dark/org.orbital.dark.plymouth`
(priority 200, manual)

Commands run:

```sh
sudo update-alternatives --install \
  /usr/share/plymouth/themes/default.plymouth default.plymouth \
  /usr/share/plymouth/themes/org.orbital.dark/org.orbital.dark.plymouth 200
sudo update-alternatives --set default.plymouth \
  /usr/share/plymouth/themes/org.orbital.dark/org.orbital.dark.plymouth
```

`plymouth-set-default-theme` does not exist on this system; the alternatives
database is what the initramfs hook reads.

Verify:

```sh
update-alternatives --query default.plymouth | sed -n 's/^Value: //p'
```

## 7. Initramfs rebuilt (system)

```sh
sudo update-initramfs -u -k all
```

Rebuilt `/boot/initrd.img-7.0.0-48-generic` and
`/boot/initrd.img-7.0.0-44-generic`, both 87 MB.

The initramfs grew by the theme (2 MB) plus the modules the hook pulls in
because `ModuleName=script`:

```
usr/lib/x86_64-linux-gnu/plymouth/script.so
usr/lib/x86_64-linux-gnu/plymouth/label-pango.so
usr/share/plymouth/themes/org.orbital.dark/          (9 files)
usr/share/fonts/truetype/ubuntu/Ubuntu[wdth,wght].ttf
usr/share/fonts/truetype/ubuntu/UbuntuMono[wght].ttf
etc/fonts/conf.d/60-latin.conf
```

Verify:

```sh
lsinitramfs /boot/initrd.img-$(uname -r) | grep -E "org.orbital.dark|label-pango|Ubuntu\[wdth"
```

## What was deliberately NOT changed

Stated explicitly, because absence of change is part of the design:

| Item | State |
|---|---|
| GRUB configuration | untouched — `/etc/default/grub` mtime 1 Dec, `grub.cfg` 8 Dec |
| Display manager | still SDDM; no switch, no `systemctl enable/disable` |
| Packages | **none installed** — every tool used was already present |
| Shell configuration | `.bashrc`, `.profile` untouched |
| Wallpaper | untouched; the theme uses its own derived crop |
| Global look and feel | still `org.ubuntustudio-classic-dark.desktop` |
| Existing SDDM/Plymouth themes | all still installed |
| `sddm.conf.d/kde_settings.conf`, `lubuntu_settings.conf` | unmodified |
| `/etc/plymouth/plymouthd.conf` | unmodified |
| Kernel cmdline | unmodified (`quiet splash` was already there) |

No packages were installed during this work. Verified against the apt history:

```sh
grep -E "^(Start-Date|Commandline)" /var/log/apt/history.log | tail -20
```

## Development litter removed

During development a temporary probe file was written to test whether a splash
theme could read configuration at runtime:

```
~/.config/orbital-dark/probe.txt      (content: "motion=reduced")
```

It is not used — reduced motion is a source-level flag in `Splash.qml` — and was
deleted along with the now-empty directory.

## Audit trail

The system-level commands that produced sections 3–7 were all run through the
project's own installer, which is what took the backups:

```sh
sudo scripts/install.sh --sddm --plymouth --yes
```

Nothing was installed by hand. `scripts/install.sh --dry-run` reproduces the
exact command sequence for any component:

```sh
scripts/install.sh --all --dry-run
```

## Backups produced

| File | Contents |
|---|---|
| `backups/plymouth-previous.txt` | `…/ubuntustudio-logo/ubuntustudio-logo.plymouth` |
| `backups/sddm-previous-theme.txt` | `lubuntu` |
| `backups/lnf-org.orbital.dark-20261209-203720/` | the previous Plasma package |

No backup was needed for the SDK theme or Plymouth theme directories because
neither existed before. `backups/` is git-ignored.

## Post-install verification

This is the full evidence trail from the machine, after a real reboot with the
theme active:

```
sddm: Authentication for user "bezaleelpaul" successful
sddm: Session "/usr/share/wayland-sessions/ubuntustudio.desktop" selected
plymouth-start.service: Started
plymouth-quit.service: Finished
plasma-ksplash.service: Finished (1.169s CPU, 6.594s wall)
```

No Plymouth errors in the journal. `scripts/validate.sh --installed` passes all
checks.
