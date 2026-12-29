# 05 — Migrating an Existing Batocera SSD (`SHARE`) Onto PS5 M.2

> [← 04 — Sinden Lightguns & Crosshairs](04-sinden-lightguns-and-crosshairs.md) | [Guide Home](../README.md) | [Next: 06 — Troubleshooting & Verification →](06-troubleshooting-and-verification.md)

Already have a loaded Batocera PC or external SSD full of ROMs, BIOS, Wine/TeknoParrot runners, saves, bezels, themes, and scripts? This chapter shows how to copy the **entire external Batocera `SHARE` partition** onto your PS5 internal M.2 SSD cleanly — without breaking PS5 Wi-Fi, audio, resolution, or storage detection.

---

## 1. Why Stock Batocera Fails to Mount External Batocera `SHARE` Drives on PS5 M.2

Two bugs in stock `/usr/bin/batocera-storage-manager` affect PS5 M.2 installs:

1. **Bind-Mounted `/userdata` Syntax:** On PS5 M.2, `findmnt -n -o SOURCE /userdata` returns `/dev/nvme0n1p1[/batocera]`. Stock `is_system_disk()` passes that bracketed string straight to `lsblk`, failing to recognize `nvme0n1` as the system disk.
2. **External `SHARE` Partition Rejected as Android:** Stock `android_regex` matches `PARTLABEL=userdata`, causing Batocera to ignore or reject an external Batocera SSD whose `SHARE` partition happens to carry `PARTLABEL=userdata`.

Both bugs are fixed in [`patches/02-batocera-butterfly-ps5-sinden.patch`](../patches/02-batocera-butterfly-ps5-sinden.patch) and preserved automatically by `upgrade-tools/ps5-stage-butterfly-upgrade.sh`. If you need to check why an external drive wasn't auto-mounted, inspect `/var/log/batocera-storage.log`.

---

## 2. Check USB Port Speed Before Copying Hundreds of Gigabytes!

Before starting a large copy (e.g. 300–500 GB), check your enclosure's negotiated USB speed!
- The PS5's **front USB-A port** (on original Fat models) is **USB 2.0 (`480M`, ~35 MB/s)** — copying 400 GB there takes **3+ hours**.
- The PS5's **rear USB-A SuperSpeed ports** (or front USB-C SuperSpeed port) run at **USB 3.2 Gen 2 (`5000M`–`10000M`, ~200–400 MB/s)** — copying 400 GB takes **~20–35 minutes**.

Plug your external SSD into a **rear SuperSpeed port** and verify speed with `lsusb -t`:

```sh
lsusb -t
```

Look for `5000M` or `10000M` on `usb-storage` / `uas` (if it says `480M`, move to a rear port or swap to a USB 3 data cable).

---

## 3. Clean Up `mergerfs` First (If Previously Used)

If you previously mounted the external drive via Batocera's **Storage Device / `mergerfs.roms`** feature, unmount `mergerfs` and clear `mergerfs.roms=` **before** copying so you don't copy a directory onto itself!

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

1. Identify your external SSD's `SHARE` partition (e.g. `/dev/sdb2`, **not** `/dev/nvme0n1p1` or your boot USB `/dev/sda*`):
   ```sh
   lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTLABEL,MOUNTPOINTS
   ```
2. Mount it read-only at `/mnt/ext-share`:
   ```sh
   mkdir -p /mnt/ext-share
   mount -o ro /dev/sdX2 /mnt/ext-share
   ls /mnt/ext-share   # Should list: bios, roms, saves, system, decorations, themes, etc.
   ```
3. **Back up your working PS5 `batocera.conf` first!**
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
   *(Tip: run inside `nohup ... > /tmp/copy.log 2>&1 &` if copying over Wi-Fi SSH so a dropped SSH session won't interrupt the transfer!)*

---

## 5. Merge `batocera.conf` Safely (Preserve PS5 Hardware Settings!)

**Never blindly overwrite** your PS5's `/userdata/system/batocera.conf` with a PC `batocera.conf`! A PC `batocera.conf` often contains:
- A PC PCI sound card address like `audio.profile=output:hdmi-surround@alsa_card.pci-0000_25_00.1` — this breaks HDMI audio on PS5!
- Different Wi-Fi credentials or disabled Wi-Fi.
- PC-specific display modes or `es.resolution` values.

Safe merge checklist:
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

# Optional: apply always-on lightgun crosshairs across all migrated systems:
sh /path/to/enable_all_crosshairs.sh
```

---

> [← 04 — Sinden Lightguns & Crosshairs](04-sinden-lightguns-and-crosshairs.md) | [Guide Home](../README.md) | [Next: 06 — Troubleshooting & Verification →](06-troubleshooting-and-verification.md)
