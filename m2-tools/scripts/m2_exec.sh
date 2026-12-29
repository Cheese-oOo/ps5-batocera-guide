#!/bin/sh
set -eu

if [ "$(id -u)" -ne 0 ]; then
    echo "Error: run as root." >&2
    exit 1
fi

NVME_PART="/dev/nvme0n1p1"
KEXEC_BIN="${KEXEC_BIN:-/usr/local/sbin/kexec}"

if [ ! -x "$KEXEC_BIN" ]; then
    KEXEC_BIN=$(command -v kexec || true)
fi
if [ -z "$KEXEC_BIN" ] || [ ! -x "$KEXEC_BIN" ]; then
    echo "Error: kexec binary not found. Run install-tools.sh first." >&2
    exit 1
fi

if [ ! -b "$NVME_PART" ]; then
    echo "Error: $NVME_PART not found. Run m2_init and ps5-m2-install first." >&2
    exit 1
fi

ROOT_LABEL=$(blkid -s LABEL -o value "$NVME_PART" || true)
M2_UUID=$(blkid -s UUID -o value "$NVME_PART" || true)
if [ -z "$ROOT_LABEL" ] || [ -z "$M2_UUID" ]; then
    echo "Error: $NVME_PART has no ext4 label/UUID. Run ps5-m2-install first." >&2
    exit 1
fi

VMLINUZ="/boot/bzImage"
INITRD="/boot/initrd.img"
if [ ! -f "$VMLINUZ" ] || [ ! -f "$INITRD" ]; then
    echo "Error: $VMLINUZ or $INITRD not found (is /boot mounted?)." >&2
    exit 1
fi

if [ -f /boot/cmdline.txt.m2 ]; then
    CMDLINE=$(tr '\n' ' ' < /boot/cmdline.txt.m2 | sed -e 's/[[:space:]]\+/ /g' -e 's/^ //' -e 's/ $//')
elif [ -f /boot/cmdline.txt ]; then
    CMDLINE=$(tr '\n' ' ' < /boot/cmdline.txt | sed -e "s|root=[^ ]*|root=LABEL=$ROOT_LABEL|g" -e 's/[[:space:]]\+/ /g' -e 's/^ //' -e 's/ $//')
else
    CMDLINE=$(tr '\n' ' ' < /proc/cmdline | sed -e "s|root=[^ ]*|root=LABEL=$ROOT_LABEL|g" -e 's/[[:space:]]\+/ /g' -e 's/^ //' -e 's/ $//')
fi

# Ensure S11share mounts /userdata from the M.2 partition UUID on next boot
mount -o remount,rw /boot 2>/dev/null || true
if [ -f /boot/batocera-boot.conf.m2 ]; then
    cp /boot/batocera-boot.conf.m2 /boot/batocera-boot.conf
elif [ -f /boot/batocera-boot.conf ]; then
    [ -f /boot/batocera-boot.conf.usb ] || cp /boot/batocera-boot.conf /boot/batocera-boot.conf.usb
    grep -vE '^[[:space:]]*sharedevice=' /boot/batocera-boot.conf > /tmp/batocera-boot.conf.tmp || true
    printf 'sharedevice=DEV %s\n' "$M2_UUID" >> /tmp/batocera-boot.conf.tmp
    mv /tmp/batocera-boot.conf.tmp /boot/batocera-boot.conf
else
    printf 'sharedevice=DEV %s\n#autoresize=true\nsplash.screen.enabled=0\n' "$M2_UUID" > /boot/batocera-boot.conf
fi
sync

echo "Kernel:  $VMLINUZ"
echo "Initrd:  $INITRD"
echo "Root:    $NVME_PART (LABEL=$ROOT_LABEL, UUID=$M2_UUID)"
echo "Cmdline: $CMDLINE"

"$KEXEC_BIN" -l "$VMLINUZ" --initrd="$INITRD" --append="$CMDLINE"

echo "Stopping EmulationStation and syncing filesystems..."
if [ -x /etc/init.d/S31emulationstation ]; then
    /etc/init.d/S31emulationstation stop >/dev/null 2>&1 || true
fi
sync
sleep 1

echo "Executing kexec into M.2 Batocera..."
exec "$KEXEC_BIN" -e
