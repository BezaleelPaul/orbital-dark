#!/usr/bin/env bash
#
# ORBITAL DARK — uninstaller
#
#   scripts/uninstall.sh --plasma      remove the user-level splash, restore ksplashrc
#   scripts/uninstall.sh --sddm        remove the greeter override and theme (sudo)
#   scripts/uninstall.sh --plymouth    restore previous alternative + initramfs (sudo)
#   scripts/uninstall.sh --all         all three
#
#   --dry-run    print what would happen, change nothing
#   --yes        do not prompt before system-level changes
#
# Backups in backups/ are never deleted. Component removal is independent:
# remove one without affecting the other two.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKUPS="$ROOT/backups"

DO_PLASMA=0
DO_SDDM=0
DO_PLYMOUTH=0
DRY=0
ASSUME_YES=0

say()     { printf '  %s\n' "$*"; }
section() { printf '\n\033[1m%s\033[0m\n' "$*"; }
warn()    { printf '\033[33m  ! %s\033[0m\n' "$*"; }
die()     { printf '\033[31merror:\033[0m %s\n' "$*" >&2; exit 1; }

run() {
    if [ "$DRY" -eq 1 ]; then
        printf '  [dry-run] %s\n' "$*"
    else
        "$@"
    fi
}

usage() {
    sed -n '3,17p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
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
    printf '\n%s\nType "yes" to continue: ' "$1"
    read -r answer
    [ "$answer" = "yes" ] || die "aborted by user"
}

latest_backup() {
    ls -1dt "$BACKUPS/$1"* 2>/dev/null | head -1 || true
}

# ---------------------------------------------------------------------------
uninstall_plasma() {
    section "Plasma splash (user level)"

    local data="${XDG_DATA_HOME:-$HOME/.local/share}"
    local dest="$data/plasma/look-and-feel/org.orbital.dark"
    local ksplashrc="${XDG_CONFIG_HOME:-$HOME/.config}/ksplashrc"

    if [ -d "$dest" ]; then
        say "remove  $dest"
        run rm -rf "$dest"
    else
        say "not installed: $dest"
    fi

    local backup
    backup=$(latest_backup "ksplashrc-")
    if [ -n "$backup" ]; then
        say "restore $backup -> $ksplashrc"
        run cp -a "$backup" "$ksplashrc"
    else
        warn "no ksplashrc backup found; setting theme to org.kde.breeze.desktop"
        if [ "$DRY" -eq 0 ]; then
            mkdir -p "$(dirname "$ksplashrc")"
            python3 - "$ksplashrc" <<'PY'
import sys, pathlib
p = pathlib.Path(sys.argv[1])
lines = p.read_text().splitlines() if p.exists() else []
out, in_ksplash = [], False
for line in lines:
    s = line.strip()
    if s.startswith("["):
        in_ksplash = s == "[KSplash]"
    if in_ksplash and s.startswith("Theme="):
        out.append("Theme=org.kde.breeze.desktop"); continue
    out.append(line)
if not any(l.strip() == "[KSplash]" for l in out):
    out += ["[KSplash]", "Theme=org.kde.breeze.desktop"]
p.write_text("\n".join(out).rstrip("\n") + "\n")
PY
        fi
    fi

    local pkg
    pkg=$(latest_backup "lnf-org.orbital.dark-")
    if [ -n "$pkg" ]; then
        say "note: previous package saved at $pkg (not restored automatically)"
    fi
}

# ---------------------------------------------------------------------------
uninstall_sddm() {
    section "SDDM greeter (system level)"
    need_root "The SDDM step" "--sddm"

    local override="/etc/sddm.conf.d/zz-orbital-dark.conf"
    local theme_dir="/usr/share/sddm/themes/org.orbital.dark"

    if [ -f "$override" ]; then
        say "remove  $override  (previous theme becomes active again)"
        run rm -f "$override"
    else
        say "not installed: $override"
    fi

    if [ -d "$theme_dir" ]; then
        say "remove  $theme_dir"
        run rm -rf "$theme_dir"
    fi

    if [ -f "$BACKUPS/sddm-previous-theme.txt" ]; then
        say "theme that was active before install: $(cat "$BACKUPS/sddm-previous-theme.txt")"
    fi

    say "takes effect at the next logout (or: systemctl restart sddm)"
}

# ---------------------------------------------------------------------------
uninstall_plymouth() {
    section "Plymouth boot splash (system level)"
    need_root "The Plymouth step" "--plymouth"

    local theme_dir="/usr/share/plymouth/themes/org.orbital.dark"
    local link="/usr/share/plymouth/themes/default.plymouth"

    local previous=""
    [ -f "$BACKUPS/plymouth-previous.txt" ] && previous=$(cat "$BACKUPS/plymouth-previous.txt")

    if [ -z "$previous" ]; then
        previous="/usr/share/plymouth/themes/ubuntustudio-logo/ubuntustudio-logo.plymouth"
        warn "no recorded previous alternative; assuming $previous"
    fi

    confirm "This restores default.plymouth to:
  $previous
and rebuilds the initramfs (update-initramfs -u -k all)."

    if [ -f "$previous" ]; then
        say "set alternative -> $previous"
        run update-alternatives --set default.plymouth "$previous"
    else
        warn "$previous no longer exists; falling back to --auto"
        run update-alternatives --auto default.plymouth
    fi

    if [ -d "$theme_dir" ]; then
        say "remove  $theme_dir"
        run rm -rf "$theme_dir"
    fi

    say "rebuild initramfs"
    run update-initramfs -u -k all

    say "done — previous splash returns on the next reboot"
}

# ---------------------------------------------------------------------------

section "ORBITAL DARK uninstaller"
[ "$DRY" -eq 1 ] && warn "dry run — nothing will be changed"

[ "$DO_PLASMA"   -eq 1 ] && uninstall_plasma
[ "$DO_SDDM"     -eq 1 ] && uninstall_sddm
[ "$DO_PLYMOUTH" -eq 1 ] && uninstall_plymouth

printf '\n'
say "backups kept in: $BACKUPS"
