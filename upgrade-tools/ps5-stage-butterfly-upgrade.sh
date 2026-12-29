#!/bin/bash
set -euo pipefail

# Stage 1 of the Zero-PC Offline PS5 Batocera Butterfly M.2 Upgrade.
# Run while booted normally on M.2 (/dev/nvme0n1p1).
# Downloads boot.tar.xz, unsquashes batocera + rufomaculata into staging,
# preserves PS5 kernel 7.3.3 modules/firmware/fstab/tools, re-applies all
# PS5 + Sinden + crosshair runtime fixes, and runs pre-flight checks.

BOOT_TAR_URL="${BOOT_TAR_URL:-https://mirrors.o2switch.fr/batocera/x86_64/butterfly/last/boot.tar.xz}"
WORK_DIR="${WORK_DIR:-/userdata/system/ps5-upgrade}"
REUSE_DOWNLOAD=0
KEEP_TARBALL=0

usage() {
    cat <<EOF
Usage: $(basename "$0") [options]
  --url <URL>         Override boot.tar.xz URL
                      (default: $BOOT_TAR_URL)
  --work-dir <DIR>    Staging directory on /userdata
                      (default: $WORK_DIR)
  --reuse-download    Skip downloading if boot.tar.xz already exists in work-dir
  --keep-tarball      Do not delete boot.tar.xz after staging succeeds
  -h, --help          Show this help
EOF
    exit 1
}

while [ $# -gt 0 ]; do
    case "$1" in
        --url)            BOOT_TAR_URL="$2"; shift 2 ;;
        --work-dir)       WORK_DIR="$2"; shift 2 ;;
        --reuse-download) REUSE_DOWNLOAD=1; shift ;;
        --keep-tarball)   KEEP_TARBALL=1; shift ;;
        -h|--help)        usage ;;
        *) echo "Unknown option: $1" >&2; usage ;;
    esac
done

if [ "$(id -u)" -ne 0 ]; then
    echo "Error: run as root." >&2
    exit 1
fi

ROOT_SRC=$(findmnt -no SOURCE / 2>/dev/null || true)
case "$ROOT_SRC" in
    /dev/nvme*) ;;
    *)
        echo "Error: Stage 1 must be run while booted on M.2 (/dev/nvme*), not '$ROOT_SRC'." >&2
        exit 1
        ;;
esac

for cmd in tar unsquashfs python3 depmod findmnt; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Error: required tool '$cmd' not found." >&2
        exit 1
    fi
done

if command -v curl >/dev/null 2>&1; then
    DL_TOOL="curl"
elif command -v wget >/dev/null 2>&1; then
    DL_TOOL="wget"
else
    echo "Error: neither curl nor wget is installed." >&2
    exit 1
fi

AVAIL_KB=$(df -Pk /userdata | awk 'NR==2 {print $4}')
if [ "${AVAIL_KB:-0}" -lt 22000000 ]; then
    echo "Error: need at least 22 GB free on /userdata for staging (found $((AVAIL_KB / 1024 / 1024)) GB)." >&2
    exit 1
fi

KVER=$(uname -r)
OLD_VER=$(cat /usr/share/batocera/batocera.version 2>/dev/null || echo "unknown")
TARBALL="$WORK_DIR/boot.tar.xz"
EXTRACT_DIR="$WORK_DIR/extract"
NEWROOT="$WORK_DIR/newroot"

echo "================================================================"
echo " PS5 Batocera Butterfly Upgrade — Stage 1 (Download & Stage)"
echo "================================================================"
echo "Current OS:   $OLD_VER"
echo "PS5 Kernel:   $KVER"
echo "Source URL:   $BOOT_TAR_URL"
echo "Staging Dir:  $WORK_DIR"
echo "================================================================"

mkdir -p "$WORK_DIR"

if [ "$REUSE_DOWNLOAD" -eq 1 ] && [ -s "$TARBALL" ]; then
    echo "=== 1. Reusing existing $TARBALL ($(du -h "$TARBALL" | cut -f1)) ==="
else
    echo "=== 1. Downloading Butterfly boot.tar.xz ==="
    rm -f "$TARBALL.part"
    if [ "$DL_TOOL" = "curl" ]; then
        curl -fL --retry 3 --retry-delay 5 --progress-bar -o "$TARBALL.part" "$BOOT_TAR_URL"
    else
        wget -O "$TARBALL.part" "$BOOT_TAR_URL"
    fi
    mv "$TARBALL.part" "$TARBALL"
    echo "Downloaded: $(du -h "$TARBALL" | cut -f1)"
fi

echo "=== 2. Inspecting archive & extracting squashfs layers ==="
TAR_LIST=$(tar -tJf "$TARBALL")
PRIMARY_SQFS=""
for cand in boot/batocera.update ./boot/batocera.update boot/batocera ./boot/batocera; do
    if printf '%s\n' "$TAR_LIST" | grep -qx "$cand"; then
        PRIMARY_SQFS="$cand"
        break
    fi
done
if [ -z "$PRIMARY_SQFS" ]; then
    echo "Error: could not find boot/batocera.update (or boot/batocera) inside $TARBALL." >&2
    exit 1
fi

SECONDARY_SQFS=""
for cand in boot/rufomaculata.update ./boot/rufomaculata.update boot/rufomaculata ./boot/rufomaculata; do
    if printf '%s\n' "$TAR_LIST" | grep -qx "$cand"; then
        SECONDARY_SQFS="$cand"
        break
    fi
done

echo "  Primary squashfs:   $PRIMARY_SQFS"
echo "  Secondary squashfs: ${SECONDARY_SQFS:-<none>}"

rm -rf "$EXTRACT_DIR" "$NEWROOT"
mkdir -p "$EXTRACT_DIR" "$NEWROOT"

if [ -n "$SECONDARY_SQFS" ]; then
    tar -xJf "$TARBALL" -C "$EXTRACT_DIR" "$PRIMARY_SQFS" "$SECONDARY_SQFS"
else
    tar -xJf "$TARBALL" -C "$EXTRACT_DIR" "$PRIMARY_SQFS"
fi

echo "=== 3. Unsquashing Batocera OS layers into $NEWROOT ==="
unsquashfs -f -d "$NEWROOT" "$EXTRACT_DIR/$PRIMARY_SQFS"
if [ -n "$SECONDARY_SQFS" ]; then
    unsquashfs -f -d "$NEWROOT" "$EXTRACT_DIR/$SECONDARY_SQFS"
fi
rm -rf "$EXTRACT_DIR"

NEW_VER=$(cat "$NEWROOT/usr/share/batocera/batocera.version" 2>/dev/null || echo "unknown")
echo "  Staged OS version: $NEW_VER"

echo "=== 4. Preserving PS5 kernel $KVER modules, firmware, fstab, tools & users ==="
mkdir -p "$NEWROOT/lib/modules" "$NEWROOT/lib/firmware" "$NEWROOT/usr/local/sbin" \
         "$NEWROOT/etc/modprobe.d" "$NEWROOT/etc/modules-load.d" "$NEWROOT/etc/init.d"

rm -rf "$NEWROOT/lib/modules/$KVER"
cp -a "/lib/modules/$KVER" "$NEWROOT/lib/modules/$KVER"
depmod -a -b "$NEWROOT" "$KVER"

if [ -d /lib/firmware/nxp ]; then
    rm -rf "$NEWROOT/lib/firmware/nxp"
    cp -a /lib/firmware/nxp "$NEWROOT/lib/firmware/nxp"
fi
if ls /lib/firmware/amdgpu/viola* >/dev/null 2>&1; then
    mkdir -p "$NEWROOT/lib/firmware/amdgpu"
    cp -a /lib/firmware/amdgpu/viola* "$NEWROOT/lib/firmware/amdgpu/"
fi

cp -a /usr/local/sbin/. "$NEWROOT/usr/local/sbin/"
cp -a /etc/fstab "$NEWROOT/etc/fstab"

for d in /etc/modprobe.d /etc/modules-load.d; do
    [ -d "$d" ] || continue
    for f in "$d"/*; do
        [ -e "$f" ] || continue
        base=$(basename "$f")
        if [ ! -e "$NEWROOT$d/$base" ] || printf '%s' "$base" | grep -qE '^(amdgpu|moal|uinput|ps5)'; then
            cp -a "$f" "$NEWROOT$d/$base"
        fi
    done
done

for svc in S00ps5runexec S06ps5firmware S07ps5share S13ps5wifi S33ps5bt; do
    if [ -f "/etc/init.d/$svc" ]; then
        cp -a "/etc/init.d/$svc" "$NEWROOT/etc/init.d/$svc"
        chmod 0755 "$NEWROOT/etc/init.d/$svc"
    fi
done

if [ ! -x "$NEWROOT/etc/init.d/S00ps5runexec" ]; then
    cat > "$NEWROOT/etc/init.d/S00ps5runexec" <<'EOF'
#!/bin/sh
case "$1" in
    start|"") mount -o remount,exec /run 2>/dev/null || true ;;
    stop|restart|reload|*) ;;
esac
EOF
    chmod 0755 "$NEWROOT/etc/init.d/S00ps5runexec"
fi

# Preserve ps5 user entry while keeping Batocera 45's /etc/shadow symlink intact
if grep -q '^ps5:' /etc/passwd && ! grep -q '^ps5:' "$NEWROOT/etc/passwd"; then
    grep '^ps5:' /etc/passwd >> "$NEWROOT/etc/passwd"
fi
if grep -q '^ps5:' /etc/group && ! grep -q '^ps5:' "$NEWROOT/etc/group"; then
    grep '^ps5:' /etc/group >> "$NEWROOT/etc/group"
fi

# Preserve customized Sinden LightgunMono.exe.config (e.g. fixed offscreen buttons)
if [ -f /usr/share/sinden/LightgunMono.exe.config ] && [ -d "$NEWROOT/usr/share/sinden" ]; then
    cp -a /usr/share/sinden/LightgunMono.exe.config "$NEWROOT/usr/share/sinden/LightgunMono.exe.config"
fi

echo "=== 5. Re-applying PS5, Wi-Fi, Storage, DualSense & Sinden fixes ==="
if [ -f "$NEWROOT/etc/init.d/S08connman" ]; then
    sed -i \
        -e 's/grep -q "wlan" \/proc\/net\/dev/grep -qE "(wlan|mlan)" \/proc\/net\/dev/' \
        -e 's/"\$wait_count" -ge 15/"$wait_count" -ge 25/' \
        -e 's/not detected after 15s/not detected after 25s/' \
        "$NEWROOT/etc/init.d/S08connman"
fi

if [ -f "$NEWROOT/etc/init.d/S65values4boot" ]; then
    sed -i \
        -e 's/^[[:space:]]*mount -o remount,rw \/boot$/    grep -q " \/boot " \/proc\/mounts \&\& mount -o remount,rw \/boot/' \
        -e 's/^[[:space:]]*mount -o remount,ro \/boot$/    grep -q " \/boot " \/proc\/mounts \&\& mount -o remount,ro \/boot/' \
        "$NEWROOT/etc/init.d/S65values4boot"
fi

EMUPY=$(ls -1 "$NEWROOT"/usr/lib/python3.*/site-packages/batocera_launch_libretro/emulator.py 2>/dev/null | head -n1 || true)
if [ -n "$EMUPY" ] && [ -f "$EMUPY" ]; then
    python3 - "$EMUPY" <<'PYPATCH'
import re, sys
p = sys.argv[1]
src = open(p, encoding="utf-8").read()
if "PS5: map HOTKEY combos to gamepad" not in src:
    m = re.search(
        r'^([ \t]*)custom_config\.set\([\'"]input_enable_hotkey_btn[\'"],\s*self\.controllers\[0\]\.inputs\[[\'"]hotkey[\'"]\]\.id\)',
        src,
        re.M,
    )
    if m:
        indent = m.group(1)
        extra = (
            f"\n{indent}# PS5: map HOTKEY combos to gamepad\n"
            f"{indent}for batocera_key, retroarch_key in [\n"
            f"{indent}    ('start', 'input_exit_emulator_btn'),\n"
            f"{indent}    ('select', 'input_menu_toggle_btn'),\n"
            f"{indent}    ('pageup', 'input_load_state_btn'),\n"
            f"{indent}    ('pagedown', 'input_save_state_btn'),\n"
            f"{indent}]:\n"
            f"{indent}    if batocera_key in self.controllers[0].inputs:\n"
            f"{indent}        custom_config.set(retroarch_key, self.controllers[0].inputs[batocera_key].id)"
        )
        open(p, "w", encoding="utf-8").write(src[:m.end()] + extra + src[m.end():])
        print("  patched batocera_launch_libretro/emulator.py")
    else:
        print("  WARN: hotkey line not found in emulator.py")
PYPATCH
    rm -f "$(dirname "$EMUPY")"/__pycache__/emulator.cpython-*.pyc
    python3 -m py_compile "$EMUPY"
fi

if [ -f "$NEWROOT/usr/bin/batocera-storage-manager" ]; then
    python3 - "$NEWROOT/usr/bin/batocera-storage-manager" <<'PYSTORAGE'
import sys
from pathlib import Path

p = Path(sys.argv[1])
text = p.read_text(encoding="utf-8")

old_func = r'''is_system_disk() {
    local parent=$1
    local boot_src=$(findmnt -n -o SOURCE /boot)
    local data_src=$(findmnt -n -o SOURCE /userdata)
    
    local boot_disk=$(lsblk -no pkname "$boot_src" 2>/dev/null)
    [ -z "$boot_disk" ] && boot_disk="${boot_src#/dev/}"
    
    local data_disk=$(lsblk -no pkname "$data_src" 2>/dev/null)
    [ -z "$data_disk" ] && data_disk="${data_src#/dev/}"
    
    if [[ "$parent" == "$boot_disk" ]] || [[ "$parent" == "$data_disk" ]]; then
        return 0 # True, is system
    fi
    return 1 # False
}'''

new_func = r'''_disk_from_mount() {
    local mnt="$1"
    local src=$(findmnt -n -o SOURCE "$mnt" 2>/dev/null)
    src="${src%%\[*}"
    [[ "$src" == /dev/* ]] || return 1
    local disk=$(lsblk -no pkname "$src" 2>/dev/null | head -n1)
    [ -z "$disk" ] && disk="${src#/dev/}"
    printf '%s\n' "$disk"
}

is_system_disk() {
    local parent=$1
    local root_disk=$(_disk_from_mount /)
    local boot_disk=$(_disk_from_mount /boot)
    local data_disk=$(_disk_from_mount /userdata)

    if { [ -n "$root_disk" ] && [[ "$parent" == "$root_disk" ]]; } || \
       { [ -n "$boot_disk" ] && [[ "$parent" == "$boot_disk" ]]; } || \
       { [ -n "$data_disk" ] && [[ "$parent" == "$data_disk" ]]; }; then
        return 0 # True, is system
    fi
    return 1 # False
}'''

old_cond = 'if [[ "$combined_test" =~ $android_regex ]]; then'
new_cond = 'if [[ ! ("$label" == "SHARE" && "$part_label" == "userdata") ]] && [[ "$combined_test" =~ $android_regex ]]; then'

changed = False
if "_disk_from_mount()" not in text and old_func in text:
    text = text.replace(old_func, new_func, 1)
    changed = True
if new_cond not in text and old_cond in text:
    text = text.replace(old_cond, new_cond, 1)
    changed = True
if changed:
    p.write_text(text, encoding="utf-8")
    print("  patched batocera-storage-manager")
PYSTORAGE
fi

if [ -f "$NEWROOT/usr/share/sinden/libCameraInterface.so" ]; then
    chmod 0755 "$NEWROOT/usr/share/sinden/libCameraInterface.so"
fi

if [ -f "$NEWROOT/usr/bin/virtual-sindenlightgun-add" ]; then
    python3 - "$NEWROOT/usr/bin/virtual-sindenlightgun-add" <<'PYSINDEN'
import sys
from pathlib import Path
p = Path(sys.argv[1])
text = p.read_text(encoding="utf-8")
old = "PATH=/bin:/sbin:/usr/bin:/usr/sbin nohup mono-service"
new = "LD_PRELOAD=/usr/lib/libjpeg.so.8 PATH=/bin:/sbin:/usr/bin:/usr/sbin nohup mono-service"
if new not in text and old in text:
    p.write_text(text.replace(old, new, 1), encoding="utf-8")
    print("  patched virtual-sindenlightgun-add with LD_PRELOAD=/usr/lib/libjpeg.so.8")
PYSINDEN
fi

# Preserve always-on crosshair udev flag if active on current PS5
if grep -q 'ID_INPUT_GUN_NEED_CROSS' /etc/udev/rules.d/99-sinden.rules 2>/dev/null && \
   [ -f "$NEWROOT/etc/udev/rules.d/99-sinden.rules" ]; then
    python3 - "$NEWROOT/etc/udev/rules.d/99-sinden.rules" <<'PYUDEV'
import sys
from pathlib import Path
p = Path(sys.argv[1])
lines = p.read_text(encoding="utf-8").splitlines(True)
out = []
for line in lines:
    if 'ENV{ID_INPUT_GUN_NEED_BORDERS}="1"' in line and 'ID_INPUT_GUN_NEED_CROSS' not in line:
        line = line.replace(
            'ENV{ID_INPUT_GUN_NEED_BORDERS}="1"',
            'ENV{ID_INPUT_GUN_NEED_CROSS}="1", ENV{ID_INPUT_GUN_NEED_BORDERS}="1"',
        )
    out.append(line)
p.write_text("".join(out), encoding="utf-8")
print("  preserved ENV{ID_INPUT_GUN_NEED_CROSS}=\"1\" in 99-sinden.rules")
PYUDEV
fi

echo "=== 6. Creating required mountpoints ==="
mkdir -p "$NEWROOT/dev" "$NEWROOT/dev/pts" "$NEWROOT/dev/shm" "$NEWROOT/proc" "$NEWROOT/sys" \
         "$NEWROOT/tmp" "$NEWROOT/run" "$NEWROOT/var" "$NEWROOT/media" "$NEWROOT/mnt" \
         "$NEWROOT/boot" "$NEWROOT/userdata" "$NEWROOT/batocera"
chmod 1777 "$NEWROOT/tmp" "$NEWROOT/var" "$NEWROOT/run" "$NEWROOT/media" || true
chmod 0777 "$NEWROOT/dev/shm" || true

echo "=== 7. Pre-flight verification of staged rootfs ==="
bash -n "$NEWROOT/etc/init.d/S08connman"
bash -n "$NEWROOT/usr/bin/batocera-storage-manager"
bash -n "$NEWROOT/usr/bin/virtual-sindenlightgun-add"

test -x "$NEWROOT/etc/init.d/S00ps5runexec"
test -x "$NEWROOT/usr/share/sinden/libCameraInterface.so"
grep -q "LD_PRELOAD=/usr/lib/libjpeg.so.8" "$NEWROOT/usr/bin/virtual-sindenlightgun-add"
test -f "$NEWROOT/etc/fstab"
find "$NEWROOT/lib/modules/$KVER" -name 'uvcvideo.ko*' | grep -q . || echo "WARN: uvcvideo.ko not found in $KVER"
find "$NEWROOT/lib/modules/$KVER" -name 'moal.ko*' | grep -q . || echo "WARN: moal.ko not found in $KVER"
test -L "$NEWROOT/etc/shadow" || echo "NOTE: /etc/shadow is not a symlink in this build"

if [ "$KEEP_TARBALL" -eq 0 ]; then
    rm -f "$TARBALL"
fi
sync

echo ""
echo "================================================================"
echo " === STAGE 1 COMPLETE ==="
echo "================================================================"
echo " Old version: $OLD_VER"
echo " New version: $NEW_VER"
echo " Staged root: $NEWROOT ($(du -sh "$NEWROOT" | cut -f1))"
echo ""
echo " Next steps:"
echo "   1. Plug in your PS5 Boot USB stick."
echo "   2. Run: /usr/local/sbin/ps5-prep-usb-upgrade.sh"
echo "   3. Reboot onto USB, then run: /usr/local/sbin/ps5-finish-upgrade"
echo "================================================================"
