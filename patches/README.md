# PS5 Linux Patches for Batocera Butterfly (v45) & Sinden Lightgun

> [**← Guide Home**](../README.md) · [**Part 1 — Building & First Boot on PS5**](../docs/01-build-and-flash.md)

All three patches in this folder apply cleanly in sequence (`01` → `02` → `03`) on top of [`ps5-linux/ps5-linux-image`](https://github.com/ps5-linux/ps5-linux-image) *(tested against commit `7ce4aa3`, `PATCHES_REF=kernel-7.3.3-846e182`)*.

> [!NOTE]
> **YMMV Note:** If [`ps5-linux/ps5-linux-image`](https://github.com/ps5-linux/ps5-linux-image) updates past `7ce4aa3`, check out `7ce4aa3` first or inspect `git apply --check` output before building.

---

## Included Patches

| Patch | File(s) Touched | Purpose |
|---|---|---|
| [`01-kernel-uvc-sinden.patch`](01-kernel-uvc-sinden.patch) | `docker/kernel-builder/build.sh` | Enables Linux `7.3.3` V4L2 + UVC camera kernel modules (`uvcvideo.ko`, `videodev.ko`) for Sinden IR cameras & USB webcams |
| [`02-batocera-butterfly-ps5-sinden.patch`](02-batocera-butterfly-ps5-sinden.patch) | `distros/batocera/build-rootfs.sh` | Full Butterfly dual-squashfs extraction, PS5 Wi-Fi/BT/GPU/storage/DualSense fixes, and Sinden Mono runtime fixes |
| [`03-default-butterfly-channel.patch`](03-default-butterfly-channel.patch) | `build_image.sh`, `distros/batocera/build-rootfs.sh` | Switches default `BATOCERA_INDEX_URL` to `x86_64/butterfly/last/` and forwards `BATOCERA_INDEX_URL`/`BATOCERA_URL` into Docker |

<details>
<summary><b>Click to expand every change inside <code>01</code> and <code>02</code></b></summary>

- **`01-kernel-uvc-sinden.patch` (`docker/kernel-builder/build.sh`):**
  - Enables `MEDIA_SUPPORT=m`, `MEDIA_SUPPORT_FILTER=y`, `MEDIA_CAMERA_SUPPORT=y`, `MEDIA_USB_SUPPORT=y`, `MEDIA_CONTROLLER=y`, `VIDEO_DEV=m`, `USB_VIDEO_CLASS=m`, and `USB_VIDEO_CLASS_INPUT_EVDEV=y`.
- **`02-batocera-butterfly-ps5-sinden.patch` (`distros/batocera/build-rootfs.sh`):**
  - Adds Docker `/dev/loopN` `mknod` fallback before `losetup -Pf`.
  - Extracts Butterfly's secondary `/boot/rufomaculata` squashfs on top of `$CHROOT` so `/usr/lib/libretro/` cores and `mame` are included.
  - Installs PS5 `linux-ps5` kernel `7.3.3`, NXP IW620 Wi-Fi (`moal`/`mlan`), host `mkinitramfs` (`MODULES=most`), `amdgpu dpm=0 gpu_recovery=0`, and `uinput` autoload.
  - Patches `batocera_launch_libretro/emulator.py` (Batocera 44/45+) and legacy `configgen/libretroControllers.py` to bind gamepad hotkey combos (`start`, `select`, `pageup`, `pagedown`).
  - Writes Batocera 45 virtual-filesystem `/etc/fstab` and disables `#autoresize=true` so `S07ps5share` / `ps5-share-init` can create `SHARE` safely on first boot.
  - Fixes BusyBox SysVinit Wi-Fi/BT init (`S06ps5firmware`, `S33ps5bt`, `S08connman` `(wlan|mlan)` + 25s timeout, `S65values4boot` `/boot` guard, `S13ps5wifi`).
  - Patches `/usr/bin/batocera-storage-manager` for M.2 bind-mounted `/userdata` and external `SHARE` (`part_label=userdata`) drives.
  - Applies Sinden runtime fixes: `/etc/init.d/S00ps5runexec` (`mount -o remount,exec /run`), `chmod 0755 /usr/share/sinden/libCameraInterface.so`, and `LD_PRELOAD=/usr/lib/libjpeg.so.8` in `/usr/bin/virtual-sindenlightgun-add`.

</details>

---

## Applying the Patches

```bash
git clone https://github.com/Cheese-oOo/ps5-batocera-guide.git
git clone https://github.com/ps5-linux/ps5-linux-image.git
cd ps5-linux-image
git checkout 7ce4aa3

git apply --check ../ps5-batocera-guide/patches/*.patch
git apply ../ps5-batocera-guide/patches/*.patch

./build_image.sh --distro batocera
```
