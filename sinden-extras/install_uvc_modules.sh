#!/bin/sh
set -eu

# Hot-install Linux 7.3.3 UVC camera modules + PS5 Sinden runtime fixes
# onto an already-booted PS5 Batocera Butterfly image (run as root).

FORCE=0
ARCHIVE=""

usage() {
    echo "Usage: $(basename "$0") [--force] /path/to/ps5-uvc-modules-7.3.3.tar.gz"
    echo "  --force   Proceed even if uname -r != 7.3.3 (not recommended unless modules match)"
    exit 1
}

while [ $# -gt 0 ]; do
    case "$1" in
        --force) FORCE=1; shift ;;
        -h|--help) usage ;;
        *)
            if [ -z "$ARCHIVE" ]; then
                ARCHIVE="$1"; shift
            else
                echo "Unexpected argument: $1" >&2
                usage
            fi
            ;;
    esac
done

if [ -z "$ARCHIVE" ] || [ ! -f "$ARCHIVE" ]; then
    echo "Error: archive not found: ${ARCHIVE:-<missing>}" >&2
    usage
fi

if [ "$(id -u)" -ne 0 ]; then
    echo "Error: run as root." >&2
    exit 1
fi

KVER="$(uname -r)"
if [ "$KVER" != "7.3.3" ] && [ "$FORCE" -ne 1 ]; then
    echo "Error: running kernel is '$KVER', expected '7.3.3' (re-run with --force only if compatible)." >&2
    exit 1
fi

MOD_DST="/lib/modules/${KVER}/extra/uvc"
echo "=== 1. Installing UVC / V4L2 kernel modules into $MOD_DST ==="
mkdir -p "$MOD_DST"
tar -xzf "$ARCHIVE" -C "$MOD_DST"
depmod -a "$KVER"

echo "=== 2. Ensuring /run is mounted exec (S00ps5runexec) ==="
cat > /etc/init.d/S00ps5runexec <<'EOF'
#!/bin/sh
case "$1" in
    start|"") mount -o remount,exec /run 2>/dev/null || true ;;
    stop|restart|reload|*) ;;
esac
EOF
chmod 0755 /etc/init.d/S00ps5runexec
mount -o remount,exec /run 2>/dev/null || true

echo "=== 3. Fixing libCameraInterface.so permissions & LD_PRELOAD ==="
if [ -f /usr/share/sinden/libCameraInterface.so ]; then
    chmod 0755 /usr/share/sinden/libCameraInterface.so
else
    echo "WARN: /usr/share/sinden/libCameraInterface.so not found"
fi

ADD_SCRIPT="/usr/bin/virtual-sindenlightgun-add"
if [ -f "$ADD_SCRIPT" ]; then
    if ! grep -q "LD_PRELOAD=/usr/lib/libjpeg.so.8" "$ADD_SCRIPT"; then
        cp -p "$ADD_SCRIPT" "${ADD_SCRIPT}.bak"
        sed -i 's|PATH=/bin:/sbin:/usr/bin:/usr/sbin nohup mono-service|LD_PRELOAD=/usr/lib/libjpeg.so.8 PATH=/bin:/sbin:/usr/bin:/usr/sbin nohup mono-service|' "$ADD_SCRIPT"
        sh -n "$ADD_SCRIPT"
        echo "Patched $ADD_SCRIPT with LD_PRELOAD=/usr/lib/libjpeg.so.8"
    else
        echo "$ADD_SCRIPT already has LD_PRELOAD=/usr/lib/libjpeg.so.8"
    fi
fi

echo "=== 4. Loading uvcvideo & verifying Sinden devices ==="
modprobe videodev || true
modprobe uvcvideo || true
sync

ls -l /dev/video* 2>/dev/null || echo "(no /dev/video* yet — plug in or replug Sinden Lightgun)"
ls -l /dev/ttyACM* 2>/dev/null || echo "(no /dev/ttyACM* yet)"

if [ -x /usr/bin/virtual-sindenlightgun-remap ]; then
    /usr/bin/virtual-sindenlightgun-remap || true
    sleep 2
fi

if command -v batocera-guns >/dev/null 2>&1; then
    echo "=== batocera-guns ==="
    batocera-guns || true
fi

echo ""
echo "Done! Check /var/log/virtual-sindenlightgun-devices.*.log2 if a gun does not calibrate."
