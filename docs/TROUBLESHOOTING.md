# Troubleshooting

## Common to all three components

**Nothing changed after installing.**
Each component is cached at a different point in the boot. Plasma splash: next
session start. SDDM: next greeter start (logout, or restart `sddm`). Plymouth:
only after `update-initramfs` *and* a reboot. If you installed Plymouth but did
not rebuild the initramfs, the old splash is still inside it.

**Text is missing but the background shows.**
The text renderer is `label-pango.so`. Check it exists:

```sh
ls /usr/lib/x86_64-linux-gnu/plymouth/label-pango.so
```

On the Plasma or SDDM side, missing text usually means the font family did not
resolve. This theme asks for `Ubuntu` and `Ubuntu Light`; both come from
`/usr/share/fonts/truetype/ubuntu/Ubuntu[wdth,wght].ttf`, which is installed.

## Plasma splash

**Old splash still appears after login.**
`ksplashqml` reads the id from `ksplashrc`, then looks the package up on disk.
Check both:

```sh
cat ~/.config/ksplashrc
kpackagetool6 --type Plasma/LookAndFeel --list
```

If `ksplashrc` says `Theme=org.orbital.dark` and the package is listed but you
still see the old splash, a stale KPackage cache is the usual cause. Removing
`~/.cache/ksycoca6*` and logging out again rebuilds it.

**Splash is blank/dark for a moment.**
That is the intended fast-boot path. If Plasma jumps from stage 0 to stage 5,
the theme reveals the finished state instantly and fades, rather than animating
into a session that is already waiting. It never adds delay.

**I want to reduce the motion.**
Set `property bool reducedMotion: true` at the top of
`contents/splash/Splash.qml`. That keeps opacity cross-fades and removes rotation,
drift, twinkle and the light sweep. Qt exposes no cross-platform reduced-motion
query usable at splash time, so this is an explicit switch rather than an
automatic one.

## SDDM greeter

**Greeter is black, or falls back to a plain prompt.**
The logs say why:

```sh
journalctl -u sddm -b --no-pager | tail -50
```

A QML error means the theme loaded and failed. Remove the override and get back
in — see `ROLLBACK.md`.

**Power buttons look faded.**
In `--test-mode` SDDM reports `canSuspend`, `canReboot` and `canPowerOff` as
false, so the buttons render at their disabled opacity. On a real seat they are
full strength. This is expected, not a bug.

**The user avatar is a letter, not a photo.**
The theme uses SDDM's real face icon when the user has one, and otherwise shows
the first letter of the real name on a tinted disc. The stock
`/usr/share/sddm/faces/.face.icon` silhouette is black on transparent and is
invisible on the dark card, so it is deliberately skipped.

**Keyboard navigation.**
`Tab` moves between user, session, password and the power controls. `Enter`
submits. Focus is drawn as a violet border on the focused control.

**The clock/date is wrong.**
It reads the system clock at greeter start. If it is wrong there but right in
your session, the RTC or timezone is the cause, not the theme.

## Plymouth

**Splash does not appear at all, just a text boot.**
Either the initramfs was not rebuilt, or the theme failed to parse. Check the
parser first — it is the same parser boot uses:

```sh
python3 build/plymouth-check.py
```

If that passes, confirm the alternative and the initramfs contents:

```sh
update-alternatives --query default.plymouth | sed -n '1,6p'
lsinitramfs /boot/initrd.img-$(uname -r) | grep org.orbital
```

You should see the theme directory and `script.so` in the listing.

**It is at the wrong scale.**
The theme reads `Window.GetWidth()` / `GetHeight()` and scales from those, so it
follows the framebuffer set by the kernel. If the splash is coarse, the kernel
mode is coarse; `video=` on the kernel command line is the fix, not the theme.

**Password prompt never appears.**
The theme draws one when Plymouth enters password mode. This machine has an
unencrypted root, so that state is normally never entered. It is implemented and
previewed (`previews/plymouth-password.png`) but not exercised on this system.

**Plymouth is slow.**
It redraws in software. The theme is built for that: stars and the scrim are
baked into one full-screen `wallpaper.png`, and only small sprites move. The
loader is 14 dot sprites positioned with trigonometry, not a rotating image: a
per-frame `Image.Rotate` allocates a buffer every frame, which was measured at
about 1.2 ms at this size.

## Validation tools

```sh
# Plymouth: structure, asset existence, API whitelist, real parser
python3 build/plymouth-check.py

# QML lint (reports errors/warnings; renders blank offscreen, not for stills)
python3 build/qml-check.py plasma/theme/org.orbital.dark/contents/splash/Splash.qml

# Plymouth preview composites (reads geometry from the installed script)
python3 build/plymouth-preview.py

# Everything
scripts/validate.sh
```

## Where things live

| Component | Installed path | Config |
|---|---|---|
| Plasma | `~/.local/share/plasma/look-and-feel/org.orbital.dark` | `~/.config/ksplashrc` |
| SDDM | `/usr/share/sddm/themes/org.orbital.dark` | `/etc/sddm.conf.d/zz-orbital-dark.conf` |
| Plymouth | `/usr/share/plymouth/themes/org.orbital.dark` | `default.plymouth` alternative |
| Backups | `backups/` in this project | — |
