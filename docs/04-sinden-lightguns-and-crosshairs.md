# 04 — Sinden Lightguns, Always-On Crosshairs & Per-Game Recoil

> [← 03 — Upgrading Batocera](03-upgrading-batocera.md) | [Guide Home](../README.md) | [Next: 05 — Migrating an Existing Drive →](05-migrating-existing-userdata.md)

This chapter covers everything needed to run **1 or 2 Sinden Lightguns** cleanly on PS5 Batocera Butterfly (v45): kernel & Mono fixes, dual-gun camera verification, **always-on global crosshairs**, balanced hotkey chords, and automatic per-game Single Shot vs. Machine Gun recoil.

---

## 1. Why Sinden Lightguns Fail Out of the Box on PS5 Linux (and the 4 Fixes)

Even though Batocera's UI displays Sinden options, four separate issues prevent Sinden tracking from working on PS5 Linux until fixed:

| # | Issue on PS5 Linux | Symptom | Fix |
|---|---|---|---|
| **1** | **Missing V4L2/UVC Kernel Modules** | Buttons appear as HID (`Unknown SindenLightgun`), `/dev/ttyACM0` exists, **but no `/dev/video*`** | Baked into `7.3.3` via [`01-kernel-uvc-sinden.patch`](../patches/01-kernel-uvc-sinden.patch), OR hot-installed via [`ps5-uvc-modules-7.3.3.tar.gz`](https://github.com/Cheese-oOo/ps5-batocera-guide/releases/tag/v2.0.0) + [`install_uvc_modules.sh`](../sinden-extras/install_uvc_modules.sh) |
| **2** | **`/run` Mounted `noexec`** | `virtual-sindenlightgun-add` copies `libCameraInterface.so` into `/var/run/sinden/p*/`; Debian's initramfs mounts `/run` `noexec`, blocking Mono from mapping the `.so` | `/etc/init.d/S00ps5runexec` runs `mount -o remount,exec /run` at boot |
| **3** | **`libCameraInterface.so` Permissions (`0644`)** | `DllNotFoundException` in `/var/log/virtual-sindenlightgun-devices.*.log2` | `chmod 0755 /usr/share/sinden/libCameraInterface.so` |
| **4** | **Missing `libjpeg.so.8` `DT_NEEDED` Linkage** | Mono crashes loading `libCameraInterface.so` with unresolved JPEG symbols (`jpeg_std_error`) | Launch `mono-service` with `LD_PRELOAD=/usr/lib/libjpeg.so.8` inside `/usr/bin/virtual-sindenlightgun-add` |

### Hot-Installing on an Existing `7.3.3` PS5 Batocera Image

If you built your image with all 3 patches in [`patches/`](../patches/), these 4 fixes are **already included**.

If you have an existing `7.3.3` image without Sinden UVC modules:
1. Download **`ps5-uvc-modules-7.3.3.tar.gz`** from [**Release `v2.0.0`**](https://github.com/Cheese-oOo/ps5-batocera-guide/releases/tag/v2.0.0) and [`sinden-extras/install_uvc_modules.sh`](../sinden-extras/install_uvc_modules.sh).
2. Run on the PS5 as `root`:
   ```sh
   sh install_uvc_modules.sh /path/to/ps5-uvc-modules-7.3.3.tar.gz
   ```

---

## 2. Verifying Single & Dual Sinden Lightguns

> **Important Dual-Gun Hardware Rule:** Each Sinden Lightgun must have a **different USB Product ID / firmware color** (e.g. `16d0:1098` `SindenCamD` + `16d0:1097` `SindenCamC`, or Red/Blue/Black firmware flashed via the Sinden Windows software). Two guns with identical firmware IDs will conflict.

Plug both guns in (use rear USB ports or a powered USB hub if running dual recoil) and verify over SSH:

```sh
lsusb | grep -i 16d0
ls -l /dev/video* /dev/ttyACM*
lsmod | grep uvcvideo              # Refcount should match number of connected guns (1 or 2)
ps aux | grep LightgunMono         # Should show 1 LightgunMono daemon per connected gun
batocera-guns
```

Healthy dual-gun `batocera-guns` output looks like:

```text
gun 1: /dev/input/eventXX (Sinden lightgun ...)
  needs borders: True
  needs cross: True
gun 2: /dev/input/eventYY (Sinden lightgun ...)
  needs borders: True
  needs cross: True
```

If a gun isn't tracking, check the Mono daemon logs:

```sh
cat /var/log/virtual-sindenlightgun-devices.*.log2
```

---

## 3. Always-On Global Lightgun Crosshairs (All Emulators + `lr-mame`)

By default in Batocera 45, many emulators hide crosshairs unless either the gun advertises `ID_INPUT_GUN_NEED_CROSS="1"` in udev **or** the emulator's specific crosshair option is enabled — and `lr-mame` separately reads `<crosshairs>` from `default.cfg` (plus per-game `.cfg` files like `crszone.cfg`).

We provide a single idempotent script — [`sinden-extras/enable_all_crosshairs.sh`](../sinden-extras/enable_all_crosshairs.sh) — that enables crosshairs **globally across all 30 Batocera 45 emulator crosshair keys**, udev, and MAME/`lr-mame` in one command!

### Run It on the PS5

```sh
sh /path/to/enable_all_crosshairs.sh
```

### What `enable_all_crosshairs.sh` Configures

1. **Udev Gun Flag (`/etc/udev/rules.d/99-sinden.rules`):**
   - Adds `ENV{ID_INPUT_GUN_NEED_CROSS}="1"` to all 5 virtual `Sinden lightgun*` rules (`Sinden lightgun`, `P2`, `RED`, `BLUE`, `BLACK`).
   - Triggers `udevadm trigger --action=add` **one device node at a time** (required so every connected gun updates cleanly to `needs cross: True`), covering Sega CD / PicoDrive and every gun-aware Batocera generator automatically.
2. **All 30 Verified Batocera 45 `global.*` Crosshair Keys (`/userdata/system/batocera.conf`):**
   - **Arcade:** MAME (`global.mame_crosshair=enabled`), MAME 2003-Plus, FBNeo (`always show`), Hypseus-Singe (`global.singe_crosshair=0`), Keisho Model 2 & 3, ArcadeDuck, LinuxLoader (Lindbergh), Xemu-Chihiro
   - **Console / RetroArch:** Dolphin/Wii, Flycast Standalone (P1–P4 RGBA values), Flycast/Reicast Libretro (P1–P4 Red/Blue/Green/White), PCSX2, PCSX2x6 (Namco 246/256), DuckStation, SwanStation, PCSX-ReARMed (P1/P2), RPCS3, Beetle Saturn, SNES9x Super Scope (`2`), Genesis Plus GX MD & MS, FCEUmm, Nestopia, Stella
3. **MAME & `lr-mame` XML Configs:**
   - Adds `<crosshairs><crosshair player="0..3" mode="1" /></crosshairs>` to `/userdata/saves/mame/mame/cfg/default.cfg` and `/userdata/system/configs/lr-mame/custom/default.cfg`.
   - Flips any existing per-game `mode="0"` crosshair overrides (e.g., `crszone.cfg`) to `mode="1"`.

*(A timestamped backup of `batocera.conf` and `99-sinden.rules` is created automatically before any edit.)*

---

## 4. Button Mapping, Off-Screen Fix & Safe Hotkey Chords

Ready-to-install configs live in [`sinden-extras/`](../sinden-extras/) (see the complete physical button & chord reference in [`SINDEN_CHEATSHEET.md`](../sinden-extras/SINDEN_CHEATSHEET.md)):

- **`LightgunMono.exe.config`:** Fixes Batocera's off-screen side-button mismatch (`ButtonFrontRightOffscreen=10`, `ButtonRearRightOffscreen=9`) while keeping `OffscreenReload=0` and preserving Sinden firmware holds (**D-Pad Left 3–5s** = Global Center Calibration; **D-Pad Up 3–5s** = cycle recoil).
- **`hotkeys.keys` + `evmapy/wine.keys`:** Balanced P1 + P2 hold chords (`Rear-Right + Rear-Left` = Exit, `Rear-Right + Front-Right` = Menu/`ESC`, `Rear-Right + Pump` = Pause/`P`, `Rear-Left + Front-Right` = Toggle Borders, `Rear-Right + D-Pad Up/Down` = Volume), with P1-only Save/Load/Slot/Reset so Player 2 never accidentally overwrites saves.
- **`batocera_sinden_recommended.conf`:** Recommended camera & border baseline (`contrast=60`, `brightness=120`, `exposure=-7`, `borderssize=medium`, `borderscolor=white`).

Install over SSH:

```sh
mkdir -p /userdata/system/configs/evmapy
cp hotkeys.keys /userdata/system/configs/hotkeys.keys
cp evmapy/wine.keys /userdata/system/configs/evmapy/wine.keys
chmod 644 /userdata/system/configs/hotkeys.keys /userdata/system/configs/evmapy/wine.keys

cp -p /usr/share/sinden/LightgunMono.exe.config /usr/share/sinden/LightgunMono.exe.config.bak
cp LightgunMono.exe.config /usr/share/sinden/LightgunMono.exe.config
chmod 644 /usr/share/sinden/LightgunMono.exe.config
/usr/bin/virtual-sindenlightgun-remap || true
```

---

## 5. Automatic Per-Game Recoil Switching (Single Shot vs. Machine Gun vs. Off)

Stock Batocera only supports one global `controllers.guns.recoil` mode. [`sinden-extras/recoil/`](../sinden-extras/recoil/) adds an upgrade-safe EmulationStation `gameStart` / `gameStop` hook stored completely in `/userdata/system/`:

- **Global default (`gun`):** True single-shot kick @ strength `100` (`TriggerRecoilNormalOrRepeat=0`).
- **Full-auto cabinets (`machinegun-quiet`):** Rapid automatic pulses @ strength `40` (`TriggerRecoilNormalOrRepeat=1`, `AutoRecoilStartDelay=1`, `AutoRecoilDelayBetweenPulses=10`) — punchy feel without beating up your solenoid.
- **Custom / disabled (`gun-quiet`, `machinegun`, `mixed`, `off`):** Set per-game or per-system in `batocera.conf`, preserving `LD_PRELOAD=/usr/lib/libjpeg.so.8` on PS5 whenever `mono-service` restarts.

See [`sinden-extras/recoil/README.md`](../sinden-extras/recoil/README.md) for manual install commands, or use **Prompt 3** in [`AI_PROMPT.md`](../AI_PROMPT.md) to classify your entire ROM library automatically and audit `0` filename mismatches.

---

> [← 03 — Upgrading Batocera](03-upgrading-batocera.md) | [Guide Home](../README.md) | [Next: 05 — Migrating an Existing Drive →](05-migrating-existing-userdata.md)
