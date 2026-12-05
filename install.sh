#!/usr/bin/env bash
#
#  CayberAudioFix — installer
#  Fix audio hang untuk Intel Cherry Trail + Realtek RT5645/RT5650.
#
#  Pemakaian:
#     sudo ./install.sh              # fix utama (SST legacy)
#     sudo ./install.sh --all        # + power-save + HDMI jack retask
#     sudo ./install.sh --dry-run    # lihat rencana, tidak menulis
#     sudo ./install.sh --help
#
#  Semua file diberi prefix "cayber-" agar tidak menimpa config lain.
#
set -euo pipefail

APP="CayberAudioFix"
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="$(cat "$SRC/VERSION" 2>/dev/null || echo '1.0.0')"
ORIG_ARGS=("$@")

DESTDIR=""
ASSUME_YES=0
DRY_RUN=0
FORCE=0
WITH_POWER_SAVE=0
WITH_HDMI=0

# ------------------------------------------------------------------ warna --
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
$APP $VERSION — fix audio Intel Cherry Trail + Realtek RT5645/RT5650

Pemakaian:
  sudo ./install.sh [opsi]

Opsi:
  -y, --yes              non-interaktif
      --dry-run          tampilkan rencana, tidak menulis apa pun
      --all              SST + power-save + HDMI jack retask
      --with-power-save  tambah power-save HDA
      --with-hdmi        tambah HDMI/DP jack retask
      --force            paksa di hardware yang tidak terdeteksi
      --destdir DIR      pasang ke root alternatif (untuk testing)
  -h, --help             tampilkan bantuan ini

Contoh:
  sudo ./install.sh --all
  sudo ./install.sh --dry-run
  ./install.sh --destdir /tmp/cayber-test --force --all --yes
EOF
}

# ------------------------------------------------------------------ parse --
while [ $# -gt 0 ]; do
    case "$1" in
        -y|--yes)          ASSUME_YES=1; shift ;;
        --dry-run)         DRY_RUN=1; shift ;;
        --force)           FORCE=1; shift ;;
        --with-power-save) WITH_POWER_SAVE=1; shift ;;
        --with-hdmi)       WITH_HDMI=1; shift ;;
        --all)             WITH_POWER_SAVE=1; WITH_HDMI=1; shift ;;
        --destdir)
            [ $# -ge 2 ] || die "--destdir butuh argumen"
            DESTDIR="$2"; shift 2 ;;
        -h|--help)         usage; exit 0 ;;
        *)                 die "Opsi tidak dikenal: $1 (coba --help)" ;;
    esac
done

if [ -n "$DESTDIR" ]; then
    case "$DESTDIR" in
        /*) ;;
        *) DESTDIR="$PWD/$DESTDIR" ;;
    esac
fi

# --------------------------------------------------------------- naik root --
if [ -z "$DESTDIR" ] && [ "$DRY_RUN" -eq 0 ] && [ "$(id -u)" -ne 0 ]; then
    if command -v sudo >/dev/null 2>&1; then
        exec sudo -- bash "$SRC/install.sh" "${ORIG_ARGS[@]}"
    else
        die "Jalankan sebagai root: sudo $0"
    fi
fi

MODPROBE_DIR="${DESTDIR}/etc/modprobe.d"
FIRMWARE_DIR="${DESTDIR}/lib/firmware"
BACKUP_ROOT="${DESTDIR}/var/backups/cayber-audio-fix"
BACKUP_DIR="$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)-$$"
BACKUP_USED=0

# --------------------------------------------------------------- deteksi --
DMI_PRODUCT="$(cat /sys/class/dmi/id/product_name 2>/dev/null || true)"
DMI_BOARD="$(cat /sys/class/dmi/id/board_name 2>/dev/null || true)"
CARDS="$(cat /proc/asound/cards 2>/dev/null || true)"
MODULES="$(lsmod 2>/dev/null || true)"
MATCH=0

[ "$DMI_PRODUCT" = "Kefka" ] && MATCH=1
[ "$DMI_BOARD" = "Kefka" ] && MATCH=1
grep -qiE 'chtrt5650|cht-bsw-rt5645|rt5645|rt5650' <<< "$CARDS" && MATCH=1 || true
grep -qE 'snd_soc_sst_cht_bsw_rt5645|snd_sof_acpi_intel_byt' <<< "$MODULES" && MATCH=1 || true

# ------------------------------------------------------------------ plan --
say ""
say "${C_P}${C_B}$APP $VERSION${C_R}"
say "${C_D}Intel Cherry Trail + Realtek RT5645/RT5650 audio rescue${C_R}"
say ""
say "Hardware : ${DMI_PRODUCT:-?} / ${DMI_BOARD:-?}"
say "Kernel   : $(uname -r)"
if grep -qiE 'chtrt5650|cht-bsw-rt5645' <<< "$CARDS"; then
    say "Soundcard: CHT/RT5645 terdeteksi"
else
    say "Soundcard: CHT/RT5645 tidak terdeteksi"
fi
say ""

if [ "$MATCH" -eq 0 ] && [ "$FORCE" -eq 0 ]; then
    warn "Hardware ini tidak cocok dengan target (Google Kefka / CHT + RT5645)."
    warn "Kalau kamu yakin, jalankan ulang dengan --force."
    exit 1
fi
[ "$MATCH" -eq 0 ] && warn "Hardware tidak cocok, tapi --force dipakai. Lanjut dengan risiko sendiri."

# ------------------------------------------------------------- konflik? ---
CONFLICT_DSP="$(grep -RnsE '^[[:space:]]*options[[:space:]].*dsp_driver=' "$MODPROBE_DIR" 2>/dev/null | grep -v '/cayber-' || true)"
if [ -n "$CONFLICT_DSP" ]; then
    warn "Sudah ada pengaturan dsp_driver lain:"
    printf '%s\n' "$CONFLICT_DSP" | sed 's/^/     /'
    warn "File cayber-audio-sst-fix.conf akan tetap dipasang; pastikan tidak bentrok."
fi

if [ "$WITH_HDMI" = 1 ]; then
    CONFLICT_HDMI="$(grep -RnsE '^[[:space:]]*options[[:space:]].*snd-hda-intel.*patch=' "$MODPROBE_DIR" 2>/dev/null | grep -v '/cayber-' || true)"
    if [ -n "$CONFLICT_HDMI" ]; then
        warn "Sudah ada patch snd-hda-intel lain. HDMI retask dilewati agar tidak konflik."
        WITH_HDMI=0
    fi
fi

say "File yang akan dipasang:"
say "  - ${MODPROBE_DIR}/cayber-audio-sst-fix.conf  (wajib)"
[ "$WITH_POWER_SAVE" = 1 ] && say "  - ${MODPROBE_DIR}/cayber-audio-power-save.conf  (opsional)"
[ "$WITH_HDMI" = 1 ] && say "  - ${MODPROBE_DIR}/cayber-hdmi-jack-retask.conf + ${FIRMWARE_DIR}/cayber-hdmi-jack-retask.fw  (opsional)"
say ""

if [ "$DRY_RUN" -eq 1 ]; then
    say "${C_Y}Mode dry-run: tidak ada file yang diubah.${C_R}"
else
    ask "Lanjutkan?" || { say "Dibatalkan."; exit 0; }
fi

# ---------------------------------------------------------------- install --
install_one() {
    local src="$1" dest="$2" mode="${3:-644}"
    [ -f "$src" ] || die "File sumber tidak ada: $src"

    if [ -f "$dest" ] && cmp -s "$src" "$dest"; then
        ok "sudah ada: $dest"
        return 0
    fi

    if [ -f "$dest" ]; then
        mkdir -p "$BACKUP_DIR"
        cp -a "$dest" "$BACKUP_DIR/$(basename "$dest")"
        BACKUP_USED=1
        warn "backup: $dest -> $BACKUP_DIR/$(basename "$dest")"
    fi

    if [ "$DRY_RUN" -eq 1 ]; then
        say "  [dry-run] pasang $src -> $dest"
        return 0
    fi

    mkdir -p "$(dirname "$dest")"
    install -m "$mode" "$src" "$dest"
    ok "$dest"
}

install_one "$SRC/files/cayber-audio-sst-fix.conf" \
            "$MODPROBE_DIR/cayber-audio-sst-fix.conf"

if [ "$WITH_POWER_SAVE" = 1 ]; then
    install_one "$SRC/files/cayber-audio-power-save.conf" \
                "$MODPROBE_DIR/cayber-audio-power-save.conf"
fi

if [ "$WITH_HDMI" = 1 ]; then
    install_one "$SRC/files/cayber-hdmi-jack-retask.conf" \
                "$MODPROBE_DIR/cayber-hdmi-jack-retask.conf"
    install_one "$SRC/firmware/cayber-hdmi-jack-retask.fw" \
                "$FIRMWARE_DIR/cayber-hdmi-jack-retask.fw"
fi

# --------------------------------------------------------------- initramfs --
if [ "$DRY_RUN" -eq 0 ] && [ -z "$DESTDIR" ]; then
    say ""
    say "Memperbarui initramfs..."
    if command -v update-initramfs >/dev/null 2>&1; then
        update-initramfs -u || warn "update-initramfs gagal (tidak wajib untuk modul audio)."
    elif command -v dracut >/dev/null 2>&1; then
        dracut -f || warn "dracut gagal (tidak wajib untuk modul audio)."
    elif command -v mkinitcpio >/dev/null 2>&1; then
        mkinitcpio -P || warn "mkinitcpio gagal (tidak wajib untuk modul audio)."
    else
        warn "Tool initramfs tidak ditemukan; dilewati (tidak wajib untuk modul audio)."
    fi
fi

# ----------------------------------------------------------------- ringkas --
say ""
if [ "$DRY_RUN" -eq 1 ]; then
    say "${C_G}${C_B}Dry-run selesai.${C_R} Tidak ada perubahan pada sistem."
else
    say "${C_G}${C_B}Selesai.${C_R} Reboot untuk mengaktifkan driver SST legacy:"
    say ""
    say "  sudo reboot"
    say ""
    say "Setelah reboot, cek dengan:"
    say "  ./diagnose.sh"
    say "  cat /sys/module/snd_intel_dspcfg/parameters/dsp_driver   # harus 2"
fi
[ "$BACKUP_USED" -eq 1 ] && say "" && say "Backup: $BACKUP_DIR"
say ""
