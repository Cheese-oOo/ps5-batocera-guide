#!/bin/sh
set -eu

if [ "$(id -u)" -ne 0 ]; then
    echo "Error: run as root." >&2
    exit 1
fi

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
DEST="/usr/local/sbin"
mkdir -p "$DEST"

for f in ps5-stage-butterfly-upgrade.sh ps5-prep-usb-upgrade.sh ps5-finish-upgrade; do
    if [ ! -f "$HERE/$f" ]; then
        echo "Error: missing $HERE/$f" >&2
        exit 1
    fi
    cp "$HERE/$f" "$DEST/$f"
    chmod 0755 "$DEST/$f"
done

echo "=== Installed PS5 Batocera Butterfly Upgrade Tools in $DEST ==="
ls -lh "$DEST/ps5-stage-butterfly-upgrade.sh" \
       "$DEST/ps5-prep-usb-upgrade.sh" \
       "$DEST/ps5-finish-upgrade"

echo ""
echo "Next step (while booted on M.2): run '/usr/local/sbin/ps5-stage-butterfly-upgrade.sh'"
