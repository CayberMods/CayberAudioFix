# Teknis — CayberAudioFix

Dokumen ini menjelaskan kenapa fix-nya berupa satu baris `modprobe` dan apa
yang sebenarnya terjadi di kernel.

## 1. Dua driver untuk audio Intel

Di platform Intel Cherry Trail (BYT/CHT), ada dua jalur driver yang bisa
menangani DSP audio:

| Driver | Module | Keterangan |
|---|---|---|
| **SST legacy** | `snd_intel_sst_acpi`, `snd_soc_sst_cht_bsw_rt5645` | Driver lama, sederhana, stabil |
| **SOF** | `snd_sof_acpi_intel_byt`, `snd_sof` | Driver modern, firmware DSP terpisah |

Kernel memilih salah satunya lewat parameter `dsp_driver` pada module
`snd-intel-dspcfg`:

| Nilai | Arti |
|---|---|
| `0` | auto (default kernel) |
| `1` | paksa HDA |
| `2` | paksa SST legacy |
| `3` | paksa SOF |
| `4` | paksa AVS |

Cek nilai yang sedang dipakai:

```bash
cat /sys/module/snd_intel_dspcfg/parameters/dsp_driver
```

## 2. Kenapa SOF bermasalah di BYT/CHT?

SOF untuk BYT/CHT sudah **maintenance mode**. Rilis terakhirnya adalah
SOF v2.2. Di sebagian device (termasuk Google Kefka dengan RT5645/RT5650),
firmware DSP bisa hang saat playback. Gejala di kernel:

- `hw_ptr` ALSA membeku;
- aplikasi tetap “playing” tapi tidak ada suara;
- restart PipeWire kadang membantu sementara;
- muncul lagi setelah beberapa menit.

Karena SOF BYT/CHT tidak lagi aktif dikembangkan, solusi paling praktis
adalah kembali ke driver SST legacy yang sudah terbukti stabil di hardware ini.

## 3. Apa yang dilakukan fix ini?

File:

```ini
# /etc/modprobe.d/cayber-audio-sst-fix.conf
options snd-intel-dspcfg dsp_driver=2
```

Saat boot, `modprobe` membaca file di `/etc/modprobe.d/` dan menerapkan
parameter ke module `snd-intel-dspcfg`. Module itu lalu memilih SST legacy
sebelum SOF sempat mengambil alih.

Tidak ada firmware yang diganti. Tidak ada kernel yang di-downgrade.
Kalau ingin kembali, cukup hapus file atau ubah ke `dsp_driver=3`, lalu reboot.

## 4. Urutan pembacaan modprobe.d

`modprobe` membaca file di `/etc/modprobe.d/` secara **alfabetis**.
Kalau ada beberapa file yang mengatur parameter yang sama, nilai dari file
yang dibaca **terakhir** yang menang.

Karena itu:

- File CayberAudioFix memakai prefix `cayber-`.
- Kalau kamu punya file lain yang juga mengatur `dsp_driver`, pastikan nilainya
  tidak bentrok.
- Installer akan menampilkan peringatan kalau menemukan override lain.

Cek semua override:

```bash
grep -Rns 'dsp_driver' /etc/modprobe.d/
```

## 5. Power save (opsional)

File `cayber-audio-power-save.conf` berisi:

```ini
options snd_hda_intel power_save=0
```

Ini mematikan power saving HDA. Di beberapa device, power saving bisa
menyebabkan pop, klik, atau audio terlambat bangun. Untuk ASoC/CHT, efeknya
tidak selalu besar, tapi aman dicoba kalau ada masalah pop/kresek.

Cek nilai aktif:

```bash
cat /sys/module/snd_hda_intel/parameters/power_save
```

## 6. HDMI jack retask (opsional)

File `cayber-hdmi-jack-retask.conf` memakai parameter `patch=` pada
`snd-hda-intel`:

```ini
options snd-hda-intel patch=cayber-hdmi-jack-retask.fw,cayber-hdmi-jack-retask.fw,cayber-hdmi-jack-retask.fw,cayber-hdmi-jack-retask.fw
```

Firmware `cayber-hdmi-jack-retask.fw` berisi patch pin config untuk codec
Intel HDMI `0x80862883`:

```ini
[codec]
0x80862883 0x80860101 2

[pincfg]
0x05 0x18560070
0x06 0x18560070
0x07 0x18560070
```

Tujuannya agar pin HDMI/DP dikenali dengan benar oleh driver HDA Intel.
Ini **tidak diperlukan** kalau HDMI audio sudah normal, dan bisa konflik
dengan patch `snd-hda-intel` lain. Karena itu installer melewatinya kalau
sudah ada patch lain.

## 7. Verifikasi setelah reboot

```bash
# 1. Parameter driver
cat /sys/module/snd_intel_dspcfg/parameters/dsp_driver
# output: 2

# 2. Module legacy
lsmod | grep snd_soc_sst_cht_bsw_rt5645

# 3. Sound card
cat /proc/asound/cards
# harus ada: chtrt5650

# 4. PipeWire
pactl info
pactl list short sinks
```

`./diagnose.sh` merangkum semuanya.

## 8. Referensi

- Kernel documentation — Sound Open Firmware:
  <https://www.kernel.org/doc/html/latest/sound/soc/sof/index.html>
- SOF project:
  <https://github.com/thesofproject/sof>
- ALSA UCM:
  <https://github.com/alsa-project/alsa-ucm-conf>
- MrChromebox firmware (untuk konteks Chromebook conversion):
  <https://github.com/MrChromebox/firmware>

Catatan: tautan bisa berubah. Yang penting adalah parameter kernel
`snd-intel-dspcfg.dsp_driver=2` dan module `snd_soc_sst_cht_bsw_rt5645`.
