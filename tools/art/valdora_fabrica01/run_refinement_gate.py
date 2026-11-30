"""Run the existing asset gate with an authenticated temporary Xorg renderer."""
import argparse
import importlib.util
import os
from pathlib import Path
import socket
import struct
import subprocess
import sys
import time

HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('cc0_engine_support',HERE.parent/'cc0_foundation/run_engine_gate.py')
support=importlib.util.module_from_spec(spec)
spec.loader.exec_module(support)


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--asset',required=True,type=Path)
    parser.add_argument('--contract',required=True,type=Path)
    parser.add_argument('--output',required=True,type=Path)
    args=parser.parse_args()
    out=args.output.resolve()
    out.mkdir(parents=True,exist_ok=False)
    display=next((n for n in range(81,96) if not Path(f'/tmp/.X{n}-lock').exists()
                  and not Path(f'/tmp/.X11-unix/X{n}').exists()),None)
    if display is None:
        raise RuntimeError('No free temporary display')
    config=out/'xorg.conf'
    config.write_text(support.XORG_CONFIG)
    authority=out/'Xauthority'
    fields=[b'',str(display).encode(),b'MIT-MAGIC-COOKIE-1',os.urandom(16)]
    payload=struct.pack('>H',65535)+b''.join(struct.pack('>H',len(f))+f for f in fields)
    with os.fdopen(os.open(authority,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600),'wb') as handle:
        handle.write(payload)
    server=None
    try:
        with (out/'xorg-process.log').open('w') as stream:
            server=subprocess.Popen(['Xorg',f':{display}','-config',str(config),'-noreset',
                '-logfile',str(out/'xorg.log'),'-nolisten','unix','-nolisten','local',
                '-listen','tcp','-nolisten','inet6','-auth',str(authority)],stdout=stream,stderr=subprocess.STDOUT)
            deadline=time.monotonic()+10
            ready=False
            while time.monotonic()<deadline and server.poll() is None:
                try:
                    with socket.create_connection(('127.0.0.1',6000+display),timeout=.1):
                        ready=True
                    break
                except OSError:
                    time.sleep(.1)
            if not ready or server.poll() is not None:
                raise RuntimeError('Temporary Xorg startup failed; inspect xorg.log')
            environment=dict(os.environ,DISPLAY=f'127.0.0.1:{display}',XAUTHORITY=str(authority),
                             LIBGL_ALWAYS_SOFTWARE='1',LP_NUM_THREADS='2')
            command=[sys.executable,str(HERE.parent/'valdora_taberna01/run_engine_gate.py'),
                '--asset',str(args.asset.resolve()),'--contract',str(args.contract.resolve()),
                '--family','building','--output',str(out/'gate'),'--render']
            return subprocess.run(command,env=environment,check=False).returncode
    finally:
        if server is not None:
            server.terminate()
            try:
                server.wait(timeout=10)
            except subprocess.TimeoutExpired:
                server.kill()
                server.wait()
        authority.unlink(missing_ok=True)


if __name__=='__main__':
    raise SystemExit(main())
