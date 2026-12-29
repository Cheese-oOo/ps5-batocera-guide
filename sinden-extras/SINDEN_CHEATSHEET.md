# Sinden Lightgun — PS5 Batocera Butterfly (v45) Input & Hotkey Reference

> [**← Core Guide Home**](../README.md) · [**🎯 Bonus Guide: Sinden Lightguns**](../docs/04-sinden-lightguns-and-crosshairs.md) · [**Sinden Extras →**](README.md)

<p align="center">
  <img src="../assets/sinden-layout.svg" alt="Sinden Lightgun Physical Button Map &amp; Modifier Roles" width="100%" />
</p>

This pack configures both **Player 1 (Gun 1)** and **Player 2 (Gun 2)** Sinden lightguns with a **Balanced Arcade + Safe Chord Shortcuts** layout across MAME, RetroArch, Wine/TeknoParrot, PCSX2, and RPCS3.

---

## 1. Physical Sinden Button Mapping

Each Sinden button maps cleanly both **on-screen** and **off-screen** (fixing Batocera's stock off-screen `Front-Right` and `Rear-Right` mismatches in `LightgunMono.exe.config`):

| Physical Gun Button | `LightgunMono` Code | Batocera `evsieve` / Global | MAME | RetroArch (`mbtn`) | Wine / TeknoParrot | PCSX2 / RPCS3 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| <kbd>Trigger</kbd> *(On-Screen)* | `1` (Mouse Left) | `left` (`TRIGGER`) | `BUTTON1` (Fire) | `gun_trigger` (`1`) | Mouse Left (`BTN_LEFT`) | Trigger |
| <kbd>Trigger</kbd> *(Off-Screen)* | `3` (Mouse Right) | `right` (`ACTION`) | Offscreen / Reload | `gun_offscreen_shot` (`2`) | Mouse Right (`BTN_RIGHT`) | Reload / Offscreen |
| <kbd>Pump</kbd> / <kbd>Front-Left</kbd> | `3` (Mouse Right) | `right` (`ACTION`) | `BUTTON2` (Alt / Reload) | `gun_offscreen_shot` (`2`) | Mouse Right (`BTN_RIGHT`) | Action / Secondary |
| <kbd>Rear-Left</kbd> | `2` (Mouse Middle) | `middle` (`START`) | `START` (`BUTTON3`) | `gun_start` (`3`) | `BTN_MIDDLE` | Start / Secondary |
| <kbd>Rear-Right</kbd> *(Fixed Off-Screen)* | `9` (`1` key, on &amp; offscreen) | `1` (`SELECT`) | `COIN` (`BUTTON4`) | `gun_select` (`4`) | `BTN_1` | Select / Coin |
| <kbd>Front-Right</kbd> *(Fixed Off-Screen)* | `10` (`2` key, on &amp; offscreen) | `2` (`SUB1`) | `BUTTON3` (`BUTTON5`) | `gun_aux_a` (`5`) | `BTN_2` | Aux / Special |
| <kbd>D-Pad</kbd> (<kbd>↑</kbd> <kbd>↓</kbd> <kbd>←</kbd> <kbd>→</kbd>) | `74/75/76/77` (Arrows) | `5` / `6` / `7` / `8` | `BUTTON4–6+` / Nav | `gun_dpad_*` (`8–11`) | `BTN_5`–`BTN_8` | D-Pad / Nav |

> [!NOTE]
> `OffscreenReload` remains `0` in `LightgunMono.exe.config` so Batocera's emulators handle offscreen trigger shots natively without cursor-corner jumps.

---

## 2. Gun Hotkey Chords (Hold Shortcuts)

Single-button taps always work as normal game inputs (including D-Pad arrows). Hold the **modifier button** first (<kbd>Rear-Right</kbd> or <kbd>Rear-Left</kbd>), then hold the second button for the listed duration:

### Everyday Controls (Both Gun 1 & Gun 2)

| Hold Chord | `evmapy` Trigger | Hold | Action | Target Key (`Wine` Override) |
| :--- | :--- | :--- | :--- | :--- |
| <kbd>Rear-Right</kbd> + <kbd>Rear-Left</kbd> | `["1", "middle"]` | **1.5s** | Exit Emulator | `KEY_EXIT` |
| <kbd>Trigger</kbd> + <kbd>Pump</kbd> + <kbd>Rear-Left</kbd> | `["left", "right", "middle"]` | **2.0s** | Exit Emulator *(stock fallback)* | `KEY_EXIT` |
| <kbd>Rear-Right</kbd> + <kbd>Front-Right</kbd> | `["1", "2"]` | **0.8s** | Emulator Menu | `KEY_MENU` (`KEY_ESC` in Wine/TP) |
| <kbd>Rear-Right</kbd> + <kbd>Pump</kbd> | `["1", "right"]` | **0.8s** | Pause / Resume | `KEY_PAUSE` (`KEY_P` in Wine/TP) |
| <kbd>Rear-Right</kbd> + <kbd>Trigger</kbd> | `["1", "left"]` | **1.0s** | Batocera Control Center | `KEY_CONTEXT_MENU` |
| <kbd>Rear-Left</kbd> + <kbd>Front-Right</kbd> | `["middle", "2"]` | **1.0s** | Toggle Bezels / Borders | `KEY_FRONT` |
| <kbd>Rear-Right</kbd> + <kbd>D-Pad Up</kbd> | `["1", "5"]` | **0.5s** | Volume Up (+5%) | `KEY_VOLUMEUP` |
| <kbd>Rear-Right</kbd> + <kbd>D-Pad Down</kbd> | `["1", "6"]` | **0.5s** | Volume Down (-5%) | `KEY_VOLUMEDOWN` |
| <kbd>Rear-Left</kbd> + <kbd>D-Pad Right</kbd> | `["middle", "8"]` | **0.8s** | Screenshot | `KEY_SYSRQ` |

### Save States & Reset (Gun 1 Only — Gun 2 Protected)

| Hold Chord | `evmapy` Trigger | Hold | Gun 1 Action | Gun 2 Action | Target Key |
| :--- | :--- | :--- | :--- | :--- | :--- |
| <kbd>Rear-Right</kbd> + <kbd>D-Pad Left</kbd> | `["1", "7"]` | **0.5s** | Load / Restore State | *(Disabled for P2 safety)* | `KEY_SEND` |
| <kbd>Rear-Right</kbd> + <kbd>D-Pad Right</kbd> | `["1", "8"]` | **0.5s** | Save State | *(Disabled for P2 safety)* | `KEY_SAVE` |
| <kbd>Rear-Left</kbd> + <kbd>D-Pad Up</kbd> | `["middle", "5"]` | **0.5s** | Previous Save Slot | *(Disabled for P2 safety)* | `KEY_PREVIOUS` |
| <kbd>Rear-Left</kbd> + <kbd>D-Pad Down</kbd> | `["middle", "6"]` | **0.5s** | Next Save Slot | *(Disabled for P2 safety)* | `KEY_NEXT` |
| <kbd>Rear-Left</kbd> + <kbd>D-Pad Left</kbd> | `["middle", "7"]` | **1.0s** | Reset Game | *(Disabled for P2 safety)* | `KEY_RESTART` |

> [!TIP]
> **Why `evmapy/wine.keys` matters:** In Wine/PC titles where `KEY_MENU` / `KEY_PAUSE` may not open the menu or pause, `evmapy/wine.keys` remaps <kbd>Rear-Right</kbd> + <kbd>Front-Right</kbd> to `KEY_ESC` and <kbd>Rear-Right</kbd> + <kbd>Pump</kbd> to `KEY_P` while inheriting Exit, Control Center, Bezels, Volume, and Screenshot cleanly from `hotkeys.keys`.

---

## 3. Built-In Sinden Firmware Shortcuts

All D-Pad hotkey chords above use `0.5s–1.0s` holds so they never collide with the gun's built-in firmware holds:

> [!TIP]
> - **Hold <kbd>D-Pad Left</kbd> (3–5 seconds):** Enter **Global Center Calibration** — point dead center at the screen and pull <kbd>Trigger</kbd> once (`AutoSaveCalibrationInLightgun` saves it directly to the gun).
> - **Hold <kbd>D-Pad Up</kbd> (3–5 seconds):** Cycle **Recoil Mode** (`Off` → `Single Shot` → `Automatic`) when recoil is enabled in Batocera Sinden settings.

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

> [!NOTE]
> On **PS5 Batocera**, the OS lives directly on an `ext4` rootfs (`LABEL=batocera` or `LABEL=batocera-m2`), so `/usr/share/sinden/LightgunMono.exe.config` persists directly on disk (do **not** run `batocera-save-overlay`). On standard x86 PC Batocera USB builds, run `batocera-save-overlay` only if you intentionally use `/boot/overlay` *(remember to remove `/boot/overlay` before running `batocera-upgrade`)*.
