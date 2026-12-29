# Part 1 of 5 — Building & First Boot on PS5

> [**← Guide Home**](../README.md) · **Core Guide (Part 1 of 5)** · [**Next: Part 2 — M.2 NVMe SSD & USB-Free Boot →**](02-m2-nvme-install.md)

Build a bootable **PS5 Batocera Butterfly (v45)** disk image from source using Docker (on Linux or Windows WSL2 + Docker Desktop), flash it to USB, and verify your first boot on PS5 hardware.

**In this chapter:** [1. Prerequisites](#1-prerequisites) · [2. Clone & Patch](#2-clone--apply-the-ps5-batocera-butterfly-patches) · [3. Pre-Stage `.img.gz`](#3-optional-pre-stage-the-batocera-butterfly-imggz) · [4. Run Build](#4-run-the-build) · [5. Flash & Verify `/boot`](#5-flash-to-usb--verify-boot) · [6. First Boot](#6-first-boot--post-boot-verification)

> [!WARNING]
> **YMMV & Drive Safety:** Building and flashing modifies disk partitions and was tested on Batocera Butterfly dev builds (`7ce4aa3`, Linux `7.3.3`). Always double-check `/dev/sdX` with `lsblk` before writing (`dd`) — wiping the wrong drive is on you, not this guide!

---

## 1. Prerequisites

| Component | Requirements |
|---|---|
| **PS5 Hardware** | PlayStation 5 configured to boot a PS5 Linux kernel (`bzImage` + `initrd.img` + `cmdline.txt` + `vram.txt` from a FAT32 USB partition) |
| **USB Storage** | USB 3.0 flash drive or SSD (`32 GB+` for USB-only use, or a small `32 GB` stick if moving to internal M.2 NVMe in [**Part 2**](02-m2-nvme-install.md)) |
| **Optional Peripherals** | USB keyboard (`Ctrl+Alt+F3` local shell) and 1–2 Sinden Lightguns (see the [**Bonus Sinden Guide**](04-sinden-lightguns-and-crosshairs.md)) |
| **Build Host** | Linux or Windows WSL2 + Docker Desktop with `--privileged` `linux/amd64` support |
| **Build Disk Space** | **~35 GB free** (kernel source, `batocera-x86_64-45-*.img.gz`, extracted chroot, and the final `16 GB` `.img`) |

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
| [`01-kernel-uvc-sinden.patch`](../patches/01-kernel-uvc-sinden.patch) | `docker/kernel-builder/build.sh` | Compiles V4L2 + UVC camera modules into Linux `7.3.3` so Sinden cameras enumerate as `/dev/video*` |
| [`02-batocera-butterfly-ps5-sinden.patch`](../patches/02-batocera-butterfly-ps5-sinden.patch) | `distros/batocera/build-rootfs.sh` | Extracts both `batocera` + `rufomaculata` squashfs images, sets up PS5 Wi-Fi/BT/GPU/M.2 storage & DualSense hotkeys, and bakes in Sinden runtime fixes |
| [`03-default-butterfly-channel.patch`](../patches/03-default-butterfly-channel.patch) | `build_image.sh`, `distros/batocera/build-rootfs.sh` | Defaults `BATOCERA_INDEX_URL` to `https://mirrors.o2switch.fr/batocera/x86_64/butterfly/last/` and forwards env vars into Docker |

<details>
<summary><b>Click to expand exact technical details included in Patches 01 &amp; 02</b></summary>

- **Patch 01 (`docker/kernel-builder/build.sh`):** Enables `MEDIA_SUPPORT=m`, `MEDIA_CAMERA_SUPPORT=y`, `VIDEO_DEV=m`, `USB_VIDEO_CLASS=m`, `USB_VIDEO_CLASS_INPUT_EVDEV=y`.
- **Patch 02 (`distros/batocera/build-rootfs.sh`):**
  - Unsquashes **both** `/boot/batocera` and `/boot/rufomaculata`.
  - Adds Docker `mknod` loop fallback and forces `MODULES=most` in initramfs.
  - Configures `amdgpu dpm=0 gpu_recovery=0`, `uinput`, and IW620 Wi-Fi (`moal`/`mlan0`).
  - Installs BusyBox SysVinit hooks (`S06ps5firmware`, `S07ps5share`, `S08connman` 25s + `mlan`, `S13ps5wifi`, `S33ps5bt`, `S65values4boot` `/boot` guard).
  - Binds DualSense hotkeys in `batocera_launch_libretro/emulator.py`.
  - Fixes `batocera-storage-manager` for M.2/external `SHARE`.
  - Applies Sinden runtime fixes (`S00ps5runexec`, `libCameraInterface.so` `0755`, `LD_PRELOAD=/usr/lib/libjpeg.so.8`).

</details>

---

## 3. (Optional) Pre-Stage the Batocera Butterfly `.img.gz`

> [!TIP]
> **Download Speed Tip:** Batocera's upstream mirror (`mirrors.o2switch.fr`) throttles sustained single-connection downloads (~250 KB/s for `.img.gz`). If you already grabbed `batocera-x86_64-45-YYYYMMDD.img.gz` from `https://mirrors.o2switch.fr/batocera/x86_64/butterfly/last/`, drop it into `work/cache/` using the normalized filename (without `-x86_64`) to skip the slow download inside Docker:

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

| Output Path | Contents |
|---|---|
| `output/ps5-batocera.img` | `16000 MB` GPT image: **Partition 1** (`ext4`, `LABEL=batocera` rootfs) + **Partition 2** (`FAT32`, `LABEL=boot` PS5 boot partition) |
| `linux-bin/linux-ps5_7.3.3_amd64.deb` | PS5 Linux `7.3.3` kernel package with NXP IW620 Wi-Fi & Sinden UVC modules |

---

## 5. Flash to USB & Verify `/boot`

> [!CAUTION]
> **Double-check your target device before running `dd`!** Check `lsblk` first and confirm `/dev/sdX` is your USB drive — never point `dd` at an internal system disk.

1. Flash `output/ps5-batocera.img` to your USB 3.0 drive using **Rufus**, **balenaEtcher**, or Linux `dd`:
   ```bash
   sudo dd if=output/ps5-batocera.img of=/dev/sdX bs=4M status=progress conv=fsync
   ```
2. Verify that the `FAT32` `boot` partition (`LABEL=boot`) contains:
   - `bzImage` (Linux `7.3.3`) & `initrd.img`
   - `cmdline.txt`:
     ```text
     root=LABEL=batocera rw rootwait console=ttyTitania0 console=tty0 video=DP-1:1920x1080@60 mitigations=off idle=halt preempt=full
     ```
   - `vram.txt` (`0x20000000`)
   - `batocera-boot.conf` (`sharedevice=INTERNAL`, `#autoresize=true` commented out)
   - `boot/batocera.board` (`x86_64`)

> [!NOTE]
> **Windows Disk Management Tip:** On removable USB sticks, Windows may not auto-assign a drive letter to Partition 2 (`FAT32` ESP) if Partition 1 is `ext4`. That is normal — PS5 Linux reads the `FAT32` partition directly regardless of Windows drive letters.

---

## 6. First Boot & Post-Boot Verification

1. Plug the USB drive into a **rear SuperSpeed USB 3.0 port** on the PS5 and boot into PS5 Linux.
2. On first boot, `/etc/init.d/S07ps5share` automatically extends the GPT table and formats Partition 3 (`LABEL=SHARE`, `ext4`) so `/userdata` is disk-backed instead of falling back to a `256 MB` tmpfs.
3. Connect to Wi-Fi via **Main Menu → Network Settings** (or Ethernet).
4. SSH into your PS5 to verify everything came up cleanly:
   - Default credentials on fresh builds: **`root` / `ps5`** (and `ps5` / `ps5`) — *(standard Batocera defaults to `root` / `linux` if you import a PC `batocera.conf` or reset the root password)*.

```sh
ssh root@<PS5-IP>

uname -r                                # Expected: 7.3.3
cat /usr/share/batocera/batocera.version
findmnt -no SOURCE,FSTYPE,TARGET / /boot /userdata
df -h / /userdata
lsmod | grep -E 'moal|uvcvideo|uinput'
```

**Healthy First-Boot Checklist:**
- [ ] `uname -r` prints `7.3.3`.
- [ ] `/userdata` is backed by `/dev/sda3` (`ext4`), **not** a `256 MB` `tmpfs`.
- [ ] `/boot` is mounted at `/boot` (never `/boot/efi`, because `batocera-part` greps `/proc/mounts` for `/boot`).
- [ ] `lsmod` shows `moal`, `uvcvideo`, and `uinput`.

---

> [**← Guide Home**](../README.md) · **Core Guide (Part 1 of 5)** · [**Next: Part 2 — M.2 NVMe SSD & USB-Free Boot →**](02-m2-nvme-install.md)
