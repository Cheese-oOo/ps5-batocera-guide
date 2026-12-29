# PS5 Batocera Butterfly (v45) — Zero-PC Offline M.2 Upgrade Tools

> [**← Guide Home**](../README.md) · [**Part 3 — Upgrading Batocera Butterfly (Full Walkthrough)**](../docs/03-upgrading-batocera.md)

These three scripts safely upgrade a **PS5 Batocera Butterfly M.2 NVMe** installation to the latest Butterfly build directly on the PS5 — without plugging your USB stick into a PC and without touching `/userdata` (ROMs, BIOS, saves, configs).

> [!CAUTION]
> **Never use stock `batocera-upgrade` on PS5!** Stock `batocera-upgrade` installs a PC x86_64 kernel and squashfs layout that breaks PS5 Linux boot. Always back up important saves/configs first — YMMV on bleeding-edge Butterfly dev builds.

---

## Included Scripts

| Script | Where You Run It | What It Does |
|---|---|---|
| [`install-upgrade-tools.sh`](install-upgrade-tools.sh) | On M.2 (once) | Installs the 3 upgrade scripts into `/usr/local/sbin` |
| [`ps5-stage-butterfly-upgrade.sh`](ps5-stage-butterfly-upgrade.sh) | **Stage 1** — on M.2 | Downloads Butterfly `boot.tar.xz`, extracts `batocera.update` + `rufomaculata.update`, preserves PS5 kernel `7.3.3` modules/firmware/fstab/tools/users, re-applies all PS5 & Sinden fixes, runs syntax checks |
| [`ps5-prep-usb-upgrade.sh`](ps5-prep-usb-upgrade.sh) | **Stage 2** — on M.2 (with boot USB plugged in) | Syncs PS5 Wi-Fi settings to USB `SHARE`, forces `sharedevice=INTERNAL` on USB boot, copies `ps5-finish-upgrade` to USB rootfs, switches USB `/boot` to USB target |
| [`ps5-finish-upgrade`](ps5-finish-upgrade) | **Stage 3** — booted on USB | Performs a ~30s offline `rsync` swap onto `/dev/nvme0n1p1` excluding `/batocera` (`/userdata`) & `/boot`, verifies the new OS, cleans staging, and switches `/boot` back to M.2 |

---

## Quick Usage

```sh
# One-time install (from extracted ps5-batocera-upgrade-tools-v2.0.0 archive):
sh install-upgrade-tools.sh

# Stage 1 (booted on M.2 — USB not needed yet):
/usr/local/sbin/ps5-stage-butterfly-upgrade.sh

# Stage 2 (plug in PS5 Boot USB stick, still booted on M.2):
/usr/local/sbin/ps5-prep-usb-upgrade.sh
reboot

# Stage 3 (after PS5 boots from USB, SSH back in):
/usr/local/sbin/ps5-finish-upgrade
reboot
```
