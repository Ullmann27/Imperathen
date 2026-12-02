"""Inventory the actual GLBs in a materialized IMPERATHEN project for a handoff."""
import argparse
import csv
import hashlib
import json
from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / 'prototype/assets'


def data(relative):
    return json.loads((ASSETS / relative).read_bytes())


def write_table(directory, name, columns, rows):
    with (directory / (name + '.csv')).open('w', encoding='utf-8-sig', newline='') as stream:
        writer = csv.writer(stream, delimiter=';')
        writer.writerow(columns)
        writer.writerows(rows)


def glb_info(path):
    with path.open('rb') as stream:
        header = stream.read(20)
        if len(header) != 20:
            raise ValueError(f'Truncated GLB header: {path}')
        magic, version, length, size, kind = struct.unpack('<4sIII4s', header)
        if (magic, version, kind) != (b'glTF', 2, b'JSON') or length != path.stat().st_size or size > length - 20:
            raise ValueError(f'Invalid GLB: {path}')
        doc = json.loads(stream.read(size))
        stream.seek(0)
        digest = hashlib.file_digest(stream, 'sha256').hexdigest()
    return [path.relative_to(ROOT).as_posix(), length, digest, len(doc.get('meshes', [])),
            len(doc.get('skins', [])), len(doc.get('animations', []))]


def inventory(directory):
    directory.mkdir(parents=True, exist_ok=True)
    models = [glb_info(p) for p in sorted(ASSETS.rglob('*.glb'))]
    write_table(directory, '3D-Dateien', ['Projektpfad','Byte','SHA256','Meshes','Skins','Clips'], models)
    paths = {m[0] for m in models}
    shop = []
    for key, row in data('shops/gear_catalog.json')['items'].items():
        n = row['lods']
        tiers = [f"prototype/assets/meshy/{row['model_dir']}/{row['model']}_{i}.glb" for i in range(n)]
        shop.append([key,row['name'],row.get('listed',True),n,sum(p in paths for p in tiers),
                     ' | '.join(tiers),row.get('model_note',row.get('unlisted_reason',''))])
    write_table(directory, 'Ausrüstungsladen', ['ID','Artikel','Gelistet','Soll-LODs','Vorhandene LODs','Dateien','Modellhinweis'], shop)
    city = []
    for family in data('world/city_catalog.json')['families']:
        tiers = [t['path'].replace('res://','prototype/',1) for t in family['tiers']]
        city.append([family['id'],family['name'],family['category'],len(tiers),sum(p in paths for p in tiers),' | '.join(tiers)])
    write_table(directory, 'Stadt', ['ID','Name','Kategorie','Soll','Vorhanden','Dateien'], city)
    cast = {}
    missions = []
    for band in data('story/campaign_arc.json')['bands']:
        for group in ('main_missions','side_quests'):
            for mission in band[group]:
                actors = mission.get('cast',[])
                for actor in actors:
                    cast.setdefault(actor,[]).append(mission['id'])
                missions.append([band['band'],group,mission['id'],mission['title'],mission.get('location',''),' | '.join(actors),mission.get('story_core','')])
    write_table(directory,'Story', ['Band','Gruppe','Missions-ID','Titel','Ort','Besetzung laut Drehbuch','Szenenkern'], missions)
    write_table(directory,'Storybesetzung',['Drehbuchname','Missions-IDs'], ((name, ' | '.join(ids)) for name, ids in sorted(cast.items())))
    open_world = data('world_expansion/manifest.json')
    rows = []
    for key in ('building_assets','road_assets','vegetation_assets','settlements','services','regions','trade_routes'):
        for row in open_world[key]:
            rows.append([key,row['id'],row.get('label',''),json.dumps(row,ensure_ascii=False)])
    write_table(directory,'Welt',['Kategorie','ID','Bezeichnung','Originaleintrag'],rows)
    catalogs = data('meshy/manifest.json')['assets']
    write_table(directory,'Meshy-Originalkatalog',['ID','Kategorie','Name','Originalauftrag','Status laut Katalog'],
                ((x['stable_id'],x['category'],x['display_name'],x.get('meshy_task_id',''),x['status']) for x in catalogs))
    props = []
    for src,field in [('interiors/kit_manifest.json','props'),('city/street_furniture/street_furniture_catalog.json','items')]:
        for key,row in data(src)[field].items():
            props.append([key,src,row.get('triangles',''),row.get('era_set',''),json.dumps(row,ensure_ascii=False)])
    write_table(directory,'Innenraum-und-Stadtobjekte',['ID','Katalog','Dreiecke','Zeitspanne','Originaleintrag'],props)
    return {'scanned_glb':len(models),'shop_listed':sum(r[2] for r in shop),
            'shop_listed_missing_lod':[r[0] for r in shop if r[2] and r[3]!=r[4]],
            'shop_unlisted':[r[0] for r in shop if not r[2]],'city_families':len(city),
            'city_glbs_expected':sum(r[3] for r in city),'city_glbs_present':sum(r[4] for r in city),
            'story_entries':len(missions),'named_cast_entries':len(cast),'meshy_catalog':len(catalogs),
            'interior_and_street_entries':len(props)}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    summary=inventory(args.output)
    (args.output / 'Umfang.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(summary,ensure_ascii=False))
