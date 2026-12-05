# Troubleshooting — CayberAudioFix

## Sebelum mulai

Jalankan:

```bash
./diagnose.sh
```

Perhatikan:

- apakah sound card `chtrt5650` terdeteksi;
- nilai `dsp_driver` (harus `2` setelah fix);
- apakah `snd_soc_sst_cht_bsw_rt5645` ada di `lsmod`;
- sink default di PipeWire.

## Tidak ada suara setelah reboot

1. Cek card:

   ```bash
   cat /proc/asound/cards
   aplay -l
   ```

2. Cek mixer tidak mute:

   ```bash
   alsamixer -c 1
   ```

3. Cek PipeWire:

   ```bash
   systemctl --user status pipewire wireplumber pipewire-pulse
   pactl info
   pactl list short sinks
   ```

4. Coba restart audio user:

   ```bash
   systemctl --user restart pipewire wireplumber pipewire-pulse
   ```

5. Kalau tetap diam, revert dulu:

   ```bash
   sudo ./uninstall.sh
   sudo reboot
   ```

## Audio masih hang

1. Pastikan fix benar-benar aktif:

   ```bash
   cat /sys/module/snd_intel_dspcfg/parameters/dsp_driver   # harus 2
   lsmod | grep snd_soc_sst_cht_bsw_rt5645
   ```

2. Cek apakah masih ada SOF yang mengambil alih:

   ```bash
   lsmod | grep sof
   journalctl -k -b | grep -iE 'sof|sst|rt5645|hw_ptr'
   ```

3. Cek override lain:

   ```bash
   grep -Rns 'dsp_driver' /etc/modprobe.d/
   ```

   Kalau ada file lain yang menulis `dsp_driver=3`, hapus atau samakan.

4. Pastikan sudah reboot (bukan hanya restart PipeWire).

5. Kalau masih hang, coba power-save:

   ```bash
   sudo ./install.sh --with-power-save
   sudo reboot
   ```

## HDMI tidak ada suara

1. Cek apakah HDMI terdeteksi:

   ```bash
   aplay -l
   pactl list short sinks
   ```

2. Coba pasang HDMI jack retask:

   ```bash
   sudo ./install.sh --with-hdmi
   sudo reboot
   ```

3. Kalau sebelumnya sudah punya patch `snd-hda-intel` lain, installer akan
   melewati HDMI retask. Cek:

   ```bash
   grep -Rns 'snd-hda-intel.*patch' /etc/modprobe.d/
   ```

4. Kalau HDMI justru rusak setelah retask, hapus file
   `/etc/modprobe.d/cayber-hdmi-jack-retask.conf` dan reboot.

## Pop / kresek / audio telat

Coba:

```bash
sudo ./install.sh --with-power-save
sudo reboot
```

Cek:

```bash
cat /sys/module/snd_hda_intel/parameters/power_save   # harus 0
```

## Headphone tidak pindah otomatis

Di setup ini, jack headphone umumnya ditangani oleh UCM/PipeWire secara
otomatis. Cek:

```bash
wpctl status
pactl list short sinks
```

Kalau muncul sink terpisah, pilih manual:

```bash
wpctl set-default <ID>
```

Atau pakai `pavucontrol` → tab **Output Devices**.

> Script lama `headphone-switch.sh` dengan node ID hardcoded (54/55) **tidak
> disertakan** karena node ID PipeWire tidak stabil dan `/proc/asound/card1/codec#0`
> tidak selalu ada di driver ASoC.

## Ingin kembali ke SOF

```bash
sudo ./uninstall.sh
sudo reboot
```

Atau edit manual:

```bash
sudo sed -i 's/dsp_driver=2/dsp_driver=3/' /etc/modprobe.d/cayber-audio-sst-fix.conf
sudo reboot
```

## Secure Boot

Fix ini hanya parameter module dan file firmware patch untuk `snd-hda-intel`.
Tidak memuat module kernel unsigned, jadi tidak perlu mematikan Secure Boot.

## Perbedaan distro

| Distro | Update initramfs |
|---|---|
| Debian / Ubuntu / Mint | `sudo update-initramfs -u` |
| Fedora / RHEL | `sudo dracut -f` |
| Arch / Manjaro | `sudo mkinitcpio -P` |

Untuk module audio, update initramfs sebenarnya tidak selalu wajib, tapi
dianjurkan agar urutan module konsisten.

## Log yang berguna saat melapor

```bash
./diagnose.sh
journalctl -k -b > /tmp/kernel.log
pactl info > /tmp/pulse.log
lsmod > /tmp/lsmod.log
```

Sertakan juga model laptop, distro, dan kernel saat membuat issue.
