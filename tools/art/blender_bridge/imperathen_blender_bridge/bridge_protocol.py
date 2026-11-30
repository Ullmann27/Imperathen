# SPDX-License-Identifier: GPL-3.0-or-later
"""Pure-Python validation for GitHub-hosted ChatGPT-to-Blender 3D jobs.

The document is *data*, never Python or shell code. This module intentionally
has no Blender dependency so it can be tested separately from the Android port.
"""

import json
import math
import re

MAX_JOB_BYTES = 100_000
MAX_SCENE_OBJECTS = 40
MAX_LIGHTS = 12
MAX_TEXT_LENGTH = 96
SUPPORTED_KINDS = frozenset({
    'cube', 'sphere', 'ico', 'cylinder', 'cone', 'torus', 'plane', 'text',
    
})
_JOB_ID_RE = re.compile(r'^[a-zA-Z0-9._-]{3,80}$')
_HEX_RE = re.compile(r'^#[a-fA-F0-9]{6}$')


def _finite_triplet(value, key, low, high):
    if not isinstance(value, list) or len(value) != 3:
        raise ValueError('{} muss ein Array mit 3 Zahlen sein'.format(key))
    result = []
    for item in value:
        if isinstance(item, bool) or not isinstance(item, (int, float)):
            raise ValueError('{} enthaelt ungueltige Zahlen'.format(key))
        if not math.isfinite(item) or not low <= item <= high:
            raise ValueError('{} ausserhalb des zulaessigen Bereichs'.format(key))
        result.append(float(item))
    return result


def _bounded_num(value, key, lo, hi):
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        raise ValueError('{} muss numerisch sein'.format(key))
    if not math.isfinite(value) or not lo <= value <= hi:
        raise ValueError('{} ausserhalb des Bereichs'.format(key))
    return float(value)


def _string(value, key, max_len=80):
    if not isinstance(value, str) or not 1 <= len(value) <= max_len:
        raise ValueError('{} ist kein gueltiger Text'.format(key))
    if not value.isprintable():
        raise ValueError('{} enthaelt Steuerzeichen'.format(key))
    return value


def _color(value, key):
    if not isinstance(value, str) or not _HEX_RE.fullmatch(value):
        raise ValueError('{} erwartet Farbe #RRGGBB'.format(key))
    return value.upper()


def parse_job(raw):
    """Return normalized scene job or raise ValueError; max 100 kB UTF-8."""
    if not isinstance(raw, (bytes, bytearray)):
        raise ValueError('3D-Auftrag muss als Bytes vorliegen')
    if len(raw) > MAX_JOB_BYTES:
        raise ValueError('3D-Auftrag ist zu gross')
    try:
        document = json.loads(raw.decode('utf-8'))
    except (ValueError, UnicodeError) as exc:
        raise ValueError('Datei enthaelt kein gueltiges UTF-8 JSON') from exc
    if not isinstance(document, dict):
        raise ValueError('JSON-Objekt erwartet')
    if type(document.get('version')) is not int or document['version'] != 1:
        raise ValueError('Unbekannte Auftragsversion')
    job_id = document.get('job_id')
    if not isinstance(job_id, str) or not _JOB_ID_RE.fullmatch(job_id):
        raise ValueError('Ungueltige job_id')
    title = _string(document.get('title'), 'title', 70)
    project = _string(document.get('project'), 'project', 30)
    if project != 'IMPERATHEN':
        raise ValueError('Projekt nicht freigegeben')
    objects = document.get('objects')
    if not isinstance(objects, list) or not 1 <= len(objects) <= MAX_SCENE_OBJECTS:
        raise ValueError('Objektzahl muss zwischen 1 und 40 liegen')
    clean_objects = []
    for i, o in enumerate(objects):
        if not isinstance(o, dict):
            raise ValueError('Objekt {} ist kein JSON-Objekt'.format(i))
        kind = _string(o.get('kind'), 'kind', 16)
        if kind not in SUPPORTED_KINDS:
            raise ValueError('Unbekannter 3D-Objekttyp: {}'.format(kind))
        item = {
            'kind': kind,
            'name': _string(o.get('name'), 'name', 65),
            'location': _finite_triplet(o.get('location'), 'location', -40, 40),
            'rotation': _finite_triplet(o.get('rotation', [0, 0, 0]), 'rotation', -360, 360),
            'size': _finite_triplet(o.get('size'), 'size', 0.02, 20),
            'color': _color(o.get('color'), 'color'),
            'metallic': _bounded_num(o.get('metallic', 0.3), 'metallic', 0, 1),
            'roughness': _bounded_num(o.get('roughness', 0.4), 'roughness', .03, 1),
            'emission': _bounded_num(o.get('emission', 0), 'emission', 0, 8),
            'bevel': _bounded_num(o.get('bevel', 0), 'bevel', 0, .2),
        }
        if 'text' in o:
            item['text'] = _string(o['text'], 'text', MAX_TEXT_LENGTH)
        if 'spin' in o:
            if not isinstance(o['spin'], bool):
                raise ValueError('spin muss true/false sein')
            item['spin'] = o['spin']
        clean_objects.append(item)
    lights = document.get('lights', [])
    if not isinstance(lights, list) or len(lights) > MAX_LIGHTS:
        raise ValueError('Zu viele Lichtquellen')
    clean_lights = []
    for i, item in enumerate(lights):
        if not isinstance(item, dict):
            raise ValueError('Licht {} ist kein JSON-Objekt'.format(i))
        clean_lights.append({
            'location': _finite_triplet(item.get('location'), 'light.location', -40, 40),
            'color': _color(item.get('color'), 'light.color'),
            'power': _bounded_num(item.get('power', 700), 'light.power', 0, 10000),
        })
    return {
        'version': 1, 'job_id': job_id, 'project': project,
        'title': title, 'objects': clean_objects, 'lights': clean_lights,
    }
