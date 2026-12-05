# CayberAudioFix

<p align="center">
  <img src="screenshots/banner.png" alt="CayberAudioFix — Intel Cherry Trail + Realtek RT5645 audio rescue" width="100%">
</p>

<p align="center">
  <b>Fix audio hang untuk Intel Cherry Trail + Realtek RT5645/RT5650</b><br>
  Google Kefka / Chromebook conversion · Linux Mint / Ubuntu · PipeWire
</p>

<p align="center">
  <img alt="platform" src="https://img.shields.io/badge/platform-Linux-informational">
  <img alt="hardware" src="https://img.shields.io/badge/hardware-CHT%20%2B%20RT5645-purple">
  <img alt="driver" src="https://img.shields.io/badge/driver-SST%20legacy-blueviolet">
  <img alt="license" src="https://img.shields.io/badge/license-MIT-blue">
</p>

---

## Masalah

Di laptop **Google Kefka** (Chromebook conversion, Intel Celeron N3060 / Cherry Trail,
Realtek RT5645/RT5650), audio bisa **hang** setelah beberapa saat playback.

Gejalanya khas:

- suara tiba-tiba berhenti, tapi aplikasi masih “playing”;
- `hw_ptr` di ALSA membeku;
- restart PipeWire / WirePlumber kadang menyembuhkan sementara;
- muncul lagi setelah beberapa menit, terutama saat lagu pindah atau banyak suara.

Penyebabnya ada di kombinasi **SOF (Sound Open Firmware) + platform BYT/CHT**.
SOF untuk BYT/CHT sudah masuk **maintenance mode** (SOF v2.2 adalah rilis terakhir),
dan di sebagian device firmware DSP-nya hang saat playback.

## Solusi

Paksa kernel memakai driver **SST legacy** (`dsp_driver=2`) alih-alih SOF
(`dsp_driver=3`):

```ini
options snd-intel-dspcfg dsp_driver=2
```

Ini bukan downgrade kernel, bukan ganti firmware, dan bukan hack GRUB.
Cukup satu file di `/etc/modprobe.d/`, lalu reboot. Mudah dibatalkan.

## Tested on

| Komponen | Detail |
|---|---|
| Device | Google Kefka (Chromebook conversion) |
| BIOS | MrChromebox-2509.4 |
| CPU | Intel Celeron N3060 (Cherry Trail) |
| Audio | Realtek RT5645/RT5650 (`chtrt5650`) |
| OS | Linux Mint 22.2 (Ubuntu 24.04 base) |
| Kernel | 6.14.0-29-generic |
| Audio server | PipeWire 1.0.5 + WirePlumber |

> Mungkin berhasil di device lain dengan kombinasi Intel BYT/CHT + RT5645/RT5650.
> Gunakan `--force` hanya kalau kamu yakin dengan hardware-mu.

## Quick start

```bash
git clone https://github.com/CayberMods/CayberAudioFix.git
cd CayberAudioFix

sudo ./install.sh          # fix utama (SST legacy)
# atau lengkap:
sudo ./install.sh --all    # + power-save + HDMI jack retask

sudo reboot
```

Setelah reboot, cek hasilnya:

```bash
./diagnose.sh
```

## Apa yang dipasang?

| File | Wajib? | Fungsi |
|---|---|---|
| `/etc/modprobe.d/cayber-audio-sst-fix.conf` | ✅ | Paksa `dsp_driver=2` (SST legacy) |
| `/etc/modprobe.d/cayber-audio-power-save.conf` | opsional | `power_save=0` untuk mengurangi pop/hang |
| `/etc/modprobe.d/cayber-hdmi-jack-retask.conf` | opsional | Patch pin HDMI/DP |
| `/lib/firmware/cayber-hdmi-jack-retask.fw` | opsional | Firmware patch untuk HDMI retask |

Semua file diberi prefix `cayber-` supaya tidak menimpa config lain.
File yang sudah ada dan berbeda akan di-backup ke
`/var/backups/cayber-audio-fix/`.

## Opsi installer

| Opsi | Arti |
|---|---|
| `--yes` | non-interaktif |
| `--dry-run` | tampilkan rencana, tidak menulis |
| `--all` | SST + power-save + HDMI |
| `--with-power-save` | tambah power-save |
| `--with-hdmi` | tambah HDMI jack retask |
| `--force` | paksa di hardware yang tidak terdeteksi |
| `--destdir DIR` | pasang ke root alternatif (untuk testing) |

## Verifikasi

```bash
cat /sys/module/snd_intel_dspcfg/parameters/dsp_driver
# harus: 2

lsmod | grep snd_soc_sst_cht_bsw_rt5645
cat /proc/asound/cards
```

`diagnose.sh` menampilkan semua info di atas plus status PipeWire dan
kesimpulan apakah fix sedang aktif.

## Manual install

Kalau tidak mau memakai installer:

```bash
sudo install -m 644 files/cayber-audio-sst-fix.conf /etc/modprobe.d/
sudo update-initramfs -u    # Debian/Ubuntu
# Fedora: sudo dracut -f
# Arch:   sudo mkinitcpio -P
sudo reboot
```

Untuk HDMI retask, salin juga:

```bash
sudo install -m 644 files/cayber-hdmi-jack-retask.conf /etc/modprobe.d/
sudo install -m 644 firmware/cayber-hdmi-jack-retask.fw /lib/firmware/
```

## Uninstall

```bash
sudo ./uninstall.sh
sudo reboot
```

Kalau ingin menghapus backup juga:

```bash
sudo ./uninstall.sh --purge
```

## Troubleshooting

| Gejala | Solusi |
|---|---|
| Tidak ada suara setelah reboot | Cek `aplay -l`; pastikan card `chtrt5650` ada; jalankan `./diagnose.sh` |
| Masih hang | Pastikan `dsp_driver=2`; cek `journalctl -k -b \| grep -i sof` |
| HDMI tidak ada suara | Coba `sudo ./install.sh --with-hdmi`; cek `aplay -l` |
| Pop / kresek | Coba `sudo ./install.sh --with-power-save` |
| Headphone tidak pindah | Biasanya otomatis via UCM/PipeWire; cek `wpctl status` atau `pavucontrol` |
| Ingin kembali ke SOF | `sudo ./uninstall.sh`, atau ubah ke `dsp_driver=3`, lalu reboot |

Detail: [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md)

## Teknis singkat

- `dsp_driver` values: `0=auto`, `1=HDA`, `2=SST`, `3=SOF`, `4=AVS`.
- `snd_soc_sst_cht_bsw_rt5645` = driver SST legacy untuk CHT + RT5645.
- `snd_sof_acpi_intel_byt` = driver SOF untuk BYT/CHT.
- `hda-jack-retask.fw` = patch pin config untuk codec Intel HDMI `0x80862883`.

Penjelasan lebih dalam: [`docs/TECHNICAL.md`](docs/TECHNICAL.md)

## English quick start

CayberAudioFix stops audio hangs on Intel Cherry Trail + Realtek RT5645/RT5650
laptops (tested on Google Kefka) by forcing the legacy SST driver instead of SOF.

```bash
git clone https://github.com/CayberMods/CayberAudioFix.git
cd CayberAudioFix
sudo ./install.sh        # core fix
# or: sudo ./install.sh --all
sudo reboot
./diagnose.sh
```

Revert with `sudo ./uninstall.sh`.

## Lisensi

MIT © [CayberMods](https://github.com/CayberMods) 2026.

Dibuat karena audio laptop ini sempat bikin frustrasi.
Semoga membantu pemilik Kefka / Chromebook CHT lainnya.
