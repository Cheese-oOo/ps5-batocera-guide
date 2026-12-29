# 02 — Installing on the PS5 Internal M.2 NVMe SSD (& USB-Free Post-Boot)

> [← 01 — Build & First Boot](01-build-and-flash.md) | [Guide Home](../README.md) | [Next: 03 — Upgrading Batocera →](03-upgrading-batocera.md)

Running Batocera off the PS5's internal **M.2 NVMe expansion slot** (`/dev/nvme0n1`) gives you full NVMe load speeds and terabytes of room for ROMs, CHDs, Wine/TeknoParrot games, and saves — without wearing out a USB stick.

---

## How the Hybrid Boot Architecture Works

| Boot Stage | What Reads What | USB Needed? |
|---|---|---|
| **Cold Boot (first ~5 seconds)** | PS5 Linux loads `bzImage`, `initrd.img`, and `cmdline.txt` from the small FAT32 USB stick (`LABEL=boot`) | **Yes** — USB must be plugged in when starting Linux |
| **Normal Operation (Standard M.2 Mode)** | Linux mounts `/dev/nvme0n1p1` as `/` and `/userdata`, and mounts the USB `FAT32` partition at `/boot` | **Yes** — leave the small USB stick plugged in |
| **Normal Operation (USB-Free Post-Boot Mode)** | Linux mounts `/dev/nvme0n1p1` as `/` and `/userdata`, and reads `/boot/batocera-boot.conf` directly from M.2 (`LABEL=boot` removed from M.2 `/etc/fstab`) | **No** — once EmulationStation loads, you can **unplug the USB stick completely**! |

> **Keep your USB stick safe:** Even in **USB-free post-boot mode**, you still plug the small USB stick back in briefly when cold-booting PS5 Linux or when running an offline Butterfly upgrade ([Chapter 03](03-upgrading-batocera.md)).

---

## Step 1 — Download & Install `ps5-batocera-m2-tools`

> **WARNING:** `ps5-m2-install` runs `m2_init`, which **permanently erases everything on `/dev/nvme0n1`** (including any PS5 games stored on that M.2 expansion drive). Back up first!

1. Download **`ps5-batocera-m2-tools-v2.0.0.tar.gz`** (or `.zip`) from [**GitHub Release `v2.0.0`**](https://github.com/Cheese-oOo/ps5-batocera-guide/releases/tag/v2.0.0).
2. Boot PS5 Batocera from your USB stick and copy the bundle onto `/userdata/system/`:
   - **Windows File Explorer:** Extract the `.zip` into `\\BATOCERA\share\system\ps5-batocera-m2-tools`
   - **SSH / `scp`:**
     ```bash
     scp ps5-batocera-m2-tools-v2.0.0.tar.gz root@<PS5-IP>:/userdata/system/
     ```
3. SSH into the PS5 and install the utilities into `/usr/local/sbin`:
   ```sh
   cd /userdata/system
   tar -xzf ps5-batocera-m2-tools-v2.0.0.tar.gz   # skip if you extracted the .zip
   cd ps5-batocera-m2-tools
   sh install-tools.sh
   ```

Verify your M.2 SSD appears as `/dev/nvme0n1`:

```sh
lsblk
```

Expected output shows your USB (`sda1`/`sda2`/`sda3`) and your internal NVMe (`nvme0n1`).

---

## Step 2 — Run `ps5-m2-install`

> **PATH Tip:** On Batocera, `/usr/local/sbin` is sometimes omitted from default non-login shells. If `ps5-m2-install` says `command not found`, run it with its full path: `/usr/local/sbin/ps5-m2-install`.

Choose either **Standard Mode** (keeps USB `/boot` mounted) or **USB-Free Post-Boot Mode** (`--usb-free`):

```sh
# Standard M.2 install (USB stays plugged in as /boot):
/usr/local/sbin/ps5-m2-install

# OR M.2 install with USB-free post-boot enabled immediately:
/usr/local/sbin/ps5-m2-install --usb-free
```

Type **`YES`** in uppercase when prompted. The installer will:
1. Initialize `/dev/nvme0n1` with `m2_init` (PS5-safe GPT layout).
2. Format `/dev/nvme0n1p1` as `ext4` (`LABEL=batocera-m2`).
3. Copy the entire Batocera root filesystem onto `/dev/nvme0n1p1`.
4. Copy `/userdata` (configs, BIOS, saves, ROMs) into `/batocera` on `/dev/nvme0n1p1` *(Batocera mounts `<partition>/batocera` as `/userdata` when `sharedevice=DEV <UUID>` is set!)*.
5. Write Batocera 45's `/etc/fstab` onto M.2 (omitting `LABEL=boot` and staging local `/boot/batocera-boot.conf` + `boot/batocera.board` if `--usb-free` was passed).
6. Save `.usb` backups of `/boot/cmdline.txt` and `/boot/batocera-boot.conf` on the USB stick, then point `/boot` to `root=LABEL=batocera-m2` and `sharedevice=DEV <M2-UUID>`.

---

## Step 3 — Boot Into M.2 Immediately

You can jump straight into your new M.2 rootfs using `kexec` without a cold reboot:

```sh
/usr/local/sbin/m2_exec.sh
```

Or simply reboot your PS5 with the boot USB plugged in.

### Verify You Are Running on M.2

```sh
df -h / /userdata
for m in / /boot /userdata; do
    findmnt -no SOURCE,TARGET "$m" 2>/dev/null || echo "(local dir on /) $m"
done
```

Expected output:

```text
Filesystem      Size  Used Avail Use% Mounted on
/dev/nvme0n1p1  938G   13G  878G   2% /
/dev/nvme0n1p1  938G   13G  878G   2% /userdata
```

*(Note: `/userdata` appears as `/dev/nvme0n1p1[/batocera]` in `findmnt` — that is normal and handled by our `batocera-storage-manager` fix.)*

---

## Step 4 — Converting an Existing M.2 Install to USB-Free Post-Boot

Already ran `ps5-m2-install` without `--usb-free`? You can convert it safely at any time with **`ps5-m2-usb-free`** (included in `m2-tools/scripts/ps5-m2-usb-free`):

```sh
/usr/local/sbin/ps5-m2-usb-free
```

What `ps5-m2-usb-free` does:
1. Mounts `/dev/nvme0n1p1` (or edits `/` directly if already booted on M.2).
2. Copies `/boot/batocera-boot.conf.m2` → `<M2>/boot/batocera-boot.conf`, `boot/batocera.board` → `<M2>/boot/boot/batocera.board`, and `/boot/lib` (if present) into `<M2>/boot/`.
3. Removes the `LABEL=boot /boot vfat ...` line from `<M2>/etc/fstab`.
4. Verifies `S65values4boot` has the `/boot` mount guard so Wi-Fi/settings saves don't fail when `/boot` lives on `/`.

After your next reboot into M.2, `findmnt /boot` returns empty (meaning `/boot` is a normal directory on `/dev/nvme0n1p1`), and you can safely unplug the USB stick once EmulationStation loads.

---

## Day-to-Day M.2 Management Commands

```sh
# Check active mounts, boot target, and USB boot backups (mounts LABEL=boot temporarily if USB-free):
/usr/local/sbin/ps5-boot-target status

# Switch the USB stick's boot target back to USB rootfs (needed for offline upgrades):
/usr/local/sbin/ps5-boot-target usb

# Switch the USB stick's boot target back to M.2 SSD:
/usr/local/sbin/ps5-boot-target m2

# Optional PS5 fan & boost controls:
/usr/local/sbin/ps5_control --fan on
/usr/local/sbin/ps5_control --boost on
```

---

> [← 01 — Build & First Boot](01-build-and-flash.md) | [Guide Home](../README.md) | [Next: 03 — Upgrading Batocera →](03-upgrading-batocera.md)
