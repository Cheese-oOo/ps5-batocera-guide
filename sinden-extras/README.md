# Sinden Lightgun Extras — Bonus Guide Suite (`v45`)

> [**← Core Guide Home**](../README.md) · [**🎯 Bonus Guide — Sinden Lightguns & Crosshairs**](../docs/04-sinden-lightguns-and-crosshairs.md) · [**Button Cheatsheet**](SINDEN_CHEATSHEET.md) · [**Per-Game Recoil**](recoil/README.md)

Everything in this optional **Bonus Guide** folder gets **1 or 2 Sinden Lightguns** running cleanly on PS5 Batocera Butterfly (v45) — kernel UVC drivers, Mono runtime fixes, **always-on global crosshairs across 30+ emulators & `lr-mame`**, safe hotkey chords, and automatic per-game Single Shot vs. Machine Gun recoil switching.

---

## Quick Pick

> [!TIP]
> **Built your image using all 3 [`patches/`](../patches/)?**
> `uvcvideo.ko`, `S00ps5runexec`, `libCameraInterface.so` (`0755`), and `LD_PRELOAD=/usr/lib/libjpeg.so.8` are **already baked in**. Jump straight to `enable_all_crosshairs.sh`, copy `hotkeys.keys` & `LightgunMono.exe.config`, and check out [`recoil/`](recoil/).

- **Already booted an older `7.3.3` PS5 Batocera image without UVC modules?**
  Download [`ps5-uvc-modules-7.3.3.tar.gz`](https://github.com/Cheese-oOo/ps5-batocera-guide/releases/tag/v2.0.0) and run:
  ```sh
  sh install_uvc_modules.sh /path/to/ps5-uvc-modules-7.3.3.tar.gz
  sh enable_all_crosshairs.sh
  ```
- **Want automatic per-game Single Shot vs. Machine Gun recoil?**
  See [**Automatic Per-Game Recoil**](recoil/README.md) and **Prompt 3** in [`AI_PROMPT.md`](../AI_PROMPT.md).

---

## Contents

| File / Folder | Purpose | Destination / Action |
|---|---|---|
| [`install_uvc_modules.sh`](install_uvc_modules.sh) | Hot-installs `ps5-uvc-modules-7.3.3.tar.gz` (from [Release `v2.0.0`](https://github.com/Cheese-oOo/ps5-batocera-guide/releases/tag/v2.0.0)) + applies the 3 runtime fixes (`S00ps5runexec`, `libCameraInterface.so` `0755`, `LD_PRELOAD=/usr/lib/libjpeg.so.8`) on an already-booted `7.3.3` image | Run once on PS5 as `root` |
| [`enable_all_crosshairs.sh`](enable_all_crosshairs.sh) | Enables always-on lightgun crosshairs globally: sets `ENV{ID_INPUT_GUN_NEED_CROSS}="1"` in `99-sinden.rules`, writes all 30 verified Batocera 45 `global.*` crosshair keys to `batocera.conf`, and updates MAME / `lr-mame` `default.cfg` XML | Run once on PS5 as `root` |
| [`hotkeys.keys`](hotkeys.keys) | Balanced P1 + P2 Sinden chord shortcuts (`evmapy`) while keeping gamepad hotkeys intact | `/userdata/system/configs/hotkeys.keys` |
| [`evmapy/wine.keys`](evmapy/wine.keys) | Wine / TeknoParrot hotkey override (`KEY_ESC`, `KEY_P`) | `/userdata/system/configs/evmapy/wine.keys` |
| [`LightgunMono.exe.config`](LightgunMono.exe.config) | Fixes offscreen `ButtonFrontRightOffscreen=10` (`2`) and `ButtonRearRightOffscreen=9` (`1`), keeps `OffscreenReload=0` | `/usr/share/sinden/LightgunMono.exe.config` |
| [`batocera_sinden_recommended.conf`](batocera_sinden_recommended.conf) | Reference `controllers.guns.*` border, camera (`contrast=60`, `brightness=120`, `exposure=-7`), and recoil settings | Merge into `/userdata/system/batocera.conf` |
| [`SINDEN_CHEATSHEET.md`](SINDEN_CHEATSHEET.md) | Visual gun map + full physical button & chord reference | Companion reference doc |
| [`recoil/`](recoil/) | Upgrade-safe per-game **Single Shot vs. Machine Gun vs. Off** recoil switcher (`sinden_recoil.py` + `sinden_recoil.sh`) | `/userdata/system/sinden_recoil/` + `/userdata/system/scripts/` |
