#!/bin/bash
set -euo pipefail

# Stage 2 of the Zero-PC Offline PS5 Batocera Butterfly M.2 Upgrade.
# Run while booted on M.2 with your PS5 Boot USB stick plugged in.
# Syncs current Wi-Fi settings & sharedevice=INTERNAL to the USB stick,
# copies ps5-finish-upgrade onto the USB rootfs, and switches USB /boot
# to boot the USB rootfs once for the offline M.2 swap.

WORK_DIR="${WORK_DIR:-/userdata/system/ps5-upgrade}"
NEWROOT="$WORK_DIR/newroot"

if [ "$(id -u)" -ne 0 ]; then
    echo "Error: run as root." >&2
    exit 1
fi

if [ ! -f "$NEWROOT/usr/share/batocera/batocera.version" ] || [ ! -f "$NEWROOT/etc/fstab" ]; then
    echo "Error: staged rootfs not found at $NEWROOT." >&2
    echo "Run /usr/local/sbin/ps5-stage-butterfly-upgrade.sh first." >&2
    exit 1
fi

FINISH_SRC="/usr/local/sbin/ps5-finish-upgrade"
if [ ! -x "$FINISH_SRC" ]; then
    SCRIPT_DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
    if [ -x "$SCRIPT_DIR/ps5-finish-upgrade" ]; then
        FINISH_SRC="$SCRIPT_DIR/ps5-finish-upgrade"
    else
        echo "Error: ps5-finish-upgrade not found in /usr/local/sbin or $SCRIPT_DIR." >&2
        exit 1
    fi
fi

USB_BOOT_DEV=$(blkid -L boot 2>/dev/null || true)
USB_ROOT_DEV=$(blkid -L batocera 2>/dev/null || true)
USB_SHARE_DEV=$(blkid -L SHARE 2>/dev/null || true)

if [ -z "$USB_BOOT_DEV" ] || [ ! -b "$USB_BOOT_DEV" ]; then
    echo "Error: USB FAT32 partition LABEL=boot not found. Plug in your PS5 Boot USB stick first." >&2
    exit 1
fi
if [ -z "$USB_ROOT_DEV" ] || [ ! -b "$USB_ROOT_DEV" ]; then
    echo "Error: USB rootfs partition LABEL=batocera not found." >&2
    exit 1
fi

case "$USB_BOOT_DEV:$USB_ROOT_DEV:${USB_SHARE_DEV:-}" in
    */dev/nvme*)
        echo "Error: refusing to touch an NVMe partition during USB prep." >&2
        exit 1
        ;;
esac

MNT_BASE="/tmp/ps5-usb-prep.$$"
MNT_BOOT="$MNT_BASE/boot"
MNT_ROOT="$MNT_BASE/root"
MNT_SHARE="$MNT_BASE/share"

cleanup() {
    set +e
    for m in "$MNT_SHARE" "$MNT_ROOT" "$MNT_BOOT"; do
        if mountpoint -q "$m" 2>/dev/null; then
            umount "$m" 2>/dev/null || umount -l "$m" 2>/dev/null || true
        fi
    done
    rm -rf "$MNT_BASE" 2>/dev/null || true
}
trap cleanup EXIT

mkdir -p "$MNT_BOOT" "$MNT_ROOT" "$MNT_SHARE"

echo "================================================================"
echo " PS5 Batocera Butterfly Upgrade — Stage 2 (Prep Boot USB)"
echo "================================================================"
echo "USB Boot:   $USB_BOOT_DEV"
echo "USB Root:   $USB_ROOT_DEV"
echo "USB Share:  ${USB_SHARE_DEV:-<not found>}"
echo "================================================================"

echo "=== 1. Copying ps5-finish-upgrade onto USB rootfs ($USB_ROOT_DEV) ==="
mount "$USB_ROOT_DEV" "$MNT_ROOT"
mkdir -p "$MNT_ROOT/usr/local/sbin"
cp -a "$FINISH_SRC" "$MNT_ROOT/usr/local/sbin/ps5-finish-upgrade"
chmod 0755 "$MNT_ROOT/usr/local/sbin/ps5-finish-upgrade"
for helper in ps5-boot-target m2_exec.sh; do
    if [ -x "/usr/local/sbin/$helper" ]; then
        cp -a "/usr/local/sbin/$helper" "$MNT_ROOT/usr/local/sbin/$helper"
        chmod 0755 "$MNT_ROOT/usr/local/sbin/$helper"
    fi
done
umount "$MNT_ROOT"

if [ -n "$USB_SHARE_DEV" ] && [ -b "$USB_SHARE_DEV" ] && [ -f /userdata/system/batocera.conf ]; then
    echo "=== 2. Syncing PS5 Wi-Fi settings to USB SHARE ($USB_SHARE_DEV) ==="
    mount "$USB_SHARE_DEV" "$MNT_SHARE"
    mkdir -p "$MNT_SHARE/system"
    USB_CONF="$MNT_SHARE/system/batocera.conf"
    if [ -f "$USB_CONF" ]; then
        cp -p "$USB_CONF" "$USB_CONF.pre-upgrade.bak"
        grep -vE '^wifi\.' "$USB_CONF" > "$USB_CONF.tmp" || true
    else
        : > "$USB_CONF.tmp"
    fi
    grep -E '^wifi\.' /userdata/system/batocera.conf >> "$USB_CONF.tmp" || true
    mv "$USB_CONF.tmp" "$USB_CONF"
    chmod 0600 "$USB_CONF"
    umount "$MNT_SHARE"
else
    echo "=== 2. Skipping USB SHARE Wi-Fi sync (USB SHARE or M.2 batocera.conf not found) ==="
fi

echo "=== 3. Switching USB /boot ($USB_BOOT_DEV) to USB target (sharedevice=INTERNAL) ==="
mount -o rw "$USB_BOOT_DEV" "$MNT_BOOT"

if [ ! -f "$MNT_BOOT/cmdline.txt.usb" ] || [ ! -f "$MNT_BOOT/cmdline.txt.m2" ]; then
    echo "Error: expected cmdline.txt.usb and cmdline.txt.m2 on $USB_BOOT_DEV." >&2
    exit 1
fi

if [ ! -f "$MNT_BOOT/batocera-boot.conf.usb" ]; then
    cat > "$MNT_BOOT/batocera-boot.conf.usb" <<'USBCONF'
sharedevice=INTERNAL
#autoresize=true
splash.screen.enabled=0
USBCONF
fi

# Always force sharedevice=INTERNAL on USB boot so USB never stalls waiting for an unplugged drive UUID
grep -vE '^[[:space:]]*sharedevice=' "$MNT_BOOT/batocera-boot.conf.usb" > "$MNT_BOOT/batocera-boot.conf.usb.tmp" || true
printf 'sharedevice=INTERNAL\n' >> "$MNT_BOOT/batocera-boot.conf.usb.tmp"
mv "$MNT_BOOT/batocera-boot.conf.usb.tmp" "$MNT_BOOT/batocera-boot.conf.usb"

cp "$MNT_BOOT/cmdline.txt.usb" "$MNT_BOOT/cmdline.txt"
cp "$MNT_BOOT/batocera-boot.conf.usb" "$MNT_BOOT/batocera-boot.conf"

echo "  USB cmdline.txt: $(cat "$MNT_BOOT/cmdline.txt")"
echo "  USB sharedevice: $(grep '^sharedevice=' "$MNT_BOOT/batocera-boot.conf" || true)"

sync
umount "$MNT_BOOT"

echo ""
echo "================================================================"
echo " === STAGE 2 COMPLETE ==="
echo "================================================================"
echo " Next steps:"
echo "   1. Leave your PS5 Boot USB stick plugged in and REBOOT the PS5."
echo "   2. Once booted from USB, SSH back in and run:"
echo "        /usr/local/sbin/ps5-finish-upgrade"
echo "================================================================"
