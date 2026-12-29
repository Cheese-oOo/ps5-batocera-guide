<p align="center">
  <img src="assets/banner.svg" alt="PS5 Batocera Butterfly v45 Guide &amp; Toolkit" width="100%" />
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Batocera-Butterfly_v45-0070D1?style=for-the-badge" alt="Batocera Butterfly v45" />
  <img src="https://img.shields.io/badge/Linux_Kernel-7.3.3-1E293B?style=for-the-badge&amp;logo=linux&amp;logoColor=white" alt="Linux Kernel 7.3.3" />
  <a href="https://github.com/Cheese-oOo/ps5-batocera-guide/releases/tag/v2.0.0"><img src="https://img.shields.io/badge/Release-v2.0.0-16A34A?style=for-the-badge&amp;logo=github&amp;logoColor=white" alt="Release v2.0.0" /></a>
  <img src="https://img.shields.io/badge/M.2_NVMe-USB--Free_Boot-7C3AED?style=for-the-badge" alt="M.2 NVMe USB-Free Boot" />
  <a href="docs/04-sinden-lightguns-and-crosshairs.md"><img src="https://img.shields.io/badge/Bonus_Guide-Sinden_Lightguns-F59E0B?style=for-the-badge" alt="Bonus Guide: Sinden Lightguns" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-475569?style=for-the-badge" alt="MIT License" /></a>
</p>

A structured guide, reproducible patch set, internal M.2 NVMe & zero-PC upgrade toolkit for running **Batocera Butterfly (v45)** on **PlayStation 5** hardware — plus an optional **Bonus Sinden Lightgun Suite** with Linux `7.3.3` UVC camera drivers, global always-on crosshairs, and automatic per-game recoil.

> [!WARNING]
> **Disclaimer — YMMV (Use at Your Own Risk!)**
>
> Everything in this repository was built and tested on my own PlayStation 5, internal M.2 SSD, USB sticks, TV, and Sinden Lightguns — **Your Mileage May Vary (YMMV)**. Different PS5 board revisions, NVMe drives, USB enclosures, displays, and bleeding-edge Batocera Butterfly dev builds can behave differently.
>
> Many commands and tools here flash images, repartition/wipe disks (`dd`, `m2_init`, `ps5-m2-install`), or modify Linux rootfs files. **Always back up anything important and double-check every device path before hitting Enter — if you wipe the wrong drive or cock it up, that's on you, not me!** See the full [Credits & Disclaimer](#credits--disclaimer) below.

---

## Choose Your Starting Point

| If You Want To… | Start Here |
|---|---|
| 🚀 **Build & boot PS5 Batocera v45 from scratch** | [**Part 1 — Build & First Boot**](docs/01-build-and-flash.md) |
| 💾 **Move Batocera onto internal M.2 NVMe (+ USB-free boot)** | [**Part 2 — M.2 NVMe SSD & USB-Free Boot**](docs/02-m2-nvme-install.md) |
| 🔄 **Update an existing M.2 install without a PC** | [**Part 3 — Upgrading Batocera Butterfly**](docs/03-upgrading-batocera.md) |
| 🎯 **Add 1 or 2 Sinden Lightguns, crosshairs & recoil** | [**Bonus Guide — Sinden Lightguns, Crosshairs & Recoil**](docs/04-sinden-lightguns-and-crosshairs.md) |

> [!NOTE]
> **Tested & Verified Reference Build:** `Batocera 45-dev-0692a5b1d1 (2026/12/29)` on PS5 internal M.2 NVMe (`/dev/nvme0n1p1`), Linux `7.3.3` with V4L2/UVC camera modules, USB-free post-boot operation, NXP IW620 Wi-Fi (`mlan0`), zero-PC offline Butterfly OS upgrades, and dual Sinden Lightguns with global crosshairs & per-game recoil.

---

## Three Golden Rules on PS5 Batocera

> [!CAUTION]
> **Never use Batocera's built-in `batocera-upgrade` (Main Menu → Updates & Downloads → Start Update) on PS5.**
> Stock `batocera-upgrade` pulls a PC x86_64 kernel and squashfs layout that overwrites or bypasses your PS5 `7.3.3` Linux boot setup and breaks boot. Always update using the zero-PC offline workflow in [**Part 3 — Upgrading Batocera Butterfly**](docs/03-upgrading-batocera.md).

> [!IMPORTANT]
> 1. **Writable `ext4` Rootfs (No Overlay Needed):** Unlike standard PC Batocera USB sticks, PS5 Batocera unsquashes the OS directly onto a writable `ext4` filesystem. System edits persist automatically — **never run `batocera-save-overlay`**.
> 2. **Keep Your Small Boot USB Safe:** Even after enabling **USB-free post-boot** on M.2, hold onto your small `LABEL=boot` USB stick — you still plug it in briefly to cold-boot PS5 Linux and whenever you run an offline Butterfly OS upgrade.

---

## Core Guide — PS5 Batocera Butterfly (Parts 1–5)

Follow these 5 chapters in order for a clean, reliable PS5 M.2 NVMe Batocera v45 installation:

| Part | Guide | What It Covers | Best For |
|---:|---|---|---|
| **1** | [**Build & First Boot**](docs/01-build-and-flash.md) | Docker/WSL2 build patches, dual-squashfs extraction, kernel `7.3.3` UVC drivers, flashing, and first boot | Starting from scratch |
| **2** | [**M.2 NVMe SSD & USB-Free Boot**](docs/02-m2-nvme-install.md) | Moving OS + `/userdata` to PS5 internal NVMe (`ps5-m2-install`), `kexec` switch, and optional `ps5-m2-usb-free` | Fast NVMe storage & unplugging USB after boot |
| **3** | [**Upgrading Batocera Butterfly**](docs/03-upgrading-batocera.md) | Engine vs. Trunk mental model and 3-stage zero-PC offline M.2 upgrades via `boot.tar.xz` | Updating Butterfly safely |
| **4** | [**Migrating an Existing Batocera Drive**](docs/05-migrating-existing-userdata.md) | Copying ROMs, BIOS, saves, themes & scripts from an external `SHARE` drive without breaking PS5 Wi-Fi or audio | Moving an existing library to PS5 |
| **5** | [**Troubleshooting & Verification**](docs/06-troubleshooting-and-verification.md) | One-paste SSH health check, categorized symptom-to-fix tables, and log locations | Verifying installs or fixing issues |

---

## 🎯 Bonus Guide — Sinden Lightgun Suite (Optional)

> [!TIP]
> **Using a DualSense or standard controller?** You can skip this bonus section completely — the Core Guide above already configures DualSense hotkeys and full gamepad support.
> **Own 1 or 2 Sinden Lightguns?** This bonus suite turns PS5 Batocera v45 into a plug-and-play lightgun setup with kernel `7.3.3` camera tracking, fixed off-screen side buttons, always-on crosshairs across 30+ emulators, and automatic per-game solenoid recoil.

| Resource | Scope | Link |
|---|---|---|
| **Main Bonus Guide** | 4 PS5 Sinden fixes, dual-gun camera checks, global crosshairs & setup | [**Sinden Lightguns, Crosshairs & Per-Game Recoil**](docs/04-sinden-lightguns-and-crosshairs.md) |
| **Button & Chord Cheatsheet** | Visual button map, off-screen codes & safe P1/P2 hold shortcuts | [`sinden-extras/SINDEN_CHEATSHEET.md`](sinden-extras/SINDEN_CHEATSHEET.md) |
| **Automatic Per-Game Recoil** | `gameStart` / `gameStop` hook for Single Shot vs. Machine Gun vs. Off | [`sinden-extras/recoil/README.md`](sinden-extras/recoil/README.md) |
| **Sinden Extras Folder** | `install_uvc_modules.sh`, `enable_all_crosshairs.sh`, `.keys` & configs | [`sinden-extras/`](sinden-extras/) |

---

## Architecture at a Glance

```mermaid
flowchart TD
    classDef boot fill:#172554,stroke:#38BDF8,color:#F8FAFC,stroke-width:1.5px;
    classDef storage fill:#1E293B,stroke:#60A5FA,color:#F8FAFC,stroke-width:1.5px;
    classDef core fill:#0F172A,stroke:#34D399,color:#F8FAFC,stroke-width:1.5px;
    classDef bonus fill:#2E1065,stroke:#F59E0B,color:#FEF3C7,stroke-width:1.5px;

    subgraph BOOT["1. Cold Boot Medium"]
        USBBOOT["PS5 Boot USB (FAT32 LABEL=boot)<br/>bzImage 7.3.3 · initrd.img · cmdline.txt · vram.txt"]:::boot
    end

    subgraph TARGET["2. Rootfs & Storage Target"]
        USBROOT["USB ext4 Rootfs + SHARE<br/>(Default First Boot)"]:::storage
        M2["PS5 Internal M.2 NVMe /dev/nvme0n1p1<br/>(LABEL=batocera-m2 via ps5-m2-install)"]:::storage
        UNPLUG["USB Unplugged After Boot<br/>(Optional ps5-m2-usb-free)"]:::storage
    end

    subgraph CORE["3. PS5 Batocera Butterfly v45 Runtime"]
        OS["Unsquashed Writable Rootfs<br/>(batocera + rufomaculata)"]:::core
        PS5["PS5 Kernel &amp; SysVinit Stack<br/>amdgpu · IW620 Wi-Fi mlan0 · DualSense · storage-manager fix"]:::core
        DATA["/batocera → bind-mounted at /userdata<br/>(ROMs, BIOS, saves, configs — safe during upgrades)"]:::core
    end

    subgraph SINDEN["4. Bonus: Sinden Lightgun Stack (Optional)"]
        GUNS["7.3.3 UVC + S00ps5runexec + libjpeg.so.8<br/>enable_all_crosshairs.sh · hotkeys.keys · sinden_recoil.py"]:::bonus
    end

    USBBOOT --> USBROOT
    USBBOOT -->|"ps5-m2-install"| M2
    M2 -.->|"--usb-free"| UNPLUG
    USBROOT --> OS
    M2 --> OS
    M2 --> DATA
    OS --> PS5
    OS -.->|"Optional Sinden Suite"| GUNS
```

---

## Repository Toolkit & Downloads

| Folder / Release | Contents |
|---|---|
| [**GitHub Release `v2.0.0`**](https://github.com/Cheese-oOo/ps5-batocera-guide/releases/tag/v2.0.0) | Prebuilt `ps5-uvc-modules-7.3.3.tar.gz`, `ps5-batocera-m2-tools-v2.0.0` (`.zip`/`.tar.gz` with compiled `m2_init`, `ps5_control`, `kexec`), `ps5-batocera-upgrade-tools-v2.0.0`, and `SHA256SUMS.txt` |
| [`patches/`](patches/) | Clean unified diffs against [`ps5-linux/ps5-linux-image`](https://github.com/ps5-linux/ps5-linux-image) (`01` kernel UVC, `02` Batocera Butterfly + PS5/Sinden fixes, `03` default Butterfly channel) |
| [`m2-tools/`](m2-tools/) | M.2 NVMe installer (`ps5-m2-install`), USB-free post-boot converter (`ps5-m2-usb-free`), `kexec` switcher (`m2_exec.sh`), smart boot target toggle (`ps5-boot-target`), and NVMe-safe `ps5-share-init` |
| [`upgrade-tools/`](upgrade-tools/) | Zero-PC offline M.2 Butterfly upgrade scripts (`ps5-stage-butterfly-upgrade.sh`, `ps5-prep-usb-upgrade.sh`, `ps5-finish-upgrade`) |
| [`sinden-extras/`](sinden-extras/) | Bonus Sinden Lightgun toolkit: `install_uvc_modules.sh`, `enable_all_crosshairs.sh`, `hotkeys.keys`, `LightgunMono.exe.config`, cheatsheet, and [`recoil/`](sinden-extras/recoil/) |
| [`AI_PROMPT.md`](AI_PROMPT.md) | 5 ready-to-paste prompts for Antigravity, Claude Code, Codex, or Cursor (Core Build & Offline Upgrades + Bonus Sinden hotfix, recoil classification & global crosshairs) |

---

## Why Butterfly (v45) Matters on PS5

- **Newer Mesa / RADV Vulkan Stack:** Better compatibility and frame pacing on Sony's custom AMD RDNA2 APU.
- **Modern Arcade & Lightgun Emulators:** Includes **OpenRaven** (*Halo: Fireteam Raven*), **Keisho** (Sega Model 2 & 3), **ArcadeDuck** (Namco System 10/12, Konami GV/GQ/573, ZN1), **PCSX2x6** (Namco System 246/256), updated **Lindbergh**, and **xemu-chihiro**.
- **Python 3.14 `batocera_launch` & Dual-Squashfs Layout:** Butterfly v45 moved libretro launcher config to `batocera_launch_libretro/emulator.py` and split core binaries/emulators into `/boot/rufomaculata`. Both are handled automatically by the patches and upgrade tools in this repository.

---

## Credits & Disclaimer

- Upstream PS5 Linux kernel, patches, and image builder: [`ps5-linux/ps5-linux-image`](https://github.com/ps5-linux/ps5-linux-image) (`ps5-linux-patches`, `ps5-linux-mwifiex`, `m2_init`, `ps5_control`).
- Emulation distribution: [Batocera.linux](https://batocera.org/) (`x86_64` Butterfly builds).
- Lightgun software: [Sinden Lightgun](https://sindenlightgun.com/) (`LightgunMono`).

> [!WARNING]
> **Full Disclaimer (YMMV / No Warranty):**
> - This repository contains **documentation, source patches, shell/Python scripts, and compiled open-source/PS5 helper utilities only** — no copyrighted ROMs, BIOS files, console keys, system firmware, or Batocera disk images are hosted here.
> - Disk and partition tools (`dd`, `ps5-m2-install`, `m2_init`, `rsync --delete`) **permanently erase or overwrite target drives**. Always back up your data and verify target device names (`lsblk` / `findmnt`) before running anything.
> - Provided strictly **"AS IS"**, without warranty of any kind. **Your Mileage May Vary (YMMV)** across PS5 hardware revisions, M.2 SSDs, USB adapters, and future Butterfly builds — if something goes wrong or you wipe the wrong drive, you take full responsibility. Licensed under the [MIT License](LICENSE).
