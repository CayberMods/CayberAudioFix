#!/usr/bin/env bash
#
#  CayberAudioFix — diagnose
#  Menampilkan kondisi audio, driver, dan konfigurasi yang relevan.
#
#  Tidak perlu root. Beberapa bagian (journal/dmesg) mungkin kosong
#  kalau user tidak punya izin baca log.
#
set -uo pipefail

APP="CayberAudioFix"

if [ -t 1 ]; then
    C_R=$'\e[0m'; C_B=$'\e[1m'; C_P=$'\e[35m'; C_G=$'\e[32m'
    C_Y=$'\e[33m'; C_RD=$'\e[31m'; C_D=$'\e[2m'
else
    C_R=''; C_B=''; C_P=''; C_G=''; C_Y=''; C_RD=''; C_D=''
fi

say()  { printf '%s\n' "$*"; }
head_() { say ""; say "${C_P}${C_B}$*${C_R}"; }

say ""
say "${C_P}${C_B}$APP — diagnose${C_R}"
say "${C_D}$(date)${C_R}"

head_ "Hardware"
for f in sys_vendor product_name product_version board_vendor board_name bios_version bios_date; do
    printf '  %-14s: %s\n' "$f" "$(cat "/sys/class/dmi/id/$f" 2>/dev/null || echo '?')"
done

head_ "OS / kernel"
grep -E '^(PRETTY_NAME|VERSION_ID)=' /etc/os-release 2>/dev/null | sed 's/^/  /' || true
say "  $(uname -a)"

head_ "Sound cards"
if [ -r /proc/asound/cards ]; then
    sed 's/^/  /' /proc/asound/cards
else
    say "  (tidak bisa baca /proc/asound/cards)"
fi

head_ "Playback devices"
if command -v aplay >/dev/null 2>&1; then
    aplay -l 2>/dev/null | sed 's/^/  /' || say "  (aplay gagal)"
else
    say "  aplay tidak terpasang"
fi

head_ "Driver & parameter"
DSP="$(cat /sys/module/snd_intel_dspcfg/parameters/dsp_driver 2>/dev/null || echo '?')"
POWER="$(cat /sys/module/snd_hda_intel/parameters/power_save 2>/dev/null || echo '?')"
printf '  %-18s: %s  %s\n' "dsp_driver" "$DSP" "(0=auto 1=HDA 2=SST 3=SOF 4=AVS)"
printf '  %-18s: %s\n' "hda power_save" "$POWER"

head_ "Module yang relevan"
LSMOD_OUT="$(lsmod 2>/dev/null || true)"
if [ -n "$LSMOD_OUT" ]; then
    grep -E 'snd_soc_sst_cht_bsw_rt5645|snd_sof|snd_intel_sst|snd_intel_dspcfg|snd_soc_rt5645|snd_hda_intel' <<< "$LSMOD_OUT" | sed 's/^/  /' || say "  (tidak ada)"
else
    say "  lsmod tidak tersedia"
fi

head_ "Override di /etc/modprobe.d"
if [ -d /etc/modprobe.d ]; then
    grep -RnsE 'dsp_driver|snd-hda-intel.*patch|power_save' /etc/modprobe.d 2>/dev/null | sed 's/^/  /' || say "  (tidak ada override)"
else
    say "  /etc/modprobe.d tidak ada"
fi

head_ "PipeWire / PulseAudio"
if command -v pactl >/dev/null 2>&1; then
    pactl info 2>/dev/null | grep -E 'Server Name|Default Sink|Default Source' | sed 's/^/  /' || say "  (pactl gagal)"
    say ""
    say "  Sinks:"
    pactl list short sinks 2>/dev/null | sed 's/^/    /' || true
else
    say "  pactl tidak terpasang"
fi

if command -v wpctl >/dev/null 2>&1; then
    head_ "wpctl (Audio)"
    wpctl status 2>/dev/null | sed -n '/Audio/,/Video/p' | head -40 | sed 's/^/  /' || true
fi

head_ "Log audio terakhir"
if command -v journalctl >/dev/null 2>&1; then
    journalctl -k -b --no-pager 2>/dev/null \
        | grep -iE 'sof|sst|rt5645|rt5650|hw_ptr|firmware' \
        | tail -20 | sed 's/^/  /' || say "  (tidak ada log yang cocok)"
else
    dmesg 2>/dev/null | grep -iE 'sof|sst|rt5645|hw_ptr' | tail -20 | sed 's/^/  /' || say "  (tidak ada log)"
fi

head_ "Kesimpulan"
LEGACY=0
SOF=0
grep -q '^snd_soc_sst_cht_bsw_rt5645' <<< "$LSMOD_OUT" && LEGACY=1
grep -q '^snd_sof_acpi_intel_byt' <<< "$LSMOD_OUT" && SOF=1

CARD_INFO="$(cat /proc/asound/cards 2>/dev/null || true)"
if grep -qiE 'chtrt5650|cht-bsw-rt5645' <<< "$CARD_INFO"; then
    say "  ${C_G}✓${C_R} Sound card CHT/RT5645 terdeteksi."
else
    say "  ${C_RD}✗${C_R} Sound card CHT/RT5645 tidak terdeteksi."
fi

case "$DSP" in
    2)
        if [ "$LEGACY" -eq 1 ]; then
            say "  ${C_G}✓${C_R} dsp_driver=2 (SST legacy) dan driver legacy aktif."
            say "     Ini kondisi yang diinginkan CayberAudioFix."
        else
            say "  ${C_Y}!${C_R} dsp_driver=2, tapi driver legacy belum terlihat di lsmod."
            say "     Coba reboot, lalu jalankan diagnose lagi."
        fi
        ;;
    3)
        say "  ${C_Y}!${C_R} dsp_driver=3 (SOF) sedang dipakai."
        say "     Kalau audio hang, jalankan: sudo ./install.sh"
        ;;
    0)
        if [ "$LEGACY" -eq 1 ]; then
            say "  ${C_G}✓${C_R} dsp_driver=auto, dan kernel memilih SST legacy."
        elif [ "$SOF" -eq 1 ]; then
            say "  ${C_Y}!${C_R} dsp_driver=auto, dan kernel memilih SOF."
            say "     Kalau audio hang, jalankan: sudo ./install.sh"
        else
            say "  ${C_Y}!${C_R} dsp_driver=auto, driver belum jelas."
        fi
        ;;
    *)
        say "  ${C_Y}!${C_R} dsp_driver=$DSP."
        ;;
esac

say ""
