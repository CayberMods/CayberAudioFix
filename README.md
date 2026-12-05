**English** | [Bahasa Indonesia](README.id.md)

[English](README.md) | **Bahasa Indonesia**

# CayberAudioFix

<p align="center">
  <img src="screenshots/banner.png" alt="CayberAudioFix — Intel Cherry Trail + Realtek RT5645 audio rescue" width="100%">
</p>

<p align="center">
  <b>Fix audio hangs for Intel Cherry Trail + Realtek RT5645/RT5650</b><br>
  Google Kefka / Chromebook conversion · Linux Mint / Ubuntu · PipeWire
</p>

<p align="center">
  <img alt="platform" src="https://img.shields.io/badge/platform-Linux-informational">
  <img alt="hardware" src="https://img.shields.io/badge/hardware-CHT%20%2B%20RT5645-purple">
  <img alt="driver" src="https://img.shields.io/badge/driver-SST%20legacy-blueviolet">
  <img alt="license" src="https://img.shields.io/badge/license-MIT-blue">
</p>

---

## Problem

On **Google Kefka** laptops (Chromebook conversion, Intel Celeron N3060 / Cherry Trail,
Realtek RT5645/RT5650), audio can **hang** after a period of playback.

Typical symptoms:

- sound suddenly stops, even though the app is still "playing";
- `hw_ptr` in ALSA freezes;
- restarting PipeWire / WirePlumber sometimes fixes it temporarily;
- happens again after a few minutes, especially when switching tracks or playing multiple sounds.

The cause lies in the combination of **SOF (Sound Open Firmware) + BYT/CHT platforms**.
SOF for BYT/CHT has entered **maintenance mode** (SOF v2.2 is the final release),
and on some devices, the DSP firmware hangs during playback.

## Solution

Force the kernel to use the **legacy SST** driver (`dsp_driver=2`) instead of SOF
(`dsp_driver=3`):

```ini
options snd-intel-dspcfg dsp_driver=2
```

This is not a kernel downgrade, not a firmware replacement, and not a GRUB hack.
Just a single file in `/etc/modprobe.d/`, then reboot. Easy to revert.

## Tested on

| Component | Details |
|---|---|
| Device | Google Kefka (Chromebook conversion) |
| BIOS | MrChromebox-2509.4 |
| CPU | Intel Celeron N3060 (Cherry Trail) |
| Audio | Realtek RT5645/RT5650 (`chtrt5650`) |
| OS | Linux Mint 22.2 (Ubuntu 24.04 base) |
| Kernel | 6.14.0-29-generic |
| Audio server | PipeWire 1.0.5 + WirePlumber |

> May work on other devices with the Intel BYT/CHT + RT5645/RT5650 combination.
> Use `--force` only if you are sure about your hardware.

## Quick start

```bash
git clone https://github.com/CayberMods/CayberAudioFix.git
cd CayberAudioFix

sudo ./install.sh          # main fix (legacy SST)
# or full:
sudo ./install.sh --all    # + power-save + HDMI jack retask

sudo reboot
```

After rebooting, check the result:

```bash
./diagnose.sh
```

## What gets installed?

| File | Required? | Function |
|---|---|---|
| `/etc/modprobe.d/cayber-audio-sst-fix.conf` | ✅ | Force `dsp_driver=2` (legacy SST) |
| `/etc/modprobe.d/cayber-audio-power-save.conf` | optional | `power_save=0` to reduce pops/hangs |
| `/etc/modprobe.d/cayber-hdmi-jack-retask.conf` | optional | HDMI/DP pin patch |
| `/lib/firmware/cayber-hdmi-jack-retask.fw` | optional | Firmware patch for HDMI retask |

All files are prefixed with `cayber-` so they do not overwrite other configs.
Existing files that differ will be backed up to
`/var/backups/cayber-audio-fix/`.

## Installer options

| Option | Meaning |
|---|---|
| `--yes` | non-interactive |
| `--dry-run` | show plan without writing |
| `--all` | SST + power-save + HDMI |
| `--with-power-save` | add power-save |
| `--with-hdmi` | add HDMI jack retask |
| `--force` | force on undetected hardware |
| `--destdir DIR` | install to an alternative root (for testing) |

## Verification

```bash
cat /sys/module/snd_intel_dspcfg/parameters/dsp_driver
# should be: 2

lsmod | grep snd_soc_sst_cht_bsw_rt5645
cat /proc/asound/cards
```

`diagnose.sh` displays all the info above plus PipeWire status and
a summary of whether the fix is currently active.

## Manual install

If you prefer not to use the installer:

```bash
sudo install -m 644 files/cayber-audio-sst-fix.conf /etc/modprobe.d/
sudo update-initramfs -u    # Debian/Ubuntu
# Fedora: sudo dracut -f
# Arch:   sudo mkinitcpio -P
sudo reboot
```

For HDMI retask, also copy:

```bash
sudo install -m 644 files/cayber-hdmi-jack-retask.conf /etc/modprobe.d/
sudo install -m 644 firmware/cayber-hdmi-jack-retask.fw /lib/firmware/
```

## Uninstall

```bash
sudo ./uninstall.sh
sudo reboot
```

If you want to remove backups as well:

```bash
sudo ./uninstall.sh --purge
```

## Troubleshooting

| Symptom | Solution |
|---|---|
| No sound after reboot | Check `aplay -l`; ensure the `chtrt5650` card exists; run `./diagnose.sh` |
| Still hangs | Ensure `dsp_driver=2`; check `journalctl -k -b \| grep -i sof` |
| No HDMI sound | Try `sudo ./install.sh --with-hdmi`; check `aplay -l` |
| Pops / crackling | Try `sudo ./install.sh --with-power-save` |
| Headphones don't switch | Usually automatic via UCM/PipeWire; check `wpctl status` or `pavucontrol` |
| Want to revert to SOF | `sudo ./uninstall.sh`, or change to `dsp_driver=3`, then reboot |

Details: [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md)

## Technical brief

- `dsp_driver` values: `0=auto`, `1=HDA`, `2=SST`, `3=SOF`, `4=AVS`.
- `snd_soc_sst_cht_bsw_rt5645` = legacy SST driver for CHT + RT5645.
- `snd_sof_acpi_intel_byt` = SOF driver for BYT/CHT.
- `hda-jack-retask.fw` = pin config patch for Intel HDMI codec `0x80862883`.

More in-depth explanation: [`docs/TECHNICAL.md`](docs/TECHNICAL.md)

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

## License

MIT © [CayberMods](https://github.com/CayberMods) 2026.

Created because this laptop's audio used to be frustrating.
Hope it helps other Kefka / CHT Chromebook owners.
