# AI Assistant Prompts (Antigravity / Claude Code / Codex / Cursor)

> [**← Guide Home**](README.md) · [**Part 1 — Build**](docs/01-build-and-flash.md) · [**Part 3 — Offline Upgrades**](docs/03-upgrading-batocera.md) · [**🎯 Bonus — Sinden Guide**](docs/04-sinden-lightguns-and-crosshairs.md)

Copy and paste the prompt matching where you are starting from into **Antigravity** or any terminal-capable AI coding agent. Every prompt tells the agent to inspect read-only first, back up configs before editing, avoid `batocera-save-overlay` on PS5 ext4 rootfs, and verify the live result afterward.

> [!WARNING]
> **YMMV & Confirmation Rule:** Always review any disk-wipe (`dd`, `m2_init`, `ps5-m2-install`) or system-modifying command an AI agent proposes before confirming — you are responsible for verifying target device paths on your own machine!

---

## Choose Your Prompt

| # | Track | Prompt | Best For | Where It Runs |
|---:|---|---|---|---
| **1** | **Core Guide** | [Full PS5 Batocera Butterfly (v45) + Sinden Docker Build](#prompt-1--full-ps5-batocera-butterfly-v45--sinden-docker-build) | Building a fresh `ps5-batocera.img` from source | Linux / WSL2 + Docker Desktop |
| **4** | **Core Guide** | [Zero-PC Offline Batocera Butterfly M.2 Upgrade Over SSH](#prompt-4--zero-pc-offline-batocera-butterfly-m2-upgrade-over-ssh) | Updating an M.2 PS5 build via `boot.tar.xz` | SSH to PS5 (`root@<PS5-IP>`) |
| **2** | **🎯 Bonus: Sinden** | [Hot-Install Sinden Lightgun Support + M.2 / USB-Free Setup Over SSH](#prompt-2--hot-install-sinden-lightgun-support--m2--usb-free-setup-over-ssh) | Adding 7.3.3 UVC drivers, fixes & M.2 transfer on an existing boot | SSH to PS5 (`root@<PS5-IP>`) |
| **3** | **🎯 Bonus: Sinden** | [Mass Auto-Classify Your ROM Set for Per-Game Sinden Recoil](#prompt-3--mass-auto-classify-your-rom-set-for-per-game-sinden-recoil) | Installing `sinden_recoil.py` + classifying all ROMs cleanly | SSH or WSL SHARE mount |
| **5** | **🎯 Bonus: Sinden** | [Enable Always-On Lightgun Crosshairs + Full ROM & System Audit](#prompt-5--enable-always-on-lightgun-crosshairs--full-rom--system-audit) | Enabling 30+ emulator crosshairs & auditing ROMs/runners | SSH to PS5 (`root@<PS5-IP>`) |

---

## Prompt 1 — Full PS5 Batocera Butterfly (v45) + Sinden Docker Build

*Track: **Core Guide** · Host: Linux or Windows (WSL2 + Docker Desktop)* — Build the complete PS5 Batocera Butterfly (v45) image from source with Sinden UVC camera drivers, PS5 Wi-Fi/BT/GPU fixes, DualSense hotkeys, and storage manager patches.

<details>
<summary><b>📋 Click to expand &amp; copy Prompt 1</b></summary>

```text
I want you to build a bootable Batocera Butterfly (v45) image for PlayStation 5 with full Sinden Lightgun support, using https://github.com/ps5-linux/ps5-linux-image and the patches/tools in https://github.com/Cheese-oOo/ps5-batocera-guide.

Important safety rules:
- Check disk space first (I need ~35 GB free for Docker kernel + Batocera build).
- Do NOT modify or wipe any drives automatically — give me the exact flash command (`dd` / Rufus / balenaEtcher) and wait for my confirmation before writing to any physical USB/NVMe device.
- Check if Docker is running and supports `--privileged` linux/amd64 containers before starting.

What I want you to do step by step:

1. Clone & verify patch prerequisites:
   - Clone `https://github.com/ps5-linux/ps5-linux-image.git` (and checkout/verify commit `7ce4aa3` with `PATCHES_REF=kernel-7.3.3-846e182`, or inspect if upstream moved cleanly).
   - Clone `https://github.com/Cheese-oOo/ps5-batocera-guide.git`.
   - Test applying all three patches in sequence using `git apply --check`:
     * `patches/01-kernel-uvc-sinden.patch` (enables V4L2/UVC camera modules in `docker/kernel-builder/build.sh`)
     * `patches/02-batocera-butterfly-ps5-sinden.patch` (dual squashfs `batocera` + `rufomaculata`, `mknod` loop fix, PS5 `7.3.3` kernel + IW620 Wi-Fi `moal`/`mlan`, BusyBox SysVinit helpers, `uinput`, `amdgpu` quirks, `S07ps5share`, DualSense hotkey combos in `batocera_launch_libretro/emulator.py`, `batocera-storage-manager` M.2/SHARE fix, and Sinden runtime fixes: `S00ps5runexec` + `libCameraInterface.so` `0755` + `LD_PRELOAD=/usr/lib/libjpeg.so.8`)
     * `patches/03-default-butterfly-channel.patch` (defaults to `x86_64/butterfly/last/` and forwards `BATOCERA_INDEX_URL`/`BATOCERA_URL`)
   - If `git apply --check` has any conflict because upstream updated, inspect and adapt cleanly before proceeding.

2. Check or pre-cache Batocera Butterfly v45:
   - Query `https://mirrors.o2switch.fr/batocera/x86_64/butterfly/last/` for the latest `batocera-x86_64-*.img.gz` filename. Note that o2switch throttles sustained `.img.gz` downloads (~250 KB/s), so let me know if I want to pre-stage it into `work/cache/`.

3. Build & verify:
   - Run `./build_image.sh --distro batocera` inside `ps5-linux-image` and monitor `build.log` until `output/ps5-batocera.img` is produced cleanly.
   - Verify `uvcvideo.ko`, `/etc/init.d/S00ps5runexec` (`+x`), `/usr/share/sinden/libCameraInterface.so` (`0755`), and `LD_PRELOAD=/usr/lib/libjpeg.so.8` in `/usr/bin/virtual-sindenlightgun-add`.

4. Guide me through flashing, verifying the FAT32 `/boot` partition, and ask if I also want to install onto my internal PS5 M.2 NVMe SSD (`--usb-free`), enable always-on crosshairs, or run Prompt 3 for per-game Sinden recoil.
```

</details>

---

## Prompt 2 — Hot-Install Sinden Lightgun Support + M.2 / USB-Free Setup Over SSH

*Track: **🎯 Bonus Sinden Guide** · Host: Booted Linux `7.3.3` PS5 Batocera Butterfly* — Add Sinden UVC camera drivers, fix Mono `/run` execution + `libjpeg.so.8`, install hotkey chords, and optionally move to M.2 NVMe with USB-free post-boot.

<details>
<summary><b>📋 Click to expand &amp; copy Prompt 2</b></summary>

```text
I have an already-booted PS5 Batocera Butterfly (v45) installation reachable over SSH at `root@<PS5-IP>`. Help me get Sinden Lightguns (and optionally M.2 NVMe + USB-free post-boot) working cleanly using https://github.com/Cheese-oOo/ps5-batocera-guide.

Important safety rules:
- Inspect `uname -a`, `/proc/mounts`, `/etc/fstab`, and existing Sinden files read-only BEFORE making any changes.
- Back up any system file you edit (`cp -p <file> <file>.bak`).
- On PS5 Batocera, `/` is a writable ext4 rootfs (NOT squashfs + overlay) — do NOT run `batocera-save-overlay`.
- Never run `ps5-m2-install` or `m2_init` without my explicit confirmation, because initializing `/dev/nvme0n1` wipes the PS5 M.2 SSD!

What I want you to do:

1. Inspect read-only:
   - Check `uname -r` (expected `7.3.3`), mount flags on `/run`, `/usr/share/sinden/libCameraInterface.so` perms, `/usr/bin/virtual-sindenlightgun-add`, `lsmod | grep uvc`, `ls -l /dev/video* /dev/ttyACM*`, `batocera-guns`, and `lsblk`.

2. Install Linux 7.3.3 Sinden UVC modules + runtime fixes:
   - Download `ps5-uvc-modules-7.3.3.tar.gz` from Release `v2.0.0` of `Cheese-oOo/ps5-batocera-guide` (verify SHA256 against `SHA256SUMS.txt`) and run `sinden-extras/install_uvc_modules.sh`.

3. Optional Sinden configs & crosshairs (confirm with me first):
   - Install `sinden-extras/hotkeys.keys`, `sinden-extras/evmapy/wine.keys`, and `sinden-extras/LightgunMono.exe.config`.
   - Run `sinden-extras/enable_all_crosshairs.sh` so all emulators + `lr-mame` show crosshairs automatically.

4. Verify live hardware:
   - Ask me to plug in (or replug) my Sinden Lightgun(s), run `/usr/bin/virtual-sindenlightgun-remap`, and verify `/dev/video*`, `/dev/ttyACM*`, running `LightgunMono` daemon(s), clean `.log2` output, and `batocera-guns` showing `needs borders: True` and `needs cross: True`.

5. Optional M.2 SSD transfer + USB-free post-boot:
   - Ask if I want to move Batocera to `/dev/nvme0n1` using `ps5-batocera-m2-tools-v2.0.0.tar.gz` from Release `v2.0.0` (`ps5-m2-install --usb-free`, or `ps5-m2-usb-free` if already on M.2). Warn me clearly before any M.2 wipe.
```

</details>

---

## Prompt 3 — Mass Auto-Classify Your ROM Set for Per-Game Sinden Recoil

*Track: **🎯 Bonus Sinden Guide** · Host: PS5 Batocera or PC Batocera v43/v44/v45* — Install `sinden_recoil.py` + `sinden_recoil.sh` and automatically classify Single Shot vs. Machine Gun vs. Off across your entire ROM library. *(Built and tested specifically for **Sinden Lightguns**.)*

<details>
<summary><b>📋 Click to expand &amp; copy Prompt 3</b></summary>

```text
I want you to configure an automatic per-game Sinden Lightgun recoil switcher (Single Shot vs. Machine Gun vs. Off) across my entire Batocera lightgun ROM collection, based on `sinden-extras/recoil/` from https://github.com/Cheese-oOo/ps5-batocera-guide.

How to access my Batocera SHARE partition:
[PICK ONE AND DELETE THE OTHER]
- Live Batocera over SSH: root@<PS5-IP> (userdata is at /userdata)
- Local WSL mount on Windows: /mnt/wsl/PHYSICALDRIVE<X>p2

What I want you to do:

1. Inspect first (read-only):
   - Check `/userdata/system/batocera.conf`, `/userdata/system/scripts/`, `/etc/init.d/S00ps5runexec` (to detect PS5 Batocera), and scan EVERY ROM folder under `/userdata/roms/`.

2. Install the upgrade-safe recoil switcher under `/userdata/system/`:
   - Install `sinden_recoil.py` to `/userdata/system/sinden_recoil/sinden_recoil.py` and `sinden_recoil.sh` to `/userdata/system/scripts/sinden_recoil.sh` (`chmod +x` on both).
   - Keep everything inside `/userdata/system/` (do NOT touch `/boot/overlay` or run `batocera-save-overlay`).
   - Confirm PS5 `LD_PRELOAD=/usr/lib/libjpeg.so.8` is preserved when restarting `mono-service`.

3. Classify my entire ROM set en masse:
   - Keep global `controllers.guns.recoil=gun` (Single Shot) so single-shot games need zero override lines.
   - Identify every full-auto / machine-gun lightgun title actually present on disk and prepare exact `<system>["<exact_filename>"].sinden_recoil=machinegun-quiet` entries (and `off` for non-gun titles like Fruit Ninja).
   - Show me the grouped review table BEFORE modifying `batocera.conf`.

4. Apply safely & verify:
   - Back up `/userdata/system/batocera.conf` first (`cp -p`), preserve `0600` perms & LF endings, wrap overrides in `# --- Per-game Sinden recoil overrides ---`, run `sinden_recoil.py audit` (confirm 0 mismatches), run `sinden_recoil.py export`, test `--dry-run`, and `sync`.
```

</details>

---

## Prompt 4 — Zero-PC Offline Batocera Butterfly M.2 Upgrade Over SSH

*Track: **Core Guide** · Host: Booted M.2 PS5 Batocera Butterfly* — Safely guide and execute the 3-stage offline M.2 upgrade over SSH without touching `/userdata` or plugging your USB into a PC.

<details>
<summary><b>📋 Click to expand &amp; copy Prompt 4</b></summary>

```text
I want to upgrade my PS5 Batocera Butterfly M.2 installation (reachable over SSH at `root@<PS5-IP>`) to the latest Butterfly build using the Zero-PC Offline M.2 Upgrade method from https://github.com/Cheese-oOo/ps5-batocera-guide (docs/03-upgrading-batocera.md and `upgrade-tools/`).

CRITICAL SAFETY RULES:
- NEVER run stock `batocera-upgrade`!
- Keep my PS5 Linux 7.3.3 kernel modules (`moal.ko`, `uvcvideo.ko`), `/lib/firmware/nxp`, `/usr/local/sbin`, `/etc/fstab`, PS5 SysVinit scripts, and ALL of `/userdata` (`/batocera`) 100% intact.
- Always check `S08connman` with `bash -n` (not `sh -n`).
- Keep `/etc/shadow` symlink intact (`../run/batocera.shadow`).
- Confirm USB `batocera-boot.conf.usb` uses `sharedevice=INTERNAL` before rebooting onto USB.

Walk me through all 3 stages cleanly:
1. Pre-flight check on M.2: verify current `batocera.version`, `uname -r`, free space on `/userdata` (>= 22 GB), and installed `upgrade-tools` in `/usr/local/sbin` (install from `Cheese-oOo/ps5-batocera-guide` Release `v2.0.0` if missing).
2. Stage 1 (on M.2): run `/usr/local/sbin/ps5-stage-butterfly-upgrade.sh`, verify `boot/batocera.update` + `boot/rufomaculata.update` extracted cleanly, verify all PS5 + Sinden + crosshair fixes & syntax checks passed, and show me the Old vs. New `batocera.version`.
3. Stage 2 (on M.2): ask me to plug in my PS5 Boot USB stick, then run `/usr/local/sbin/ps5-prep-usb-upgrade.sh` (syncing Wi-Fi + `sharedevice=INTERNAL` + copying `ps5-finish-upgrade` to USB) and ask me to reboot onto USB.
4. Stage 3 (after I confirm I rebooted onto USB): confirm `findmnt -no SOURCE /` is USB (`/dev/sd*`, NOT `/dev/nvme*`), run `/usr/local/sbin/ps5-finish-upgrade` (offline rsync excluding `/batocera`, `/boot`, `/lost+found`), verify `/boot` switched back to M.2, and ask me to reboot back into M.2.
5. Post-upgrade check (back on M.2): verify new `batocera.version`, `df -h / /userdata`, `lsmod | grep -E 'moal|uvcvideo|uinput'`, `batocera-guns`, running `LightgunMono` daemons, and any custom pack post-upgrade checks.
```

</details>

---

## Prompt 5 — Enable Always-On Lightgun Crosshairs + Full ROM & System Audit

*Track: **🎯 Bonus Sinden Guide** · Host: Booted PS5 Batocera Butterfly* — Make sure crosshairs show across every lightgun emulator (`lr-mame`, MAME, FBNeo, Dolphin, Flycast, Keisho, PCSX2/PCSX2x6, DuckStation/SwanStation, ArcadeDuck, Lindbergh, Chihiro, RPCS3, Saturn, SNES, MD/MS/Sega CD, NES, Atari) and audit that every ROM folder, Wine runner, and symlink is healthy.

<details>
<summary><b>📋 Click to expand &amp; copy Prompt 5</b></summary>

```text
SSH into my PS5 Batocera installation at `root@<PS5-IP>` and perform two tasks based on https://github.com/Cheese-oOo/ps5-batocera-guide (docs/04-sinden-lightguns-and-crosshairs.md and docs/06-troubleshooting-and-verification.md):

1. Enable always-on global lightgun crosshairs safely:
   - Inspect `/etc/udev/rules.d/99-sinden.rules`, `/userdata/system/batocera.conf`, and MAME / `lr-mame` `default.cfg` read-only first.
   - Run `sinden-extras/enable_all_crosshairs.sh` (backing up `99-sinden.rules` and `batocera.conf` first, preserving `0600` perms, adding `ENV{ID_INPUT_GUN_NEED_CROSS}="1"`, triggering udev one gun device at a time, writing all 30 Batocera 45 `global.*` crosshair keys, updating MAME & `lr-mame` `default.cfg`, and flipping any per-game `mode="0"` crosshair entries to `mode="1"`).
   - Verify `batocera-guns` shows `needs cross: True` and `needs borders: True` on every connected gun.

2. Run a read-only ROM & emulator health audit:
   - Check every non-empty folder under `/userdata/roms/` against `es_systems*.cfg` to ensure every populated system has a valid emulator/core entry.
   - Check all `wine-runner=` references in `/userdata/system/batocera.conf` exist on disk (`/userdata/system/wine/custom/` or `/usr/wine/`).
   - Check for any broken symlinks under `/userdata/roms` and `/userdata/system`.
   - Report a concise summary table of findings and any recommended fixes before changing any ROM or emulator settings.
```

</details>
