#!/bin/sh
set -eu

if [ "$(id -u)" -ne 0 ]; then
    echo "Error: run as root." >&2
    exit 1
fi

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
DEST_DIR="/userdata/system/sinden_recoil"
HOOK_DIR="/userdata/system/scripts"

mkdir -p "$DEST_DIR" "$HOOK_DIR"
cp "$HERE/sinden_recoil.py" "$DEST_DIR/sinden_recoil.py"
chmod 0755 "$DEST_DIR/sinden_recoil.py"

cp "$HERE/sinden_recoil.sh" "$HOOK_DIR/sinden_recoil.sh"
chmod 0755 "$HOOK_DIR/sinden_recoil.sh"

sync

echo "Installed per-game Sinden recoil switcher:"
echo "  Script : $DEST_DIR/sinden_recoil.py"
echo "  Hook   : $HOOK_DIR/sinden_recoil.sh"
echo ""
echo "Useful commands:"
echo "  python3 $DEST_DIR/sinden_recoil.py status"
echo "  python3 $DEST_DIR/sinden_recoil.py audit"
echo "  python3 $DEST_DIR/sinden_recoil.py set <system> \"<rom_filename>\" machinegun-quiet"
echo "  python3 $DEST_DIR/sinden_recoil.py export"
