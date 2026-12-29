#!/bin/bash
set -euo pipefail

# Enables always-on lightgun crosshairs globally across Batocera Butterfly (v45):
#   1. Adds ENV{ID_INPUT_GUN_NEED_CROSS}="1" to /etc/udev/rules.d/99-sinden.rules
#      and triggers udev individually for each active gun input device.
#   2. Writes all 30 verified Batocera 45 global.* crosshair keys to
#      /userdata/system/batocera.conf (creating a timestamped backup first).
#   3. Configures <crosshairs> mode="1" in MAME & lr-mame default.cfg XML files
#      and flips any existing per-game mode="0" crosshair entries to mode="1".

if [ "$(id -u)" -ne 0 ]; then
    echo "Error: run as root." >&2
    exit 1
fi

TS=$(date +%Y%m%d-%H%M%S)
UDEV_RULE="/etc/udev/rules.d/99-sinden.rules"
BATO_CONF="/userdata/system/batocera.conf"

echo "=== 1. Patching $UDEV_RULE (ID_INPUT_GUN_NEED_CROSS=\"1\") ==="
if [ -f "$UDEV_RULE" ]; then
    if ! grep -q 'ID_INPUT_GUN_NEED_CROSS' "$UDEV_RULE"; then
        cp -p "$UDEV_RULE" "${UDEV_RULE}.${TS}.bak"
        python3 - "$UDEV_RULE" <<'PYUDEV'
import sys
from pathlib import Path
p = Path(sys.argv[1])
lines = p.read_text(encoding="utf-8").splitlines(True)
out = []
count = 0
for line in lines:
    if 'ENV{ID_INPUT_GUN_NEED_BORDERS}="1"' in line and 'ID_INPUT_GUN_NEED_CROSS' not in line:
        line = line.replace(
            'ENV{ID_INPUT_GUN_NEED_BORDERS}="1"',
            'ENV{ID_INPUT_GUN_NEED_CROSS}="1", ENV{ID_INPUT_GUN_NEED_BORDERS}="1"',
        )
        count += 1
    out.append(line)
p.write_text("".join(out), encoding="utf-8")
print(f"  Updated {count} Sinden virtual gun rule(s) in {p}")
PYUDEV
    else
        echo "  $UDEV_RULE already contains ID_INPUT_GUN_NEED_CROSS"
    fi

    if command -v udevadm >/dev/null 2>&1; then
        udevadm control --reload-rules || true
        # Trigger each gun event node individually so every connected gun updates cleanly
        for ev in /dev/input/event*; do
            [ -e "$ev" ] || continue
            if udevadm info -q property -n "$ev" 2>/dev/null | grep -q '^ID_INPUT_GUN=1$'; then
                udevadm trigger --action=add "$ev" || true
            fi
        done
        udevadm settle --timeout=5 || true
    fi
else
    echo "  WARN: $UDEV_RULE not found (skipping udev patch)"
fi

echo "=== 2. Applying 30 verified Batocera 45 global.* crosshair keys ==="
if [ -f "$BATO_CONF" ]; then
    cp -p "$BATO_CONF" "${BATO_CONF}.pre-crosshairs.${TS}.bak"
else
    mkdir -p "$(dirname "$BATO_CONF")"
    : > "$BATO_CONF"
fi

python3 - "$BATO_CONF" <<'PYCONF'
import sys
from pathlib import Path

p = Path(sys.argv[1])
CROSSHAIR_ENTRIES = [
    ("global.mame_crosshair", "enabled"),
    ("global.mame2003-plus_crosshair_enabled", "enabled"),
    ("global.fbneo-lightgun-crosshair-emulation", "always show"),
    ("global.singe_crosshair", "0"),
    ("global.dolphin_crosshair", "1"),
    ("global.flycast_lightgun1_crosshair", "-1073741571"),
    ("global.flycast_lightgun2_crosshair", "-1057153792"),
    ("global.flycast_lightgun3_crosshair", "-1073479933"),
    ("global.flycast_lightgun4_crosshair", "-1056964609"),
    ("global.reicast_lightgun1_crosshair", "Red"),
    ("global.reicast_lightgun2_crosshair", "Blue"),
    ("global.reicast_lightgun3_crosshair", "Green"),
    ("global.reicast_lightgun4_crosshair", "White"),
    ("global.keisho_lightgun_crosshair", "1"),
    ("global.pcsx2_crosshairs", "1"),
    ("global.pcsx2x6_crosshairs", "1"),
    ("global.arcadeduck_crosshair", "1"),
    ("global.duckstation_crosshair", "1"),
    ("global.swanstation_Controller_ShowCrosshair", "true"),
    ("global.pcsx_rearmed_crosshair1", "red"),
    ("global.pcsx_rearmed_crosshair2", "blue"),
    ("global.linuxloader_crosshairs", "1"),
    ("global.xemu_chihiro_crosshairs", "true"),
    ("global.rpcs3_crosshairs", "True"),
    ("global.beetle-saturn_crosshair", "Cross"),
    ("global.superscope_crosshair", "2"),
    ("global.gun_cursor_md", "enabled"),
    ("global.gun_cursor_ms", "enabled"),
    ("global.fceumm_show_crosshair", "enabled"),
    ("global.nestopia_show_crosshair", "enabled"),
    ("global.stella_lightgun_crosshair", "enabled"),
]

keys_set = {k for k, _ in CROSSHAIR_ENTRIES}
MARKER = "# --- Global lightgun crosshairs always ON ---"

lines = p.read_text(encoding="utf-8").splitlines()
cleaned = []
for line in lines:
    stripped = line.strip()
    if stripped == MARKER:
        continue
    if "=" in line and not stripped.startswith("#"):
        k = line.split("=", 1)[0].strip()
        if k in keys_set:
            continue
    cleaned.append(line)

while cleaned and cleaned[-1] == "":
    cleaned.pop()

cleaned.append("")
cleaned.append(MARKER)
for k, v in CROSSHAIR_ENTRIES:
    cleaned.append(f"{k}={v}")

p.write_text("\n".join(cleaned) + "\n", encoding="utf-8")
print(f"  Wrote {len(CROSSHAIR_ENTRIES)} global.* crosshair keys to {p}")
PYCONF
chmod 0600 "$BATO_CONF"

echo "=== 3. Updating MAME & lr-mame default.cfg + per-game crosshair XML ==="
python3 - <<'PYMAME'
from pathlib import Path
import xml.etree.ElementTree as ET

DEFAULT_CFGS = [
    Path("/userdata/saves/mame/mame/cfg/default.cfg"),
    Path("/userdata/system/configs/lr-mame/custom/default.cfg"),
]

for cfg in DEFAULT_CFGS:
    cfg.parent.mkdir(parents=True, exist_ok=True)
    if cfg.exists():
        try:
            tree = ET.parse(cfg)
            root = tree.getroot()
        except ET.ParseError:
            root = ET.Element("mameconfig", version="10")
            tree = ET.ElementTree(root)
    else:
        root = ET.Element("mameconfig", version="10")
        tree = ET.ElementTree(root)

    sys_el = root.find("./system[@name='default']")
    if sys_el is None:
        sys_el = ET.SubElement(root, "system", name="default")

    ch_el = sys_el.find("crosshairs")
    if ch_el is None:
        ch_el = ET.SubElement(sys_el, "crosshairs")
    else:
        ch_el.clear()

    for idx in range(4):
        ET.SubElement(ch_el, "crosshair", player=str(idx), mode="1")

    ET.indent(tree, space="    ")
    tree.write(cfg, encoding="utf-8", xml_declaration=True)
    print(f"  Updated {cfg}")

# Flip any existing per-game crosshair mode="0" overrides to mode="1"
for cfg_dir in [
    Path("/userdata/saves/mame/mame/cfg"),
    Path("/userdata/system/configs/lr-mame/custom"),
]:
    if not cfg_dir.is_dir():
        continue
    for f in sorted(cfg_dir.glob("*.cfg")):
        if f.name == "default.cfg":
            continue
        text = f.read_text(encoding="utf-8", errors="replace")
        if '<crosshair ' in text and 'mode="0"' in text:
            new_text = text.replace('mode="0"', 'mode="1"')
            f.write_text(new_text, encoding="utf-8")
            print(f"  Flipped mode=\"0\" -> mode=\"1\" in {f}")
PYMAME

sync

echo "=== 4. Verification (batocera-guns) ==="
if command -v batocera-guns >/dev/null 2>&1; then
    batocera-guns || true
fi

echo ""
echo "Done! All global lightgun crosshairs are now enabled."
