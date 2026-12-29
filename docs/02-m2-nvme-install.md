# Part 2 of 5 — Installing on PS5 Internal M.2 NVMe (& USB-Free Boot)

> [**← Part 1: Build & First Boot**](01-build-and-flash.md) · [**Guide Home**](../README.md) · [**Next: Part 3 — Upgrading Batocera →**](03-upgrading-batocera.md)

Running Batocera off the PS5's internal **M.2 NVMe expansion slot** (`/dev/nvme0n1`) gives you full NVMe speeds and terabytes of room for ROMs, CHDs, and saves — without wearing out a USB stick.

**In this chapter:** [Hybrid Boot Modes](#how-the-hybrid-boot-architecture-works) · [Step 1: Install Tools](#step-1--download--install-ps5-batocera-m2-tools) · [Step 2: Run Installer](#step-2--run-ps5-m2-install) · [Step 3: Boot M.2 (`kexec`)](#step-3--boot-into-m2-immediately) · [Step 4: Convert Existing M.2](#step-4--converting-an-existing-m2-install-to-usb-free-post-boot) · [Management Commands](#day-to-day-m2-management-commands)

> [!CAUTION]
> **Full Drive Wipe Warning (YMMV):** `ps5-m2-install` runs `m2_init`, which **permanently erases everything on `/dev/nvme0n1`** (including any PS5 games stored on that M.2 expansion SSD). Always back up first and verify `/dev/nvme0n1` — different NVMe drives/enclosures vary, and any data loss from running disk tools on the wrong target is strictly at your own risk!

---

## How the Hybrid Boot Architecture Works

| Boot Mode | Cold Boot (~5s) | After EmulationStation Loads | USB Needed Once Booted? |
|---|---|---|---|
| **USB-Only** | Reads `bzImage` + `initrd.img` from USB `LABEL=boot` | Runs `/` and `SHARE` from USB | **Yes** |
| **Standard M.2** | Reads `bzImage` + `initrd.img` from USB `LABEL=boot` | Mounts `/dev/nvme0n1p1` (`/` + `/userdata`), keeps USB mounted at `/boot` | **Yes** |
| **USB-Free Post-Boot M.2** | Reads `bzImage` + `initrd.img` from USB `LABEL=boot` | Mounts `/dev/nvme0n1p1` (`/` + `/userdata`) and uses local `/boot` on M.2 | **No — unplug USB anytime!** |

> [!IMPORTANT]
> **Keep your small USB stick safe:** Even in **USB-free post-boot mode**, you still plug the small `LABEL=boot` USB stick back in briefly when cold-booting PS5 Linux or when running an offline Butterfly upgrade ([**Part 3**](03-upgrading-batocera.md)).

---

## Step 1 — Download & Install `ps5-batocera-m2-tools`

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

Confirm your M.2 SSD appears as `/dev/nvme0n1` alongside your USB (`sda1`/`sda2`/`sda3`):

```sh
lsblk
```

---

## Step 2 — Run `ps5-m2-install`

> [!TIP]
> **PATH Note:** On Batocera, `/usr/local/sbin` is sometimes omitted from non-login SSH shells. Always invoke M.2 tools with their full path (`/usr/local/sbin/...`).

Choose **Standard Mode** (keeps USB `/boot` mounted) or **USB-Free Post-Boot Mode** (`--usb-free`):

```sh
# Standard M.2 install (USB stays plugged in as /boot):
/usr/local/sbin/ps5-m2-install

# OR M.2 install with USB-free post-boot enabled immediately:
/usr/local/sbin/ps5-m2-install --usb-free
```

Type **`YES`** in uppercase when prompted. Your original USB rootfs stays intact with `.usb` boot backups so you can switch back anytime.

<details>
<summary><b>Click to expand what <code>ps5-m2-install</code> does step by step</b></summary>

1. Initializes `/dev/nvme0n1` with `m2_init` (PS5-safe GPT layout).
2. Formats `/dev/nvme0n1p1` as `ext4` (`LABEL=batocera-m2`).
3. Copies the entire Batocera root filesystem onto `/dev/nvme0n1p1`.
4. Copies `/userdata` (configs, BIOS, saves, ROMs) into `/batocera` on `/dev/nvme0n1p1` *(Batocera mounts `<partition>/batocera` as `/userdata` when `sharedevice=DEV <UUID>` is set)*.
5. Writes Batocera 45's `/etc/fstab` onto M.2 (omitting `LABEL=boot` and staging local `/boot/batocera-boot.conf` + `boot/batocera.board` if `--usb-free` was passed).
6. Saves `.usb` backups of `/boot/cmdline.txt` and `/boot/batocera-boot.conf` on the USB stick, then points `/boot` to `root=LABEL=batocera-m2` and `sharedevice=DEV <M2-UUID>`.

</details>

---

## Step 3 — Boot Into M.2 Immediately

Jump straight into your new M.2 rootfs using `kexec` without a cold reboot (or simply reboot your PS5 with the boot USB plugged in):

```sh
/usr/local/sbin/m2_exec.sh
```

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

Already ran `ps5-m2-install` without `--usb-free`? Convert it safely anytime with **`ps5-m2-usb-free`**:

```sh
/usr/local/sbin/ps5-m2-usb-free
```

<details>
<summary><b>Click to expand what <code>ps5-m2-usb-free</code> changes</b></summary>

1. Mounts `/dev/nvme0n1p1` (or edits `/` directly if already booted on M.2).
2. Copies `/boot/batocera-boot.conf.m2` → `<M2>/boot/batocera-boot.conf`, `boot/batocera.board` → `<M2>/boot/boot/batocera.board`, and `/boot/lib` (if present) into `<M2>/boot/`.
3. Removes the `LABEL=boot /boot vfat ...` line from `<M2>/etc/fstab`.
4. Verifies `S65values4boot` has the `/boot` mount guard so Wi-Fi/settings saves don't fail when `/boot` lives on `/`.

</details>

After your next reboot into M.2, `findmnt /boot` returns empty (meaning `/boot` is a normal directory on `/dev/nvme0n1p1`), and you can safely unplug the USB stick once EmulationStation loads.

---

## Day-to-Day M.2 Management Commands

| Command | Purpose |
|---|---|
| `/usr/local/sbin/ps5-boot-target status` | Show active mounts, boot target, and USB boot backups (mounts `LABEL=boot` temporarily if USB-free) |
| `/usr/local/sbin/ps5-boot-target usb` | Switch the boot USB target back to USB rootfs (required for offline upgrades) |
| `/usr/local/sbin/ps5-boot-target m2` | Switch the boot USB target back to the M.2 SSD |
| `/usr/local/sbin/ps5_control --fan on` | Enable optional PS5 fan control curve |
| `/usr/local/sbin/ps5_control --boost on` | Enable optional PS5 APU boost |

```sh
/usr/local/sbin/ps5-boot-target status
/usr/local/sbin/ps5-boot-target usb
/usr/local/sbin/ps5-boot-target m2
```

---

> [**← Part 1: Build & First Boot**](01-build-and-flash.md) · [**Guide Home**](../README.md) · [**Next: Part 3 — Upgrading Batocera →**](03-upgrading-batocera.md)
