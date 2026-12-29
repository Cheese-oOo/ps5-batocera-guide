#!/bin/sh
set -eu

if [ "$(id -u)" -ne 0 ]; then
    echo "Error: run as root." >&2
    exit 1
fi

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
DEST="/usr/local/sbin"
mkdir -p "$DEST"

for f in m2_init ps5_control kexec; do
    if [ ! -f "$HERE/bin/$f" ]; then
        echo "Error: missing $HERE/bin/$f" >&2
        exit 1
    fi
    cp "$HERE/bin/$f" "$DEST/$f"
    chmod 0755 "$DEST/$f"
done

for f in ps5-m2-install ps5-m2-usb-free m2_exec.sh ps5-boot-target ps5-share-init; do
    if [ ! -f "$HERE/scripts/$f" ]; then
        echo "Error: missing $HERE/scripts/$f" >&2
        exit 1
    fi
    cp "$HERE/scripts/$f" "$DEST/$f"
    chmod 0755 "$DEST/$f"
done

echo "=== Verifying installed tools in $DEST ==="
"$DEST/kexec" --version
"$DEST/ps5_control" 2>&1 | head -n 1 || true
ls -lh "$DEST/m2_init" "$DEST/ps5_control" "$DEST/kexec" \
       "$DEST/ps5-m2-install" "$DEST/ps5-m2-usb-free" "$DEST/m2_exec.sh" \
       "$DEST/ps5-boot-target" "$DEST/ps5-share-init"

echo ""
echo "Installation complete!"
echo "Next steps:"
echo "  - Fresh M.2 install:      /usr/local/sbin/ps5-m2-install [--usb-free]"
echo "  - Existing M.2 USB-free:  /usr/local/sbin/ps5-m2-usb-free"
