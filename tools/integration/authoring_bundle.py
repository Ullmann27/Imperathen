#!/usr/bin/env python3
"""Assemble a review-only game overlay from actual authoring exports, never live files."""
import argparse
import copy
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import sys
import zipfile

from authoring_review import decode, inventory, read, require, sha, require_articy_export_member
from authoring_candidates import dialogue_candidate, gait_candidate, validate_profile

BAND = "prototype/assets/story/missions/band1"
GAIT = "prototype/assets/animations/shared_humanoid_gaits.json"
VOICE = "prototype/assets/audio/voice/manifest.json"
MAX_ZIP = 512 * 1024 * 1024
MAX_TOTAL = 1024 * 1024 * 1024
MAX_MEMBER = 16 * 1024 * 1024
MAX_PACKAGES = 1000
MAX_SELECTED = 128 * 1024 * 1024


def clean_path(name):
    require(isinstance(name, str) and name and not any(x in name for x in ('\\', ':', '\x00')), "Unsafe relative path")
    p = PurePosixPath(name)
    require(not p.is_absolute() and all(x not in ('', '.', '..') for x in name.split('/')), "Unsafe relative path")
    return p


def local_file(root, name):
    p = root.joinpath(*clean_path(name).parts)
    require(p.resolve().is_relative_to(root.resolve()) and not any(x.is_symlink() for x in [p, *p.parents] if x != root and x.is_relative_to(root)), "Unsafe input path")
    return p


def bytes_json(value):
    return (json.dumps(value, ensure_ascii=False, allow_nan=False, indent=2) + '\n').encode('utf-8')


def zip_packages(path, wanted, expected):
    require(path.is_file() and not path.is_symlink() and 0 < path.stat().st_size <= MAX_ZIP, "Invalid export ZIP")
    import hashlib
    with path.open('rb') as f:
        require(hashlib.file_digest(f, 'sha256').hexdigest() == expected, "Wrong export ZIP hash")
        f.seek(0)
        with zipfile.ZipFile(f) as z:
            entries = z.infolist()
            require(len(entries) <= 4000, "Too many export entries")
            seen, total, selected, selected_bytes = set(), 0, {}, 0
            for i in entries:
                name = i.filename.rstrip('/') if i.is_dir() else i.filename
                clean_path(name)
                if not i.is_dir():
                    require_articy_export_member(name)
                key = name.casefold()
                require(key not in seen, "Duplicate archive path")
                seen.add(key)
                kind = stat.S_IFMT(i.external_attr >> 16)
                require(kind in (0, stat.S_IFDIR if i.is_dir() else stat.S_IFREG), "Unsafe archive entry type")
                total += i.file_size
                require(total <= MAX_TOTAL, "Expanded archive too large")
                if name in wanted:
                    require(not i.is_dir() and name.lower().endswith('.json') and 0 < i.file_size <= MAX_MEMBER, "Invalid JSON package")
                    selected_bytes += i.file_size
                    require(selected_bytes <= MAX_SELECTED, "Selected JSON packages too large")
                    selected[name] = z.read(i)
            require(set(selected) == wanted, "Requested export package missing")
        f.seek(0)
        require(hashlib.file_digest(f, 'sha256').hexdigest() == expected, "Export ZIP changed during read")
    return selected


def step_at(doc, target):
    mission, kind, step_id = target.split('/')
    require(doc['mission'] == mission, "Mission identity changed")
    return doc['slice']['steps'][step_id] if kind == 'slice' else next(s for s in doc[{'step':'steps','bridge':'bridges'}[kind]] if s['id'] == step_id)


def voice_index(manifest):
    by_id, by_key = {}, {}
    for line in manifest.get('lines', []):
        if not isinstance(line, dict):
            continue
        lid, speaker, text = (line.get(k) for k in ('line_id','speaker_id','text'))
        if not all(isinstance(v, str) and v for v in (lid,speaker,text)) or line.get('text_key') != sha(text.encode())[:16]:
            continue
        by_id[lid] = None if lid in by_id else line
        if line.get('kind','story') == 'story':
            key = (speaker, line['text_key'])
            by_key[key] = None if key in by_key else line
    return by_id, by_key


def voice_status(root, indexes, speaker, text):
    by_id, by_key = indexes
    speaker = {'chronik':'narrator','wachmann':'severus'}.get(speaker.strip().lower(),speaker.strip().lower())
    key = sha(text.encode())[:16]
    line = by_key.get((speaker,key))
    status = 'missing_or_ambiguous_exact_voice'
    if line and line.get('text') == text and by_id.get(line['line_id']):
        status = 'missing_or_unsafe_audio_or_visemes'
        try:
            folder = local_file(root,'prototype/assets/audio/voice')
            audio, visemes = (local_file(folder,line[k]) for k in ('file','visemes'))
            if audio.is_file() and audio.stat().st_size and visemes.is_file() and visemes.stat().st_size:
                track = decode(read(visemes))
                if isinstance(track,dict) and track.get('schema_version') == 1 and all(track.get(k) == line.get(k) for k in ('line_id','speaker_id','text_key')):
                    status = 'exact_manifest_and_assets_present_not_acoustically_verified'
        except (ValueError, KeyError, TypeError, OSError):
            pass
    return {'speaker_id':speaker,'text_key':key,'status':status}


def assemble(checkout, inputs, manifest):
    require(manifest.get('schema') == 'imperathen.authoring-bundle/v1', "Unsupported bundle schema")
    story, motions = manifest.get('story'), manifest.get('motions', [])
    require(story or motions, "No authoring inputs")
    require(isinstance(motions,list) and len(motions)<=2, "At most one source per gait")
    out, originals, evidence = {}, {}, {'dialogues':[], 'motions':[]}
    if story:
        band = local_file(checkout, BAND)
        inv = inventory(band)
        bindings = story['packages']
        require(isinstance(bindings,list) and 0<len(bindings)<=MAX_PACKAGES, "Invalid package inventory")
        wanted = {p['member'] for p in bindings}
        require(len(wanted)==len(bindings), "Duplicate package binding")
        source = zip_packages(local_file(inputs,story['archive']),wanted,story['archive_sha256'])
        docs = {name:decode(read(band/name)) for name in inv['files_sha256'] if name!='index.json'}
        seen_targets, seen_ids, speakers, reverse = set(), set(), {}, {}
        voice_raw = read(local_file(checkout,VOICE))
        originals[VOICE] = sha(voice_raw)
        vi = voice_index(decode(voice_raw))
        for p in bindings:
            config_raw = read(local_file(inputs,p['mapping']))
            config = decode(config_raw)
            candidate = dialogue_candidate(band,source[p['member']],config)
            for b in config['bindings']:
                require(b['target'] not in seen_targets and b['source_id'] not in seen_ids, "Duplicate cross-package binding")
                require(speakers.setdefault(b['source_speaker_id'],b['target_npc'])==b['target_npc'] and reverse.setdefault(b['target_npc'],b['source_speaker_id'])==b['source_speaker_id'], "Conflicting cross-package speaker")
                seen_targets.add(b['target']); seen_ids.add(b['source_id'])
            for change in candidate['changes']:
                name = change['target'].split('/')[0]+'.json'
                new = step_at(candidate['candidate_mission_files'][name],change['target'])['text']
                step_at(docs[name],change['target'])['text'] = new
                evidence['dialogues'].append({**change,'voice':voice_status(checkout,vi,change['npc'],new),'source_package_sha256':candidate['source_sha256'],'mapping_sha256':sha(config_raw)})
        for target in seen_targets:
            name = target.split('/')[0]+'.json'
            out[BAND+'/'+name] = bytes_json(docs[name])
        originals.update({BAND+'/'+name:digest for name,digest in inv['files_sha256'].items()})
        evidence['save_order_sha256'] = inv['save_order_sha256']
        evidence['archive_sha256'] = story['archive_sha256']
    if motions:
        raw = read(local_file(checkout,GAIT))
        originals[GAIT] = sha(raw)
        profile = decode(raw)
        merged = copy.deepcopy(profile)
        seen = set()
        for motion in motions:
            config_raw = read(local_file(inputs,motion['mapping']))
            config = decode(config_raw)
            action = config['clip']
            require(action not in seen,"Duplicate gait source")
            seen.add(action)
            candidate = gait_candidate(read(local_file(inputs,motion['source'])),raw,config)
            merged['clips'][action] = candidate['candidate_profile']['clips'][action]
            evidence['motions'].append({'clip':action,'source_sha256':candidate['source_sha256'],'mapping_sha256':sha(config_raw),'source_bones':candidate['source_bones'],'loop_residual_deg':candidate['source_loop_residual_deg'],'baseline_provenance':candidate['baseline_provenance']})
        merged['source_credit'] = 'Mixed original baseline and unverified external BVH candidates; see review receipt.'
        merged.pop('source_archive_sha256',None); merged.pop('source_url',None)
        validate_profile(merged)
        out[GAIT] = bytes_json(merged)
    require(out, "No changed game files")
    for name,digest in originals.items():
        require(sha(read(local_file(checkout,name)))==digest,"Checkout changed during assembly")
    receipt = {'schema':'imperathen.authoring-overlay/v1','inputs':evidence,'baseline_files_sha256':originals,
               'overlay_files':{name:{'sha256':sha(raw),'bytes':len(raw)} for name,raw in sorted(out.items())},
               'provider_provenance_verified':False,'audio_review_passed':False,'motion_review_passed':False,
               'runtime_approved':False,'apk_approved':False,'live_checkout_modified':False}
    return out, receipt


def write_overlay(checkout, destination, out, receipt):
    dest=destination.resolve()
    require(not dest.is_relative_to(checkout.resolve()) and 'prototype' not in dest.parts, "Overlay must be outside live checkout")
    require(not destination.exists() and not destination.is_symlink(), "Overlay destination already exists")
    require(set(out)==set(receipt['overlay_files']), "Overlay file inventory mismatch")
    require(receipt.get('runtime_approved') is False and receipt.get('apk_approved') is False, "Overlay cannot carry approval")
    require(all(sha(read(local_file(checkout,name)))==digest for name,digest in receipt['baseline_files_sha256'].items()), "Checkout changed before staging")
    require(all(p==GAIT or re.fullmatch(re.escape(BAND)+r'/[A-Za-z0-9][A-Za-z0-9_.-]{0,127}\.json',p) and p!=BAND+'/index.json' for p in out),"Unexpected overlay path")
    destination.mkdir()
    try:
        for name,raw in sorted(out.items()):
            require(sha(raw)==receipt['overlay_files'][name]['sha256'], "Overlay hash mismatch")
            p=destination/'overlay'/name
            p.parent.mkdir(parents=True,exist_ok=True)
            with p.open('xb') as f:f.write(raw)
            require(sha(read(p))==sha(raw),"Overlay readback differs")
        with (destination/'receipt.json').open('xb') as f:f.write(bytes_json(receipt))
    except BaseException:
        shutil.rmtree(destination)
        raise


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--checkout',type=Path,required=True)
    p.add_argument('--manifest',type=Path,required=True)
    p.add_argument('--destination',type=Path,required=True)
    args=p.parse_args()
    try:
        raw=read(args.manifest)
        out,receipt=assemble(args.checkout.resolve(),args.manifest.resolve().parent,decode(raw))
        receipt['bundle_manifest_sha256']=sha(raw)
        write_overlay(args.checkout,args.destination,out,receipt)
    except (ValueError,KeyError,TypeError,IndexError,AttributeError,StopIteration,OSError,RuntimeError,zipfile.BadZipFile) as e:
        print('AUTHORING_OVERLAY_BLOCKED: '+str(e),file=sys.stderr)
        return 2
    print('AUTHORING_OVERLAY_READY: isolated review only; runtime unchanged')
    return 0


if __name__=='__main__':
    sys.exit(main())
