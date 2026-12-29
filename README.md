# PlayStation 5 Batocera Butterfly (v45) — Complete Guide & Toolkit

An organized, end-to-end guide, reproducible patch set, M.2 NVMe & offline upgrade toolkit, and Sinden Lightgun configuration suite for running **Batocera Butterfly (v45)** on **PlayStation 5** hardware.

> **Tested & Verified:** `Batocera 45-dev-0692a5b1d1 (2026/12/29)` running on PS5 internal M.2 NVMe (`/dev/nvme0n1p1`), Linux `7.3.3` with V4L2/UVC camera modules, USB-free post-boot operation, NXP IW620 Wi-Fi (`mlan0`), dual Sinden Lightguns with global always-on crosshairs & automatic per-game recoil, and zero-PC offline Butterfly OS upgrades.

---

## Start Here — Guide Navigation

Pick the chapter that matches what you want to do:

| Chapter | Topic | Best For |
|---|---|---|
| [**01. Build & First Boot**](docs/01-build-and-flash.md) | Building PS5 Batocera Butterfly (v45) from source with Docker/WSL2, dual-squashfs extraction, kernel `7.3.3` UVC drivers, flashing, and first boot | Starting from scratch |
| [**02. M.2 NVMe SSD & USB-Free Boot**](docs/02-m2-nvme-install.md) | Moving Batocera OS + `/userdata` onto the PS5's internal M.2 SSD (`ps5-m2-install`), `kexec` switching, and optional **USB-free post-boot** (`ps5-m2-usb-free`) | Fast NVMe storage & unplugging the USB after boot |
| [**03. Upgrading Batocera Butterfly**](docs/03-upgrading-batocera.md) | Why you must **never** run `batocera-upgrade` on PS5, how the OS + `/userdata` split works (plain-English guide), and zero-PC offline M.2 upgrades via `boot.tar.xz` | Updating to newer Butterfly releases safely |
| [**04. Sinden Lightguns, Crosshairs & Recoil**](docs/04-sinden-lightguns-and-crosshairs.md) | All 4 PS5 Sinden fixes, dual-gun setup, **always-on global crosshairs** across 30+ emulators & `lr-mame`, safe hotkey chords, and automatic per-game Single Shot vs. Machine Gun recoil | Getting 1 or 2 Sinden Lightguns working out of the box |
| [**05. Migrating an Existing Batocera Drive**](docs/05-migrating-existing-userdata.md) | Copying ROMs, BIOS, saves, themes, and scripts from an existing PC/external Batocera SSD (`SHARE`) onto the PS5 M.2 without breaking PS5 Wi-Fi or audio | Bringing an existing Batocera library over to PS5 |
| [**06. Troubleshooting & Verification**](docs/06-troubleshooting-and-verification.md) | Symptom-to-fix reference table, live health checks, storage/Wi-Fi/Sinden diagnostics, and ROM/system audit checklist | Fixing issues or verifying a fresh install/upgrade |

---

## Repository Toolkit & Downloads

| Folder / Release | Contents |
|---|---|
| [**GitHub Release `v2.0.0`**](https://github.com/Cheese-oOo/ps5-batocera-guide/releases/tag/v2.0.0) | Prebuilt `ps5-uvc-modules-7.3.3.tar.gz`, `ps5-batocera-m2-tools-v2.0.0` (`.zip`/`.tar.gz` with compiled `m2_init`, `ps5_control`, `kexec`), `ps5-batocera-upgrade-tools-v2.0.0`, and `SHA256SUMS.txt` |
| [`patches/`](patches/) | Clean unified diffs against [`ps5-linux/ps5-linux-image`](https://github.com/ps5-linux/ps5-linux-image) (`01` kernel UVC, `02` Batocera Butterfly + PS5/Sinden fixes, `03` default Butterfly channel) |
| [`m2-tools/`](m2-tools/) | M.2 NVMe installer (`ps5-m2-install`), USB-free post-boot converter (`ps5-m2-usb-free`), `kexec` switcher (`m2_exec.sh`), smart boot target toggle (`ps5-boot-target`), and NVMe-safe `ps5-share-init` |
| [`upgrade-tools/`](upgrade-tools/) | Zero-PC offline M.2 Butterfly upgrade scripts (`ps5-stage-butterfly-upgrade.sh`, `ps5-prep-usb-upgrade.sh`, `ps5-finish-upgrade`) |
| [`sinden-extras/`](sinden-extras/) | Hot-installer (`install_uvc_modules.sh`), **global crosshair enabler (`enable_all_crosshairs.sh`)**, button/hotkey configs (`hotkeys.keys`, `LightgunMono.exe.config`), cheatsheet, and [per-game recoil switcher (`recoil/`)](sinden-extras/recoil/) |
| [`AI_PROMPT.md`](AI_PROMPT.md) | 5 ready-to-paste prompts for Antigravity, Claude Code, Codex, or Cursor (full build, SSH Sinden hotfix, per-game recoil classification, offline M.2 upgrade, and global crosshairs + ROM audit) |

---

## Architecture at a Glance

```mermaid
flowchart TD
    BOOT["PS5 Linux Boot Medium (FAT32 LABEL=boot: bzImage 7.3.3, initrd.img, cmdline.txt, vram.txt)"] --> MODE{"Rootfs Target"}
    MODE -->|"Default USB Boot"| USB["USB ext4 rootfs (LABEL=batocera) + SHARE (/userdata)"]
    MODE -->|"After ps5-m2-install"| M2["PS5 Internal M.2 NVMe /dev/nvme0n1p1 (LABEL=batocera-m2)"]
    USB --> OS["Batocera Butterfly v45 Unsquashed Rootfs (batocera + rufomaculata)"]
    M2 --> OS
    M2 -.->|"Optional ps5-m2-usb-free"| UNPLUG["USB Unplugged After Boot (/boot config staged on M.2)"]
    OS --> PS5["PS5 Runtime: amdgpu quirks, uinput, IW620 Wi-Fi (mlan0), BT quiet, DualSense hotkeys, storage-manager fix"]
    OS --> SINDEN["Sinden Stack: Linux 7.3.3 UVC + S00ps5runexec + libjpeg.so.8 preload + global crosshairs + sinden_recoil.py"]
    M2 --> DATA["/batocera bind-mounted at /userdata (ROMs, BIOS, saves, configs — untouched during OS upgrades)"]
```

### Three Rules to Remember on PS5 Batocera

1. **Writable `ext4` Rootfs (No Squashfs Overlay):** Unlike PC Batocera USB sticks, PS5 Batocera unsquashes the OS onto a normal writable `ext4` filesystem. System file edits persist directly — **never run `batocera-save-overlay`**.
2. **Never Use Built-In `batocera-upgrade`:** Batocera's stock updater replaces `/boot/batocera` squashfs images and kernels for x86 PCs and will break a PS5 Linux install. Always use the offline M.2 workflow in [Chapter 03](docs/03-upgrading-batocera.md).
3. **Keep Your Small Boot USB Safe:** Even with **USB-free post-boot** enabled on M.2, keep your small USB stick handy — you need it briefly to cold-boot PS5 Linux and whenever you run an offline Butterfly OS upgrade.

---

## Why Butterfly (v45) Matters on PS5

- **Newer Mesa / RADV Vulkan Stack:** Better compatibility and performance on Sony's custom AMD RDNA2 APU.
- **Modern Arcade & Lightgun Emulators:** Includes **OpenRaven** (*Halo: Fireteam Raven*), **Keisho** (Sega Model 2 & 3), **ArcadeDuck** (Namco System 10/12, Konami GV/GQ/573, ZN1), **PCSX2x6** (Namco System 246/256), updated **Lindbergh**, and **xemu-chihiro**.
- **Python 3.14 `batocera_launch` & Dual-Squashfs Layout:** Butterfly v45 moved libretro launcher config to `batocera_launch_libretro/emulator.py` and split core binaries/emulators into `/boot/rufomaculata`. Both are handled automatically by the patches and upgrade tools in this repository.

---

## Credits & Disclaimer

- Upstream PS5 Linux kernel, patches, and image builder: [`ps5-linux/ps5-linux-image`](https://github.com/ps5-linux/ps5-linux-image) (`ps5-linux-patches`, `ps5-linux-mwifiex`, `m2_init`, `ps5_control`).
- Emulation distribution: [Batocera.linux](https://batocera.org/) (`x86_64` Butterfly builds).
- Lightgun software: [Sinden Lightgun](https://sindenlightgun.com/) (`LightgunMono`).
- **Disclaimer:** This repository contains **documentation, source patches, shell/Python scripts, and compiled open-source/PS5 helper utilities only**. No copyrighted ROMs, BIOS files, console keys, system firmware, or Batocera disk images are hosted here. Disk and partition tools (`dd`, `ps5-m2-install`, `m2_init`) erase target drives — always double-check device names and back up first. Licensed under the [MIT License](LICENSE).
