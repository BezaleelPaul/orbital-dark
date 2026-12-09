# Design notes

## Why three implementations instead of one

Nothing renders across all three phases of boot. Plymouth draws before any
compositor exists, in software, with a tiny scripting language. SDDM draws in a
Qt Quick compositor of its own. The Plasma splash draws inside the session's
compositor.

So the identity is shared as **assets plus geometry**, not as code. One emblem,
one background crop, one palette, and a set of layout proportions that each
implementation applies in its own language. That is why the three screens look
like one system without sharing a single line of code.

## The background crop

The source is 1365×768, which is not 16:9 at 1080p. Rather than letterbox it,
the build does a centred cover crop with a 1.406× Lanczos upscale and a mild
`UnsharpMask` to recover edge definition lost in the enlargement. No colour
grading is applied — the source's own violet bloom is the palette anchor.

The composition was chosen around the image: the planet horizon sits at about
64% height, leaving a dark calm band above it. Every text element is placed in
that band. This is why the type never competes with the horizon glow.

## Plasma splash

### Lifecycle, not a timer

Plasma exposes an integer `stage` on the splash root. Breeze behaves like this:

| Stage | Meaning | This theme |
|---|---|---|
| 1, 2 | session starting | start the reveal |
| 5 | session ready | fade out |

The theme reacts to the stage; it never decides when to leave. There is a
2600 ms `Timer` in the file, but it is a **safety net**, not a hold — if Plasma
never advances the stage the splash still gets out of the way.

There is also a `holdTimer` of 320 ms. On a very fast boot Plasma can jump from
0 to 5 before the reveal has started. Instead of flashing an empty frame, the
theme presents the finished lockup instantly, holds it for 320 ms so it is
legible, then fades. That is a deliberate floor on legibility, not an artificial
delay: the total added time is under a third of a second.

### Reveal timings

All durations are multiplied by `root.ms()`, so reduced-motion mode can compress
them without editing each animation.

| Step | Start | Duration | Effect |
|---|---|---|---|
| composite | 0 ms | 700 ms | opacity 0→1, ease-out cubic |
| greeting | 840 ms | 460 ms fade / 520 ms rise | fade in and lift |
| emblem | 360 ms | 900 ms fade, 1400 ms scale 0.94→1 | settles into place |
| BEZALEEL | 1080 ms | 700 ms fade, 780 ms rise, 900 ms scale 0.985→1 | with glow to 0.85 |
| motivation line | 1420 ms | 520 ms fade, 600 ms rise | independent track |
| rest of lockup | 1420 ms+ | 520/600 ms each | staggered 260 ms apart |

The tracks run in parallel with staggered pauses rather than one long sequence,
so the copy unfolds instead of arriving as a block. Fast boot collapses all of
this to the end state.

### Continuous motion

| Element | Motion |
|---|---|
| star field A | opacity 0.42↔0.88 over 3.1 s |
| star field B | opacity 0.30↔0.76 over 4.7 s |
| faint orbit paths | 360° rotation over 96 s |
| inner arc | −360° rotation over 23 s |
| outer arc | 360° rotation over 5.2 s |
| emblem | scale 1.0↔1.018 over 3.4 s, glow 0.22↔0.46 over 2.4 s |
| orbit dot | 360° over 5.2 s |

Rotations are of pre-rendered PNGs, not shaders. Two star fields at different
periods read as depth without a particle system.

### What is deliberately absent

- **No shaders, no blur at runtime.** The BEZALEEL glow is a pre-rendered
  `name-glow.png`, composited at a fixed opacity. A runtime `MultiEffect` blur
  would cost GPU time on the exact frames where the session is starting.
- **No Canvas.** Every layer is a PNG.
- **No per-frame JavaScript.** Animations are declarative property
  interpolations.
- **No window fade.** Plasma owns the window. Breeze fades only its content item
  and leaves the root black; this theme does the same, because fading the root
  rectangle leaves a white flash on close.

### Reduced motion

`property bool reducedMotion` at the top of `Splash.qml`. Set it to `true` and
the theme keeps opacity cross-fades while removing rotation, drift, twinkle,
scale pulses and the light sweep.

Qt offers no cross-platform reduced-motion query that a splash theme can read at
this lifecycle stage, so this is an explicit switch. `Qt.labs.settings` is not
installed on this system, and reading a config file over XHR from a splash is
both fragile and slow, so a source-level flag is the honest choice.

## SDDM greeter

Self-contained QtQuick: `QtQuick` and `QtQuick.Controls` only. No
`SddmComponents`, no Kirigami, no Plasma imports. Those libraries change between
releases; the greeter cannot afford to break at a login prompt.

Layout is proportional to `screenModel.geometry(screenModel.primary)`, with a
`unit = min(width, height)`. Every size is a fraction of `unit`, so 1440p and 4K
scale without a DPI setting.

### Account handling

- The account list comes from SDDM's `userModel`. Nothing is hardcoded.
- The real name is shown under the login name, taken from `model.realName`.
- The password is passed straight to `sddm.login(user, password, session)`.
  There is no stored credential anywhere in the theme.
- When a user has no face icon, the theme draws the first letter of their real
  name on a tinted disc. The stock
  `/usr/share/sddm/faces/.face.icon` silhouette is black on transparent and
  disappears against the dark card, so it is explicitly skipped.

### Failure handling

The error label is present but hidden (`visible: text.length > 0`), and its
`Layout.preferredHeight` follows its visibility. Without that, a hidden label
still reserves a row and the card jitters on a failed login.

### Power controls

Each is a circular button with its own dark-glass disc rather than a bare
glyph. At 21 px, a white line icon over the nebula's brightest region is
invisible; the disc guarantees contrast wherever the wallpaper is bright.

Disabled buttons render at 0.45 opacity, not 0.32. A disabled control still has
to be readable, and in `--test-mode` SDDM reports every capability as false, so
0.32 made the entire row vanish in screenshots.

## Plymouth

### Why the `script` module

`two-step` cannot animate or place text. `script` can, and it is the only
Plymouth module that gives the same composition as the other two screens:
positioned sprites, runtime text, and trigonometry.

### Cost model

Plymouth redraws in software at 30 fps (`Plymouth.SetRefreshRate(30)`). That
budget rules out the obvious approaches:

- **Stars and scrim are baked into one `wallpaper.png`.** Three animated
  full-screen layers would be three full-screen software composites per frame.
  One static layer costs nothing.
- **The loader is 14 small sprites, not a rotating image.** A comet trail of
  `dot.png` sprites repositioned with `Math.Cos`/`Math.Sin`. `Image.Rotate` was
  measured at about 1.2 ms per call at this size *and* allocates a new buffer
  every frame; at 30 fps that is 36 ms of allocation and rotation per second for
  a decoration.
- **No per-frame image creation.** Sprite positions and opacities change; images
  are created once at startup.

`Image.Rotate` takes **radians**, not degrees. This was confirmed by compiling a
test against `libply-splash-graphics` and diffing renders at 0, 45, 90 and 180
degrees, not by reading documentation — the script binding passes a single
float straight through.

### Text

Rendered at runtime with `Image.Text(text, r, g, b, a, font, align)` through
Pango. No pre-rendered text PNGs, so the copy can change without a rebuild, and
it stays crisp at any resolution.

The font is `"Ubuntu Light 62"` and `"Ubuntu 15"`. Pango parses those as family
`Ubuntu` at weight 300 / 400. The initramfs only ships the Ubuntu variable font
and the Mono fonts, so this had to be verified rather than assumed — and it was,
against Pango directly (see `SYSTEM-COMPATIBILITY.md`). Pango has no
letter-spacing control, so the wide wordmark spacing is produced with U+2009
THIN SPACE characters.

`Plymouth.GetMode()` can return an empty string early in boot, so the script
defaults it to `"boot"` before comparing against `"shutdown"`, which is what
selects the shutdown caption.

### Handlers

| Handler | Purpose |
|---|---|
| `SetRefreshFunction` | the animation frame |
| `SetBootProgressFunction` | drives the progress rule fill |
| `SetUpdateStatusFunction` | parses `fsckd:<devices>:<progress>:<text>` and `fsck:<device>:<progress>` |
| `SetDisplayMessageFunction` | boot messages into the reserved line |
| `SetDisplayPasswordFunction` | password prompt, bullets, backspace/enter |
| `SetDisplayNormalFunction` | return to the normal composition |

The API surface was read out of `script.so` (strings and disassembly) rather
than guessed. `build/plymouth-check.py` enforces that whitelist, which is how a
real bug was caught: an earlier draft called `Plymouth.SetMessageFunction`,
which does not exist. The correct name is `SetDisplayMessageFunction`. At boot
that line would have thrown and every handler registered after it would never
have run.

## Previews

| Image | How it was made |
|---|---|
| `previews/plasma-splash.png` | live `ksplashqml` capture, `spectacle` |
| `previews/sddm-greeter.png` | live `sddm-greeter-qt6 --test-mode` capture |
| `previews/plymouth-boot.png` | composited by `build/plymouth-preview.py` |
| `previews/plymouth-password.png` | composited, password state |
| `previews/plymouth-storyboard.png` | composited, loader through its cycle |

The Plymouth previews are composites, not screenshots. Plymouth has no
renderer that works inside a desktop session on this machine (only `drm` and
`frame-buffer`), so there is no way to screenshot it short of rebooting. The
compositor reads the geometry constants and sprite offsets straight out of the
installed `.script`, so it tracks the real theme rather than a hand-drawn
approximation. It is still a composite, and is labelled as one.

The offscreen QML harness (`build/qml-check.py`) is a **lint tool**, not a
renderer: the offscreen platform has no scene graph and returns a blank frame.
Stills come from `ksplashqml` instead.
