#!/usr/bin/env python3
"""Read-only raw-GLB motion calibration; no native runtime or source mutation.

Decode the actual GLB accessors, hierarchical TRS and LINEAR/STEP samplers
(SLERP for LINEAR rotations). Report raw animation before AnimationTree blending and native IK.
This is not an engine acceptance result or a replacement for contact gates.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import struct
import numpy as np


class RawGLB:
    def __init__(self, path):
        self.path = Path(path)
        self.data = self.path.read_bytes()
        magic, version, length = struct.unpack_from('<4sII', self.data)
        assert magic == b'glTF' and version == 2 and length == len(self.data)
        cursor = 12
        chunks = {}
        while cursor < len(self.data):
            size, kind = struct.unpack_from('<II', self.data, cursor)
            assert cursor + 8 + size <= len(self.data)
            chunks[kind] = (cursor + 8, size)
            cursor += 8 + size
        jo, size = chunks[0x4E4F534A]
        self.doc = json.loads(self.data[jo:jo+size])
        self.bin_offset = chunks[0x004E4942][0]
        self.cache = {}
        self.names = {node['name']:i for i,node in enumerate(self.doc['nodes'])}
        self.animations = {anim['name']:anim for anim in self.doc['animations']}

    def accessor(self, index):
        if index in self.cache:
            return self.cache[index]
        a = self.doc['accessors'][index]
        assert 'sparse' not in a, 'Sparse accessors require a separate implementation'
        view = self.doc['bufferViews'][a['bufferView']]
        assert view.get('buffer', 0) == 0
        dtype = np.dtype({5126:'<f4', 5125:'<u4', 5123:'<u2', 5121:'u1'}[a['componentType']])
        columns = {'SCALAR':1, 'VEC2':2, 'VEC3':3, 'VEC4':4, 'MAT4':16}[a['type']]
        offset = self.bin_offset + view.get('byteOffset',0) + a.get('byteOffset',0)
        stride = view.get('byteStride', dtype.itemsize*columns)
        values = np.ndarray((a['count'],columns), dtype=dtype, buffer=self.data,
                            offset=offset, strides=(stride,dtype.itemsize)).astype(float)
        assert np.isfinite(values).all()
        assert not a.get('normalized',False), 'Normalized animation data is unsupported'
        self.cache[index] = values
        return values

    @staticmethod
    def rotation(q):
        q = np.asarray(q,float)
        q = q / np.linalg.norm(q)
        x,y,z,w = q
        return np.array([
            [1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],
            [2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],
            [2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])

    @staticmethod
    def interpolate(times, values, time, quaternion, interpolation):
        index = min(len(times)-1,max(0,int(np.searchsorted(times,time,'right')-1)))
        if index == len(times)-1 or interpolation == 'STEP':
            return values[index]
        u = (time-times[index])/(times[index+1]-times[index])
        a,b = values[index], values[index+1]
        if not quaternion:
            return a*(1-u)+b*u
        dot = float(np.dot(a,b))
        if dot < 0:
            b,dot = -b,-dot
        if dot > .9995:
            q = a*(1-u)+b*u
            return q/np.linalg.norm(q)
        theta = math.acos(float(np.clip(dot,-1,1)))
        return (a*math.sin((1-u)*theta)+b*math.sin(u*theta))/math.sin(theta)

    def duration(self, name):
        return max(float(self.accessor(s['input'])[-1,0]) for s in self.animations[name]['samplers'])

    def pose(self, name=None, seconds=0.0):
        channels = [{
            'translation':np.array(n.get('translation',[0,0,0]),float),
            'rotation':np.array(n.get('rotation',[0,0,0,1]),float),
            'scale':np.array(n.get('scale',[1,1,1]),float)} for n in self.doc['nodes']]
        assert all('matrix' not in node for node in self.doc['nodes'])
        if name is not None:
            animation = self.animations[name]
            for channel in animation['channels']:
                sampler = animation['samplers'][channel['sampler']]
                assert sampler.get('interpolation','LINEAR') in ['LINEAR','STEP']
                kind = channel['target']['path']
                assert kind in ['translation','rotation','scale']
                channels[channel['target']['node']][kind] = self.interpolate(
                    self.accessor(sampler['input'])[:,0], self.accessor(sampler['output']),
                    seconds, kind == 'rotation', sampler.get('interpolation','LINEAR'))
        result = {}
        def visit(index, parent):
            value = channels[index]
            matrix = np.eye(4)
            matrix[:3,:3] = self.rotation(value['rotation'])@np.diag(value['scale'])
            matrix[:3,3] = value['translation']
            result[index] = parent@matrix
            for child in self.doc['nodes'][index].get('children',[]):
                visit(child,result[index])
        for index in self.doc['scenes'][self.doc.get('scene',0)]['nodes']:
            visit(index,np.eye(4))
        return result


def orthonormal(matrix):
    x = matrix[:,0]/np.linalg.norm(matrix[:,0])
    y = matrix[:,1]-x*np.dot(x,matrix[:,1]);y /= np.linalg.norm(y)
    z = matrix[:,2]-x*np.dot(x,matrix[:,2])-y*np.dot(y,matrix[:,2]);z /= np.linalg.norm(z)
    return np.column_stack([x,y,z])


def difference(raw, a, b):
    left = raw.pose(a,raw.duration(a));right = raw.pose(b,raw.duration(b))
    translations = []
    rotations = []
    for name,index in raw.names.items():
        if index not in raw.doc['skins'][0]['joints']:
            continue
        translation = float(np.linalg.norm(left[index][:3,3]-right[index][:3,3]))
        relative = orthonormal(left[index][:3,:3]).T@orthonormal(right[index][:3,:3])
        angle = math.degrees(math.acos(float(np.clip((np.trace(relative)-1)/2,-1,1))))
        translations.append((translation,name));rotations.append((angle,name))
    return {'from_raw_end_pose':a,'to_raw_end_pose':b,
            'max_translation_m':max(translations)[0],'translation_bone':max(translations)[1],
            'max_rotation_deg':max(rotations)[0],'rotation_bone':max(rotations)[1]}


def inspect(path):
    raw = RawGLB(path)
    rest = raw.pose()
    result = {'source':str(path),'sha256':hashlib.sha256(raw.data).hexdigest(),
              'bytes':len(raw.data),'rest_ankles_gltf_y_up':{side:rest[raw.names['Foot_'+side]][:3,3].tolist() for side in 'LR'},'clips':[]}
    for action,reference_stance,body_speed in [('march',.56,1.45),('run',.40,3.8)]:
        duration = raw.duration(action)
        poses = [raw.pose(action,duration*frame/600) for frame in range(601)]
        row = {'name':action,'duration_s':duration,'raw_phase_samples':601,
               'core_target_speed_m_s':body_speed,'reference_authoring_stance_fraction':reference_stance,
               'core_swing_threshold_m':.055,'feet':{}}
        for side,phase_offset in [('R',0.0),('L',.5)]:
            index = raw.names['Foot_'+side]
            points = np.array([pose[index][:3,3] for pose in poses])
            elevation = points[:,1]-rest[index][1,3]
            phase = np.mod(np.arange(601)/600+phase_offset,1.0)
            chosen = np.where((phase>.08)&(phase<reference_stance-.08))[0]
            groups = np.split(chosen,np.where(np.diff(chosen)>1)[0]+1)
            slopes = [float(np.polyfit(group*duration/600,points[group,2],1)[0]) for group in groups if len(group)>8]
            row['feet'][side] = {
                'raw_y_range_m':[float(points[:,1].min()),float(points[:,1].max())],
                'elevation_over_rest_range_m':[float(elevation.min()),float(elevation.max())],
                'fraction_at_or_below_core_swing_threshold':float(np.mean(elevation<=.055)),
                'fitted_stance_velocity_raw_gltf_z_m_s':slopes,
                'raw_phase_points':[{'phase':phase,'ankle':raw.pose(action,phase*duration)[index][:3,3].tolist()} for phase in [0,.25,.5,.65,.75,.9,1.0]]}
        result['clips'].append(row)
    result['raw_upper_end_pose_differences'] = [difference(raw,a,b) for a,b in [('work','block'),('block','attack'),('attack','hit')]]
    return result


def main():
    parser=argparse.ArgumentParser();parser.add_argument('--root',type=Path,required=True);parser.add_argument('--output',type=Path,required=True);args=parser.parse_args()
    rel='prototype/assets/meshy/characters/unit_legacy_gladiator_0.glb'
    tracked=['prototype/scripts/character_core/character_core.gd','prototype/scripts/character_core/locomotion_graph.gd','prototype/scripts/character_core/foot_placement.gd','prototype/scripts/character_core/meshy_core_adapter.gd','prototype/tests/motion_core_sources.gd','prototype/tests/motion_core_measurement.gd','prototype/tests/motion_core_observer.gd','prototype/tests/motion_skin_measurement.gd','tools/characters/build_meshy_people.py']
    hashes={p:hashlib.sha256((args.root/p).read_bytes()).hexdigest() for p in tracked}
    result={'scope':'read_only_cpu_raw_glb_calibration_not_native_acceptance','method':'hierarchical raw glTF TRS with actual LINEAR/STEP channel modes and quaternion SLERP; 601 normalized phase samples; interior stance least-squares linear fits; no AnimationTree or IK simulation','limitations':['Raw imported source evaluation precedes native Godot import resampling, graph blending and modifiers.','Stance .56/.40 is the existing authoring-code reference; it is not a new contact gate.','Height fractions describe the source curve against the existing .055-m production classifier, not measured native contact duration.','Native causal isolation of speed, plant state and reset events remains required.'],'source_code_sha256_before':hashes,'models':[inspect(args.root/rel)]}
    result['source_code_sha256_after']={p:hashlib.sha256((args.root/p).read_bytes()).hexdigest() for p in tracked}
    assert result['source_code_sha256_before']==result['source_code_sha256_after']
    result['runtime_sources_unchanged']=True
    result['audit_script_sha256']=hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    args.output.write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps({'output':str(args.output),'source_sha256':result['models'][0]['sha256'],'end_pose_comparison':result['models'][0]['raw_upper_end_pose_differences'],'runtime_sources_unchanged':True},indent=2))

if __name__=='__main__':main()
