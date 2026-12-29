# 01 — Building & First Boot on PS5

> [← Guide Home](../README.md) | [Next: 02 — M.2 NVMe SSD & USB-Free Boot →](02-m2-nvme-install.md)

This chapter walks through building a bootable **PS5 Batocera Butterfly (v45)** image from source using Docker (on Linux or Windows WSL2 + Docker Desktop), flashing it to USB, and completing first boot.

---

## 1. Prerequisites

- **Hardware:**
  - PlayStation 5 configured to boot a PS5 Linux kernel (`bzImage` + `initrd.img` + `cmdline.txt` + `vram.txt` from a FAT32 USB partition).
  - USB 3.0 flash drive or SSD (`32 GB+` for USB-only use, or a small `32 GB` stick if migrating to an internal M.2 NVMe SSD in [Chapter 02](02-m2-nvme-install.md)).
  - Optional: USB keyboard (handy for `Ctrl+Alt+F3` local shell) and 1–2 Sinden Lightguns.
- **Build Host (Linux or Windows WSL2 + Docker Desktop):**
  - Docker with `--privileged` support (`linux/amd64`).
  - **~35 GB free disk space** (for kernel source, `batocera-x86_64-45-*.img.gz`, extracted chroot, and the final `16 GB` `.img`).

---

## 2. Clone & Apply the PS5 Batocera Butterfly Patches

All three patches in [`patches/`](../patches/) apply cleanly on top of [`ps5-linux/ps5-linux-image`](https://github.com/ps5-linux/ps5-linux-image) (verified against commit `7ce4aa3`, `PATCHES_REF=kernel-7.3.3-846e182`):

```bash
git clone https://github.com/Cheese-oOo/ps5-batocera-guide.git
git clone https://github.com/ps5-linux/ps5-linux-image.git
cd ps5-linux-image
git checkout 7ce4aa3

git apply --check ../ps5-batocera-guide/patches/*.patch
git apply ../ps5-batocera-guide/patches/*.patch
```

### What the 3 Patches Fix Automatically

| Patch | File(s) Modified | What It Solves |
|---|---|---|
| [`01-kernel-uvc-sinden.patch`](../patches/01-kernel-uvc-sinden.patch) | `docker/kernel-builder/build.sh` | Enables V4L2 + UVC camera modules (`MEDIA_SUPPORT=m`, `MEDIA_CAMERA_SUPPORT=y`, `VIDEO_DEV=m`, `USB_VIDEO_CLASS=m`, `USB_VIDEO_CLASS_INPUT_EVDEV=y`) in Linux `7.3.3` so Sinden cameras enumerate as `/dev/video*` |
| [`02-batocera-butterfly-ps5-sinden.patch`](../patches/02-batocera-butterfly-ps5-sinden.patch) | `distros/batocera/build-rootfs.sh` | Unsquashes **both** `/boot/batocera` and `/boot/rufomaculata`; adds Docker `mknod` loop fallback; forces `MODULES=most` in initramfs; configures `amdgpu dpm=0 gpu_recovery=0`, `uinput`, IW620 Wi-Fi (`moal`/`mlan0`), BusyBox SysVinit hooks (`S06ps5firmware`, `S07ps5share`, `S08connman` 25s + `mlan`, `S13ps5wifi`, `S33ps5bt`, `S65values4boot` `/boot` guard); binds DualSense hotkeys in `batocera_launch_libretro/emulator.py`; fixes `batocera-storage-manager` for M.2/external `SHARE`; applies Sinden runtime fixes (`S00ps5runexec`, `libCameraInterface.so` `0755`, `LD_PRELOAD=/usr/lib/libjpeg.so.8`) |
| [`03-default-butterfly-channel.patch`](../patches/03-default-butterfly-channel.patch) | `build_image.sh`, `distros/batocera/build-rootfs.sh` | Switches default `BATOCERA_INDEX_URL` to `https://mirrors.o2switch.fr/batocera/x86_64/butterfly/last/` and forwards `BATOCERA_INDEX_URL`/`BATOCERA_URL` into Docker |

---

## 3. (Optional) Pre-Stage the Batocera Butterfly `.img.gz`

Batocera's upstream mirror (`mirrors.o2switch.fr`) throttles sustained single-connection downloads (~250 KB/s for `.img.gz`). If you already downloaded `batocera-x86_64-45-YYYYMMDD.img.gz` from `https://mirrors.o2switch.fr/batocera/x86_64/butterfly/last/`, drop it into `work/cache/` using the normalized filename (without `-x86_64`):

```bash
mkdir -p work/cache
cp /path/to/batocera-x86_64-45-20261229.img.gz work/cache/batocera-45-20261229.img.gz
```

---

## 4. Run the Build

```bash
./build_image.sh --distro batocera
```

To target a specific channel or exact image URL:

```bash
BATOCERA_INDEX_URL="https://mirrors.o2switch.fr/batocera/x86_64/butterfly/last/" \
  ./build_image.sh --distro batocera
```

### Build Outputs

When complete, you will have:
- `output/ps5-batocera.img` — `16000 MB` GPT disk image:
  - **Partition 1:** `ext4` (`LABEL=batocera`) — unsquashed Batocera Butterfly v45 root filesystem
  - **Partition 2:** `FAT32` (`LABEL=boot`) — PS5 Linux boot partition
- `linux-bin/linux-ps5_7.3.3_amd64.deb` — PS5 Linux `7.3.3` kernel package with NXP IW620 Wi-Fi & Sinden UVC modules

---

## 5. Flash to USB & Verify `/boot`

1. Flash `output/ps5-batocera.img` to your USB 3.0 drive using **Rufus**, **balenaEtcher**, or Linux `dd`:
   ```bash
   sudo dd if=output/ps5-batocera.img of=/dev/sdX bs=4M status=progress conv=fsync
   ```
   *(Replace `/dev/sdX` with your USB drive — double-check with `lsblk` first!)*

2. Inspect the `FAT32` `boot` partition (`LABEL=boot`). It should contain:
   - `bzImage` (Linux `7.3.3`)
   - `initrd.img`
   - `cmdline.txt`:
     ```text
     root=LABEL=batocera rw rootwait console=ttyTitania0 console=tty0 video=DP-1:1920x1080@60 mitigations=off idle=halt preempt=full
     ```
   - `vram.txt`: `0x20000000`
   - `batocera-boot.conf` (`sharedevice=INTERNAL`, `#autoresize=true` commented out)
   - `boot/batocera.board` (`x86_64`)

> **Windows Disk Management Tip:** On removable USB sticks, Windows may not auto-assign a drive letter to Partition 2 (`FAT32` ESP) if Partition 1 is `ext4`. That is normal — PS5 Linux reads the `FAT32` partition directly regardless of Windows drive letters.

---

## 6. First Boot & Post-Boot Verification

1. Plug the USB drive into a **rear SuperSpeed USB 3.0 port** on the PS5 and boot into PS5 Linux.
2. On first boot, `/etc/init.d/S07ps5share` automatically extends the GPT table and formats Partition 3 (`LABEL=SHARE`, `ext4`) so `/userdata` is disk-backed instead of falling back to a `256 MB` tmpfs.
3. Connect to Wi-Fi via **Main Menu → Network Settings** (or Ethernet).
4. SSH into your PS5 to verify everything came up cleanly:
   - Default credentials on fresh builds: **`root` / `ps5`** (and `ps5` / `ps5`) — *(note: standard Batocera defaults to `root` / `linux` if you import a PC `batocera.conf` or reset root password)*.

```sh
ssh root@<PS5-IP>

uname -r                                # Expected: 7.3.3
cat /usr/share/batocera/batocera.version
findmnt -no SOURCE,FSTYPE,TARGET / /boot /userdata
df -h / /userdata
lsmod | grep -E 'moal|uvcvideo|uinput'
```

- `/userdata` should be backed by `/dev/sda3` (`ext4`), **not** `tmpfs`.
- `/boot` must be mounted at `/boot` (never `/boot/efi`, because `batocera-part` greps `/proc/mounts` for `/boot`).

---

> [← Guide Home](../README.md) | [Next: 02 — M.2 NVMe SSD & USB-Free Boot →](02-m2-nvme-install.md)
