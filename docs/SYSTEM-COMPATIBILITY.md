# System compatibility report

Generated from a live inspection of this machine before any theme file was
written. Everything below was read from the running system, not assumed.

## Host

| Item | Value |
|---|---|
| Distribution | Ubuntu 26.04.1 LTS |
| Kernel | 7.0.0-48-generic |
| Desktop | KDE Plasma 6.6.7 (Wayland session) |
| Qt | 6.10.2 |
| GPU | Intel HD Graphics 620, Mesa 26.2.4, OpenGL 4.6 |
| Display | 1920×1080 @ 60 Hz, scale factor 1 |
| Root filesystem | `/dev/sda1`, unencrypted, 13 GB free |
| `/boot` | Not a separate partition (lives on `/`) |

Unencrypted root matters for Plymouth: a LUKS prompt would add a password
stage this theme would also have to draw. It does draw a password screen, but
no such prompt exists here.

## Boot splash (Plymouth)

| Item | Value |
|---|---|
| Active theme | `ubuntustudio-logo` (via `default.plymouth` alternative, priority 150) |
| Current module | `two-step` |
| `script.so` plugin | present in `/usr/lib/x86_64-linux-gnu/plymouth/` |
| `label-pango.so` | present (required for runtime text) |
| Round-trip safety | `ubuntustudio-logo`, `details`, `text` still installed, so a fallback exists |

**Verdict: compatible.** The theme uses the `script` module, which is installed
and — importantly — is copied into the initramfs by
`/usr/share/initramfs-tools/hooks/plymouth` because that hook reads
`ModuleName=` from the theme file named by the `default.plymouth` alternative.
That same hook also copies the theme directory, `label-pango.so`,
`details.so`, and the Ubuntu fonts. No extra packaging is needed.

Text is rendered by Pango inside the initramfs. The only sans family available
there is the Ubuntu variable font. The script asks for `"Ubuntu Light 62"` and
`"Ubuntu 15"`; Pango parses those as family `Ubuntu` with weight 300 / 400,
which the variable font provides. Verified against Pango directly:

```
Ubuntu Light 62 -> family='Ubuntu' weight=300  px=373x94
Ubuntu 62       -> family='Ubuntu' weight=400  px=376x94
DejaVu Sans 62  -> family='DejaVu Sans' weight=400  px=419x97
```

The distinct widths confirm the Light face is genuinely selected, not a
fallback.

## Login screen (SDDM)

| Item | Value |
|---|---|
| Version | 0.21.0+git20250502.4fe234b-2ubuntu3 |
| Display server | Wayland (`/etc/sddm.conf.d/10-wayland.conf`) |
| Current theme | `lubuntu` |
| Config layering | `/etc/sddm.conf.d/*.conf`, read in lexical order, later wins |
| Installed themes | lubuntu, breeze, ubuntustudio, Orchis |

**Verdict: compatible.** The theme is plain `QtQuick` + `QtQuick.Controls`
compiled against Qt 6, with no `SddmComponents` or Kirigami dependency. SDDM
0.21 provides `config`, `sddm`, `userModel`, `sessionModel` and `screenModel`,
which is the full API surface the theme uses. It was verified with
`sddm-greeter-qt6 --test-mode`, which loads the real greeter engine.

Activation is a new file `/etc/sddm.conf.d/zz-orbital-dark.conf`. Because the
directory is read in lexical order, `zz-` sorts after `kde_settings.conf`
(which currently sets `lubuntu`), so it wins without editing any existing file.

## Plasma splash

| Item | Value |
|---|---|
| Global Look-and-Feel | `org.ubuntustudio-classic-dark.desktop` |
| `~/.config/ksplashrc` | `[KSplash] Theme=org.orbital.dark` (already set) |
| User Look-and-Feel dir | `~/.local/share/plasma/look-and-feel/` (writable) |

**Verdict: compatible.** The splash ships as a user-level Look-and-Feel
package. `ksplashqml` reads the theme id from `ksplashrc`, and the package is
discovered by `kpackagetool6` (`kpackagetool6 --type Plasma/LookAndFeel
--list` shows `org.orbital.dark`). The global `LookAndFeelPackage` setting is
**not** touched, so the rest of the desktop's look and feel is unchanged.

The theme uses the canonical Plasma 6 `property int stage` lifecycle that
Breeze uses (reveal at stage 1/2, fade at stage 5) and never delays the
session.

## Tooling used for validation

| Tool | Purpose |
|---|---|
| `ctypes` → `script_parse_file` from `script.so` | definitive Plymouth syntax check |
| `sddm-greeter-qt6 --test-mode` | real SDDM greeter engine, offscreen from display manager |
| `kpackagetool6` | proves package discovery |
| PyQt6 6.10.2 offscreen | QML lint (renders blank offscreen, so not used for stills) |
| `spectacle` + live greeter | real captures for previews |

## What was *not* verified

- Plymouth has not been rendered on a real boot. That requires a reboot or
  console takeover. Validation is syntax-level (the actual parser) plus
  asset-accurate compositing. See `TROUBLESHOOTING.md` for the recovery path
  before you reboot with it.
- The Plasma splash was never run against a real session-start; it was
  validated for QML correctness and captured from a test-mode run.
