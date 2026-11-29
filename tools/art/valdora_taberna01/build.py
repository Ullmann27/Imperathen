"""Headless reproduction of the Valdora Taberna 01 atelier.

Run only in a fresh Blender 5.2 process:
  blender --background --factory-startup --python-exit-code 1 \
    --python tools/art/valdora_taberna01/build.py -- --output /absolute/empty/directory
"""
import argparse
import hashlib
import json
import pathlib
import struct
import sys
import bpy

HERE = pathlib.Path(__file__).resolve().parent

class Artifact:
    def __init__(self, path):
        self.path = path
    def publish(self):
        if not self.path.is_file() or self.path.stat().st_size == 0:
            raise RuntimeError(f"Missing render {self.path.name}")

class Artifacts:
    def __init__(self, output):
        self.output = output
    def file(self, name, media_type):
        if pathlib.Path(name).name != name or media_type != "image/png":
            raise ValueError(f"Unsupported artifact: {name}")
        return Artifact(self.output / name)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", required=True, type=pathlib.Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    if any(out.iterdir()):
        raise RuntimeError("Output directory must be empty")
    if bpy.data.filepath or bpy.app.version[:2] != (5, 2):
        raise RuntimeError("Use a fresh Blender 5.2 process; do not overwrite a working scene")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for col in list(bpy.data.collections):
        bpy.data.collections.remove(col)
    ns = {"__name__": "__main__", "artifacts": Artifacts(out)}
    reports = {}
    for filename in ("geometry.py", "materials.py"):
        source = (HERE / filename).read_text(encoding="utf-8")
        ns["SOURCE"] = source
        exec(compile(source, filename, "exec"), ns)
        reports[filename] = ns["result"]
    glb = out / "valdora_taberna_01.glb"
    opts = dict(filepath=str(glb), export_format="GLB", use_selection=False,
                export_normals=True, export_tangents=True, export_texcoords=True,
                export_yup=True, export_apply=False, export_animations=False,
                export_skins=False, export_cameras=False, export_lights=False)
    if "FINISHED" not in bpy.ops.export_scene.gltf(**opts):
        raise RuntimeError("Final export failed")
    with glb.open("rb") as f:
        magic, version, length = struct.unpack("<4sII", f.read(12))
        if (magic, version, length) != (b"glTF", 2, glb.stat().st_size):
            raise RuntimeError("GLB header failed")
        size, kind = struct.unpack("<I4s", f.read(8))
        if kind != b"JSON":
            raise RuntimeError("Missing JSON chunk")
        doc = json.loads(f.read(size))
    primitives = [p for mesh in doc["meshes"] for p in mesh["primitives"]]
    if any(not {"POSITION", "NORMAL", "TANGENT", "TEXCOORD_0"} <= set(p["attributes"]) for p in primitives):
        raise RuntimeError("Final GLB primitive contract failed")
    if any("uri" in image for image in doc["images"]):
        raise RuntimeError("External image reference in GLB")
    for mat in doc["materials"]:
        pbr = mat.get("pbrMetallicRoughness", {})
        mr = pbr.get("metallicRoughnessTexture", {}).get("index")
        ao = mat.get("occlusionTexture", {}).get("index")
        if not pbr.get("baseColorTexture") or not mat.get("normalTexture") or mr is None or ao is None:
            raise RuntimeError("PBR material contract failed: " + mat["name"])
        if doc["textures"][mr]["source"] != doc["textures"][ao]["source"]:
            raise RuntimeError("ORM is not channel packed: " + mat["name"])
    reports["final_export"] = {"bytes": glb.stat().st_size,
        "sha256": hashlib.sha256(glb.read_bytes()).hexdigest(),
        "materials": len(doc["materials"]), "images": len(doc["images"]),
        "primitives": len(primitives)}
    reports["godot_acceptance"] = "NOT_PERFORMED"
    reports["visual_acceptance"] = "NOT_PERFORMED"
    bpy.ops.wm.save_as_mainfile(filepath=str(out / "valdora_taberna_01.blend"))
    (out / "build_report.json").write_text(json.dumps(reports, indent=2), encoding="utf-8")
    print("TABERNA01_EXPORT_PASS", json.dumps(reports["final_export"]))

if __name__ == "__main__":
    main()
