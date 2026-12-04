import sys, json, importlib.util
from pathlib import Path
import bpy
spec = importlib.util.spec_from_file_location("tool", "/home/user/Imperathen-wt/tools/characters/build_story_parent.py")
tool = importlib.util.module_from_spec(spec); spec.loader.exec_module(tool)
S = "/tmp/claude-0/-home-user-Imperathen/e6d9d7e4-13cf-5f74-a7e6-6c35d2978a78/scratchpad"
out = {}
for who in ("julia", "silvanus", "aurelia", "decimus", "cassia"):
    d = S + ("/parents_rig/" if who in ("julia", "silvanus") else "/cast2/")
    out[who] = {}
    for clip, file in (("march", "walking"), ("run", "running")):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        loaded = tool.load(Path(d + who + "_" + file + ".glb"))
        arm = next(o for o in loaded if o.type == "ARMATURE")
        bpy.context.view_layer.update()
        out[who][clip] = round(tool.ground_stride(arm.animation_data.action, arm, ("LeftFoot", "RightFoot")), 3)
print("STRIDES", json.dumps(out))
