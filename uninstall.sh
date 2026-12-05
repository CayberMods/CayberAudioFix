#!/usr/bin/env bash
#
#  CayberAudioFix — uninstaller
#  Hapus konfigurasi yang dipasang oleh install.sh.
#
#  Pemakaian:
#     sudo ./uninstall.sh
#     sudo ./uninstall.sh --purge
#
set -euo pipefail

APP="CayberAudioFix"
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ORIG_ARGS=("$@")

DESTDIR=""
ASSUME_YES=0
DRY_RUN=0
PURGE=0

if [ -t 1 ]; then
    C_R=$'\e[0m'; C_B=$'\e[1m'; C_P=$'\e[35m'; C_G=$'\e[32m'
    C_Y=$'\e[33m'; C_RD=$'\e[31m'; C_D=$'\e[2m'
else
    C_R=''; C_B=''; C_P=''; C_G=''; C_Y=''; C_RD=''; C_D=''
fi

say()  { printf '%s\n' "$*"; }
ok()   { printf '%s  %s%s\n' "${C_G}OK${C_R}" "$*"; }
warn() { printf '%s  %s%s\n' "${C_Y}!!${C_R}" "$*"; }
die()  { printf '%s  %s%s\n' "${C_RD}XX${C_R}" "$*" >&2; exit 1; }

ask() {
    [ "$ASSUME_YES" = 1 ] && return 0
    local reply
    printf '%s  %s [Y/n] ' "${C_P}?${C_R}" "$1"
    read -r reply || true
    case "${reply:-y}" in [yY]*) return 0 ;; *) return 1 ;; esac
}

usage() {
    cat <<EOF
$APP — uninstaller

Pemakaian:
  sudo ./uninstall.sh [opsi]

Opsi:
  -y, --yes       non-interaktif
      --dry-run   tampilkan rencana, tidak menghapus apa pun
      --purge     hapus juga folder backup /var/backups/cayber-audio-fix
      --destdir DIR  operasi pada root alternatif (testing)
  -h, --help      bantuan
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        -y|--yes)   ASSUME_YES=1; shift ;;
        --dry-run)  DRY_RUN=1; shift ;;
        --purge)    PURGE=1; shift ;;
        --destdir)
            [ $# -ge 2 ] || die "--destdir butuh argumen"
            DESTDIR="$2"; shift 2 ;;
        -h|--help)  usage; exit 0 ;;
        *)          die "Opsi tidak dikenal: $1 (coba --help)" ;;
    esac
done

if [ -n "$DESTDIR" ]; then
    case "$DESTDIR" in
        /*) ;;
        *) DESTDIR="$PWD/$DESTDIR" ;;
    esac
fi

if [ -z "$DESTDIR" ] && [ "$DRY_RUN" -eq 0 ] && [ "$(id -u)" -ne 0 ]; then
    if command -v sudo >/dev/null 2>&1; then
        exec sudo -- bash "$SRC/uninstall.sh" "${ORIG_ARGS[@]}"
    else
        die "Jalankan sebagai root: sudo $0"
    fi
fi

MODPROBE_DIR="${DESTDIR}/etc/modprobe.d"
FIRMWARE_DIR="${DESTDIR}/lib/firmware"
BACKUP_ROOT="${DESTDIR}/var/backups/cayber-audio-fix"

FILES=(
    "$MODPROBE_DIR/cayber-audio-sst-fix.conf"
    "$MODPROBE_DIR/cayber-audio-power-save.conf"
    "$MODPROBE_DIR/cayber-hdmi-jack-retask.conf"
    "$FIRMWARE_DIR/cayber-hdmi-jack-retask.fw"
)

say ""
say "${C_P}${C_B}$APP — uninstall${C_R}"
say ""

if [ "$DRY_RUN" -eq 0 ]; then
    ask "Hapus konfigurasi CayberAudioFix?" || { say "Dibatalkan."; exit 0; }
fi

found=0
for f in "${FILES[@]}"; do
    if [ -f "$f" ]; then
        found=1
        if [ "$DRY_RUN" -eq 1 ]; then
            say "  [dry-run] hapus $f"
        else
            rm -f "$f"
            ok "hapus $f"
        fi
    fi
done

if [ "$found" -eq 0 ]; then
    say "Tidak ada file CayberAudioFix yang terpasang."
fi

if [ "$PURGE" -eq 1 ]; then
    if [ -d "$BACKUP_ROOT" ]; then
        if [ "$DRY_RUN" -eq 1 ]; then
            say "  [dry-run] hapus $BACKUP_ROOT"
        else
            rm -rf "$BACKUP_ROOT"
            ok "hapus $BACKUP_ROOT"
        fi
    else
        say "Folder backup tidak ada: $BACKUP_ROOT"
    fi
fi

if [ "$found" -eq 1 ] && [ "$DRY_RUN" -eq 0 ] && [ -z "$DESTDIR" ]; then
    say ""
    say "Memperbarui initramfs..."
    if command -v update-initramfs >/dev/null 2>&1; then
        update-initramfs -u || warn "update-initramfs gagal (tidak wajib untuk modul audio)."
    elif command -v dracut >/dev/null 2>&1; then
        dracut -f || warn "dracut gagal."
    elif command -v mkinitcpio >/dev/null 2>&1; then
        mkinitcpio -P || warn "mkinitcpio gagal."
    else
        warn "Tool initramfs tidak ditemukan; dilewati."
    fi
fi

say ""
if [ "$DRY_RUN" -eq 1 ]; then
    say "${C_G}${C_B}Dry-run selesai.${C_R} Tidak ada perubahan pada sistem."
else
    say "${C_G}${C_B}Selesai.${C_R} Reboot untuk kembali ke driver default (SOF/auto):"
    say "  sudo reboot"
fi
say ""
