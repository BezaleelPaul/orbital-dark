#!/usr/bin/env bash
#
# ORBITAL DARK — installer
#
#   scripts/install.sh --plasma            user-level splash (no sudo)
#   scripts/install.sh --sddm              login screen (sudo)
#   scripts/install.sh --plymouth          boot splash + initramfs (sudo)
#   scripts/install.sh --all               all three, in that order
#
#   --dry-run    print what would happen, change nothing
#   --yes        do not prompt before system-level changes
#
# Every destructive step is preceded by a timestamped backup in backups/.
# Re-running is safe: the previous install is backed up again, not merged.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUPS="$ROOT/backups"

DO_PLASMA=0
DO_SDDM=0
DO_PLYMOUTH=0
DRY=0
ASSUME_YES=0

say()  { printf '  %s\n' "$*"; }
section() { printf '\n\033[1m%s\033[0m\n' "$*"; }
warn() { printf '\033[33m  ! %s\033[0m\n' "$*"; }
die()  { printf '\033[31merror:\033[0m %s\n' "$*" >&2; exit 1; }

run() {
    if [ "$DRY" -eq 1 ]; then
        printf '  [dry-run] %s\n' "$*"
    else
        "$@"
    fi
}

usage() {
    sed -n '3,18p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit "${1:-0}"
}

while [ $# -gt 0 ]; do
    case "$1" in
        --plasma)   DO_PLASMA=1 ;;
        --sddm)     DO_SDDM=1 ;;
        --plymouth) DO_PLYMOUTH=1 ;;
        --all)      DO_PLASMA=1; DO_SDDM=1; DO_PLYMOUTH=1 ;;
        --dry-run)  DRY=1 ;;
        --yes|-y)   ASSUME_YES=1 ;;
        -h|--help)  usage 0 ;;
        *)          die "unknown option: $1  (try --help)" ;;
    esac
    shift
done

[ $((DO_PLASMA + DO_SDDM + DO_PLYMOUTH)) -gt 0 ] || usage 1

need_root() {
    if [ "$(id -u)" -ne 0 ]; then
        if [ "$DRY" -eq 1 ]; then
            warn "$1 needs root; showing the plan only"
        else
            die "$1 needs root. Re-run with: sudo $0 $2"
        fi
    fi
}

confirm() {
    [ "$DRY" -eq 1 ] && return 0
    [ "$ASSUME_YES" -eq 1 ] && return 0
    printf '\n%s\n' "$1"
    printf 'Type "yes" to continue: '
    read -r answer
    [ "$answer" = "yes" ] || die "aborted by user"
}

mkdir -p "$BACKUPS"

# ---------------------------------------------------------------------------
# Plasma splash — user level
# ---------------------------------------------------------------------------
install_plasma() {
    section "Plasma splash (user level)"

    local src="$ROOT/plasma/theme/org.orbital.dark"
    local data="${XDG_DATA_HOME:-$HOME/.local/share}"
    local dest="$data/plasma/look-and-feel/org.orbital.dark"
    local ksplashrc="${XDG_CONFIG_HOME:-$HOME/.config}/ksplashrc"

    [ -d "$src" ] || die "missing $src"
    [ -f "$src/contents/splash/Splash.qml" ] || die "missing Splash.qml"

    if [ -d "$dest" ]; then
        say "backup  $dest -> backups/lnf-org.orbital.dark-$STAMP"
        run cp -a "$dest" "$BACKUPS/lnf-org.orbital.dark-$STAMP"
    fi

    say "install $src -> $dest"
    run rm -rf "$dest"
    run mkdir -p "$(dirname "$dest")"
    run cp -a "$src" "$dest"

    if [ -f "$ksplashrc" ]; then
        say "backup  $ksplashrc -> backups/ksplashrc-$STAMP"
        run cp -a "$ksplashrc" "$BACKUPS/ksplashrc-$STAMP"
    fi

    say "set     [KSplash] Theme=org.orbital.dark"
    if [ "$DRY" -eq 1 ]; then
        say "[dry-run] would rewrite $ksplashrc"
    else
        mkdir -p "$(dirname "$ksplashrc")"
        python3 - "$ksplashrc" <<'PY'
import sys, pathlib
p = pathlib.Path(sys.argv[1])
lines = p.read_text().splitlines() if p.exists() else []
out, in_ksplash, wrote = [], False, False
for line in lines:
    s = line.strip()
    if s.startswith("["):
        if in_ksplash and not wrote:
            out.append("Theme=org.orbital.dark"); wrote = True
        in_ksplash = s == "[KSplash]"
    if in_ksplash and s.startswith("Theme="):
        if not wrote:
            out.append("Theme=org.orbital.dark"); wrote = True
        continue
    out.append(line)
if in_ksplash and not wrote:
    out.append("Theme=org.orbital.dark"); wrote = True
if not wrote:
    out += ["[KSplash]", "Theme=org.orbital.dark"]
p.write_text("\n".join(out).rstrip("\n") + "\n")
PY
    fi

    say "done — preview: ksplashqml --test --nofork $dest"
}

# ---------------------------------------------------------------------------
# SDDM greeter — system level
# ---------------------------------------------------------------------------
install_sddm() {
    section "SDDM greeter (system level)"
    need_root "The SDDM step" "--sddm"

    local src="$ROOT/sddm/theme/org.orbital.dark"
    local theme_dir="/usr/share/sddm/themes/org.orbital.dark"
    local override="/etc/sddm.conf.d/zz-orbital-dark.conf"

    [ -d "$src" ] || die "missing $src"
    [ -f "$src/Main.qml" ] || die "missing Main.qml"
    [ -d /usr/share/sddm/themes ] || die "SDDM does not appear to be installed"

    # Never leave the machine without a working theme.
    local candidates
    candidates=$(ls /usr/share/sddm/themes 2>/dev/null | grep -v '^org\.orbital\.dark$' || true)
    [ -n "$candidates" ] || die "no other SDDM theme installed — refusing to replace the only one"
    say "fallback themes present: $(echo "$candidates" | tr '\n' ' ')"

    # Record the theme in use right now, so rollback can restore it.
    local previous=""
    for f in $(ls /etc/sddm.conf.d/*.conf 2>/dev/null | sort); do
        [ "$f" = "$override" ] && continue
        local v
        v=$(sed -n 's/^[[:space:]]*Current[[:space:]]*=[[:space:]]*//p' "$f" | tail -1)
        [ -n "$v" ] && previous="$v"
    done
    if [ -n "$previous" ]; then
        say "previous theme: $previous"
        [ "$DRY" -eq 0 ] && echo "$previous" > "$BACKUPS/sddm-previous-theme.txt"
    fi

    if [ -d "$theme_dir" ]; then
        say "backup  $theme_dir -> backups/sddm-theme-$STAMP"
        run cp -a "$theme_dir" "$BACKUPS/sddm-theme-$STAMP"
    fi

    say "install $src -> $theme_dir"
    run rm -rf "$theme_dir"
    run mkdir -p "$(dirname "$theme_dir")"
    run cp -a "$src" "$theme_dir"

    if [ -f "$override" ]; then
        say "backup  $override -> backups/zz-orbital-dark.conf-$STAMP"
        run cp -a "$override" "$BACKUPS/zz-orbital-dark.conf-$STAMP"
    fi

    say "enable  [Theme] Current=org.orbital.dark in $override"
    if [ "$DRY" -eq 1 ]; then
        say "[dry-run] would write $override"
    else
        mkdir -p /etc/sddm.conf.d
        printf '[Theme]\nCurrent=org.orbital.dark\n' > "$override"
    fi

    say "done — preview: sddm-greeter-qt6 --test-mode --theme $theme_dir"
    say "takes effect at the next logout (or: systemctl restart sddm)"
}

# ---------------------------------------------------------------------------
# Plymouth boot splash — system level
# ---------------------------------------------------------------------------
install_plymouth() {
    section "Plymouth boot splash (system level)"
    need_root "The Plymouth step" "--plymouth"

    local src="$ROOT/plymouth/theme/org.orbital.dark"
    local theme_dir="/usr/share/plymouth/themes/org.orbital.dark"
    local link="/usr/share/plymouth/themes/default.plymouth"
    local plymouth_file="$theme_dir/org.orbital.dark.plymouth"

    [ -d "$src" ] || die "missing $src"
    [ -f "$src/org.orbital.dark.plymouth" ] || die "missing theme descriptor"
    [ -f "$src/org.orbital.dark.script" ] || die "missing theme script"
    [ -f /usr/lib/x86_64-linux-gnu/plymouth/script.so ] || die "plymouth script module is not installed"
    [ -f /usr/lib/x86_64-linux-gnu/plymouth/label-pango.so ] || die "plymouth label-pango module is not installed"
    command -v update-initramfs >/dev/null || die "update-initramfs not found"

    # The parser at boot is the same one this checks with. Refuse to install a
    # theme that does not parse: that is a boot-time failure.
    say "validate theme script"
    python3 "$ROOT/build/plymouth-check.py" >/dev/null || die "theme failed validation — run build/plymouth-check.py to see why"

    local previous
    previous=$(update-alternatives --query default.plymouth 2>/dev/null \
               | sed -n 's/^Value: //p' | tail -1)
    if [ -n "$previous" ]; then
        say "previous alternative: $previous"
        [ "$DRY" -eq 0 ] && echo "$previous" > "$BACKUPS/plymouth-previous.txt"
    fi

    if [ -d "$theme_dir" ]; then
        say "backup  $theme_dir -> backups/plymouth-theme-$STAMP"
        run cp -a "$theme_dir" "$BACKUPS/plymouth-theme-$STAMP"
    fi

    say "install $src -> $theme_dir"
    run rm -rf "$theme_dir"
    run mkdir -p "$(dirname "$theme_dir")"
    run cp -a "$src" "$theme_dir"

    confirm "This will change the boot splash and rebuild the initramfs (update-initramfs -u -k all).
The previous theme stays installed and is recorded in backups/plymouth-previous.txt."

    say "register alternative (priority 200, beats ubuntustudio-logo at 150)"
    run update-alternatives --install "$link" default.plymouth "$plymouth_file" 200
    run update-alternatives --set default.plymouth "$plymouth_file"

    say "rebuild initramfs (this takes ~30-60 s)"
    run update-initramfs -u -k all

    say "done — takes effect on the next reboot"
    if [ "$DRY" -eq 0 ]; then
        if lsinitramfs "/boot/initrd.img-$(uname -r)" 2>/dev/null | grep -q "org.orbital.dark"; then
            say "verified: theme is inside the initramfs"
        else
            warn "theme not found in the initramfs listing — check /boot permissions"
        fi
    fi
}

# ---------------------------------------------------------------------------

section "ORBITAL DARK installer"
[ "$DRY" -eq 1 ] && warn "dry run — nothing will be changed"

[ "$DO_PLASMA"  -eq 1 ] && install_plasma
[ "$DO_SDDM"    -eq 1 ] && install_sddm
[ "$DO_PLYMOUTH" -eq 1 ] && install_plymouth

printf '\n'
say "backups written to: $BACKUPS"
say "validate with:      scripts/validate.sh"
say "undo with:          scripts/uninstall.sh --<component>"
