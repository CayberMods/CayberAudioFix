<div align="center"> 
   
   **English** | [Bahasa Indonesia](TROUBLESHOOTING.id.md) 
</div>

# Troubleshooting — CayberAudioFix

## Before starting

Run:

```bash
./diagnose.sh
```

Note:

- whether the `chtrt5650` sound card is detected;
- the `dsp_driver` value (must be `2` after the fix);
- whether `snd_soc_sst_cht_bsw_rt5645` is in `lsmod`;
- the default sink in PipeWire.

## No sound after reboot

1. Check the card:

   ```bash
   cat /proc/asound/cards
   aplay -l
   ```

2. Check that the mixer is not muted:

   ```bash
   alsamixer -c 1
   ```

3. Check PipeWire:

   ```bash
   systemctl --user status pipewire wireplumber pipewire-pulse
   pactl info
   pactl list short sinks
   ```

4. Try restarting user audio:

   ```bash
   systemctl --user restart pipewire wireplumber pipewire-pulse
   ```

5. If it remains silent, revert first:

   ```bash
   sudo ./uninstall.sh
   sudo reboot
   ```

## Audio still hangs

1. Make sure the fix is actually active:

   ```bash
   cat /sys/module/snd_intel_dspcfg/parameters/dsp_driver   # must be 2
   lsmod | grep snd_soc_sst_cht_bsw_rt5645
   ```

2. Check if SOF is still taking over:

   ```bash
   lsmod | grep sof
   journalctl -k -b | grep -iE 'sof|sst|rt5645|hw_ptr'
   ```

3. Check for other overrides:

   ```bash
   grep -Rns 'dsp_driver' /etc/modprobe.d/
   ```

   If another file writes `dsp_driver=3`, remove it or match it.

4. Make sure you have rebooted (not just restarted PipeWire).

5. If it still hangs, try power-save:

   ```bash
   sudo ./install.sh --with-power-save
   sudo reboot
   ```

## No HDMI sound

1. Check if HDMI is detected:

   ```bash
   aplay -l
   pactl list short sinks
   ```

2. Try installing the HDMI jack retask:

   ```bash
   sudo ./install.sh --with-hdmi
   sudo reboot
   ```

3. If you previously had another `snd-hda-intel` patch, the installer will
   skip the HDMI retask. Check:

   ```bash
   grep -Rns 'snd-hda-intel.*patch' /etc/modprobe.d/
   ```

4. If HDMI actually breaks after the retask, remove the file
   `/etc/modprobe.d/cayber-hdmi-jack-retask.conf` and reboot.

## Pops / crackling / delayed audio

Try:

```bash
sudo ./install.sh --with-power-save
sudo reboot
```

Check:

```bash
cat /sys/module/snd_hda_intel/parameters/power_save   # must be 0
```

## Headphones do not switch automatically

In this setup, the headphone jack is generally handled automatically by
UCM/PipeWire. Check:

```bash
wpctl status
pactl list short sinks
```

If a separate sink appears, select it manually:

```bash
wpctl set-default <ID>
```

Or use `pavucontrol` → **Output Devices** tab.

> The old `headphone-switch.sh` script with hardcoded node IDs (54/55) **is not
> included** because PipeWire node IDs are not stable and `/proc/asound/card1/codec#0`
> does not always exist on ASoC drivers.

## Want to revert to SOF

```bash
sudo ./uninstall.sh
sudo reboot
```

Or edit manually:

```bash
sudo sed -i 's/dsp_driver=2/dsp_driver=3/' /etc/modprobe.d/cayber-audio-sst-fix.conf
sudo reboot
```

## Secure Boot

This fix only consists of module parameters and a firmware patch file for `snd-hda-intel`.
It does not load unsigned kernel modules, so there is no need to disable Secure Boot.

## Distro differences

| Distro | Update initramfs |
|---|---|
| Debian / Ubuntu / Mint | `sudo update-initramfs -u` |
| Fedora / RHEL | `sudo dracut -f` |
| Arch / Manjaro | `sudo mkinitcpio -P` |

For audio modules, updating initramfs is not strictly mandatory, but
it is recommended so the module load order remains consistent.

## Useful logs when reporting

```bash
./diagnose.sh
journalctl -k -b > /tmp/kernel.log
pactl info > /tmp/pulse.log
lsmod > /tmp/lsmod.log
```

Also include your laptop model, distro, and kernel when creating an issue.
