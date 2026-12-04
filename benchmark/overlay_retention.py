#!/usr/bin/env python3
"""Benchmark resident `remya_screen_capture --background` memory retention across overlay cycles."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time


def find_resident_pid():
    result = subprocess.run(
        ['pgrep', '-f', r'remya_screen_capture --background'],
        capture_output=True,
        text=True,
    )
    for line in result.stdout.splitlines():
        pid = int(line.strip())
        if pid != os.getpid():
            return pid
    return None


def read_memory(pid):
    fields = {}
    for line in Path(f'/proc/{pid}/smaps_rollup').read_text().splitlines():
        if ':' in line:
            key, val = line.split(':', 1)
            fields[key.strip()] = int(val.strip().split()[0])
    status = {}
    for line in Path(f'/proc/{pid}/status').read_text().splitlines():
        if line.startswith(('VmHWM:', 'VmRSS:', 'Threads:')):
            key, val = line.split(':', 1)
            status[key.strip()] = int(val.strip().split()[0])
    return {
        'pss_kib': fields['Pss'],
        'pss_anon_kib': fields['Pss_Anon'],
        'pss_file_kib': fields['Pss_File'],
        'rss_kib': fields['Rss'],
        'vm_hwm_kib': status.get('VmHWM', 0),
        'threads': status.get('Threads', 0),
    }


def overlay_present():
    out = subprocess.check_output(['hyprctl', 'layers', '-j'], text=True)
    data = json.loads(out)
    for output in data.values():
        for level in output.get('levels', {}).values():
            for layer in level:
                if layer.get('namespace', '').startswith('top.remya.screen_capture/'):
                    return True
    return False


def wait_overlay(present: bool, timeout: float = 10.0):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if overlay_present() == present:
            return
        time.sleep(0.05)
    raise TimeoutError(f'Timed out waiting for overlay present={present}')


def send_escape(ydotool_sock: str | None):
    if shutil.which('wtype'):
        res = subprocess.run(['wtype', '-k', 'Escape'], capture_output=True)
        if res.returncode == 0:
            return
    if shutil.which('ydotool') and ydotool_sock:
        env = {**os.environ, 'YDOTOOL_SOCKET': ydotool_sock}
        subprocess.run(['ydotool', 'key', '1:1', '1:0'], env=env, check=True)
        return
    raise RuntimeError('Neither wtype nor ydotoold/ydotool could send Escape')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', default=str(Path.home() / '.local/bin/remya_screen_capture'))
    parser.add_argument('--mode', default='color', choices=['color', 'region', 'window', 'text', 'qr'])
    parser.add_argument('--cycles', type=int, default=3)
    parser.add_argument('--settle-seconds', type=float, default=2.0)
    parser.add_argument('--max-retained-kib', type=int, default=None)
    parser.add_argument('--max-cycle-growth-kib', type=int, default=None)
    parser.add_argument('--json', action='store_true')
    args = parser.parse_args()

    pid = find_resident_pid()
    if pid is None:
        raise SystemExit('No resident `remya_screen_capture --background` process found')

    if overlay_present():
        raise SystemExit('A screen capture overlay is already open')

    ydotool_proc = None
    ydotool_sock = None
    tmp_dir = None
    try:
        if not shutil.which('wtype') and shutil.which('ydotoold'):
            tmp_dir = tempfile.TemporaryDirectory(prefix='remya-cap-bench-')
            ydotool_sock = str(Path(tmp_dir.name) / 'ydotool.sock')
            ydotool_proc = subprocess.Popen(
                ['ydotoold', '--socket-path', ydotool_sock],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            for _ in range(40):
                if Path(ydotool_sock).exists():
                    break
                time.sleep(0.05)

        baseline = read_memory(pid)
        if not args.json:
            print(
                f"baseline pid={pid} pss={baseline['pss_kib']} KiB "
                f"anon={baseline['pss_anon_kib']} KiB rss={baseline['rss_kib']} KiB "
                f"threads={baseline['threads']}"
            )
        cycles = []
        for cycle in range(1, args.cycles + 1):
            subprocess.run([args.executable, args.mode], check=True, timeout=15)
            wait_overlay(True, timeout=10.0)
            time.sleep(0.25)
            during = read_memory(pid)
            send_escape(ydotool_sock)
            wait_overlay(False, timeout=10.0)
            time.sleep(args.settle_seconds)
            after = read_memory(pid)
            entry = {
                'cycle': cycle,
                'during': during,
                'after': after,
                'retained_vs_baseline_kib': after['pss_kib'] - baseline['pss_kib'],
            }
            cycles.append(entry)
            if not args.json:
                print(
                    f"cycle={cycle} during_pss={during['pss_kib']} KiB "
                    f"after_pss={after['pss_kib']} KiB "
                    f"(anon={after['pss_anon_kib']} KiB, threads={after['threads']}, "
                    f"delta_vs_baseline={entry['retained_vs_baseline_kib']} KiB)"
                )

        growth = cycles[-1]['after']['pss_kib'] - cycles[0]['after']['pss_kib'] if cycles else 0
        payload = {'pid': pid, 'mode': args.mode, 'baseline': baseline, 'cycles': cycles, 'cycle_growth_kib': growth}
        if args.json:
            print(json.dumps(payload, indent=2))
        if args.max_retained_kib is not None and cycles:
            worst = max(c['retained_vs_baseline_kib'] for c in cycles)
            if worst > args.max_retained_kib:
                raise SystemExit(f'FAIL: retained PSS {worst} KiB > {args.max_retained_kib} KiB')
        if args.max_cycle_growth_kib is not None and growth > args.max_cycle_growth_kib:
            raise SystemExit(f'FAIL: cycle growth {growth} KiB > {args.max_cycle_growth_kib} KiB')
    finally:
        if ydotool_proc is not None:
            ydotool_proc.terminate()
            ydotool_proc.wait(timeout=5)
        if tmp_dir is not None:
            tmp_dir.cleanup()


if __name__ == '__main__':
    main()
