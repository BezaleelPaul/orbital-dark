#!/usr/bin/env bash
#
# ORBITAL DARK — dependency check
#
#   scripts/check-deps.sh            runtime dependencies (themes must render)
#   scripts/check-deps.sh --build    also the authoring tools (rebuild/validate)
#
# Read-only. Never installs anything; prints the apt command for anything
# missing. Exit 1 if a runtime dependency is missing, 2 if an authoring one is.

set -uo pipefail

WANT_BUILD=0
[ "${1:-}" = "--build" ] && WANT_BUILD=1

FAIL=0
BUILD_FAIL=0

ok()   { printf '  \033[32mok\033[0m      %-34s %s\n' "$1" "${2:-}"; }
miss() { printf '  \033[31mMISSING\033[0m %-34s %s\n' "$1" "${2:-}"; }
note() { printf '  \033[2m—\033[0m       %-34s %s\n' "$1" "${2:-}"; }
section() { printf '\n\033[1m%s\033[0m\n' "$*"; }

# have <label> <path> [apt package]
have() {
    if [ -e "$2" ]; then
        ok "$1" ""
    else
        miss "$1" "install: ${3:-?}"
        FAIL=$((FAIL + 1))
    fi
}

have_build() {
    if [ -e "$2" ]; then
        ok "$1" ""
    else
        miss "$1" "install: ${3:-?}"
        BUILD_FAIL=$((BUILD_FAIL + 1))
    fi
}

py() {
    # py <label> <python expression> <apt package>
    if python3 -c "$2" >/dev/null 2>&1; then
        ok "$1" ""
    else
        miss "$1" "install: ${3:-?}"
        BUILD_FAIL=$((BUILD_FAIL + 1))
    fi
}

PLY=/usr/lib/x86_64-linux-gnu/plymouth
QTQML=/usr/lib/x86_64-linux-gnu/qt6/qml

section "Plymouth boot splash"

have "plymouthd"                 /usr/sbin/plymouthd                         plymouth
have "script module"             "$PLY/script.so"                            plymouth
have "label-pango module"        "$PLY/label-pango.so"                       plymouth-label
have "Ubuntu font (initramfs)"   "/usr/share/fonts/truetype/ubuntu/Ubuntu[wdth,wght].ttf" fonts-ubuntu
have "libply-splash-core"        /usr/lib/x86_64-linux-gnu/libply-splash-core.so.5   plymouth
have "libply-splash-graphics"    /usr/lib/x86_64-linux-gnu/libply-splash-graphics.so.5 plymouth
have "libpango"                  /usr/lib/x86_64-linux-gnu/libpango-1.0.so.0  libpango-1.0-0

section "SDDM login screen"

have "sddm"                      /usr/bin/sddm                               sddm
have "sddm-greeter-qt6"          /usr/bin/sddm-greeter-qt6                   sddm
have "QtQuick QML module"        "$QTQML/QtQuick"                            libqt6quick6
have "QtQuick.Controls"          "$QTQML/QtQuick/Controls"                   qml6-module-qtquick-controls
have "QtQuick.Layouts"           "$QTQML/QtQuick/Layouts"                    qml6-module-qtquick-layouts

section "Plasma session splash"

have "ksplashqml"                /usr/bin/ksplashqml                         plasma-workspace
have "kpackagetool6"             /usr/bin/kpackagetool6                      kpackagetool6

# ---------------------------------------------------------------------------
if [ "$WANT_BUILD" -eq 1 ]; then
    section "Authoring and validation"

    have_build "python3"         "$(command -v python3)"                       python3
    py "Pillow (PIL)"            "import PIL"                                  python3-pil
    py "numpy"                   "import numpy"                                python3-numpy
    py "PyQt6"                   "from PyQt6.QtCore import QT_VERSION_STR"     python3-pyqt6
    have_build "pango-view"      "$(command -v pango-view)"                    pango1.0-tools
    have_build "gcc"             "$(command -v gcc)"                           gcc
    have_build "spectacle"       "$(command -v spectacle)"                     kde-spectacle

    section "Python versions"
    python3 - <<'PY' 2>/dev/null || true
import sys
print(f"  python {sys.version.split()[0]}")
for mod in ("PIL", "numpy"):
    try:
        m = __import__(mod)
        print(f"  {mod:8} {getattr(m, '__version__', '?')}")
    except Exception:
        print(f"  {mod:8} missing")
try:
    from PyQt6.QtCore import QT_VERSION_STR
    import PyQt6.QtCore as c
    print(f"  PyQt6    Qt {QT_VERSION_STR}")
except Exception:
    print("  PyQt6    missing")
PY
fi

# ---------------------------------------------------------------------------
printf '\n'
if [ "$FAIL" -eq 0 ] && [ "$BUILD_FAIL" -eq 0 ]; then
    printf '\033[32mall dependencies present\033[0m\n'
    exit 0
fi

if [ "$FAIL" -gt 0 ]; then
    printf '\033[31m%d runtime dependency(ies) missing — themes will not render correctly\033[0m\n' "$FAIL"
    printf 'see docs/DEPENDENCIES.md for the apt command\n'
    exit 1
fi

printf '\033[33m%d authoring dependency(ies) missing — themes still work, rebuild/validate will not\033[0m\n' "$BUILD_FAIL"
exit 2
