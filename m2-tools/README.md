# PS5 Batocera Butterfly (v45) — M.2 NVMe SSD & USB-Free Boot Tools

These scripts transfer a booted USB **PS5 Batocera Butterfly (v45)** installation onto the PS5's internal **M.2 NVMe expansion SSD** (`/dev/nvme0n1`) and optionally enable **USB-free post-boot mode** so you can unplug the USB stick once Batocera finishes loading.

See [**Chapter 02 — Installing on the PS5 Internal M.2 NVMe SSD**](../docs/02-m2-nvme-install.md) for the complete walkthrough.

> **Warning:** Running `ps5-m2-install` (`m2_init`) **permanently erases `/dev/nvme0n1`**. Back up any PS5 games or data on the M.2 SSD first. Your original USB rootfs is left intact with `.usb` boot backups so you can switch back anytime.

---

## Included Scripts vs. Release Archive

- Tracked in Git:
  - [`install-tools.sh`](install-tools.sh)
  - [`scripts/ps5-m2-install`](scripts/ps5-m2-install) *(supports `--yes`, `--skip-userdata`, and `--usb-free`)*
  - [`scripts/ps5-m2-usb-free`](scripts/ps5-m2-usb-free) *(converts an existing M.2 install to USB-free post-boot)*
  - [`scripts/m2_exec.sh`](scripts/m2_exec.sh) *(instant `kexec` switch from USB into M.2)*
  - [`scripts/ps5-boot-target`](scripts/ps5-boot-target) *(works in both standard and USB-free post-boot mode)*
  - [`scripts/ps5-share-init`](scripts/ps5-share-init) *(NVMe-safe first-boot `SHARE` creator)*
- Ready-to-drop bundles with compiled `bin/{m2_init,ps5_control,kexec}` utilities live in [**GitHub Release `v2.0.0`**](https://github.com/Cheese-oOo/ps5-batocera-guide/releases/tag/v2.0.0):
  - `ps5-batocera-m2-tools-v2.0.0.zip` (for Windows File Explorer `\\BATOCERA\share\system\`)
  - `ps5-batocera-m2-tools-v2.0.0.tar.gz` (for `scp` / Linux)

---

## Quick Usage

```sh
# 1. Install binaries & scripts into /usr/local/sbin
cd /userdata/system/ps5-batocera-m2-tools
sh install-tools.sh

# 2. Install Batocera onto /dev/nvme0n1 (add --usb-free to unplug USB after boot)
/usr/local/sbin/ps5-m2-install --usb-free

# 3. Boot straight into M.2 via kexec (or reboot PS5)
/usr/local/sbin/m2_exec.sh

# Optional: convert an already-installed M.2 setup to USB-free post-boot later
/usr/local/sbin/ps5-m2-usb-free

# Toggle boot target or check status anytime (plug in boot USB if in USB-free mode)
/usr/local/sbin/ps5-boot-target status
/usr/local/sbin/ps5-boot-target usb
/usr/local/sbin/ps5-boot-target m2
```
