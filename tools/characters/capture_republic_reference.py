"""Capture the opt-in Godot review with a private Xorg viewport and disposable saves."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import runpy
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--stills', action='store_true')
    args = parser.parse_args()
    output = args.output.resolve()
    if args.output.is_symlink() or output.exists() or output == ROOT or ROOT in output.parents:
        parser.error('Choose a new output directory outside the project')
    output.parent.mkdir(parents=True, exist_ok=True)
    display = runpy.run_path(str(Path(__file__).with_name('capture_hero.py')))
    with tempfile.TemporaryDirectory(prefix='.imperathen-review-', dir=output.parent) as name:
        scratch = Path(name)
        verified = scratch/'verified'
        verified.mkdir()
        env = dict(os.environ, IMPERATHEN_ISOLATED_TEST='1')
        for kind in ('DATA', 'CONFIG', 'CACHE'):
            folder = scratch/kind.lower()
            folder.mkdir()
            env[f'XDG_{kind}_HOME'] = str(folder)
        server, server_log = display['start_display'](scratch, env)
        try:
            cmd = ['godot', '--path', str(ROOT/'prototype'), '--display-driver', 'x11',
                   '--rendering-method', 'gl_compatibility', '--audio-driver', 'Dummy',
                   '--resolution', '1280x720', '--disable-vsync', '--fixed-fps', '24']
            if not args.stills:
                cmd += ['--write-movie', str(scratch/'reference.avi')]
            cmd += ['--script', 'res://tests/republic_reference_review.gd', '--', str(verified)]
            if args.stills:
                cmd.append('--stills')
            logpath = verified/'godot-framebuffer.log'
            with logpath.open('w') as log:
                result = subprocess.run(cmd, check=False, timeout=360, env=env, stdout=log, stderr=subprocess.STDOUT)
            log = logpath.read_text()
            if result.returncode or display['FAILURE'].search(log):
                raise SystemExit('Godot review failed:\n' + '\n'.join(log.splitlines()[-35:]))
            if not args.stills:
                movie = verified/'IMPERATHEN-Figurenprobe.mp4'
                subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-i',str(scratch/'reference.avi'),
                                '-map','0:v:0','-map','0:a:0','-c:v','libx264','-threads','3','-preset','fast',
                                '-crf','19','-pix_fmt','yuv420p','-c:a','aac','-b:a','128k','-movflags',
                                '+faststart',str(movie)],check=True)
                with movie.open('rb') as stream:
                    sha = hashlib.file_digest(stream, 'sha256').hexdigest()
                (verified/'movie-receipt.json').write_text(json.dumps({'file':movie.name,'sha256':sha,'bytes':movie.stat().st_size},indent=2)+'\n')
            # Rename on the same filesystem only after all steps succeed so a failed run cannot publish stale results.
            if output.exists():
                raise FileExistsError(output)
            verified.rename(output)
        finally:
            server.terminate()
            server.wait(timeout=8)
            server_log.close()


if __name__ == '__main__':
    main()
