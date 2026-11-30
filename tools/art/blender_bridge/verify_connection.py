"""Exercise the installed operator against live GitHub, then read exports."""
import argparse
import hashlib
import importlib
import json
from pathlib import Path
import sys
import time

import bpy
from mathutils import Vector

parser = argparse.ArgumentParser()
parser.add_argument('--output', type=Path, required=True)
args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
out = args.output.resolve()
out.mkdir(parents=True, exist_ok=False)
bridge = importlib.import_module('bl_ext.continuum_recovery.imperathen_blender_bridge')
job_path = Path(__file__).parent / 'jobs/current.json'
expected = json.loads(job_path.read_text())
digest = hashlib.sha256(job_path.read_bytes()).hexdigest()
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)


def fetch():
    assert 'FINISHED' in bpy.ops.imperathen_bridge.fetch_job()
    deadline = time.monotonic() + 40
    while bridge._busy and time.monotonic() < deadline:
        bridge.poll_results()
        time.sleep(.1)
    bridge.poll_results()
    assert not bridge._busy, 'Network worker timed out'
    status = bpy.context.window_manager.imperathen_bridge_status
    assert not status.startswith('FEHLER'), status
    return status


status = fetch()
collection = next(c for c in bpy.data.collections if c.get('imperathen_job_id') == expected['job_id'])
assert collection['imperathen_job_sha256'] == digest
assert len(collection.objects) == len(expected['objects']) + len(expected['lights'])
for item in expected['objects']:
    obj = next(o for o in collection.objects if o.get('bridge_item_name') == item['name'])
    assert max(abs(a-b) for a,b in zip(obj.location, item['location'])) < 1e-6
    assert obj.type == 'MESH' and len(obj.data.polygons) == 6
count = len(bpy.data.objects)
assert fetch().startswith('Bereits vorhanden:')
assert len(bpy.data.objects) == count
try:
    bridge.apply_job(expected, 'changed-payload')
    raise AssertionError('Reused ID accepted')
except ValueError:
    pass
invalid_cases = []
for label, replacement in (
    ('cross_project', {'project': 'Continuum'}),
    ('object_limit', {'objects': expected['objects'] * 9}),
    ('light_limit', {'lights': expected['lights'] * 13}),
    ('untrusted_kind', {'objects': [dict(expected['objects'][0], kind='python')]}),
):
    try:
        bridge.parse_job(json.dumps(dict(expected, **replacement)).encode())
        raise AssertionError('Invalid job accepted: ' + label)
    except ValueError:
        invalid_cases.append(label)
try:
    bridge.parse_job(b' ' * 100001)
    raise AssertionError('Oversized input accepted')
except ValueError:
    invalid_cases.append('byte_limit')
assert len(bpy.data.objects) == count
scene = bpy.context.scene
camera_data = bpy.data.cameras.new('ConnectionProofCamera')
camera = bpy.data.objects.new(camera_data.name, camera_data)
scene.collection.objects.link(camera)
camera.location = (2.2, -2.5, 1.8)
camera.rotation_euler = (Vector((0, 0, .45))-camera.location).to_track_quat('-Z','Y').to_euler()
camera_data.lens = 50
scene.camera = camera
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 32
scene.cycles.use_denoising = False
scene.render.resolution_x, scene.render.resolution_y = 800, 600
scene.render.resolution_percentage = 100
scene.render.threads_mode, scene.render.threads = 'FIXED', 6
scene.world.use_nodes = True
scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value = .65
scene.view_settings.view_transform = 'AgX'
scene.render.filepath = str(out/'bridge_test.png')
bpy.ops.render.render(write_still=True)
bpy.ops.object.select_all(action='DESELECT')
for obj in collection.objects:
    if obj.type == 'MESH':
        obj.select_set(True)
glb = out/'imperathen_bridge_test.glb'
assert 'FINISHED' in bpy.ops.export_scene.gltf(filepath=str(glb), export_format='GLB', use_selection=True, export_apply=True, export_cameras=False, export_lights=False)
blend = out/'imperathen_bridge_test.blend'
bpy.ops.wm.save_as_mainfile(filepath=str(blend))
bpy.ops.wm.open_mainfile(filepath=str(blend))
assert bpy.context.scene['imperathen_last_job'] == expected['job_id']
assert sum(o.type=='MESH' for o in bpy.context.scene.objects) == 5
reopened_blend = True
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(glb))
assert sum(o.type=='MESH' for o in bpy.context.scene.objects) == 5
report = {'passed': True, 'job_id': expected['job_id'], 'github_url': bridge.JOB_URL,
          'downloaded_json_sha256': digest, 'operator_status': status,
          'blender_version': bpy.app.version_string, 'created_meshes': 5, 'created_lights': 1,
          'duplicate_rejected': True, 'changed_id_payload_rejected': True,
          'invalid_jobs_rejected': invalid_cases, 'blend_reopened': reopened_blend,
          'glb_reimported_meshes': 5, 'render': 'Cycles CPU / 32 samples / 800x600 / AgX',
          'device_scope': 'local Linux only; no Android access claimed',
          'files': {p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in out.iterdir() if p.is_file()}}
(out/'bridge_report.json').write_text(json.dumps(report,indent=2)+'\n')
print('IMPERATHEN_BRIDGE_PASS', json.dumps(report))
