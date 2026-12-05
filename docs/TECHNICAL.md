<div align="center"> 
  
  **English** | [Bahasa Indonesia](TECHNICAL.id.md) </div>

# Technical — CayberAudioFix

This document explains why the fix consists of a single `modprobe` line and what
actually happens in the kernel.

## 1. Two drivers for Intel audio

On the Intel Cherry Trail (BYT/CHT) platform, there are two driver paths that can
handle the audio DSP:

| Driver | Module | Description |
|---|---|---|
| **Legacy SST** | `snd_intel_sst_acpi`, `snd_soc_sst_cht_bsw_rt5645` | Older, simple, stable driver |
| **SOF** | `snd_sof_acpi_intel_byt`, `snd_sof` | Modern driver, separate DSP firmware |

The kernel selects one of them via the `dsp_driver` parameter on the
`snd-intel-dspcfg` module:

| Value | Meaning |
|---|---|
| `0` | auto (kernel default) |
| `1` | force HDA |
| `2` | force legacy SST |
| `3` | force SOF |
| `4` | force AVS |

Check the currently active value:

```bash
cat /sys/module/snd_intel_dspcfg/parameters/dsp_driver
```

## 2. Why does SOF have issues on BYT/CHT?

SOF for BYT/CHT is in **maintenance mode**. Its final release is
SOF v2.2. On some devices (including Google Kefka with RT5645/RT5650),
the DSP firmware can hang during playback. Symptoms in the kernel:

- ALSA `hw_ptr` freezes;
- applications remain "playing" but there is no sound;
- restarting PipeWire sometimes helps temporarily;
- reoccurs after a few minutes.

Because SOF for BYT/CHT is no longer actively developed, the most practical solution
is to revert to the legacy SST driver, which is proven to be stable on this hardware.

## 3. What does this fix do?

File:

```ini
# /etc/modprobe.d/cayber-audio-sst-fix.conf
options snd-intel-dspcfg dsp_driver=2
```

At boot, `modprobe` reads files in `/etc/modprobe.d/` and applies the
parameter to the `snd-intel-dspcfg` module. That module then selects legacy SST
before SOF can take over.

No firmware is replaced. No kernel is downgraded.
To revert, simply delete the file or change it to `dsp_driver=3`, then reboot.

## 4. modprobe.d read order

`modprobe` reads files in `/etc/modprobe.d/` **alphabetically**.
If there are multiple files configuring the same parameter, the value from the file
read **last** wins.

Therefore:

- CayberAudioFix files use the `cayber-` prefix.
- If you have other files that also configure `dsp_driver`, make sure the values
  do not conflict.
- The installer will display a warning if it finds other overrides.

Check all overrides:

```bash
grep -Rns 'dsp_driver' /etc/modprobe.d/
```

## 5. Power save (optional)

The `cayber-audio-power-save.conf` file contains:

```ini
options snd_hda_intel power_save=0
```

This disables HDA power saving. On some devices, power saving can
cause pops, clicks, or delayed audio wake-up. For ASoC/CHT, the effect
is not always significant, but it is safe to try if you have pop/crackling issues.

Check the active value:

```bash
cat /sys/module/snd_hda_intel/parameters/power_save
```

## 6. HDMI jack retask (optional)

The `cayber-hdmi-jack-retask.conf` file uses the `patch=` parameter on
`snd-hda-intel`:

```ini
options snd-hda-intel patch=cayber-hdmi-jack-retask.fw,cayber-hdmi-jack-retask.fw,cayber-hdmi-jack-retask.fw,cayber-hdmi-jack-retask.fw
```

The `cayber-hdmi-jack-retask.fw` firmware contains a pin config patch for the
Intel HDMI codec `0x80862883`:

```ini
[codec]
0x80862883 0x80860101 2

[pincfg]
0x05 0x18560070
0x06 0x18560070
0x07 0x18560070
```

The goal is for HDMI/DP pins to be properly recognized by the Intel HDA driver.
This is **not required** if HDMI audio is already working normally, and may conflict
with other `snd-hda-intel` patches. Therefore, the installer skips it if
another patch already exists.

## 7. Verification after reboot

```bash
# 1. Driver parameter
cat /sys/module/snd_intel_dspcfg/parameters/dsp_driver
# output: 2

# 2. Legacy module
lsmod | grep snd_soc_sst_cht_bsw_rt5645

# 3. Sound card
cat /proc/asound/cards
# must contain: chtrt5650

# 4. PipeWire
pactl info
pactl list short sinks
```

`./diagnose.sh` summarizes everything.

## 8. References

- Kernel documentation — Sound Open Firmware:
  <https://www.kernel.org/doc/html/latest/sound/soc/sof/index.html>
- SOF project:
  <https://github.com/thesofproject/sof>
- ALSA UCM:
  <https://github.com/alsa-project/alsa-ucm-conf>
- MrChromebox firmware (for Chromebook conversion context):
  <https://github.com/MrChromebox/firmware>

Note: links may change. The important parts are the kernel parameter
`snd-intel-dspcfg.dsp_driver=2` and the module `snd_soc_sst_cht_bsw_rt5645`.
