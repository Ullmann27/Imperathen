#!/usr/bin/env bash
S=/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad
cd /home/user/Imperathen-wt
git show HEAD:prototype/assets/cinematic/i00_vexillum.glb > prototype/assets/cinematic/i00_vexillum.glb
git show HEAD:prototype/scripts/cinematic/i00_vexillum.gdshader > prototype/scripts/cinematic/i00_vexillum.gdshader
git show HEAD:prototype/scripts/cinematic/i00_vexillum.gd > prototype/scripts/cinematic/i00_vexillum.gd
bash $S/vex_capture.sh before
cp $S/vex/newfiles/i00_vexillum.glb prototype/assets/cinematic/
cp $S/vex/newfiles/i00_vexillum.gdshader $S/vex/newfiles/i00_vexillum.gd prototype/scripts/cinematic/
bash $S/vex_capture.sh after
sha256sum prototype/assets/cinematic/i00_vexillum.glb | cut -c1-16
echo VEX_DONE
