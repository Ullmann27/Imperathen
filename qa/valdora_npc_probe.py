"""Independent native checks on the canonical job's imported project and originals."""
import json
import os
import re
import subprocess
import tempfile
from pathlib import Path


GROUPS = {
    "valdora_npc_gait": r"^VALDORA_NPC_GAIT roster=41 measured=10 moving=4 failures=0 quality_findings=0 ",
    "valdora_civilian_slope": r"^VALDORA_CIVILIAN_SLOPE failures=0$",
    "city_watch": r'^CITY_WATCH_RESULT .*"failures":\[\]',
    "soldier_visual": r"^Soldier visuals: \d+ checks, 0 failed$",
    "soldier_gait": r"^SOLDIER_GAIT_RESULT checks=\d+ failures=0 ",
    "formation_agents": r"^FORMATION_AGENTS_PASS$",
    "formation_slot_authority": r"^FORMATION_SLOT_AUTHORITY_PASS$",
    "formation_contact_trace": r"^FORMATION_CONTACT_TRACE_RESULT checks=\d+ failures=0$",
    "formation_stride_contact": r"^FORMATION_STRIDE_PASS$",
    "formation_far_ground": r"^FORMATION_FAR_GROUND_PASS$",
}


def main():
    controller = Path(os.environ['CI_PROJECT_DIR'])
    source = controller / 'canonical-product'
    evidence = controller / 'evidence/valdora-npcs'
    evidence.mkdir(parents=True, exist_ok=True)
    results = {}
    receipt = {'source_sha': os.environ['SOURCE_SHA'], 'source_tree': os.environ['SOURCE_TREE'], 'groups': results}
    try:
        for ref, wanted in [('HEAD', receipt['source_sha']), ('HEAD^{tree}', receipt['source_tree'])]:
            actual = subprocess.check_output(['git', '-C', str(source), 'rev-parse', ref], text=True).strip()
            if actual != wanted:
                raise ValueError('Product pin mismatch')
        godot = controller / 'pinned-tools/engine/godot'
        if not godot.is_file():
            raise ValueError('Original source job did not stage Godot')
        for name, marker in GROUPS.items():
            command = [str(godot), '--headless', '--path', str(source/'prototype'), '--fixed-fps', '60', '--script', f'res://tests/{name}_test.gd']
            if name == 'valdora_npc_gait':
                command += ['--', '--output='+str(evidence/'npc.json')]
            if name == 'valdora_civilian_slope':
                command += ['--', '--report='+str(evidence/'slopes.json')]
            with tempfile.TemporaryDirectory(prefix='npc-native-') as tmp:
                env = dict(os.environ, IMPERATHEN_ISOLATED_TEST='1', IMPERATHEN_REQUIRE_RECOVERED_MESHY='1')
                for kind in ('DATA','CONFIG','CACHE'):
                    env['XDG_'+kind+'_HOME'] = str(Path(tmp)/kind)
                log = evidence/(name+'.log')
                try:
                    with log.open('wb') as stream:
                        result = subprocess.run(command, cwd=source, env=env, stdout=stream, stderr=subprocess.STDOUT, timeout=300)
                    output = log.read_text(errors='replace')
                    passed = result.returncode == 0 and bool(re.search(marker, output, re.M)) and not re.search(r'^(?:(?:SCRIPT|USER|SHADER) )?ERROR:', output, re.M)
                    results[name] = {'passed': passed, 'returncode': result.returncode}
                except subprocess.TimeoutExpired:
                    results[name] = {'passed': False, 'error': 'timeout'}
            print('VALDORA_NPC_GROUP', name, results[name], flush=True)
        npc = json.loads((evidence/'npc.json').read_text())
        slopes = json.loads((evidence/'slopes.json').read_text())
        if npc['failures'] or npc['quality_findings'] or len(npc['roster']) != 41 or len(npc['measured']) != 10:
            raise ValueError('NPC roster or quality report disagrees with native assertions')
        if slopes['failures'] or set(slopes['results']) != {'julia','marius','flavia'}:
            raise ValueError('Incomplete civilian slope results')
        for checks in slopes['results'].values():
            if set(checks) != {'0','1'} or any(len(row['routes']) != 4 for row in checks.values()):
                raise ValueError('Incomplete real slope routes or LOD coverage')
        receipt['status'] = 'passed' if all(row['passed'] for row in results.values()) else 'failed'
    except (OSError, KeyError, ValueError, subprocess.SubprocessError) as error:
        receipt.update(status='blocked', error=type(error).__name__, detail=str(error)[:200])
    (evidence/'status.json').write_text(json.dumps(receipt, indent=2)+'\n')
    print('VALDORA_NPC_SUPPLEMENTAL', receipt['status'])
    return 0 if receipt['status']=='passed' else 1


if __name__ == '__main__':
    raise SystemExit(main())
