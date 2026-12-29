#!/usr/bin/env python3
"""Per-game Sinden lightgun recoil switcher, auditor, and CLI for Batocera v45+."""

from __future__ import annotations

import argparse
import csv
import glob
import os
import re
import signal
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from collections import Counter
from datetime import datetime
from pathlib import Path

try:
    import fcntl
except ImportError:  # Windows host testing / audit / set
    fcntl = None  # type: ignore[assignment]

DEFAULT_CONF = Path('/userdata/system/batocera.conf')
DEFAULT_SINDEN_DIR = Path('/var/run/sinden')
DEFAULT_ROMS_DIR = Path('/userdata/roms')
LOG_FILE = Path('/userdata/system/logs/sinden_recoil.log')

# Same system set where /userdata/system/sinden/border.py calls
# virtual-sindenlightgun-remap on gameStop, returning guns to global default.
WINSYSTEMS = frozenset({
    'windows', 'arcadepc', 'typex', 'typex2', 'nesicax', 'nesicax2',
    'segarw', 'segare', 'segaer', 'segaalls', 'adrenaline', 'lindbergh',
    'rawthrills', 'namcoes3', 'batoparrot', 'exaarcadia', 'konamipc',
    'unis', 'gaelco', 'globalvr', 'seganu', 'model2',
})

MODES: dict[str, dict[str, str]] = {
    'gun': {
        'EnableRecoil': '1',
        'RecoilStrength': '100',
        'TriggerRecoilNormalOrRepeat': '0',
        'AutoRecoilStrength': '40',
        'AutoRecoilStartDelay': '150',
        'AutoRecoilDelayBetweenPulses': '10',
    },
    'gun-quiet': {
        'EnableRecoil': '1',
        'RecoilStrength': '40',
        'TriggerRecoilNormalOrRepeat': '0',
        'AutoRecoilStrength': '40',
        'AutoRecoilStartDelay': '150',
        'AutoRecoilDelayBetweenPulses': '10',
    },
    'machinegun-quiet': {
        'EnableRecoil': '1',
        'RecoilStrength': '100',
        'TriggerRecoilNormalOrRepeat': '1',
        'AutoRecoilStrength': '40',
        'AutoRecoilStartDelay': '1',
        'AutoRecoilDelayBetweenPulses': '10',
    },
    'machinegun': {
        'EnableRecoil': '1',
        'RecoilStrength': '100',
        'TriggerRecoilNormalOrRepeat': '1',
        'AutoRecoilStrength': '100',
        'AutoRecoilStartDelay': '1',
        'AutoRecoilDelayBetweenPulses': '10',
    },
    'mixed': {
        'EnableRecoil': '1',
        'RecoilStrength': '100',
        'TriggerRecoilNormalOrRepeat': '1',
        'AutoRecoilStrength': '40',
        'AutoRecoilStartDelay': '25',
        'AutoRecoilDelayBetweenPulses': '10',
    },
    'off': {
        'EnableRecoil': '0',
        'RecoilStrength': '100',
        'TriggerRecoilNormalOrRepeat': '0',
        'AutoRecoilStrength': '40',
        'AutoRecoilStartDelay': '150',
        'AutoRecoilDelayBetweenPulses': '10',
    },
}

MODE_ALIASES: dict[str, str] = {
    'single': 'gun',
    'single-quiet': 'gun-quiet',
    'disabled': 'off',
    '0': 'off',
}

MODE_LABELS: dict[str, str] = {
    'gun': 'Single Shot (100)',
    'gun-quiet': 'Single Shot Quiet (40)',
    'machinegun-quiet': 'Machine Gun Auto Quiet (40)',
    'machinegun': 'Machine Gun Auto (100)',
    'mixed': 'Mixed (100 tap / 40 auto)',
    'off': 'Off (disabled)',
}

EXPORT_SKIP_SYSTEMS = frozenset({'rgs', 'odcommander', 'flatpak', 'steam', 'pygame'})
_IGNORE_MEDIA_DIRS = frozenset({
    'images', 'videos', 'manuals', 'downloaded_images', 'downloaded_videos',
    'bezels', 'marquee', 'wheel', 'box2dfront', 'miximages', 'saves', 'bios',
    'nvram', 'cfg', 'hi', 'sta', 'diff', 'artwork', 'samples', 'cheats', 'snap',
    '.git', '__pycache__',
})
_IGNORE_NON_ROM_EXTS = frozenset({
    '.txt', '.xml', '.png', '.jpg', '.jpeg', '.webp', '.gif', '.bmp', '.svg',
    '.mp4', '.mkv', '.avi', '.webm', '.pdf', '.md', '.srm', '.state', '.nv',
    '.cfg', '.log', '.ini', '.bak', '.tmp', '.db', '.dat', '.json', '.keys',
    '.sav', '.hi', '.fs', '.raw', '.eeprom',
})

_GAME_RECOIL_RE = re.compile(r'^([A-Za-z0-9_.-]+)\["([^"]+)"\]\.sinden_recoil\s*=\s*(.+)$')
_SYS_RECOIL_RE = re.compile(r'^([A-Za-z0-9_.-]+)\.sinden_recoil\s*=\s*(.+)$')


def _log(msg: str, dry_run: bool = False) -> None:
    line = f'[{datetime.now().strftime("%Y-%m-%d %H:%M:%S")}] {msg}'
    if dry_run:
        print(line)
        return
    try:
        LOG_FILE.parent.mkdir(parents=True, exist_ok=True)
        with LOG_FILE.open('a', encoding='utf-8', newline='\n') as f:
            f.write(line + '\n')
    except Exception:
        pass


def canonical_mode(raw: str | None) -> str | None:
    """Return canonical mode name or None if invalid."""
    if raw is None:
        return None
    val = raw.strip().lower()
    val = MODE_ALIASES.get(val, val)
    return val if val in MODES else None


def normalize_mode(raw: str | None) -> str:
    return canonical_mode(raw) or 'gun'


def load_batocera_conf(conf_path: Path) -> dict[str, str]:
    conf: dict[str, str] = {}
    if not conf_path.is_file():
        return conf
    for line in conf_path.read_text(encoding='utf-8', errors='replace').splitlines():
        s = line.strip()
        if not s or s.startswith('#') or '=' not in s:
            continue
        k, v = s.split('=', 1)
        conf[k.strip()] = v.strip()
    return conf


def _rom_candidates(system: str, rom_path: str) -> list[str]:
    p = Path(rom_path)
    skip = {'', 'roms', 'squashfs', system}
    cands: list[str] = []

    def add_name(name: str) -> None:
        if not name or name in skip:
            return
        if name not in cands:
            cands.append(name)
        if not name.endswith('.squashfs'):
            sq = f'{name}.squashfs'
            if sq not in cands:
                cands.append(sq)

    add_name(p.name)
    add_name(p.parent.name)
    add_name(p.parent.parent.name)
    return cands


def resolve_recoil_mode_with_source(conf: dict[str, str], system: str, rom_path: str) -> tuple[str, str]:
    for cand in _rom_candidates(system, rom_path):
        key = f'{system}["{cand}"].sinden_recoil'
        if key in conf:
            return normalize_mode(conf[key]), 'per-game override'
    sys_key = f'{system}.sinden_recoil'
    if sys_key in conf:
        return normalize_mode(conf[sys_key]), 'system override'
    return normalize_mode(conf.get('controllers.guns.recoil', 'gun')), 'global default'


def resolve_recoil_mode(conf: dict[str, str], system: str, rom_path: str) -> str:
    return resolve_recoil_mode_with_source(conf, system, rom_path)[0]


def wait_for_udev_locks(timeout_s: float = 5.0) -> None:
    deadline = time.monotonic() + timeout_s
    while time.monotonic() < deadline:
        if not glob.glob('/var/run/virtual-sindenlightgun-devices.*.lock'):
            return
        time.sleep(0.2)


def _find_pids_by_exe(exe_name: str) -> list[int]:
    if not Path('/proc').is_dir():
        return []
    pids: list[int] = []
    for entry in os.listdir('/proc'):
        if not entry.isdigit():
            continue
        try:
            cmd = Path(f'/proc/{entry}/cmdline').read_bytes().decode('utf-8', errors='replace')
            if exe_name in cmd:
                pids.append(int(entry))
        except Exception:
            pass
    return pids


def _kill_exe_pids(exe_name: str) -> None:
    pids = _find_pids_by_exe(exe_name)
    if not pids:
        return
    for pid in pids:
        try:
            os.kill(pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
        except Exception:
            pass
    deadline = time.monotonic() + 2.5
    while time.monotonic() < deadline:
        alive = [p for p in pids if Path(f'/proc/{p}').exists()]
        if not alive:
            return
        time.sleep(0.1)
    for pid in pids:
        try:
            if Path(f'/proc/{pid}').exists():
                os.kill(pid, signal.SIGKILL)
        except Exception:
            pass


def _read_config_values(text: str, keys: dict[str, str]) -> dict[str, str | None]:
    vals: dict[str, str | None] = {}
    for key in keys:
        m = re.search(rf'<add\s+key="{re.escape(key)}"\s+value="([^"]*)"', text)
        vals[key] = m.group(1) if m else None
    return vals


def _update_config_text(text: str, target: dict[str, str]) -> str:
    updated = text
    for key, val in target.items():
        pat = re.compile(rf'(<add\s+key="{re.escape(key)}"\s+value=")([^"]*)(")')
        if pat.search(updated):
            updated = pat.sub(rf'\g<1>{val}\g<3>', updated, count=1)
        else:
            insert = f'    <add key="{key}" value="{val}" />\n  </appSettings>'
            updated = updated.replace('</appSettings>', insert, 1)
    return updated


def _apply_mode_unlocked(mode: str, sinden_dir: Path, dry_run: bool = False) -> int:
    target = MODES[mode]
    gun_dirs = sorted(p for p in sinden_dir.glob('p*') if p.is_dir())
    configs: list[tuple[Path, Path]] = []
    for gd in gun_dirs:
        cfgs = sorted(gd.glob('LightgunMono-*.exe.config'))
        if cfgs:
            configs.append((gd, cfgs[0]))

    if not configs:
        _log(f'mode={mode}: no active Sinden guns under {sinden_dir}', dry_run=dry_run)
        return 0

    restarted = 0
    for gun_dir, cfg_path in configs:
        parenthash = gun_dir.name[1:] if gun_dir.name.startswith('p') else gun_dir.name
        exe_name = f'LightgunMono-{parenthash}.exe'
        raw = cfg_path.read_text(encoding='utf-8', errors='replace')
        cur_vals = _read_config_values(raw, target)
        cfg_matches = all(cur_vals.get(k) == v for k, v in target.items())
        proc_alive = True if dry_run else bool(_find_pids_by_exe(exe_name))

        if cfg_matches and proc_alive:
            _log(f'mode={mode}: {gun_dir.name} already configured and running (skipped)', dry_run=dry_run)
            continue

        new_text = _update_config_text(raw, target)
        if new_text != raw:
            tmp_path = cfg_path.with_suffix('.config.tmp')
            with tmp_path.open('wb') as f:
                f.write(new_text.replace('\r\n', '\n').encode('utf-8'))
            os.replace(tmp_path, cfg_path)

        if dry_run:
            _log(f'mode={mode}: [dry-run] updated {cfg_path.name} (would restart {exe_name})', dry_run=True)
            restarted += 1
            continue

        _kill_exe_pids(exe_name)
        lockfile = gun_dir / 'lockfile'
        try:
            lockfile.unlink(missing_ok=True)
        except Exception:
            pass

        log2_path = Path(f'/var/log/virtual-sindenlightgun-devices.{parenthash}.log2')
        env = dict(os.environ)
        env['PATH'] = '/bin:/sbin:/usr/bin:/usr/sbin'
        # PS5 Batocera needs libjpeg.so.8 preloaded for libCameraInterface.so inside Mono
        if Path('/etc/init.d/S00ps5runexec').exists() and Path('/usr/lib/libjpeg.so.8').is_file():
            existing_preload = env.get('LD_PRELOAD', '')
            if '/usr/lib/libjpeg.so.8' not in existing_preload:
                env['LD_PRELOAD'] = f'/usr/lib/libjpeg.so.8:{existing_preload}'.rstrip(':')
        with log2_path.open('a', encoding='utf-8', newline='\n') as log_fp:
            subprocess.Popen(
                ['mono-service', f'-l:{lockfile}', f'-d:{gun_dir}', '--no-daemon', f'./{exe_name}'],
                stdin=subprocess.DEVNULL,
                stdout=log_fp,
                stderr=subprocess.STDOUT,
                start_new_session=True,
                env=env,
            )
        restarted += 1
        _log(f'mode={mode}: restarted {exe_name} ({gun_dir.name})')

    if restarted > 0 and not dry_run:
        time.sleep(0.5)

    try:
        (sinden_dir / 'current_recoil_mode').write_text(mode + '\n', encoding='utf-8')
    except Exception:
        pass
    return 0


def apply_mode(mode: str, sinden_dir: Path, dry_run: bool = False) -> int:
    if not sinden_dir.is_dir():
        _log(f'mode={mode}: {sinden_dir} missing (no Sinden guns active)', dry_run=dry_run)
        return 0

    if not dry_run:
        wait_for_udev_locks()

    lock_path = sinden_dir / 'recoil_switch.lock'
    if fcntl is None or dry_run:
        return _apply_mode_unlocked(mode, sinden_dir, dry_run=dry_run)

    with lock_path.open('w', encoding='utf-8') as lock_f:
        fcntl.flock(lock_f.fileno(), fcntl.LOCK_EX)
        try:
            return _apply_mode_unlocked(mode, sinden_dir, dry_run=dry_run)
        finally:
            fcntl.flock(lock_f.fileno(), fcntl.LOCK_UN)


def cmd_status(conf_path: Path, sinden_dir: Path) -> int:
    conf = load_batocera_conf(conf_path)
    default_raw = conf.get('controllers.guns.recoil', 'gun')
    print(f'conf: {conf_path}')
    print(f'default (controllers.guns.recoil): {default_raw} -> {normalize_mode(default_raw)}')
    cur_file = sinden_dir / 'current_recoil_mode'
    if cur_file.is_file():
        print(f'current_recoil_mode: {cur_file.read_text(encoding="utf-8", errors="replace").strip()}')
    if not sinden_dir.is_dir():
        print(f'sinden_dir ({sinden_dir}): not present (no active Sinden guns)')
        return 0

    gun_dirs = sorted(p for p in sinden_dir.glob('p*') if p.is_dir())
    if not gun_dirs:
        print(f'sinden_dir ({sinden_dir}): present, no gun subdirectories')
        return 0

    sample_keys = MODES['gun']
    for gd in gun_dirs:
        parenthash = gd.name[1:] if gd.name.startswith('p') else gd.name
        exe_name = f'LightgunMono-{parenthash}.exe'
        pids = _find_pids_by_exe(exe_name)
        cfgs = sorted(gd.glob('LightgunMono-*.exe.config'))
        if not cfgs:
            print(f'  {gd.name}: no config (pids={pids})')
            continue
        vals = _read_config_values(cfgs[0].read_text(encoding='utf-8', errors='replace'), sample_keys)
        summary = ', '.join(f'{k}={v}' for k, v in vals.items())
        print(f'  {gd.name} (pids={pids}): {summary}')
    return 0


def _collect_rom_names(sys_dir: Path) -> set[str]:
    names: set[str] = set()
    if not sys_dir.is_dir():
        return names
    for root, dirs, files in os.walk(sys_dir):
        rel_parts = Path(root).relative_to(sys_dir).parts
        depth = len(rel_parts)
        for d in dirs:
            if depth == 0:
                names.add(d)
        for f in files:
            names.add(f)
        if depth >= 2:
            dirs[:] = []
    return names


def cmd_audit(conf_path: Path, roms_dir: Path) -> int:
    if not conf_path.is_file():
        print(f'ERROR: batocera.conf not found at {conf_path}', file=sys.stderr)
        return 1

    counts: Counter[str] = Counter()
    invalid: list[str] = []
    missing_roms: list[str] = []
    cache: dict[str, set[str]] = {}
    check_roms = roms_dir.is_dir()

    for line_no, line in enumerate(conf_path.read_text(encoding='utf-8', errors='replace').splitlines(), 1):
        s = line.strip()
        if not s or s.startswith('#'):
            continue
        m_game = _GAME_RECOIL_RE.match(s)
        if m_game:
            system, rom_name, raw_mode = m_game.group(1), m_game.group(2), m_game.group(3).strip()
            mode = canonical_mode(raw_mode)
            if mode is None:
                invalid.append(f'L{line_no}: {system}["{rom_name}"].sinden_recoil={raw_mode!r}')
            else:
                counts[mode] += 1
            if check_roms:
                if system not in cache:
                    cache[system] = _collect_rom_names(roms_dir / system)
                if rom_name not in cache[system]:
                    missing_roms.append(f'L{line_no}: {system}["{rom_name}"]')
            continue

        m_sys = _SYS_RECOIL_RE.match(s)
        if m_sys:
            system, raw_mode = m_sys.group(1), m_sys.group(2).strip()
            mode = canonical_mode(raw_mode)
            if mode is None:
                invalid.append(f'L{line_no}: {system}.sinden_recoil={raw_mode!r}')
            else:
                counts[f'system:{mode}'] += 1

    total = sum(v for k, v in counts.items() if not k.startswith('system:'))
    print(f'Per-game recoil overrides: {total}')
    for mode_name, cnt in sorted(counts.items()):
        print(f'  {mode_name}: {cnt}')

    if check_roms:
        print(f'Missing ROM entries ({roms_dir}): {len(missing_roms)}')
        for item in missing_roms:
            print(f'  [MISSING] {item}')
    else:
        print(f'Skipped ROM existence check ({roms_dir} not found)')

    if invalid:
        print(f'Invalid mode entries: {len(invalid)}')
        for item in invalid:
            print(f'  [INVALID] {item}')

    return 1 if (invalid or missing_roms) else 0


def cmd_set(conf_path: Path, system: str, rom_name: str, raw_mode: str) -> int:
    if not conf_path.is_file():
        print(f'ERROR: batocera.conf not found at {conf_path}', file=sys.stderr)
        return 1

    action_val = raw_mode.strip().lower()
    remove = action_val in {'default', 'remove', 'unset', 'delete'}
    mode: str | None = None
    if not remove:
        mode = canonical_mode(raw_mode)
        if mode is None:
            valid = ', '.join(sorted([*MODES.keys(), *MODE_ALIASES.keys(), 'default']))
            print(f'ERROR: Invalid mode {raw_mode!r}. Valid values: {valid}', file=sys.stderr)
            return 1

    key = f'{system}["{rom_name}"].sinden_recoil'
    key_pat = re.compile(rf'^\s*{re.escape(key)}\s*=')
    lines = conf_path.read_text(encoding='utf-8', errors='replace').replace('\r\n', '\n').splitlines()

    new_lines: list[str] = []
    found = 0
    for ln in lines:
        if key_pat.match(ln):
            found += 1
            if not remove and found == 1:
                new_lines.append(f'{key}={mode}')
        else:
            new_lines.append(ln)

    if not remove and found == 0:
        if new_lines and new_lines[-1].strip() != '':
            new_lines.append('')
        new_lines.append(f'{key}={mode}')

    with conf_path.open('wb') as f:
        f.write(('\n'.join(new_lines) + '\n').encode('utf-8'))

    if remove:
        print(f'Removed {found} override(s) for {key} in {conf_path}')
    elif found:
        print(f'Updated {key}={mode} in {conf_path}')
    else:
        print(f'Added {key}={mode} to {conf_path}')
    return 0


def _parse_gamelist(sys_dir: Path) -> tuple[dict[str, tuple[str, bool]], set[str]]:
    """Parse gamelist.xml into name/hidden map keyed by normalized relative path & filename."""
    gl = sys_dir / 'gamelist.xml'
    info: dict[str, tuple[str, bool]] = {}
    hidden_keys: set[str] = set()
    if not gl.is_file():
        return info, hidden_keys
    try:
        root = ET.parse(gl).getroot()
    except Exception:
        return info, hidden_keys
    for game in root.findall('game'):
        p_raw = (game.findtext('path') or '').strip()
        if not p_raw:
            continue
        p_rel = p_raw[2:] if p_raw.startswith('./') else p_raw.lstrip('/')
        name = (game.findtext('name') or '').strip() or Path(p_rel).stem
        hidden = (game.findtext('hidden') or '').strip().lower() == 'true'
        for key in (p_rel, Path(p_rel).name):
            info[key] = (name, hidden)
            if hidden:
                hidden_keys.add(key)
    return info, hidden_keys


def _scan_system_games(roms_dir: Path, system: str, conf: dict[str, str]) -> list[tuple[str, str]]:
    """Return sorted (display_name, rom_key) pairs for a system directory."""
    sys_dir = roms_dir / system
    gl_info, hidden_keys = _parse_gamelist(sys_dir)
    prefix = f'{system}["'
    explicit_keys = {
        k[len(prefix):-len('"].sinden_recoil')]
        for k in conf
        if k.startswith(prefix) and k.endswith('"].sinden_recoil')
    }

    found: dict[str, str] = {}
    if sys_dir.is_dir():
        top_entries = sorted(sys_dir.iterdir(), key=lambda p: p.name.lower())
        cue_stems = {
            p.stem.lower()
            for p in top_entries
            if p.is_file() and p.suffix.lower() in {'.cue', '.ccd', '.gdi'}
        }
        for entry in top_entries:
            name = entry.name
            if name.startswith('.') or name in _IGNORE_MEDIA_DIRS:
                continue
            if name in hidden_keys:
                continue
            if entry.is_dir():
                nested_games = sorted(
                    p for p in entry.rglob('*')
                    if p.is_file()
                    and p.suffix.lower() in {'.game', '.pc', '.sh', '.exe', '.elf'}
                    and len(p.relative_to(entry).parts) <= 2
                )
                if nested_games:
                    for ng in nested_games:
                        rel_key = ng.relative_to(sys_dir).as_posix()
                        if rel_key in hidden_keys or ng.name in hidden_keys:
                            continue
                        rom_key = ng.name
                        disp = gl_info.get(rel_key, gl_info.get(rom_key, (ng.stem, False)))[0]
                        found.setdefault(rom_key, disp)
                elif (
                    name in gl_info
                    or name in explicit_keys
                    or any(tok in name for tok in ('[TP]', '.daphne', '.singe', '.pc', '.wine'))
                ):
                    disp = gl_info.get(name, (name, False))[0]
                    found.setdefault(name, disp)
            elif entry.is_file():
                ext = entry.suffix.lower()
                if ext in _IGNORE_NON_ROM_EXTS or name in {'gamelist.xml', '_info.txt', 'readme.txt'}:
                    continue
                if ext == '.bin' and (entry.stem.lower() in cue_stems or re.sub(r'\s*\(Track\s*\d+\)$', '', entry.stem, flags=re.I).lower() in cue_stems):
                    continue
                disp = gl_info.get(name, (entry.stem, False))[0]
                found.setdefault(name, disp)

    for rom_key in sorted(explicit_keys):
        if rom_key not in found:
            disp = gl_info.get(rom_key, (Path(rom_key).stem or rom_key, False))[0]
            found[rom_key] = disp

    return sorted(((disp, rom_key) for rom_key, disp in found.items()), key=lambda x: (x[0].lower(), x[1].lower()))


def cmd_export(conf_path: Path, roms_dir: Path, out_md: Path, out_csv: Path) -> int:
    if not conf_path.is_file():
        print(f'ERROR: batocera.conf not found at {conf_path}', file=sys.stderr)
        return 1

    conf = load_batocera_conf(conf_path)
    default_mode = normalize_mode(conf.get('controllers.guns.recoil', 'gun'))

    systems: set[str] = set()
    if roms_dir.is_dir():
        for d in roms_dir.iterdir():
            if d.is_dir() and not d.name.startswith('.') and d.name not in EXPORT_SKIP_SYSTEMS:
                systems.add(d.name)
    for k in conf:
        m_g = _GAME_RECOIL_RE.match(f'{k}=x')
        if m_g and m_g.group(1) not in EXPORT_SKIP_SYSTEMS:
            systems.add(m_g.group(1))

    rows: list[tuple[str, str, str, str, str, str]] = []
    mode_counts: Counter[str] = Counter()

    for sys_name in sorted(systems):
        for disp, rom_key in _scan_system_games(roms_dir, sys_name, conf):
            mode, source = resolve_recoil_mode_with_source(conf, sys_name, rom_key)
            behavior = MODE_LABELS.get(mode, mode)
            rows.append((sys_name, disp, rom_key, mode, behavior, source))
            mode_counts[mode] += 1

    out_md.parent.mkdir(parents=True, exist_ok=True)
    out_csv.parent.mkdir(parents=True, exist_ok=True)

    with out_csv.open('w', encoding='utf-8', newline='') as f_csv:
        writer = csv.writer(f_csv, lineterminator='\n')
        writer.writerow(['system', 'game_name', 'rom_file', 'mode', 'recoil_behavior', 'source'])
        writer.writerows(rows)

    def md_cell(s: str) -> str:
        return s.replace('|', '\\|')

    overrides = [r for r in rows if r[3] != default_mode or r[5] != 'global default']
    ts_str = datetime.now().strftime('%Y-%m-%d %H:%M:%S')
    md_lines: list[str] = [
        '# Sinden Lightgun Per-Game Recoil Configuration',
        '',
        f'- **Generated:** {ts_str}',
        f'- **Source config:** `{conf_path}`',
        f'- **Global default (`controllers.guns.recoil`):** `{default_mode}` — {MODE_LABELS.get(default_mode, default_mode)}',
        f'- **Total games scanned:** {len(rows)} ({len(overrides)} explicit override(s))',
        '- **Regenerate command:** `python3 /userdata/system/sinden_recoil/sinden_recoil.py export`',
        '',
        '## Mode Breakdown',
        '',
        '| Mode Key | Recoil Behavior | Game Count |',
        '|---|---|---:|',
    ]
    for m_key, cnt in sorted(mode_counts.items(), key=lambda x: (-x[1], x[0])):
        md_lines.append(f'| `{m_key}` | {MODE_LABELS.get(m_key, m_key)} | {cnt} |')

    md_lines.extend([
        '',
        '## Explicit Overrides (Machine Gun Auto / Off / Custom)',
        '',
        '| System | Game | ROM File | Mode | Recoil Behavior | Source |',
        '|---|---|---|---|---|---|',
    ])
    for sys_name, disp, rom_key, mode, behavior, source in overrides:
        md_lines.append(
            f'| `{sys_name}` | {md_cell(disp)} | `{md_cell(rom_key)}` | `{mode}` | {behavior} | {source} |'
        )

    md_lines.extend([
        '',
        '## Full Game Inventory by System',
        '',
        '| System | Game | ROM File | Mode | Recoil Behavior | Source |',
        '|---|---|---|---|---|---|',
    ])
    for sys_name, disp, rom_key, mode, behavior, source in rows:
        md_lines.append(
            f'| `{sys_name}` | {md_cell(disp)} | `{md_cell(rom_key)}` | `{mode}` | {behavior} | {source} |'
        )

    with out_md.open('wb') as f_md:
        f_md.write(('\n'.join(md_lines) + '\n').encode('utf-8'))

    print(f'Exported {len(rows)} games ({len(overrides)} overrides) -> {out_md} and {out_csv}')
    for m_key, cnt in sorted(mode_counts.items(), key=lambda x: (-x[1], x[0])):
        print(f'  {m_key} ({MODE_LABELS.get(m_key, m_key)}): {cnt}')
    return 0


def main(argv: list[str] | None = None) -> int:
    default_dir = Path(__file__).resolve().parent
    parser = argparse.ArgumentParser(description='Per-game Sinden lightgun recoil switcher and CLI')
    parser.add_argument('--conf', default=str(DEFAULT_CONF), help='Path to batocera.conf')
    parser.add_argument('--sinden-dir', default=str(DEFAULT_SINDEN_DIR), help='Path to /var/run/sinden')
    parser.add_argument('--roms-dir', default=str(DEFAULT_ROMS_DIR), help='Path to roms directory (for audit/export)')
    parser.add_argument('--out-md', default=str(default_dir / 'recoil_games_list.md'), help='Output Markdown list path (for export)')
    parser.add_argument('--out-csv', default=str(default_dir / 'recoil_games_list.csv'), help='Output CSV list path (for export)')
    parser.add_argument('--dry-run', action='store_true', help='Update config only without killing/spawning mono-service')
    parser.add_argument(
        'action',
        choices=['apply-default', 'gameStart', 'gameStop', 'status', 'audit', 'set', 'export'],
    )
    parser.add_argument('extra', nargs='*', help='Action arguments')
    args = parser.parse_args(argv)

    conf_path = Path(args.conf)
    sinden_dir = Path(args.sinden_dir)

    if args.action == 'status':
        return cmd_status(conf_path, sinden_dir)
    if args.action == 'audit':
        return cmd_audit(conf_path, Path(args.roms_dir))
    if args.action == 'export':
        return cmd_export(conf_path, Path(args.roms_dir), Path(args.out_md), Path(args.out_csv))
    if args.action == 'set':
        if len(args.extra) != 3:
            parser.error('`set` requires 3 arguments: <system> <rom_name> <mode|default>')
        return cmd_set(conf_path, args.extra[0], args.extra[1], args.extra[2])

    conf = load_batocera_conf(conf_path)
    default_mode = normalize_mode(conf.get('controllers.guns.recoil', 'gun'))

    if args.action == 'apply-default':
        return apply_mode(default_mode, sinden_dir, dry_run=args.dry_run)

    system = args.extra[0] if len(args.extra) >= 1 else ''
    rom = args.extra[3] if len(args.extra) >= 4 else ''

    if args.action == 'gameStart':
        mode = resolve_recoil_mode(conf, system, rom)
        _log(f'gameStart system={system} rom={rom} -> mode={mode}', dry_run=args.dry_run)
        return apply_mode(mode, sinden_dir, dry_run=args.dry_run)

    if args.action == 'gameStop':
        if system in WINSYSTEMS and Path('/userdata/system/sinden/border.py').is_file():
            _log(f'gameStop system={system}: border.py handles remap, skipping recoil restore', dry_run=args.dry_run)
            return 0
        _log(f'gameStop system={system} rom={rom} -> restoring default mode={default_mode}', dry_run=args.dry_run)
        return apply_mode(default_mode, sinden_dir, dry_run=args.dry_run)

    return 0


if __name__ == '__main__':
    raise SystemExit(main())
