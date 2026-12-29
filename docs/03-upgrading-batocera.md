# 03 — Upgrading Batocera Butterfly on PS5 (Zero-PC Offline M.2 Method)

> [← 02 — M.2 NVMe SSD & USB-Free Boot](02-m2-nvme-install.md) | [Guide Home](../README.md) | [Next: 04 — Sinden Lightguns & Crosshairs →](04-sinden-lightguns-and-crosshairs.md)

> **CRITICAL RULE:** **NEVER** run Batocera's built-in **Updates & Downloads → Start Update** (`batocera-upgrade`) on a PS5!
> Stock `batocera-upgrade` downloads a PC x86_64 kernel and squashfs boot layout, which will overwrite or ignore your PS5 `7.3.3` kernel and break boot.

Instead, use the **Zero-PC Offline M.2 Upgrade** workflow below — tested live upgrading **`45-dev-d5f1c48525 (2026/12/15)` → `45-dev-0692a5b1d1 (2026/12/29)`** in ~5 minutes with **zero data loss** and **without plugging your USB stick into a PC**.

---

## Plain-English Mental Model ("Engine vs. Trunk")

Think of your PS5 M.2 SSD (`/dev/nvme0n1p1`) like a car with two completely separate compartments:

- **The Engine (`/` rootfs — ~13 GB):** Batocera's Linux OS, emulators, Mesa/Vulkan drivers, and RetroArch cores.
- **The Trunk (`/batocera` → mounted as `/userdata` — all your GBs/TBs):** Your ROMs, BIOS, saves, themes, bezels, Wi-Fi config, `batocera.conf`, and custom scripts.

You can't rip out and replace a car's engine *while you're driving on it*, so the upgrade works in **3 fast, safe stages**:

1. **Stage on M.2 (PS5 does the download itself):** While running normally on M.2, your PS5 downloads Butterfly's `boot.tar.xz` directly from Batocera's mirror (`~4 GB`, ~2 minutes — **much faster** than `.img.gz`!), unpacks the new OS into a temporary folder on M.2, copies over your PS5 kernel `7.3.3` modules + Wi-Fi firmware + `/etc/fstab` + tools, and re-applies every PS5/Sinden/crosshair patch automatically.
2. **Switch to the "Spare Tire" (USB Boot):** Plug your small PS5 boot USB into the PS5, run one script that syncs your Wi-Fi to the USB and sets it to boot USB once, then reboot.
3. **Swap the Engine Offline (~30 seconds):** While booted safely on the USB stick, run `ps5-finish-upgrade`. It swaps the new OS onto M.2 while explicitly excluding `/batocera` (your Trunk!) and `/boot`, switches the boot target back to M.2, cleans up the temp folder, and you reboot straight into the new Batocera Butterfly!

```mermaid
flowchart LR
    S1["1. On M.2: ps5-stage-butterfly-upgrade.sh (downloads boot.tar.xz, builds patched rootfs in /userdata/system/ps5-upgrade/newroot)"]
    S2["2. On M.2 (USB plugged in): ps5-prep-usb-upgrade.sh (syncs Wi-Fi + sharedevice=INTERNAL to USB, switches boot target to USB)"]
    R1["Reboot into USB (Spare Tire)"]
    S3["3. On USB: ps5-finish-upgrade (30s offline rsync to M.2 excluding /batocera & /boot, switches target back to M.2)"]
    R2["Reboot into Upgraded M.2!"]
    S1 --> S2 --> R1 --> S3 --> R2
```

---

## Prerequisites

- PS5 Batocera running on **M.2 NVMe** (`/dev/nvme0n1p1`) with at least **25 GB free** on `/userdata` (for temporary download + unpacked staging folder — deleted automatically at the end).
- Your **PS5 Boot USB stick** (from [Chapter 01](01-build-and-flash.md)) ready to plug into the PS5 for Stage 2 & Stage 3.
- Network connection (Wi-Fi or Ethernet) and SSH access (`ssh root@<PS5-IP>`).

---

## One-Time Setup: Install `upgrade-tools`

Download **`ps5-batocera-upgrade-tools-v2.0.0.tar.gz`** (or `.zip`) from [**GitHub Release `v2.0.0`**](https://github.com/Cheese-oOo/ps5-batocera-guide/releases/tag/v2.0.0), copy it to `/userdata/system/` on your PS5, and install into `/usr/local/sbin`:

```sh
cd /userdata/system
tar -xzf ps5-batocera-upgrade-tools-v2.0.0.tar.gz
cd ps5-batocera-upgrade-tools
sh install-upgrade-tools.sh
```

This installs three scripts into `/usr/local/sbin`:
- `ps5-stage-butterfly-upgrade.sh`
- `ps5-prep-usb-upgrade.sh`
- `ps5-finish-upgrade`

---

## Running an Upgrade (Step-by-Step)

### Stage 1 — Download & Build the Patched New Rootfs (Booted on M.2)

You don't even need the USB stick plugged in for Stage 1. SSH into your PS5 and run:

```sh
/usr/local/sbin/ps5-stage-butterfly-upgrade.sh
```

*(Optional: pass a custom mirror URL via `BOOT_TAR_URL="https://..." /usr/local/sbin/ps5-stage-butterfly-upgrade.sh`, or `--reuse-download` if `boot.tar.xz` is already in `/userdata/system/ps5-upgrade/`.)*

What this script does automatically:
1. Downloads `https://mirrors.o2switch.fr/batocera/x86_64/butterfly/last/boot.tar.xz` (`~4.1 GB`, ~40 MB/s on good connections).
2. Extracts **`boot/batocera.update`** and **`boot/rufomaculata.update`** (Batocera's dual-squashfs update images — note the `.update` suffix inside `boot.tar.xz`!) and unsquashes both into `/userdata/system/ps5-upgrade/newroot`.
3. Preserves your PS5-specific files from the currently running M.2 OS:
   - `/lib/modules/<KVER>` (including PS5 `moal.ko` Wi-Fi and `extra/uvc/*.ko` Sinden drivers)
   - `/lib/firmware/nxp` (IW620 Wi-Fi/BT firmware)
   - `/usr/local/sbin` (M.2, kexec, fan control, and upgrade tools)
   - `/etc/fstab`, `/etc/modprobe.d/*` (PS5 `amdgpu`/`moal` quirks), `/etc/modules-load.d/*` (`uinput`, `moal`)
   - PS5 SysVinit hooks (`S00ps5runexec`, `S06ps5firmware`, `S07ps5share`, `S13ps5wifi`, `S33ps5bt`)
   - `ps5` user entry in `/etc/passwd` & `/etc/group` (while keeping Batocera 45's dynamic `/etc/shadow -> ../run/batocera.shadow` symlink intact!)
   - Customized `/usr/share/sinden/LightgunMono.exe.config` (if modified)
4. Re-applies all PS5 + Sinden + crosshair runtime patches to the brand-new Batocera rootfs:
   - `S08connman` (`(wlan|mlan)` + 25s wait)
   - `S65values4boot` (`/boot` mount guard for USB-free mode)
   - `batocera_launch_libretro/emulator.py` (DualSense gamepad hotkey combos + `py_compile`)
   - `batocera-storage-manager` (M.2 bind-mount + external `SHARE` fix)
   - `chmod 0755 /usr/share/sinden/libCameraInterface.so`
   - `LD_PRELOAD=/usr/lib/libjpeg.so.8` in `/usr/bin/virtual-sindenlightgun-add`
   - `ENV{ID_INPUT_GUN_NEED_CROSS}="1"` in `/etc/udev/rules.d/99-sinden.rules`
5. Runs syntax verification (`bash -n` on `S08connman`, `batocera-storage-manager`, `virtual-sindenlightgun-add`; `depmod` check; version comparison).

> **Wait for `=== STAGE 1 COMPLETE ===`** before continuing! If anything fails during Stage 1, your running M.2 system hasn't been touched at all — just delete `/userdata/system/ps5-upgrade/` and nothing changed.

---

### Stage 2 — Prep Your Boot USB & Switch to USB Once

1. **Plug your small PS5 Boot USB stick into the PS5.**
2. Run:
   ```sh
   /usr/local/sbin/ps5-prep-usb-upgrade.sh
   ```
   What this script does:
   - Locates your USB stick (`LABEL=boot` FAT32, `LABEL=batocera` ext4, and `LABEL=SHARE` ext4).
   - Syncs your current PS5 Wi-Fi credentials from `/userdata/system/batocera.conf` into the USB's `SHARE` partition so the USB boots straight onto your network!
   - Ensures `/boot/batocera-boot.conf.usb` uses **`sharedevice=INTERNAL`** (so USB won't stall looking for an unplugged external drive UUID).
   - Copies `ps5-finish-upgrade` into the USB rootfs at `/usr/local/sbin/ps5-finish-upgrade`.
   - Switches `/boot/cmdline.txt` and `/boot/batocera-boot.conf` to the USB target.
3. **Reboot your PS5** (keep the USB stick plugged in).

---

### Stage 3 — Swap the Staged OS Onto M.2 (Booted on USB)

1. Once Batocera boots from the USB stick, SSH back into the PS5 (`ssh root@<PS5-IP>`).
2. Confirm you are booted from USB (`/dev/sda1`, **not** `/dev/nvme0n1p1`):
   ```sh
   findmnt -no SOURCE /
   ```
3. Run the offline swap:
   ```sh
   /usr/local/sbin/ps5-finish-upgrade
   ```
   This takes ~30 seconds:
   - Mounts `/dev/nvme0n1p1` at `/mnt/m2`.
   - Runs `rsync -aH --delete --exclude='/batocera' --exclude='/boot' --exclude='/lost+found'` from `/mnt/m2/batocera/system/ps5-upgrade/newroot/` → `/mnt/m2/`.
   - Verifies the upgraded `/mnt/m2/usr/share/batocera/batocera.version`, `uvcvideo.ko`, `moal.ko`, and `/mnt/m2/etc/fstab`.
   - Deletes the temporary `/mnt/m2/batocera/system/ps5-upgrade` folder (~18 GB reclaimed).
   - Switches `/boot` back to M.2 (`ps5-boot-target m2`).
4. **Reboot your PS5** (or run `/usr/local/sbin/m2_exec.sh`).

---

## Stage 4 — Post-Upgrade Verification (Back on M.2)

After booting back into M.2, verify everything came up cleanly:

```sh
cat /usr/share/batocera/batocera.version    # Shows the new Butterfly build date!
df -h / /userdata                           # Both on /dev/nvme0n1p1; all ROMs/saves intact
lsmod | grep -E 'moal|uvcvideo|uinput'      # Wi-Fi, Sinden camera, and uinput loaded
batocera-guns                               # Guns detected with needs cross: True & needs borders: True
ps aux | grep LightgunMono                  # One daemon per connected Sinden Lightgun
```

> **Note for Custom Packs (e.g. LGL / custom `es_systems` patches):** If you use an external pack that patches Batocera's rootfs (such as custom scripts in `/userdata/system/`), re-run your pack's post-upgrade check script after rebooting into M.2 to verify `0 FAIL`.

---

> [← 02 — M.2 NVMe SSD & USB-Free Boot](02-m2-nvme-install.md) | [Guide Home](../README.md) | [Next: 04 — Sinden Lightguns & Crosshairs →](04-sinden-lightguns-and-crosshairs.md)
