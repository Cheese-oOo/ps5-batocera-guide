<p align="center">
  <img src="../assets/sinden-banner.svg" alt="Bonus Guide — Sinden Lightguns, Crosshairs &amp; Per-Game Recoil" width="100%" />
</p>

> [**← Guide Home**](../README.md) · **🎯 Bonus Guide: Sinden Lightgun Suite (Optional)** · [**Button Cheatsheet →**](../sinden-extras/SINDEN_CHEATSHEET.md) · [**Per-Game Recoil →**](../sinden-extras/recoil/README.md)

# Bonus Guide — Sinden Lightgun Suite (Optional)

Everything needed to run **1 or 2 Sinden Lightguns** cleanly on **PS5 Batocera Butterfly (v45)**: Linux `7.3.3` V4L2/UVC camera drivers, Mono runtime fixes, dual-gun camera checks, **always-on global crosshairs across 30+ emulators & `lr-mame`**, balanced hotkey chords, and automatic per-game Single Shot vs. Machine Gun recoil.

> [!TIP]
> **Using a DualSense or standard controller?** You can skip this bonus page completely — the Core Guide (Parts 1–5) already configures DualSense hotkeys and full gamepad support.
> **Own 1 or 2 Sinden Lightguns?** This bonus suite turns PS5 Batocera v45 into a plug-and-play lightgun setup. Built and tested on two Sinden Lightguns; **Your Mileage May Vary (YMMV)** depending on ambient room lighting, TV bezel/glare, camera exposure settings, gun firmware IDs, and USB hub power. If you built your image using all 3 [`patches/`](../patches/), Section 1's four fixes are **already baked in**.

**In this bonus guide:** [Companion Resources](#sinden-suite-companion-resources) · [1. The 4 PS5 Fixes](#1-why-sinden-lightguns-fail-out-of-the-box-on-ps5-linux-and-the-4-fixes) · [2. Dual-Gun Setup](#2-verifying-single--dual-sinden-lightguns) · [3. Global Crosshairs](#3-always-on-global-lightgun-crosshairs-all-emulators--lr-mame) · [4. Buttons & Chords](#4-button-mapping-off-screen-fix--safe-hotkey-chords) · [5. Per-Game Recoil](#5-automatic-per-game-recoil-switching-single-shot-vs-machine-gun-vs-off)

---

## Sinden Suite Companion Resources

| Resource | Scope | Link |
|---|---|---|
| **Button & Chord Cheatsheet** | Visual button map, off-screen codes & safe P1/P2 hold shortcuts | [`sinden-extras/SINDEN_CHEATSHEET.md`](../sinden-extras/SINDEN_CHEATSHEET.md) |
| **Automatic Per-Game Recoil** | `gameStart` / `gameStop` hook for Single Shot vs. Machine Gun vs. Off | [`sinden-extras/recoil/README.md`](../sinden-extras/recoil/README.md) |
| **Sinden Extras Folder** | `install_uvc_modules.sh`, `enable_all_crosshairs.sh`, `.keys` & configs | [`sinden-extras/`](../sinden-extras/) |
| **AI Agent Prompts (2, 3, 5)** | Ready-to-paste SSH hotfix, mass recoil classification & crosshair audit prompts | [`AI_PROMPT.md`](../AI_PROMPT.md) |

---

## 1. Why Sinden Lightguns Fail Out of the Box on PS5 Linux (and the 4 Fixes)

Even though Batocera's UI displays Sinden options, four separate issues prevent Sinden tracking from working on PS5 Linux until fixed:

| # | Issue on PS5 Linux | Symptom | Fix |
|---:|---|---|---|
| **1** | **Missing V4L2/UVC Kernel Modules** | Buttons appear as HID (`Unknown SindenLightgun`), `/dev/ttyACM0` exists, **but no `/dev/video*`** | Baked into `7.3.3` via [`01-kernel-uvc-sinden.patch`](../patches/01-kernel-uvc-sinden.patch), OR hot-installed via [`ps5-uvc-modules-7.3.3.tar.gz`](https://github.com/Cheese-oOo/ps5-batocera-guide/releases/tag/v2.0.0) |
| **2** | **`/run` Mounted `noexec`** | `virtual-sindenlightgun-add` copies `libCameraInterface.so` into `/var/run/sinden/p*/`; Debian initramfs mounts `/run` `noexec`, blocking Mono from mapping the `.so` | `/etc/init.d/S00ps5runexec` runs `mount -o remount,exec /run` at boot |
| **3** | **`libCameraInterface.so` Perms (`0644`)** | `DllNotFoundException` in `/var/log/virtual-sindenlightgun-devices.*.log2` | `chmod 0755 /usr/share/sinden/libCameraInterface.so` |
| **4** | **Missing `libjpeg.so.8` Linkage** | Mono crashes loading `libCameraInterface.so` with unresolved JPEG symbols (`jpeg_std_error`) | Launch `mono-service` with `LD_PRELOAD=/usr/lib/libjpeg.so.8` inside `/usr/bin/virtual-sindenlightgun-add` |

<details>
<summary><b>Already booted an older <code>7.3.3</code> PS5 Batocera image without UVC modules? Click for 2-step hot-install</b></summary>

1. Download **`ps5-uvc-modules-7.3.3.tar.gz`** from [**Release `v2.0.0`**](https://github.com/Cheese-oOo/ps5-batocera-guide/releases/tag/v2.0.0) alongside [`sinden-extras/install_uvc_modules.sh`](../sinden-extras/install_uvc_modules.sh).
2. Run on the PS5 as `root`:

```sh
sh install_uvc_modules.sh /path/to/ps5-uvc-modules-7.3.3.tar.gz
```

</details>

---

## 2. Verifying Single & Dual Sinden Lightguns

> [!IMPORTANT]
> **Dual-Gun Hardware Rule:** Each Sinden Lightgun must carry a **different USB Product ID / firmware color** (e.g. `16d0:1098` `SindenCamD` + `16d0:1097` `SindenCamC`, or distinct Red/Blue/Black firmware flashed via the Sinden Windows utility). Two guns with identical firmware IDs will conflict.
> Also plug into **rear USB ports or a powered USB hub** when running dual recoil solenoids.

Verify both guns over SSH:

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

> [!TIP]
> If a gun shows up in `lsusb` but fails to track, inspect the Mono daemon logs: `cat /var/log/virtual-sindenlightgun-devices.*.log2`.

> [!NOTE]
> **Dual-Gun & Wine Stability Fixes (Batocera v45+ / LGL Builds):** If P2 stops working in `lr-mame` (*Point Blank 1*) due to a poisoned `common.rmp`, gun buttons drop after exiting Wine games (`border.py` dual-remap race), *Point Blank X* P2 coin/triggers need `KEY_5` + reload-aware `batocera-wine-guns`, or *The House of the Dead: Remake* stalls on *"Play to Start"* (`wine-proton-10.0-3-amd64` + `.keys`), see [**Troubleshooting — Bonus: Sinden Lightguns & Crosshairs**](06-troubleshooting-and-verification.md#bonus-sinden-lightguns--crosshairs) or run `post_upgrade_check.py --fix` from [`Cheese-oOo/lgl-batocera-toolkit`](https://github.com/Cheese-oOo/lgl-batocera-toolkit).

---

## 3. Always-On Global Lightgun Crosshairs (All Emulators + `lr-mame`)

In stock Batocera 45, several emulators hide crosshairs unless both udev (`ID_INPUT_GUN_NEED_CROSS="1"`) and emulator crosshair keys are set — and `lr-mame` reads `<crosshairs>` separately from `default.cfg` plus per-game `.cfg` files like `crszone.cfg`.

Run our idempotent script [`sinden-extras/enable_all_crosshairs.sh`](../sinden-extras/enable_all_crosshairs.sh) once on PS5 as `root`:

```sh
sh /path/to/enable_all_crosshairs.sh
```

*(Automatically creates timestamped backups of `batocera.conf` and `99-sinden.rules` before editing.)*

<details>
<summary><b>Click to inspect everything <code>enable_all_crosshairs.sh</code> configures (udev + 30 keys + MAME XML)</b></summary>

1. **Udev Gun Flag (`/etc/udev/rules.d/99-sinden.rules`):**
   - Adds `ENV{ID_INPUT_GUN_NEED_CROSS}="1"` to all 5 virtual `Sinden lightgun*` rules (`Sinden lightgun`, `P2`, `RED`, `BLUE`, `BLACK`).
   - Triggers `udevadm trigger --action=add` **one device node at a time** so every connected gun updates cleanly to `needs cross: True` (enabling Sega CD / PicoDrive and every gun-aware generator).
2. **All 30 Verified Batocera 45 `global.*` Crosshair Keys (`/userdata/system/batocera.conf`):**
   - **Arcade:** MAME (`global.mame_crosshair=enabled`), MAME 2003-Plus, FBNeo (`always show`), Hypseus-Singe (`global.singe_crosshair=0`), Keisho Model 2 & 3, ArcadeDuck, LinuxLoader (Lindbergh), Xemu-Chihiro
   - **Console / RetroArch:** Dolphin/Wii, Flycast Standalone (P1–P4 RGBA), Flycast/Reicast Libretro (P1–P4 Red/Blue/Green/White), PCSX2, PCSX2x6 (Namco 246/256), DuckStation, SwanStation, PCSX-ReARMed (P1/P2), RPCS3, Beetle Saturn, SNES9x Super Scope (`2`), Genesis Plus GX MD & MS, FCEUmm, Nestopia, Stella
3. **MAME & `lr-mame` XML Configs:**
   - Adds `<crosshairs><crosshair player="0..3" mode="1" /></crosshairs>` to `/userdata/saves/mame/mame/cfg/default.cfg` and `/userdata/system/configs/lr-mame/custom/default.cfg`.
   - Flips any existing per-game `mode="0"` crosshair overrides (e.g., `crszone.cfg`) to `mode="1"`.

</details>

---

## 4. Button Mapping, Off-Screen Fix & Safe Hotkey Chords

<p align="center">
  <img src="../assets/sinden-layout.svg" alt="Sinden Lightgun Physical Button Map &amp; Modifier Roles" width="100%" />
</p>

Ready-to-install configs live in [`sinden-extras/`](../sinden-extras/) *(see every button code & hold combo in the [**Sinden Button & Chord Cheatsheet**](../sinden-extras/SINDEN_CHEATSHEET.md))*:

- **`LightgunMono.exe.config`:** Fixes Batocera's off-screen side-button mismatch (`ButtonFrontRightOffscreen=10`, `ButtonRearRightOffscreen=9`) while keeping `OffscreenReload=0` and preserving Sinden firmware holds (<kbd>D-Pad Left</kbd> `3–5s` = Global Center Calibration; <kbd>D-Pad Up</kbd> `3–5s` = cycle recoil).
- **`hotkeys.keys` + `evmapy/wine.keys`:** Balanced P1 + P2 hold chords (<kbd>Rear-Right</kbd> + <kbd>Rear-Left</kbd> = Exit, <kbd>Rear-Right</kbd> + <kbd>Front-Right</kbd> = Menu/`ESC`, <kbd>Rear-Right</kbd> + <kbd>Pump</kbd> = Pause/`P`, <kbd>Rear-Left</kbd> + <kbd>Front-Right</kbd> = Toggle Borders, <kbd>Rear-Right</kbd> + <kbd>D-Pad Up</kbd>/<kbd>Down</kbd> = Volume), with P1-only Save/Load/Slot/Reset so Player 2 never overwrites saves accidentally.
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

Stock Batocera only supports a single global `controllers.guns.recoil` mode. [`sinden-extras/recoil/`](../sinden-extras/recoil/) adds an upgrade-safe EmulationStation `gameStart` / `gameStop` hook stored completely in `/userdata/system/` that switches solenoid behavior per game automatically while preserving `LD_PRELOAD=/usr/lib/libjpeg.so.8` on PS5:

| Mode Key | Behavior | Strength / Auto Delay | Best For |
|---|---|---|---|
| `gun` *(default)* | True single-shot kick (`0`) | Strength `100` | *Time Crisis*, *Point Blank*, *House of the Dead 1–3*, *Duck Hunt* |
| `gun-quiet` | Quieter single-shot kick (`0`) | Strength `40` | Late-night single-shot play |
| `machinegun-quiet` *(recommended)* | Full-auto rapid pulses (`1`) | Tap `100` · Auto `40` (`1 ms`) | *Operation Wolf*, *Alien 3*, *T2*, *Ghost Squad*, *HOTD 4*, *Aliens Armageddon* |
| `machinegun` | Full-auto rapid pulses (`1`) | Strength `100` (`1 ms`) | Maximum full-auto kick |
| `mixed` | Strong tap, quiet auto hold (`1`) | Tap `100` · Auto `40` (`25 ms`) | Hybrid weapons / rapid-tap shooters |
| `off` | Recoil disabled | — | Non-gun titles (*Fruit Ninja*, etc.) |

See [`sinden-extras/recoil/README.md`](../sinden-extras/recoil/README.md) for manual install commands, or paste **Prompt 3** from [`AI_PROMPT.md`](../AI_PROMPT.md) into Antigravity / Claude Code to auto-classify your entire ROM library and verify `0` filename mismatches.

---

> [**← Guide Home**](../README.md) · **🎯 Bonus Guide: Sinden Lightgun Suite (Optional)** · [**Button Cheatsheet →**](../sinden-extras/SINDEN_CHEATSHEET.md) · [**Per-Game Recoil →**](../sinden-extras/recoil/README.md)
