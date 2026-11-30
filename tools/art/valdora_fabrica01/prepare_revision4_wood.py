"""Derive aligned wood maps from the verified existing CC0 material bank."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image


def prepare(source: Path, output: Path):
    manifest = json.loads((source/'manifest.json').read_text())
    output.mkdir(parents=True, exist_ok=False)
    arrays, hashes = {}, {}
    for channel in ('albedo', 'normal', 'orm'):
        path = source/manifest['files'][channel]['file']
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        assert digest == manifest['files'][channel]['sha256'], channel
        hashes[channel] = digest
        arrays[channel] = np.rot90(np.asarray(Image.open(path).convert('RGB'), dtype=np.float32)/255).copy()
    rgb = arrays['albedo']
    linear = np.where(rgb <= .04045, rgb/12.92, ((rgb+.055)/1.055)**2.4)
    luminance = (linear*np.array([.2126,.7152,.0722])).sum(axis=2,keepdims=True)
    linear = np.clip((.90*linear+.10*luminance)*1.25,0,1)
    def encode(values):
        return np.where(values<=.0031308,values*12.92,1.055*values**(1/2.4)-.055)
    arrays['albedo'] = encode(linear)
    arrays['contact_albedo'] = encode(np.clip(linear*1.35,0,1))
    normal = arrays['normal']*2-1
    old_x, old_y = normal[:,:,0].copy(), normal[:,:,1].copy()
    normal[:,:,0], normal[:,:,1] = -old_y, old_x
    normal /= np.linalg.norm(normal,axis=2,keepdims=True)
    arrays['normal'] = normal*.5+.5
    assert np.max(np.abs(np.linalg.norm(normal,axis=2)-1)) < 1e-5
    assert np.min(normal[:,:,2]) > 0
    assert np.max(arrays['orm'][:,:,2]) == 0
    files = {}
    for channel, array in arrays.items():
        path = output/('wood_'+channel+'.png')
        Image.fromarray(np.rint(np.clip(array,0,1)*255).astype(np.uint8)).save(path)
        files[channel] = {'file':path.name,'sha256':hashlib.sha256(path.read_bytes()).hexdigest()}
    report = {'source':manifest['source'],'author':'Rob Tuytel','license':'CC0-1.0',
              'license_url':'https://polyhaven.com/license','source_sha256':hashes,
              'texture_width_m':manifest['physical_width_m'],
              'rotation':'90 degrees CCW in pixel space; tangent normal XY mapped to (-Y,X)',
              'albedo_transform':'linear light; 10 percent neutral desaturation; multiplier 1.25',
              'contact_albedo_multiplier':1.35,
              'roughness_metallic_ao':'unchanged source values; AO neutral white',
              'files':files,'tree_species':'not certified; existing FAB_oak IDs retained for compatibility'}
    (output/'wood_provenance.json').write_text(json.dumps(report,indent=2)+'\n')
    return report


if __name__ == '__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--source',required=True,type=Path)
    parser.add_argument('--output',required=True,type=Path)
    args=parser.parse_args()
    print(json.dumps(prepare(args.source,args.output),indent=2))
