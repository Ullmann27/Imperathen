from pathlib import Path
import hashlib
import json
import re
import shutil
import subprocess
SOURCE = Path("/tmp/imperathen-source-20261130")
ROOT = SOURCE / "prototype"
WORK = Path("/tmp/imperathen-frontier-work")
FIXTURE = WORK / "fixture"
WORK.mkdir(parents=True, exist_ok=True)
FIXTURE.mkdir(parents=True, exist_ok=True)
classes = {}
for f in (ROOT / "scripts").rglob("*.gd"):
    match = re.search(r"^class_name\s+(\w+)", f.read_text(), re.M)
    if match:
        classes[match[1]] = f.relative_to(ROOT).as_posix()
queue = ["scripts/character_core/character_core.gd", "scripts/character_core/meshy_core_adapter.gd", "scenes/character_core/imperathen_character.tscn", "tests/motion_skin_measurement.gd", "tests/character_core_phase1_test.gd"]
seen, binaries = set(), set()
while queue:
    relative = queue.pop()
    if relative in seen:
        continue
    seen.add(relative)
    source = ROOT / relative
    text = source.read_text()
    target = FIXTURE / relative
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, target)
    for match in re.finditer(r"""(?:preload\(\s*|path\s*=\s*)["']res://([^"']+)""", text):
        path = match[1]
        if Path(path).suffix in [".gd", ".tscn", ".tres"]:
            queue.append(path)
        else:
            binaries.add(path)
    for name in set(re.findall(r"\b[A-Z][A-Za-z_0-9]*\b", text)):
        if name in classes:
            queue.append(classes[name])
assert binaries == {"assets/characters/frontier_legionary_0.glb"}, binaries
original = FIXTURE / "assets/characters/frontier_legionary_0.glb"
original.parent.mkdir(parents=True, exist_ok=True)
with original.open("wb") as out:
    subprocess.run(["git", "-C", str(SOURCE), "cat-file", "blob", "a40e2a1e710dfb809fbecb48b77c640dcdfec6e7"], stdout=out, check=True)
raw = original.read_bytes()
assert hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest() == "a40e2a1e710dfb809fbecb48b77c640dcdfec6e7"
shutil.copyfile(ROOT / "assets/characters/frontier_legionary_0.glb.import", original.with_suffix(".glb.import"))
shutil.copyfile(WORK / "locomotion_graph_candidate.gd", FIXTURE / "scripts/character_core/locomotion_graph.gd")
shutil.copyfile(WORK / "core_contact_frontier_probe.gd", FIXTURE / "tests/core_contact_frontier_probe.gd")
(FIXTURE / "project.godot").write_text('config_version=5\n\n[application]\nconfig/name="IMPERATHEN isolated original Frontier contact"\n\n[editor]\nimport/use_multiple_threads=false\n\n[rendering]\ntextures/vram_compression/import_etc2_astc=true\nrenderer/rendering_method="gl_compatibility"\nrenderer/rendering_method.mobile="gl_compatibility"\n')
manifest = {"source_base":"d680784f82e721242ed079dd3d9e6c80c18232c1", "scope":"Minimal isolated fixture; selected exact recovered runtime sources; no production export", "files":[]}
for f in sorted(FIXTURE.rglob("*")):
    if f.is_file():
        b=f.read_bytes()
        manifest["files"].append({"path":f.relative_to(FIXTURE).as_posix(),"bytes":len(b),"sha256":hashlib.sha256(b).hexdigest()})
(WORK / "fixture_manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
print(json.dumps({"files":len(manifest["files"]),"bytes":sum(f["bytes"] for f in manifest["files"]),"original_bytes":len(raw),"original_sha256":hashlib.sha256(raw).hexdigest()}))
