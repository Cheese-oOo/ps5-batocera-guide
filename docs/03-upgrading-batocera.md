# Part 3 of 5 — Upgrading Batocera Butterfly (Zero-PC Offline M.2 Method)

> [**← Part 2: M.2 NVMe SSD & USB-Free Boot**](02-m2-nvme-install.md) · [**Guide Home**](../README.md) · [**Next: Part 4 — Migrating an Existing Drive →**](05-migrating-existing-userdata.md)

Upgrade your PS5 M.2 Batocera Butterfly installation directly on the console in ~5 minutes using Butterfly's `boot.tar.xz` — **with zero data loss and zero need to plug the USB stick into a PC**.

**In this chapter:** [Engine vs. Trunk](#plain-english-mental-model-engine-vs-trunk) · [⚡ Quick-Glance Commands](#quick-glance-3-stage-command-summary) · [Prerequisites & Setup](#prerequisites) · [Stage 1](#stage-1--download--build-the-patched-new-rootfs-booted-on-m2) · [Stage 2](#stage-2--prep-your-boot-usb--switch-to-usb-once) · [Stage 3](#stage-3--swap-the-staged-os-onto-m2-booted-on-usb) · [Stage 4: Verify](#stage-4--post-upgrade-verification-back-on-m2)

> [!CAUTION]
> **CRITICAL RULE:** **NEVER** run Batocera's built-in **Updates & Downloads → Start Update** (`batocera-upgrade`) on a PS5!
> Stock `batocera-upgrade` downloads a PC x86_64 kernel and squashfs layout, which overwrites or bypasses your PS5 `7.3.3` kernel and breaks boot.
> **YMMV Note:** Tested live upgrading **`45-dev-d5f1c48525 (2026/12/15)` → `45-dev-0692a5b1d1 (2026/12/29)`**. Bleeding-edge Butterfly builds can change upstream files at any time — always back up critical saves/configs before upgrading.

---

## Plain-English Mental Model ("Engine vs. Trunk")

Think of your PS5 M.2 SSD (`/dev/nvme0n1p1`) like a car with two completely separate compartments:

| Compartment | Location on M.2 | Contents | Touched During Upgrade? |
|---|---|---|---|
| **The Engine** (`~13 GB`) | `/` rootfs | Batocera Linux OS, emulators, Mesa/Vulkan drivers, RetroArch cores | **Replaced** cleanly in Stage 3 |
| **The Trunk** (all your GBs/TBs) | `/batocera` (mounted as `/userdata`) | ROMs, BIOS, saves, themes, bezels, Wi-Fi config, `batocera.conf`, scripts | **100% untouched** (`--exclude='/batocera'`) |

You can't swap a car's engine *while you're driving on it*, so the upgrade uses your boot USB briefly as a "spare tire":

```mermaid
flowchart LR
    classDef m2 fill:#172554,stroke:#38BDF8,color:#F8FAFC,stroke-width:1.5px;
    classDef usb fill:#2E1065,stroke:#F59E0B,color:#FEF3C7,stroke-width:1.5px;
    classDef done fill:#064E3B,stroke:#34D399,color:#ECFDF5,stroke-width:1.5px;

    S1["1. On M.2<br/>ps5-stage-butterfly-upgrade.sh<br/>(downloads boot.tar.xz, builds patched newroot)"]:::m2
    S2["2. On M.2 (USB plugged in)<br/>ps5-prep-usb-upgrade.sh<br/>(syncs Wi-Fi + switches target to USB)"]:::m2
    R1["Reboot onto USB<br/>(Spare Tire)"]:::usb
    S3["3. On USB<br/>ps5-finish-upgrade<br/>(30s offline rsync to M.2, switches back to M.2)"]:::usb
    R2["Reboot into<br/>Upgraded M.2!"]:::done

    S1 --> S2 --> R1 --> S3 --> R2
```

---

## Quick-Glance 3-Stage Command Summary

```sh
# STAGE 1 (On M.2 — USB not needed yet):
/usr/local/sbin/ps5-stage-butterfly-upgrade.sh

# STAGE 2 (Plug in small PS5 Boot USB, still booted on M.2):
/usr/local/sbin/ps5-prep-usb-upgrade.sh
reboot

# STAGE 3 (After PS5 boots into USB, confirm "/" is /dev/sda1, not nvme):
findmnt -no SOURCE /
/usr/local/sbin/ps5-finish-upgrade
reboot   # (or /usr/local/sbin/m2_exec.sh)
```

---

## Prerequisites

- PS5 Batocera running on **M.2 NVMe** (`/dev/nvme0n1p1`) with at least **25 GB free** on `/userdata` *(temporary staging folder — deleted automatically at the end)*.
- Your **PS5 Boot USB stick** (from [**Part 1**](01-build-and-flash.md)) ready for Stage 2 & Stage 3.
- Network connection (Wi-Fi or Ethernet) and SSH access (`ssh root@<PS5-IP>`).

### One-Time Setup: Install `upgrade-tools`

Download **`ps5-batocera-upgrade-tools-v2.0.0.tar.gz`** (or `.zip`) from [**GitHub Release `v2.0.0`**](https://github.com/Cheese-oOo/ps5-batocera-guide/releases/tag/v2.0.0), copy it to `/userdata/system/` on your PS5, and install into `/usr/local/sbin`:

```sh
cd /userdata/system
tar -xzf ps5-batocera-upgrade-tools-v2.0.0.tar.gz
cd ps5-batocera-upgrade-tools
sh install-upgrade-tools.sh
```

This installs `ps5-stage-butterfly-upgrade.sh`, `ps5-prep-usb-upgrade.sh`, and `ps5-finish-upgrade` into `/usr/local/sbin`.

---

## Running an Upgrade (Step-by-Step)

### Stage 1 — Download & Build the Patched New Rootfs (Booted on M.2)

You don't need the USB stick plugged in for Stage 1. SSH into your PS5 and run:

```sh
/usr/local/sbin/ps5-stage-butterfly-upgrade.sh
```

> [!TIP]
> Pass a custom mirror URL via `BOOT_TAR_URL="https://..." /usr/local/sbin/ps5-stage-butterfly-upgrade.sh`, or `--reuse-download` if `boot.tar.xz` is already in `/userdata/system/ps5-upgrade/`.

> [!IMPORTANT]
> Wait for **`=== STAGE 1 COMPLETE ===`** before moving on! If anything fails during Stage 1, your running M.2 system hasn't been touched at all — just delete `/userdata/system/ps5-upgrade/` and nothing changed.

<details>
<summary><b>Click to inspect everything Stage 1 preserves and re-patches automatically</b></summary>

1. Downloads `https://mirrors.o2switch.fr/batocera/x86_64/butterfly/last/boot.tar.xz` (`~4.1 GB`).
2. Extracts **`boot/batocera.update`** and **`boot/rufomaculata.update`** (note the `.update` suffix inside `boot.tar.xz`) and unsquashes both into `/userdata/system/ps5-upgrade/newroot`.
3. **Preserves from your running M.2 OS:**
   - `/lib/modules/<KVER>` (including PS5 `moal.ko` Wi-Fi and `extra/uvc/*.ko` Sinden drivers)
   - `/lib/firmware/nxp` (IW620 Wi-Fi/BT firmware)
   - `/usr/local/sbin` (M.2, `kexec`, fan control, and upgrade tools)
   - `/etc/fstab`, `/etc/modprobe.d/*` (PS5 `amdgpu`/`moal` quirks), `/etc/modules-load.d/*` (`uinput`, `moal`)
   - PS5 SysVinit hooks (`S00ps5runexec`, `S06ps5firmware`, `S07ps5share`, `S13ps5wifi`, `S33ps5bt`)
   - `ps5` user entry in `/etc/passwd` & `/etc/group` (keeping Batocera 45's `/etc/shadow -> ../run/batocera.shadow` symlink intact)
   - Customized `/usr/share/sinden/LightgunMono.exe.config` (if modified)
4. **Re-applies all PS5 + Sinden + crosshair runtime fixes to the new rootfs:**
   - `S08connman` (`(wlan|mlan)` + 25s wait)
   - `S65values4boot` (`/boot` mount guard for USB-free mode)
   - `batocera_launch_libretro/emulator.py` (DualSense gamepad hotkey combos + `py_compile`)
   - `batocera-storage-manager` (M.2 bind-mount + external `SHARE` fix)
   - `chmod 0755 /usr/share/sinden/libCameraInterface.so`
   - `LD_PRELOAD=/usr/lib/libjpeg.so.8` in `/usr/bin/virtual-sindenlightgun-add`
   - `ENV{ID_INPUT_GUN_NEED_CROSS}="1"` in `/etc/udev/rules.d/99-sinden.rules`
5. Runs syntax verification (`bash -n` on `S08connman`, `batocera-storage-manager`, `virtual-sindenlightgun-add`; `depmod` check; version comparison).

</details>

---

### Stage 2 — Prep Your Boot USB & Switch to USB Once

1. **Plug your small PS5 Boot USB stick into the PS5.**
2. Run:
   ```sh
   /usr/local/sbin/ps5-prep-usb-upgrade.sh
   ```
   This locates your USB partitions (`LABEL=boot`, `LABEL=batocera`, `LABEL=SHARE`), syncs your current Wi-Fi credentials from `/userdata/system/batocera.conf` to the USB `SHARE`, forces `sharedevice=INTERNAL` in `/boot/batocera-boot.conf.usb`, copies `ps5-finish-upgrade` into the USB rootfs, and switches `/boot` to boot USB once.
3. **Reboot your PS5** (keep the USB stick plugged in).

---

### Stage 3 — Swap the Staged OS Onto M.2 (Booted on USB)

1. Once Batocera boots from the USB stick, SSH back into the PS5 (`ssh root@<PS5-IP>`).
2. Confirm you are booted from USB (`/dev/sda1`, **not** `/dev/nvme0n1p1`):
   ```sh
   findmnt -no SOURCE /
   ```
3. Run the offline swap (~30 seconds):
   ```sh
   /usr/local/sbin/ps5-finish-upgrade
   ```
   This mounts `/dev/nvme0n1p1` at `/mnt/m2`, runs `rsync -aH --delete --exclude='/batocera' --exclude='/boot' --exclude='/lost+found'` from `/mnt/m2/batocera/system/ps5-upgrade/newroot/` → `/mnt/m2/`, verifies the new `batocera.version`, `uvcvideo.ko`, `moal.ko`, and `/etc/fstab`, deletes `/mnt/m2/batocera/system/ps5-upgrade` (~18 GB reclaimed), and switches `/boot` back to M.2 (`ps5-boot-target m2`).
4. **Reboot your PS5** (or run `/usr/local/sbin/m2_exec.sh`).

---

## Stage 4 — Post-Upgrade Verification (Back on M.2)

After booting back into M.2, verify everything came up cleanly:

```sh
cat /usr/share/batocera/batocera.version    # Shows the new Butterfly build date!
df -h / /userdata                           # Both on /dev/nvme0n1p1; all ROMs/saves intact
lsmod | grep -E 'moal|uvcvideo|uinput'      # Wi-Fi, Sinden camera, and uinput loaded
```

If you use the [**Bonus Sinden Lightgun Suite**](04-sinden-lightguns-and-crosshairs.md), also verify your guns came straight back:

```sh
batocera-guns                               # needs cross: True & needs borders: True
ps aux | grep LightgunMono                  # One daemon per connected Sinden Lightgun
```

> [!NOTE]
> **Custom Packs (e.g. LGL / custom `es_systems` patches):** If you run an external pack that patches Batocera's rootfs from `/userdata/system/`, re-run your pack's post-upgrade check script after rebooting into M.2 to verify `0 FAIL`.

---

> [**← Part 2: M.2 NVMe SSD & USB-Free Boot**](02-m2-nvme-install.md) · [**Guide Home**](../README.md) · [**Next: Part 4 — Migrating an Existing Drive →**](05-migrating-existing-userdata.md)
