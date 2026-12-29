# Sinden Lightgun — PS5 Batocera Butterfly (v45) Input & Hotkey Reference

This pack configures both **Player 1 (Gun 1)** and **Player 2 (Gun 2)** Sinden lightguns with a **Balanced Arcade + Safe Chord Shortcuts** layout across MAME, RetroArch, Wine/TeknoParrot, PCSX2, and RPCS3.

---

## 1. Physical Sinden Button Mapping

Each Sinden button maps cleanly both **on-screen** and **off-screen** (fixing Batocera's stock off-screen `Front-Right` and `Rear-Right` mismatches in `LightgunMono.exe.config`):

| Physical Gun Button | `LightgunMono` Code | Batocera `evsieve` / Global | MAME | RetroArch (`mbtn`) | Wine / TeknoParrot | PCSX2 / RPCS3 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Trigger (On-Screen)** | `1` (Mouse Left) | `left` (`TRIGGER`) | `BUTTON1` (Fire) | `gun_trigger` (`1`) | Mouse Left (`BTN_LEFT`) | Trigger |
| **Trigger (Off-Screen)** | `3` (Mouse Right) | `right` (`ACTION`) | Offscreen / Reload | `gun_offscreen_shot` (`2`) | Mouse Right (`BTN_RIGHT`) | Reload / Offscreen |
| **Pump / Front-Left** | `3` (Mouse Right) | `right` (`ACTION`) | `BUTTON2` (Alt / Reload) | `gun_offscreen_shot` (`2`) | Mouse Right (`BTN_RIGHT`) | Action / Secondary |
| **Rear-Left** | `2` (Mouse Middle) | `middle` (`START`) | `START` (`BUTTON3`) | `gun_start` (`3`) | `BTN_MIDDLE` | Start / Secondary |
| **Rear-Right (Fixed Off-Screen)** | `9` (`1` key, on & offscreen) | `1` (`SELECT`) | `COIN` (`BUTTON4`) | `gun_select` (`4`) | `BTN_1` | Select / Coin |
| **Front-Right (Fixed Off-Screen)** | `10` (`2` key, on & offscreen) | `2` (`SUB1`) | `BUTTON3` (`BUTTON5`) | `gun_aux_a` (`5`) | `BTN_2` | Aux / Special |
| **D-Pad Up / Down / Left / Right** | `74/75/76/77` (Arrows) | `5` / `6` / `7` / `8` | `BUTTON4–6+` / Nav | `gun_dpad_*` (`8–11`) | `BTN_5`–`BTN_8` | D-Pad / Nav |

*Note: `OffscreenReload` remains `0` in `LightgunMono.exe.config` so Batocera's emulators handle offscreen trigger shots natively without cursor-corner jumps.*

---

## 2. Gun Hotkey Chords (Hold Shortcuts)

Single-button taps always work as normal game inputs (including D-Pad arrows).
Hold the **modifier button** first (`Rear-Right` or `Rear-Left`), then hold the second button for the listed duration:

| Chord (Physical Buttons) | `evmapy` Trigger | Hold | Gun 1 Action | Gun 2 Action | Target Key (`Wine` override) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Rear-Right + Rear-Left** | `["1", "middle"]` | **1.5s** | Exit Emulator | Exit Emulator | `KEY_EXIT` |
| **Trigger + Pump/Front-Left + Rear-Left** | `["left", "right", "middle"]` | **2.0s** | Exit Emulator (stock fallback) | Exit Emulator (stock fallback) | `KEY_EXIT` |
| **Rear-Right + Front-Right** | `["1", "2"]` | **0.8s** | Emulator Menu | Emulator Menu | `KEY_MENU` (`KEY_ESC` in Wine/TP) |
| **Rear-Right + Pump/Front-Left** | `["1", "right"]` | **0.8s** | Pause / Resume | Pause / Resume | `KEY_PAUSE` (`KEY_P` in Wine/TP) |
| **Rear-Right + Trigger** | `["1", "left"]` | **1.0s** | Batocera Control Center | Batocera Control Center | `KEY_CONTEXT_MENU` |
| **Rear-Left + Front-Right** | `["middle", "2"]` | **1.0s** | Toggle Bezels / Borders | Toggle Bezels / Borders | `KEY_FRONT` |
| **Rear-Right + D-Pad Up** | `["1", "5"]` | **0.5s** | Volume Up (+5%) | Volume Up (+5%) | `KEY_VOLUMEUP` |
| **Rear-Right + D-Pad Down** | `["1", "6"]` | **0.5s** | Volume Down (-5%) | Volume Down (-5%) | `KEY_VOLUMEDOWN` |
| **Rear-Right + D-Pad Left** | `["1", "7"]` | **0.5s** | Load / Restore State | *(Disabled for P2 safety)* | `KEY_SEND` |
| **Rear-Right + D-Pad Right** | `["1", "8"]` | **0.5s** | Save State | *(Disabled for P2 safety)* | `KEY_SAVE` |
| **Rear-Left + D-Pad Up** | `["middle", "5"]` | **0.5s** | Previous Save Slot | *(Disabled for P2 safety)* | `KEY_PREVIOUS` |
| **Rear-Left + D-Pad Down** | `["middle", "6"]` | **0.5s** | Next Save Slot | *(Disabled for P2 safety)* | `KEY_NEXT` |
| **Rear-Left + D-Pad Right** | `["middle", "8"]` | **0.8s** | Screenshot | Screenshot | `KEY_SYSRQ` |
| **Rear-Left + D-Pad Left** | `["middle", "7"]` | **1.0s** | Reset Game | *(Disabled for P2 safety)* | `KEY_RESTART` |

- **Why Gun 2 omits Save/Load/Slot/Reset:** Prevents Player 2 from accidentally overwriting Player 1's save state or resetting a co-op session.
- **Why `evmapy/wine.keys` is included:** In Wine/PC games where `KEY_MENU` / `KEY_PAUSE` may not open the menu or pause, `evmapy/wine.keys` maps `Rear-Right + Front-Right` to `KEY_ESC` and `Rear-Right + Pump/Front-Left` to `KEY_P` while inheriting `Exit`, `Control Center`, `Bezels`, `Volume`, and `Screenshot` from `hotkeys.keys`.

---

## 3. Built-In Sinden Firmware Shortcuts

All D-Pad hotkey chords above use `0.5s–1.0s` holds so they never collide with the Sinden gun's built-in firmware holds:

- **Hold D-Pad Left (3–5 seconds):** Enter **Global Center Calibration** — point dead center at the screen and pull the Trigger once (`AutoSaveCalibrationInLightgun` saves it directly to the gun).
- **Hold D-Pad Up (3–5 seconds):** Cycle **Recoil Mode** (`Off` → `Single Shot` → `Automatic`), when recoil is enabled in Batocera Sinden settings.

---

## 4. Installing on PS5 Batocera Butterfly (v45)

Run on PS5 Batocera over SSH (`ssh root@<PS5-IP>`, password `ps5`):

```sh
# Preserves actions_player1 gamepad hotkeys + adds P1/P2 gun chords
mkdir -p /userdata/system/configs/evmapy
cp hotkeys.keys /userdata/system/configs/hotkeys.keys
cp evmapy/wine.keys /userdata/system/configs/evmapy/wine.keys
chmod 644 /userdata/system/configs/hotkeys.keys /userdata/system/configs/evmapy/wine.keys

# Optional: fix offscreen Front-Right and Rear-Right button mappings
cp -p /usr/share/sinden/LightgunMono.exe.config /usr/share/sinden/LightgunMono.exe.config.bak
cp LightgunMono.exe.config /usr/share/sinden/LightgunMono.exe.config
chmod 644 /usr/share/sinden/LightgunMono.exe.config

# Reload Sinden daemon if a gun is already plugged in
/usr/bin/virtual-sindenlightgun-remap || true
```

> **Note:** On **PS5 Batocera**, the OS lives directly on an `ext4` rootfs (`LABEL=batocera` or `LABEL=batocera-m2`), so `/usr/share/sinden/LightgunMono.exe.config` persists directly on disk (do **not** run `batocera-save-overlay`). On standard x86 PC Batocera USB builds, run `batocera-save-overlay` only if you intentionally use `/boot/overlay` (remember to remove `/boot/overlay` before running `batocera-upgrade`).
