# Per-Game Sinden Recoil Switcher (Single Shot vs. Machine Gun vs. Off)

> [**← Core Guide Home**](../../README.md) · [**🎯 Bonus Guide: Sinden Lightguns**](../../docs/04-sinden-lightguns-and-crosshairs.md) · [**Sinden Extras**](../README.md)

Stock Batocera sets `controllers.guns.recoil` **globally**, so switching between a single-shot game (*Time Crisis*, *Duck Hunt*, *Point Blank*, *House of the Dead 1–3*) and a full-auto cabinet (*Operation Wolf*, *Alien 3*, *Terminator 2*, *Ghost Squad*, *HOTD 4*, *Let's Go Jungle*, *Aliens Armageddon*, etc.) normally forces you to hold <kbd>D-Pad Up</kbd> on every gun for 3–5 seconds before each game.

[`sinden_recoil.py`](sinden_recoil.py) + [`sinden_recoil.sh`](sinden_recoil.sh) automate this using an EmulationStation `gameStart` / `gameStop` hook stored completely in `/userdata/system/` so your setup survives OS upgrades and M.2 transfers cleanly.

> [!NOTE]
> **Hardware Compatibility (YMMV):** Built and tested specifically for **Sinden Lightguns** (`LightgunMono` + `virtual-sindenlightgun-add`). I only own Sindens and do **not** know if this can be adapted for other recoil gun brands (GUN4IR, Retro Shooter, OpenFIRE, etc.).

---

## Supported Recoil Modes

Keep global `controllers.guns.recoil=gun` in `/userdata/system/batocera.conf`, then add per-game or per-system overrides as `<system>["<exact_rom_filename>"].sinden_recoil=<mode>` or `<system>.sinden_recoil=<mode>`:

| Mode Key | Alias | Behavior | `TriggerRecoilNormalOrRepeat` | `RecoilStrength` | `AutoRecoilStrength` | `AutoRecoilStartDelay` |
|---|---|---|---|---:|---:|---:|
| `gun` *(default)* | `single` | True single-shot kick | `0` | `100` | `40` | `150 ms` |
| `gun-quiet` | `single-quiet` | Quieter single-shot kick | `0` | `40` | `40` | `150 ms` |
| `machinegun-quiet` *(recommended auto)* | — | Full-auto rapid pulses without abusing the solenoid | `1` | `100` | `40` | `1 ms` |
| `machinegun` | — | Full-auto rapid pulses at max strength | `1` | `100` | `100` | `1 ms` |
| `mixed` | — | Strong single shot (`100`) on tap, quiet auto (`40`) after `25 ms` hold | `1` | `100` | `40` | `25 ms` |
| `off` | `disabled`, `0` | Recoil disabled *(e.g. non-gun / melee titles)* | `0` | `100` | `40` | `150 ms` |

When spawning `mono-service` after a mode switch, `sinden_recoil.py` automatically injects `LD_PRELOAD=/usr/lib/libjpeg.so.8` on PS5 Batocera (`/etc/init.d/S00ps5runexec` present) so the Sinden camera library stays linked.

---

## Manual Installation on Batocera

1. Copy the [`recoil/`](.) folder to `/userdata/system/sinden_recoil/` (via `\\BATOCERA\share\system\` or `scp`), or run:
   ```sh
   sh install_sinden_recoil.sh
   ```
   This installs `/userdata/system/sinden_recoil/sinden_recoil.py` and `/userdata/system/scripts/sinden_recoil.sh` (the EmulationStation `gameStart` / `gameStop` hook).

2. Confirm global single-shot default is set in `/userdata/system/batocera.conf`:
   ```ini
   controllers.guns.recoil=gun
   ```

---

## CLI Commands

Run directly on Batocera (SSH or terminal):

```sh
# Show active Sinden LightgunMono processes & current LightgunMono config values
python3 /userdata/system/sinden_recoil/sinden_recoil.py status

# Verify every .sinden_recoil override in batocera.conf matches an actual ROM on disk
python3 /userdata/system/sinden_recoil/sinden_recoil.py audit

# Set a per-game override (example: Ghost Squad on Wii -> machinegun-quiet)
python3 /userdata/system/sinden_recoil/sinden_recoil.py set wii "Ghost Squad (USA).rvz" machinegun-quiet

# Remove a per-game override (reverts game to global default)
python3 /userdata/system/sinden_recoil/sinden_recoil.py set wii "Ghost Squad (USA).rvz" default

# Export full inventory to recoil_games_list.md + recoil_games_list.csv
python3 /userdata/system/sinden_recoil/sinden_recoil.py export

# Dry-run test of gameStart hook without restarting mono-service
python3 /userdata/system/sinden_recoil/sinden_recoil.py --dry-run gameStart mame mame mame /userdata/roms/mame/opwolf.zip
```

---

## Auto-Classifying an Entire ROM Set With an AI Coding Agent

> [!TIP]
> Rather than adding hundreds of `batocera.conf` lines by hand, point **Antigravity** (or Claude Code, Codex, Cursor, etc.) at your mounted `/userdata` share using **Prompt 3** in [`AI_PROMPT.md`](../../AI_PROMPT.md). It scans every ROM folder, classifies Single Shot vs. Machine Gun vs. Off, shows you the list to review first, writes exact matching overrides, and runs `sinden_recoil.py audit` to verify zero filename typos.
