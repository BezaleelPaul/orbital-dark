# Dependencies

Short answer: **this project installed no packages and no libraries.** Every
dependency below was already present on the machine. This document exists so the
same theme can be rebuilt and installed on a different machine, and so the
requirement list is written down rather than remembered.

Two separate sets matter: what the themes need at **runtime** (or they simply
will not render), and what the **authoring** tools need (only if you regenerate
art or run the validators).

## Runtime

### Plymouth (boot splash)

| Dependency | Why | Package |
|---|---|---|
| `script` splash module | the theme's `ModuleName=script` | `plymouth` |
| `label-pango` module | `Image.Text()` renders through Pango | `plymouth-label` |
| `plymouthd` | the daemon that draws | `plymouth` |
| `libply-splash-core.so.5` | core sprite/image buffer API | `plymouth` |
| `libply-splash-graphics.so.5` | image rotate/crop/tile | `plymouth` |
| Ubuntu font (`Ubuntu[wdth,wght].ttf`) | every text sprite | `fonts-ubuntu` |
| Pango + fontconfig | text layout in the initramfs | `libpango-1.0-0`, `fontconfig` |

The theme deliberately does **not** need `plymouth-themes`: it ships its own
`script` module theme, and `plymouth-themes` only provides the optional
animated-logo themes.

Check the two modules actually exist — a missing module means Plymouth falls
back to a text splash:

```sh
ls /usr/lib/x86_64-linux-gnu/plymouth/script.so \
   /usr/lib/x86_64-linux-gnu/plymouth/label-pango.so
```

### SDDM (login screen)

| Dependency | Why | Package |
|---|---|---|
| `sddm` | the daemon and config | `sddm` |
| `sddm-greeter-qt6` | the Qt 6 greeter process | `sddm` |
| Qt 6 Quick | `QtQuick` root item | `libqt6quick6` |
| QtQuick Controls | `TextField`, `ComboBox`, `ToolTip` | `qml6-module-qtquick-controls` |
| QtQuick Layouts | `RowLayout`, `ColumnLayout` | `qml6-module-qtquick-layouts` |

The theme imports only `QtQuick`, `QtQuick.Controls` and `QtQuick.Layouts`. It
does not need `SddmComponents`, Kirigami or Plasma QML, which is what lets it
survive upstream component churn.

Check the QML modules resolve:

```sh
ls -d /usr/lib/x86_64-linux-gnu/qt6/qml/QtQuick/Controls \
      /usr/lib/x86_64-linux-gnu/qt6/qml/QtQuick/Layouts
```

### Plasma (session splash)

| Dependency | Why | Package |
|---|---|---|
| `ksplashqml` | loads the Look-and-Feel splash | `plasma-workspace` |
| KPackage (`libkf6package6`) | package discovery | `kpackagetool6` |

Check:

```sh
command -v ksplashqml
kpackagetool6 --type Plasma/LookAndFeel --list
```

## Authoring (only to rebuild art or validate)

| Dependency | Used by | Package / source |
|---|---|---|
| Python 3.11+ | all of `build/` | `python3` (3.14.4 here) |
| Pillow | asset generation, previews | `python3-pil` or `pip install pillow` |
| numpy | glow/nebula maths in asset build | `python3-numpy` or `pip install numpy` |
| PyQt6 | offscreen QML lint (`qml-check.py`) | `python3-pyqt6` or `pip install PyQt6` |
| `pango-view` | text rendering in Plymouth previews | `pango1.0-tools` |
| `ctypes` (stdlib) | loads `script.so` for the real parse check | Python stdlib |
| `gcc` | optional: only for the one-off `Image.Rotate` verification | `gcc` |
| `kde-spectacle` | optional: capturing real preview stills | `kde-spectacle` |

Version note: on this machine Pillow/numpy/PyQt6 are pip-installed, so they are
newer than the Debian packages of the same name:

```
python3-pil (deb) 12.1.1     -> pillow (pip) 12.3.0
python3-numpy     1:2.3.5    -> numpy (pip)  2.3.5   (same)
python3-pyqt6     6.10.2     -> PyQt6 (pip)  6.10.2  (same)
```

Nothing in the build depends on a specific patch version.

## Versions this was built against

Ubuntu 26.04.1 LTS, kernel 7.0.0-48-generic.

| Component | Version |
|---|---|
| plymouth | 24.004.60+git20250831.4a3c171d-0ubuntu8 |
| plymouth-label | 24.004.60+git20250831.4a3c171d-0ubuntu8 |
| sddm | 0.21.0+git20250502.4fe234b-2ubuntu3 |
| plasma-workspace | 4:6.6.7-0ubuntu0.1 |
| Qt 6 (libqt6quick6) | 6.10.2+dfsg-3 |
| qml6-module-qtquick-controls | 6.10.2+dfsg-3 |
| kpackagetool6 / libkf6package6 | 6.24.0-0ubuntu1 |
| fonts-ubuntu | 0.869+git20240321-0ubuntu2 |
| fontconfig | 2.17.1-3ubuntu1 |
| libpango-1.0-0 | 1.57.0 |
| kde-spectacle | 4:6.6.6-0ubuntu0.1 |

## Installing on a fresh machine

Runtime only (what the three themes need):

```sh
sudo apt install plymouth plymouth-label fonts-ubuntu \
                 fontconfig libpango-1.0-0 \
                 sddm libqt6quick6 qml6-module-qtquick-controls \
                 qml6-module-qtquick-layouts \
                 plasma-workspace kpackagetool6
```

Plus the IDE-era authoring tools if you intend to rebuild:

```sh
sudo apt install python3 python3-pil python3-numpy python3-pyqt6 \
                 pango1.0-tools gcc kde-spectacle
```

Then verify before installing anything:

```sh
scripts/check-deps.sh          # runtime
scripts/check-deps.sh --build  # authoring as well
scripts/validate.sh
```

## Attribution caveat

`dpkg -L plymouth` and `dpkg -L sddm` report no file lists on this machine
(`files list file … missing`), so package-to-file attribution above comes from
Ubuntu's packaging layout and the on-disk paths, not from `dpkg -L`. The files
themselves were confirmed present and working — `script.so` was loaded through
`ctypes` and used to parse the real theme, and the greeter was run for real.
