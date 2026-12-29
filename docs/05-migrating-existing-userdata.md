# Part 4 of 5 — Migrating an Existing Batocera SSD (`SHARE`) Onto PS5 M.2

> [**← Part 3: Upgrading Batocera**](03-upgrading-batocera.md) · [**Guide Home**](../README.md) · [**Next: Part 5 — Troubleshooting & Verification →**](06-troubleshooting-and-verification.md)

Already have a loaded Batocera PC or external SSD full of ROMs, BIOS, Wine/TeknoParrot runners, saves, bezels, themes, and scripts? Copy your **entire external Batocera `SHARE` partition** onto the PS5's internal M.2 SSD cleanly — without breaking PS5 Wi-Fi, HDMI audio, resolution, or storage detection.

**In this chapter:** [1. Storage Bug Fixes](#1-why-stock-batocera-fails-to-mount-external-batocera-share-drives-on-ps5-m2) · [2. USB Speed Check](#2-check-usb-port-speed-before-copying-hundreds-of-gigabytes) · [3. Clean `mergerfs`](#3-clean-up-mergerfs-first-if-previously-used) · [4. Mount & Copy](#4-mount-external-share-read-only--copy-everything-to-m2) · [5. Merge `batocera.conf`](#5-merge-batoceraconf-safely-preserve-ps5-hardware-settings) · [6. Sanity Check](#6-post-migration-sanity-check)

> [!WARNING]
> **YMMV & Config Merge Safety:** External SSD enclosures, `PARTLABEL` layouts, and PC `batocera.conf` tweaks vary wildly. Always mount your source drive **read-only (`-o ro`)** and back up `/userdata/system/batocera.conf` before copying — double-check `/dev/sdX2` in `lsblk` so you don't overwrite the wrong data!

---

## 1. Why Stock Batocera Fails to Mount External Batocera `SHARE` Drives on PS5 M.2

Both stock `/usr/bin/batocera-storage-manager` bugs on PS5 M.2 are fixed in [`patches/02-batocera-butterfly-ps5-sinden.patch`](../patches/02-batocera-butterfly-ps5-sinden.patch) and preserved automatically by `upgrade-tools/ps5-stage-butterfly-upgrade.sh`. Inspect `/var/log/batocera-storage.log` if an external drive ever fails to mount.

<details>
<summary><b>Click to inspect the 2 stock <code>batocera-storage-manager</code> bugs fixed here</b></summary>

1. **Bind-Mounted `/userdata` Syntax:** On PS5 M.2, `findmnt -n -o SOURCE /userdata` returns `/dev/nvme0n1p1[/batocera]`. Stock `is_system_disk()` passes that bracketed string straight to `lsblk`, failing to recognize `nvme0n1` as the system disk.
2. **External `SHARE` Partition Rejected as Android:** Stock `android_regex` matches `PARTLABEL=userdata`, causing Batocera to ignore or reject an external Batocera SSD whose `SHARE` partition carries `PARTLABEL=userdata`.

</details>

---

## 2. Check USB Port Speed Before Copying Hundreds of Gigabytes!

| PS5 Port Used | Link Speed (`lsusb -t`) | Real Transfer Rate | Time for ~400 GB |
|---|---|---|---|
| **Front USB-A** *(original Fat PS5)* | USB 2.0 (`480M`) | ~35 MB/s | **3+ hours** |
| **Rear USB-A SuperSpeed** *(or front USB-C)* | USB 3.2 Gen 2 (`5000M`–`10000M`) | ~200–400 MB/s | **~20–35 minutes** |

Plug your external SSD into a **rear SuperSpeed port** and verify link speed before starting:

```sh
lsusb -t
```

> [!TIP]
> Look for `5000M` or `10000M` on `usb-storage` / `uas`. If you see `480M`, move the cable to a rear USB-A port or swap to a true USB 3 data cable.

---

## 3. Clean Up `mergerfs` First (If Previously Used)

> [!WARNING]
> If you previously mounted your external drive via Batocera's **Storage Device / `mergerfs.roms`** feature, unmount `mergerfs` and clear `mergerfs.roms=` **before** copying so you don't copy a directory onto itself!

```sh
# Check if mergerfs is mounted on /userdata/roms:
findmnt /userdata/roms

# Stop EmulationStation first:
/etc/init.d/S31emulationstation stop

# If mergerfs is mounted on /userdata/roms, unmount it and restore .roms_base if present:
if findmnt -no FSTYPE /userdata/roms 2>/dev/null | grep -qi mergerfs; then
    umount /userdata/roms
    if [ -d /userdata/.roms_base ]; then
        rmdir /userdata/roms 2>/dev/null || true
        mv /userdata/.roms_base /userdata/roms
    fi
fi

# Clear mergerfs.roms= in /boot/batocera-boot.conf so it doesn't remount next boot:
sed -i 's/^mergerfs\.roms=.*/mergerfs.roms=/' /boot/batocera-boot.conf
```

---

## 4. Mount External `SHARE` Read-Only & Copy Everything to M.2

1. Identify your external SSD's `SHARE` partition (e.g. `/dev/sdb2` — **not** `/dev/nvme0n1p1` or your boot USB `/dev/sda*`):
   ```sh
   lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTLABEL,MOUNTPOINTS
   ```
2. Mount it **read-only** at `/mnt/ext-share`:
   ```sh
   mkdir -p /mnt/ext-share
   mount -o ro /dev/sdX2 /mnt/ext-share
   ls /mnt/ext-share   # Should list: bios, roms, saves, system, decorations, themes, etc.
   ```
3. **Back up your working PS5 `batocera.conf` first:**
   ```sh
   cp -p /userdata/system/batocera.conf /tmp/ps5-batocera.conf.backup
   ```
4. Copy everything (ROMs, BIOS, saves, decorations, themes, shaders, cheats, scripts, Wine runners, `system/`) onto M.2 `/userdata`, **excluding `batocera.conf` for now** so we can merge it safely in Step 5:
   ```sh
   rsync -aH --info=progress2 \
     --exclude='lost+found' \
     --exclude='system/batocera.conf' \
     --exclude='system/ps5-batocera-m2-tools' \
     /mnt/ext-share/ /userdata/
   ```

> [!TIP]
> Wrap huge transfers in `nohup ... > /tmp/copy.log 2>&1 &` if connected over Wi-Fi SSH so a dropped terminal session cannot interrupt `rsync`.

---

## 5. Merge `batocera.conf` Safely (Preserve PS5 Hardware Settings!)

> [!CAUTION]
> **Never blindly overwrite** your PS5's `/userdata/system/batocera.conf` with a PC `batocera.conf`!

| Setting Group | Source Kept | Why |
|---|---|---|
| `wifi.*`, `system.hostname`, `system.timezone`, `es.resolution`, `display.empty` | **PS5 Backup** | Preserves working PS5 IW620 Wi-Fi & display output |
| `audio.profile=...pci-...` | **Commented out** | PC PCI ALSA card addresses break PS5 HDMI audio |
| Game/emulator overrides, `controllers.*`, bezel/shader preferences | **External Drive** | Brings over your per-system & per-game tuning cleanly |

Run the safe merge:

1. Extract your PS5's working hardware lines from `/tmp/ps5-batocera.conf.backup`:
   ```sh
   grep -E '^(wifi\.|system\.hostname|system\.timezone|es\.resolution|display\.empty)' /tmp/ps5-batocera.conf.backup > /tmp/ps5-keep.conf
   ```
2. Copy the external `batocera.conf` into place and comment out any PC PCI `audio.profile` line:
   ```sh
   cp /mnt/ext-share/system/batocera.conf /userdata/system/batocera.conf
   sed -i 's/^\(audio\.profile=.*pci-.*\)$/#\1 # disabled for PS5/' /userdata/system/batocera.conf
   ```
3. Re-apply your PS5 Wi-Fi / resolution / `display.empty=1` lines (removing old duplicates first) and keep `0600` permissions:
   ```sh
   grep -vE '^(wifi\.|es\.resolution|display\.empty)' /userdata/system/batocera.conf > /tmp/batocera.conf.merged
   cat /tmp/ps5-keep.conf >> /tmp/batocera.conf.merged
   mv /tmp/batocera.conf.merged /userdata/system/batocera.conf
   chmod 0600 /userdata/system/batocera.conf
   ```
4. Unmount the external SSD, sync, and restart EmulationStation:
   ```sh
   sync
   umount /mnt/ext-share
   rmdir /mnt/ext-share
   /etc/init.d/S31emulationstation start
   ```

---

## 6. Post-Migration Sanity Check

After unplugging the external SSD and restarting EmulationStation:

```sh
# Confirm free space on M.2:
df -h / /userdata

# Check for any broken symlinks in /userdata/roms or /userdata/system:
find /userdata/roms /userdata/system -xtype l 2>/dev/null | head -n 20

# Check if any batocera.conf wine-runner points to a missing runner:
grep 'wine-runner=' /userdata/system/batocera.conf | cut -d= -f2 | sort -u | while read -r r; do
    [ -d "/userdata/system/wine/custom/$r" ] || [ -d "/usr/wine/$r" ] || echo "MISSING RUNNER: $r"
done
```

> [!TIP]
> **Using Sinden Lightguns with your migrated library?** Head over to the [**Bonus Guide — Sinden Lightguns, Crosshairs & Recoil**](04-sinden-lightguns-and-crosshairs.md) (or run `sh /path/to/enable_all_crosshairs.sh`) to enable always-on crosshairs across all migrated systems.

---

> [**← Part 3: Upgrading Batocera**](03-upgrading-batocera.md) · [**Guide Home**](../README.md) · [**Next: Part 5 — Troubleshooting & Verification →**](06-troubleshooting-and-verification.md)
