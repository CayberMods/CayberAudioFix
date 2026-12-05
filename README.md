CayberAudioFix

<p align="center">
  <img src="screenshots/banner.png" alt="CayberAudioFix — Intel Cherry Trail + Realtek RT5645 audio rescue" width="100%">
</p><p align="center">
  <b>Audio hang fix for Intel Cherry Trail + Realtek RT5645/RT5650</b><br>
  Google Kefka / Chromebook conversion · Linux Mint / Ubuntu · PipeWire
</p><p align="center">
  <img alt="platform" src="https://img.shields.io/badge/platform-Linux-informational">
  <img alt="hardware" src="https://img.shields.io/badge/hardware-CHT%20%2B%20RT5645-purple">
  <img alt="driver" src="https://img.shields.io/badge/driver-SST%20legacy-blueviolet">
  <img alt="license" src="https://img.shields.io/badge/license-MIT-blue">
</p>---

The Problem

On Google Kefka laptops (Chromebook conversions with Intel Celeron N3060 / Cherry Trail and Realtek RT5645/RT5650), audio playback may freeze after running for some time.

Typical symptoms include:

- Audio suddenly stops, while the application still shows that playback is active.
- The ALSA "hw_ptr" becomes stuck.
- Restarting PipeWire / WirePlumber sometimes temporarily restores audio.
- The issue reappears after a few minutes, especially when switching tracks or playing multiple audio streams.

The issue is related to the combination of SOF (Sound Open Firmware) and the BYT/CHT platform.

SOF support for BYT/CHT is now in maintenance mode (SOF v2.2 was the final release), and on certain devices, the DSP firmware may hang during playback.

The Solution

Force the kernel to use the legacy SST driver ("dsp_driver=2") instead of SOF ("dsp_driver=3"):

options snd-intel-dspcfg dsp_driver=2

This does not require a kernel downgrade, firmware replacement, or GRUB modification.

Simply add one configuration file under "/etc/modprobe.d/" and reboot. The change can easily be reverted.

Tested On

Component| Details
Device| Google Kefka (Chromebook conversion)
BIOS| MrChromebox-2509.4
CPU| Intel Celeron N3060 (Cherry Trail)
Audio| Realtek RT5645/RT5650 ("chtrt5650")
OS| Linux Mint 22.2 (Ubuntu 24.04 base)
Kernel| 6.14.0-29-generic
Audio Server| PipeWire 1.0.5 + WirePlumber

«This may also work on other devices using Intel BYT/CHT + RT5645/RT5650 hardware.
Only use "--force" if you are certain about your hardware configuration.»

Quick Start

git clone https://github.com/CayberMods/CayberAudioFix.git
cd CayberAudioFix

sudo ./install.sh          # Core fix (legacy SST)
# Or install everything:
sudo ./install.sh --all    # + power-save + HDMI jack retask

sudo reboot

After rebooting, verify the result:

./diagnose.sh

What Gets Installed?

File| Required?| Purpose
"/etc/modprobe.d/cayber-audio-sst-fix.conf"| ✅| Forces "dsp_driver=2" (legacy SST)
"/etc/modprobe.d/cayber-audio-power-save.conf"| Optional| Sets "power_save=0" to help reduce audio pops/hangs
"/etc/modprobe.d/cayber-hdmi-jack-retask.conf"| Optional| HDMI/DP pin retasking patch
"/lib/firmware/cayber-hdmi-jack-retask.fw"| Optional| Firmware patch for HDMI retasking

All files use the "cayber-" prefix to avoid overwriting existing configurations.

Existing files with different contents are backed up to:

"/var/backups/cayber-audio-fix/"

Installer Options

Option| Description
"--yes"| Run non-interactively
"--dry-run"| Display the installation plan without making changes
"--all"| Install SST + power-save + HDMI components
"--with-power-save"| Enable the additional power-save configuration
"--with-hdmi"| Install the HDMI jack retasking patch
"--force"| Force installation on hardware that was not automatically detected
"--destdir DIR"| Install to an alternative root directory (for testing)

Verification

cat /sys/module/snd_intel_dspcfg/parameters/dsp_driver
# Expected output: 2

lsmod | grep snd_soc_sst_cht_bsw_rt5645
cat /proc/asound/cards

"diagnose.sh" displays all the information above, along with PipeWire status and an overall assessment of whether the fix is currently active.

Manual Installation

If you prefer not to use the installer, you can install the configuration manually:

sudo install -m 644 files/cayber-audio-sst-fix.conf /etc/modprobe.d/
sudo update-initramfs -u    # Debian/Ubuntu
# Fedora: sudo dracut -f
# Arch:   sudo mkinitcpio -P
sudo reboot

For HDMI retasking, also copy the following files:

sudo install -m 644 files/cayber-hdmi-jack-retask.conf /etc/modprobe.d/
sudo install -m 644 firmware/cayber-hdmi-jack-retask.fw /lib/firmware/

Uninstallation

sudo ./uninstall.sh
sudo reboot

To also remove the backups:

sudo ./uninstall.sh --purge

Troubleshooting

Symptom| Solution
No audio after reboot| Check "aplay -l"; make sure the "chtrt5650" card is detected; run "./diagnose.sh"
Audio still hangs| Make sure "dsp_driver=2" is active; check "journalctl -k -b | grep -i sof"
No HDMI audio| Try "sudo ./install.sh --with-hdmi"; check "aplay -l"
Audio pops or crackles| Try "sudo ./install.sh --with-power-save"
Headphones do not switch automatically| This is usually handled by UCM/PipeWire; check "wpctl status" or "pavucontrol"
Want to switch back to SOF| Run "sudo ./uninstall.sh", or change the setting to "dsp_driver=3", then reboot

For more details, see ""docs/TROUBLESHOOTING.md"" (docs/TROUBLESHOOTING.md).

Technical Overview

- "dsp_driver" values: "0=auto", "1=HDA", "2=SST", "3=SOF", "4=AVS".
- "snd_soc_sst_cht_bsw_rt5645" = Legacy SST driver for CHT + RT5645.
- "snd_sof_acpi_intel_byt" = SOF driver for BYT/CHT.
- "hda-jack-retask.fw" = Pin configuration patch for the Intel HDMI codec "0x80862883".

For a more detailed explanation, see ""docs/TECHNICAL.md"" (docs/TECHNICAL.md).

License

MIT © "CayberMods" (https://github.com/CayberMods) 2026.

Built because audio issues on this laptop became frustrating to deal with.

Hopefully, this project helps other Google Kefka and Intel CHT Chromebook users get their audio working reliably again.