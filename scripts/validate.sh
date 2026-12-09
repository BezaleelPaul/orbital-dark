#!/usr/bin/env bash
#
# ORBITAL DARK — validation
#
# Checks each component with the strongest tool available on this machine, and
# reports installed state without changing anything. Exit status is non-zero if
# any check fails.
#
#   scripts/validate.sh            validate the project source tree
#   scripts/validate.sh --installed also check installed copies and system state

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK_INSTALLED=0
[ "${1:-}" = "--installed" ] && CHECK_INSTALLED=1

FAIL=0
pass() { printf '  \033[32mok\033[0m    %s\n' "$*"; }
fail() { printf '  \033[31mFAIL\033[0m  %s\n' "$*"; FAIL=$((FAIL + 1)); }
note() { printf '  \033[2m—\033[0m     %s\n' "$*"; }
section() { printf '\n\033[1m%s\033[0m\n' "$*"; }

# ---------------------------------------------------------------------------
section "Dependencies"
if scripts/check-deps.sh >/tmp/orbital-deps.log 2>&1; then
    pass "runtime dependencies present"
else
    fail "runtime dependency missing — see docs/DEPENDENCIES.md"
    sed 's/^/        /' /tmp/orbital-deps.log | tail -20
fi

# ---------------------------------------------------------------------------
section "Plymouth theme script"
# structure, asset existence, API whitelist, config sanity, and the real parser
if python3 "$ROOT/build/plymouth-check.py"; then
    :
else
    fail "plymouth-check.py reported problems"
fi

# ---------------------------------------------------------------------------
section "QML syntax"
QML="${QML:-python3}"
if command -v qmllint >/dev/null 2>&1; then
    QML_LINT=qmllint
else
    QML_LINT=""
fi

lint_qml() {
    local file="$1" label="$2"
    [ -f "$file" ] || { fail "$label: missing $file"; return; }
    if [ -n "$QML_LINT" ]; then
        if "$QML_LINT" "$file" >/tmp/orbital-qmllint.log 2>&1; then
            pass "$label"
        else
            fail "$label (qmllint)"
            sed 's/^/        /' /tmp/orbital-qmllint.log | tail -20
        fi
        return
    fi
    # No qmllint on this system: load it offscreen and report QML errors.
    if python3 "$ROOT/build/qml-check.py" "$file" --wait 0.4 >/tmp/orbital-qmlcheck.log 2>&1; then
        pass "$label"
    else
        fail "$label (QML load)"
        grep -E '^\[QML\]|FAIL' /tmp/orbital-qmlcheck.log | sed 's/^/        /'
    fi
}

lint_qml "$ROOT/plasma/theme/org.orbital.dark/contents/splash/Splash.qml" "plasma Splash.qml"
lint_qml "$ROOT/sddm/theme/org.orbital.dark/Main.qml"                    "sddm Main.qml"
lint_qml "$ROOT/sddm/theme/org.orbital.dark/PowerButton.qml"             "sddm PowerButton.qml"

# ---------------------------------------------------------------------------
section "Referenced assets exist"

check_assets() {
    local dir="$1" label="$2"
    local missing=0
    while IFS= read -r name; do
        [ -f "$dir/$name" ] || { fail "$label: missing $name"; missing=1; }
    done < <(grep -ohE '"(images/)?[A-Za-z0-9._-]+\.png"' "$dir"/*.qml 2>/dev/null \
             | tr -d '"' | sort -u)
    [ "$missing" -eq 0 ] && pass "$label"
}

check_assets "$ROOT/plasma/theme/org.orbital.dark/contents/splash" "plasma assets"
check_assets "$ROOT/sddm/theme/org.orbital.dark"                   "sddm assets"

# ---------------------------------------------------------------------------
section "Metadata"

if python3 -c "import json,sys; d=json.load(open('$ROOT/plasma/theme/org.orbital.dark/metadata.json')); assert d['KPackageStructure']=='Plasma/LookAndFeel'; assert d['KPlugin']['Id']=='org.orbital.dark'" 2>/dev/null; then
    pass "plasma metadata.json is valid LookAndFeel metadata"
else
    fail "plasma metadata.json is invalid"
fi

if grep -q '^MainScript=Main.qml' "$ROOT/sddm/theme/org.orbital.dark/metadata.desktop" \
   && grep -q '^Theme-Id=org.orbital.dark' "$ROOT/sddm/theme/org.orbital.dark/metadata.desktop"; then
    pass "sddm metadata.desktop points at Main.qml with the right id"
else
    fail "sddm metadata.desktop is incomplete"
fi

if [ -f "$ROOT/plasma/theme/org.orbital.dark/contents/previews/splash.png" ]; then
    pass "plasma preview image present"
else
    fail "plasma preview image missing"
fi

if [ -f "$ROOT/sddm/theme/org.orbital.dark/preview.png" ]; then
    pass "sddm preview image present"
else
    fail "sddm preview image missing"
fi

# ---------------------------------------------------------------------------
if [ "$CHECK_INSTALLED" -eq 1 ]; then
    section "Installed state"

    if kpackagetool6 --type Plasma/LookAndFeel --list 2>/dev/null | grep -qx "org.orbital.dark"; then
        pass "plasma package discovered by KPackage"
    else
        note "plasma package not installed (run scripts/install.sh --plasma)"
    fi

    if [ -f "${XDG_CONFIG_HOME:-$HOME/.config}/ksplashrc" ] \
       && grep -q '^Theme=org\.orbital\.dark' "${XDG_CONFIG_HOME:-$HOME/.config}/ksplashrc"; then
        pass "ksplashrc selects org.orbital.dark"
    else
        note "ksplashrc does not select org.orbital.dark"
    fi

    if [ -f /etc/sddm.conf.d/zz-orbital-dark.conf ]; then
        pass "sddm override present"
        # prove precedence: the highest-sorting file that sets Current wins
        winner=$(for f in $(ls /etc/sddm.conf.d/*.conf 2>/dev/null | sort); do
                     v=$(sed -n 's/^[[:space:]]*Current[[:space:]]*=[[:space:]]*//p' "$f" | tail -1)
                     [ -n "$v" ] && echo "$v"
                 done | tail -1)
        if [ "$winner" = "org.orbital.dark" ]; then
            pass "sddm effective theme is org.orbital.dark"
        else
            fail "sddm effective theme is '$winner', not org.orbital.dark"
        fi
    else
        note "sddm override not installed"
    fi

    if [ -f /usr/share/plymouth/themes/org.orbital.dark/org.orbital.dark.plymouth ]; then
        pass "plymouth theme installed"
        current=$(update-alternatives --query default.plymouth 2>/dev/null | sed -n 's/^Value: //p' | tail -1)
        if [ "$current" = "/usr/share/plymouth/themes/org.orbital.dark/org.orbital.dark.plymouth" ]; then
            pass "default.plymouth points at org.orbital.dark"
        else
            fail "default.plymouth points at $current"
        fi
    else
        note "plymouth theme not installed"
    fi

    if lsinitramfs "/boot/initrd.img-$(uname -r)" 2>/dev/null | grep -q "org.orbital.dark"; then
        pass "theme is inside the initramfs"
    else
        note "theme is not in the current initramfs (needs update-initramfs + reboot)"
    fi
fi

# ---------------------------------------------------------------------------
printf '\n'
if [ "$FAIL" -eq 0 ]; then
    printf '\033[32mall checks passed\033[0m\n'
    exit 0
fi
printf '\033[31m%d check(s) failed\033[0m\n' "$FAIL"
exit 1
