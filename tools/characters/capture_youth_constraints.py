"""Capture actual focused production playback; never grant visual approval."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / 'tools'), str(ROOT / 'tools/characters')]
from capture_hero import start_display
from motion_quality_gate import source_fingerprint

ERROR = re.compile(r'SCRIPT ERROR:|Parse Error:|^ERROR:|^USER ERROR:', re.MULTILINE)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--godot', default='godot')
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    fingerprint = source_fingerprint(ROOT)
    records = []
    with tempfile.TemporaryDirectory(prefix='imperathen-youth-critical-') as temporary:
        directory = Path(temporary)
        env = os.environ.copy()
        env['IMPERATHEN_ISOLATED_TEST'] = '1'
        for kind in ('DATA', 'CONFIG', 'CACHE'):
            location = directory / kind.lower()
            location.mkdir()
            env[f'XDG_{kind}_HOME'] = str(location)
        server = log = None
        try:
            server, log = start_display(directory, env)
            for outfit, family, infix in [('armoured', 'original_youth', ''),
                                          ('civil', 'civil_youth', 'civil_')]:
                destination = output / ('render-' + outfit)
                destination.mkdir(exist_ok=True)
                asset = f'assets/characters/hero_meshy_italia_{infix}0.glb'
                plan = {'id': 'youth-critical-' + outfit, 'family': family,
                        'kind': 'person', 'subjects': [asset], 'actor_paths': [asset],
                        'requested_scenarios': ['run', 'front_kick', 'side_kick', 'death_fall'],
                        'output': str(destination), 'source_fingerprint': fingerprint,
                        'limit_seconds': 0, 'resolution': [1280, 720]}
                plan_path = destination / 'plan.json'
                plan_path.write_text(json.dumps(plan, indent=2) + '\n')
                command = [args.godot, '--display-driver', 'x11', '--rendering-method',
                           'gl_compatibility', '--audio-driver', 'Dummy', '--path',
                           str(ROOT / 'prototype'), '--resolution', '1280x720',
                           '--fixed-fps', '30', '--script',
                           'res://tests/youth_motion_constraints_review.gd',
                           '--', str(plan_path)]
                with (destination / 'runtime.log').open('w') as runtime:
                    completed = subprocess.run(command, env=env, cwd=ROOT,
                                               stdout=runtime, stderr=subprocess.STDOUT,
                                               timeout=180)
                text = (destination / 'runtime.log').read_text()
                receipt = destination / 'rendered.json'
                successful = completed.returncode == 0 and not ERROR.search(text) and receipt.is_file()
                record = {'outfit': outfit, 'exit_code': completed.returncode,
                          'captured': bool(successful), 'asset': asset,
                          'sha256': hashlib.sha256((ROOT / 'prototype' / asset).read_bytes()).hexdigest(),
                          'source_fingerprint': fingerprint,
                          'render_receipt': str(receipt), 'visual_quality_approved': False,
                          'physical_fold7': False}
                records.append(record)
                print(json.dumps(record), flush=True)
                if not successful:
                    print(text[-5000:], flush=True)
                    break
        finally:
            if server:
                server.terminate()
                try:
                    server.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    server.kill()
                    server.wait()
            if log:
                log.close()
    (output / 'critical-render-receipt.json').write_text(json.dumps(records, indent=2) + '\n')
    return 0 if len(records) == 2 and all(x['captured'] for x in records) else 1


if __name__ == '__main__':
    raise SystemExit(main())
