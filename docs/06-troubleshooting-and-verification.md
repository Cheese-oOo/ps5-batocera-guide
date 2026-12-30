# Part 5 of 5 — Troubleshooting & System Health Verification

> [**← Part 4: Migrating an Existing Drive**](05-migrating-existing-userdata.md) · [**Guide Home**](../README.md) · [**🎯 Bonus: Sinden Lightgun Guide →**](bonus-sinden-lightgun-suite.md)

Use this diagnostic checklist after a fresh build, M.2 install, migration, or Butterfly offline upgrade — plus categorized fixes for common PS5 Batocera and Bonus Sinden Lightgun issues.

**In this chapter:** [1. SSH Health Check](#1-quick-health-check-script-run-over-ssh) · [2. Boot & Storage](#boot--storage-issues) · [Wi-Fi, Audio & Controllers](#wi-fi-audio--controllers) · [Offline Upgrades](#offline-upgrade--script-issues) · [Wine & Themes](#wine-arcade-pc--themes) · [🎯 Bonus: Sinden](#bonus-sinden-lightguns--crosshairs) · [3. Log Files](#3-useful-log-files-on-ps5-batocera)

---

## 1. Quick Health Check Script (Run Over SSH)

This read-only inspection block works cleanly in both Standard and USB-Free M.2 modes:

```sh
echo "=== OS & Kernel ==="
cat /usr/share/batocera/batocera.version
uname -r

echo "=== Mounts & Disk Usage ==="
for m in / /boot /userdata /run; do
    findmnt -no SOURCE,FSTYPE,TARGET,OPTIONS "$m" 2>/dev/null || echo "(local dir on /) $m"
done
df -h / /userdata

echo "=== PS5 Drivers (Wi-Fi, UVC, uinput) ==="
lsmod | grep -E 'moal|uvcvideo|videodev|uinput' || true
ip -br addr show mlan0 2>/dev/null || ip -br addr

echo "=== Sinden Lightguns ==="
ls -l /dev/video* /dev/ttyACM* 2>/dev/null || echo "(no Sinden hardware connected)"
ps aux | grep -i '[L]ightgunMono' || echo "(no LightgunMono running)"
batocera-guns 2>/dev/null || true

echo "=== PS5 Init Scripts ==="
ls -la /etc/init.d/S00ps5runexec /etc/init.d/S06ps5firmware /etc/init.d/S07ps5share /etc/init.d/S13ps5wifi /etc/init.d/S33ps5bt 2>/dev/null || true
```

---

## 2. Master Troubleshooting Table

### Boot & Storage Issues

| Symptom | Root Cause | Fix |
|---|---|---|
| **EmulationStation boots, zero games launch** | Butterfly's second squashfs `/boot/rufomaculata` wasn't extracted, so `/usr/lib/libretro/` and `mame` are missing | Rebuild with [`02-batocera-butterfly-ps5-sinden.patch`](../patches/02-batocera-butterfly-ps5-sinden.patch) or upgrade with `ps5-stage-butterfly-upgrade.sh` (extracts both `batocera.update` & `rufomaculata.update`) |
| **`/userdata` is only `256 MB` tmpfs** | `LABEL=boot` mounted at `/boot/efi` instead of `/boot`, or `#autoresize=true` conflicted with `S07ps5share` | Ensure `/etc/fstab` mounts `LABEL=boot` at `/boot`, keep `#autoresize=true` commented out, and check `/tmp/ps5-share-init.log` |
| **External Batocera SSD `SHARE` drive ignored or unmounted** | Stock `batocera-storage-manager` rejects `PARTLABEL=userdata` as Android or chokes on `/dev/nvme0n1p1[/batocera]` | Check `/var/log/batocera-storage.log`; apply the `batocera-storage-manager` fix from [`02-batocera-butterfly-ps5-sinden.patch`](../patches/02-batocera-butterfly-ps5-sinden.patch) |
| **Edited `/etc` or `/usr` file disappeared after PC habit** | Ran `batocera-save-overlay` unnecessarily | Never run `batocera-save-overlay` on PS5 Batocera — `/` is already a writable `ext4` partition |

### Wi-Fi, Audio & Controllers

| Symptom | Root Cause | Fix |
|---|---|---|
| **Wi-Fi doesn't persist or doesn't connect on boot** | PS5's IW620 (`moal`) creates `mlan0` (not `wlan0`) ~12–15s into boot; stock `S08connman` only waits 15s for `wlan`, and `S65values4boot` fails remounting `/boot` in USB-free M.2 mode | Verify `S08connman` has `(wlan\|mlan)` + 25s timeout, `S65values4boot` guards `/boot` remounts, and `S13ps5wifi` is installed (`+x`) |
| **No HDMI audio after migrating a PC `batocera.conf`** | PC PCI address left in `audio.profile=output:hdmi-surround@alsa_card.pci-...` | Comment out `audio.profile=...pci-...` in `/userdata/system/batocera.conf` and reboot |
| **DualSense controller can't exit RetroArch (`Hotkey + Start`)** | Butterfly v45 moved libretro launcher from `configgen` to `batocera_launch_libretro/emulator.py` | Confirm `/usr/lib/python3.*/site-packages/batocera_launch_libretro/emulator.py` contains the `PS5: map HOTKEY combos to gamepad` patch |

### Offline Upgrade & Script Issues

| Symptom | Root Cause | Fix |
|---|---|---|
| **`ps5-m2-install: command not found`** | `/usr/local/sbin` is omitted from default non-login `$PATH` | Run with full path: `/usr/local/sbin/ps5-m2-install` |
| **USB boots slowly or misses `/userdata` during offline upgrade** | `batocera-boot.conf.usb` still had an unplugged external drive `sharedevice=DEV ...` | Run `ps5-prep-usb-upgrade.sh` (or set `sharedevice=INTERNAL` in `/boot/batocera-boot.conf.usb`) before rebooting onto USB |
| **Syntax check fails on `/etc/init.d/S08connman` with `sh -n`** | `S08connman` uses `#!/bin/bash` and bash process substitution `< <(...)` | Always check `S08connman` with **`bash -n`**, not `sh -n` |

### Wine, Arcade PC & Themes

| Symptom | Root Cause | Fix |
|---|---|---|
| ***The House of the Dead: Remake* (`arcadepc`) freezes on a dark *"Play to Start"* screen** | `wine-9.22-amd64` + AMD Oberon RADV + v45 `ntsync` stalls Unity 2020.3's Media Foundation `MainMenuMovieController`; Arcade Mod expects `KEY_1`/`KEY_2` Start | Add `arcadepc["The House of the Dead Remake.wsquashfs"].wine-runner=wine-proton-10.0-3-amd64` in `/userdata/system/batocera.conf` and copy `The House of the Dead Remake.wsquashfs.keys` from [`Cheese-oOo/lgl-batocera-toolkit`](https://github.com/Cheese-oOo/lgl-batocera-toolkit/tree/main/upgrade-toolkit/keys) into `/userdata/roms/arcadepc/` |
| **Custom `/userdata/themes/es-theme-carbon` ignored by EmulationStation** | Batocera's `ThemeData::getThemeSets()` scans `/userdata/themes` before `/usr/share/emulationstation/themes` and overwrites identical folder names with the built-in theme | Rename your custom folder (e.g. `/userdata/themes/es-theme-carbon-lgl`) and select it in **Main Menu → User Interface Settings → Theme Set** |

### Bonus: Sinden Lightguns & Crosshairs

| Symptom | Root Cause | Fix |
|---|---|---|
| **No `/dev/video*` when Sinden Lightgun is plugged in** | Kernel lacks V4L2/UVC modules (`uvcvideo.ko`, `videodev.ko`) | Build with [`01-kernel-uvc-sinden.patch`](../patches/01-kernel-uvc-sinden.patch) or run `sinden-extras/install_uvc_modules.sh` with `ps5-uvc-modules-7.3.3.tar.gz` |
| **`/dev/video0` & `/dev/ttyACM0` exist, but Sinden won't track / calibrate** | `/run` mounted `noexec`, `libCameraInterface.so` is `0644`, or `mono-service` missing `LD_PRELOAD=/usr/lib/libjpeg.so.8` | Check `mount \| grep ' on /run '` (must show `exec`, not `noexec`), `ls -l /usr/share/sinden/libCameraInterface.so` (`0755`), and `/var/log/virtual-sindenlightgun-devices.*.log2` |
| **Second Sinden Lightgun not detected** | Both guns share the same USB Product ID, or USB power drop on unpowered hub | Flash unique firmware IDs (Red/Blue/Black or CamC/CamD) using Sinden Windows software; plug into rear USB ports or a powered hub; verify `lsusb \| grep 16d0` shows two distinct IDs |
| **Player 2 Sinden trigger/buttons dead in RetroArch (`lr-mame` *Point Blank 1*, PSX, FBNeo)** | Poisoned `/userdata/system/configs/retroarch/config/remaps/common/common.rmp` forcing `input_libretro_device_p1/p2 = "0"` (`RETRO_DEVICE_NONE`) | Back up and remove `common.rmp` (or run `post_upgrade_check.py --fix` from [`Cheese-oOo/lgl-batocera-toolkit`](https://github.com/Cheese-oOo/lgl-batocera-toolkit)) |
| **Sinden buttons stop responding intermittently after exiting Wine/arcade games (tracking still works)** | LGL's `/userdata/system/sinden/border.py` launches `virtual-sindenlightgun-remap` asynchronously once per gun in parallel on `gameStop` | Patch `border.py` to run `subprocess.run(['/usr/bin/virtual-sindenlightgun-remap'], check=False)` once synchronously + `break` (automated by `post_upgrade_check.py --fix`) |
| ***Point Blank X* (Namco ES3 / DemulShooter) P2 coin or trigger unresponsive** | Single shared `COIN=KEY_5` in `PointBlankX_BepInEx_DemulShooter_Plugin.ini` while Gun 2 defaults to `KEY_6`, plus lexicographical `event*` sorting and offscreen trigger suppression on no-reload games (`pbx`, `rha`, `mib`, `pvz`) in `batocera-wine-guns` | Copy `Point Blank X (demul).wsquashfs.keys` (Gun 2 Rear-Right `1` → `KEY_5`) into `/userdata/roms/namcoes3/` and patch `batocera-wine-guns` via [`Cheese-oOo/lgl-batocera-toolkit`](https://github.com/Cheese-oOo/lgl-batocera-toolkit) `post_upgrade_check.py --fix` |
| **Crosshairs missing in `lr-mame` or console cores** | Sinden virtual udev nodes lack `ID_INPUT_GUN_NEED_CROSS="1"`, emulator `global.*` crosshair keys aren't set, or MAME `default.cfg`/per-game `.cfg` has `mode="0"` | Run [`sinden-extras/enable_all_crosshairs.sh`](../sinden-extras/enable_all_crosshairs.sh) and confirm `batocera-guns` shows `needs cross: True` on every gun |

---

## 3. Useful Log Files on PS5 Batocera

| Log Path | What It Shows |
|---|---|
| `/var/log/virtual-sindenlightgun-devices.*.log2` | Sinden `LightgunMono` startup, camera open, `libCameraInterface.so` / `libjpeg` errors |
| `/var/log/batocera-storage.log` | External USB/SSD mounting & `batocera-storage-manager` decisions |
| `/tmp/ps5-share-init.log` | First-boot `SHARE` partition creation |
| `/tmp/ps5-stage-firmware.log` | NXP IW620 Wi-Fi/BT firmware staging |
| `/tmp/ps5-wifi-boot.log` | `S13ps5wifi` delayed `connman` reconnect on `mlan0` |
| `/userdata/system/logs/es_launch_stdout.log` & `es_launch_stderr.log` | Last launched game/emulator stdout & stderr |

---

> [**← Part 4: Migrating an Existing Drive**](05-migrating-existing-userdata.md) · [**Guide Home**](../README.md) · [**🎯 Bonus: Sinden Lightgun Guide →**](bonus-sinden-lightgun-suite.md)
