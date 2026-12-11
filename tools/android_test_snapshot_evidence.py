"""Isolated test-snapshot proof; never a production Motion Quality Gate approval."""
import json
import math
import re
from pathlib import Path
from motion_quality_gate import json_read, regular_file, digest, source_commit, source_fingerprint
from cinematic.capture_evolution_snapshot import validate_capture as validate_evolution_capture

REQUIRED_CHECKS = {
    "import": None,
    "domain": "DOMAIN_TEST_PASS",
    "combat_model": "COMBAT_MODEL_PASS",
    "combat_actions": "COMBAT_ACTIONS_PASS",
    "melee_tracks": "MELEE_TRACKS_PASS",
    "city_training": "CITY_TRAINING_PASS",
    "village_childhood": "VILLAGE_CHILDHOOD_PASS",
    "locomotion_regression": "LOCOMOTION_PASS",
    "evolution_locomotion": "EVOLUTION_LOCOMOTION_RESULT",
    "youth_authored_support": "YOUTH_AUTHORED_SUPPORT_RESULT",
    "youth_combat_profile": "YOUTH_COMBAT_PROFILE_RESULT",
    "youth_combat_entry": "YOUTH_COMBAT_ENTRY_RESULT",
    "youth_melee_presenter": "YOUTH_MELEE_PRESENTER_RESULT",
    "unmet_companion_ground": "UNMET_COMPANION_RESULT",
    "action_world": "ACTION_WORLD_PASS",
    "quarter_street_walk": "QUARTER_STREET_WALK_PASS",
    "qa_city_routes": "ROMAN_CITY_ROUTES_PASS",
    "qa_real_walk": "ROMAN_CITY_REAL_WALK_PASS",
    "youth_mocap": "YOUTH_MOCAP_RUNTIME_PASS",
    "marcus_character": "MARCUS_CHARACTER_PASS",
    "campaign_bible": "CAMPAIGN_BIBLE_TEST",
    "world_workshop_entry": "WORLD_WORKSHOP_ENTRY_PASS",
    "fabrica_r4_runtime": "FABRICA_R4_RUNTIME PASS",
    "authored_workplace_bellows": "AUTHORED_WORKPLACE_BELLOWS PASS",
    "live_npc_voice": "LIVE_NPC_VOICE_PASS",
    "mission_result_voice": "MISSION_RESULT_VOICE_PASS",
    "dialogue_lipsync": "DIALOGUE_LIPSYNC_PASS",
    "i01_water_interaction": "I01_WATER_INTERACTION_PASS",
    "i01_well_asset_contract": "I01_WELL_ASSET_PASS",
    "well_rope_splash": "WELL_ROPE_SPLASH_PASS",
    "i01_water_fx_native": "I01_NATIVE_FX_PASS",
    "locomotion_phase": "LOCOMOTION_PHASE_PASS",
    "i01_flow": "I01_FLOW_PASS",
    "i01_playthrough": "I01_PLAYTHROUGH_PASS",
    "i00_stage": "I00_STAGE_PASS",
    "i00_weather": "I00_WEATHER_RESULT",
    "opening_director": "checks []",
    "opening_well_camera": "OPENING_WELL_CAMERA_PASS",
    "camera_collision": "CAMERA_COLLISION_PASS",
    "camera_shoulder_framing": "CAMERA_SHOULDER_FRAMING_PASS",
    "companion_dialog_camera": "COMPANION_DIALOG_CAMERA_PASS",
    "vegetation_safe": "VEGETATION_SAFE_PASS",
    "horse_rig": "HORSE_RIG_PASS",
    "party_city": "PARTY_CITY_PASS",
    "main_scene": "IMPERATHEN_READY"
}
FAILURE = re.compile(r"SCRIPT ERROR:|Parse Error:|^ERROR:|^USER ERROR:", re.MULTILINE)

# These native producers print their result on both success and failure. A
# RESULT name is not a pass marker: read the actual counters and failure list.
JSON_RESULTS = {
    "i01_water_fx_native": "I01_NATIVE_FX_RESULT",
    "evolution_locomotion": "EVOLUTION_LOCOMOTION_RESULT",
    "youth_authored_support": "YOUTH_AUTHORED_SUPPORT_RESULT",
    "youth_combat_profile": "YOUTH_COMBAT_PROFILE_RESULT",
    "youth_combat_entry": "YOUTH_COMBAT_ENTRY_RESULT",
    "youth_melee_presenter": "YOUTH_MELEE_PRESENTER_RESULT",
    "i00_weather": "I00_WEATHER_RESULT",
    "unmet_companion_ground": "UNMET_COMPANION_RESULT",
    "city_training": "CITY_TRAINING_RESULT",
}
COUNT_RESULTS = {
    "well_rope_splash": "WELL_ROPE_SPLASH_RESULT",
    "locomotion_phase": "LOCOMOTION_PHASE_RESULT",
    "i01_water_interaction": "I01_WATER_INTERACTION_PASS",
    "i01_well_asset_contract": "I01_WELL_ASSET_PASS",
    "i01_flow": "I01_FLOW_PASS",
    "i01_playthrough": "I01_PLAYTHROUGH_PASS",
    "i00_stage": "I00_STAGE_RESULT",
}
RESULT_FILES = {
    "youth_authored_support": "youth-authored-support.json",
    "youth_combat_profile": "youth-combat-profile.json",
    "youth_combat_entry": "youth-combat-entry.json",
    "youth_melee_presenter": "youth-melee-presenter.json",
    "i00_weather": "i00-weather.json",
}


def _result_json(text: str) -> dict:
    def unique_fields(pairs):
        result = {}
        for key, value in pairs:
            if key in result:
                raise ValueError("Duplicate native result field: " + key)
            result[key] = value
        return result

    def invalid_constant(value):
        raise ValueError("Invalid native result number: " + value)

    def finite_float(value):
        number = float(value)
        if not math.isfinite(number):
            raise ValueError("Non-finite native result number")
        return number

    result = json.loads(text, object_pairs_hook=unique_fields,
                        parse_constant=invalid_constant, parse_float=finite_float)
    if not isinstance(result, dict):
        raise ValueError("Native result must be an object")
    return result


def validate_native_result(name: str, body: str, evidence: Path) -> None:
    """Use the same native result contract in the runner and before export."""
    if name in JSON_RESULTS:
        prefix = JSON_RESULTS[name] + " "
        rows = [line[len(prefix):].strip() for line in body.splitlines() if line.startswith(prefix)]
        if len(rows) != 1:
            raise ValueError("Missing or ambiguous native result: " + name)
        result = _result_json(rows[0])
        if (type(result.get("checks")) is not int or result["checks"] <= 0
                or result.get("failures") != []
                or any(result.get(key) is not True for key in ("success", "passed") if key in result)):
            raise ValueError("Failed or empty native result: " + name)
        if name in RESULT_FILES:
            path = evidence / RESULT_FILES[name]
            if not regular_file(evidence, path):
                raise ValueError("Missing native measurement JSON: " + name)
            measured = json_read(path)
            if json.dumps(measured, sort_keys=True) != json.dumps(result, sort_keys=True):
                raise ValueError("Native measurement JSON differs from its log: " + name)
    if name in COUNT_RESULTS:
        prefix = COUNT_RESULTS[name]
        rows = [line for line in body.splitlines() if line.startswith(prefix + " ")]
        if len(rows) != 1 or not re.fullmatch(re.escape(prefix) + r" checks=[1-9][0-9]* failures=0(?:\s.*)?", rows[0]):
            raise ValueError("Failed or empty native counters: " + name)


def require_test_snapshot(root: Path, evidence: Path) -> dict:
    root, evidence = root.resolve(), evidence.resolve()
    path = evidence / "validation_report.json"
    if not regular_file(evidence,path):
        raise ValueError("Exact test-snapshot validation report is missing")
    report = json_read(path)
    if (not isinstance(report,dict) or report.get("passed") is not True
            or report.get("source_unchanged_during_checks") is not True
            or report.get("scope") != "selected check groups"
            or report.get("motion_quality_measurement") != "not_run_selected_subset"
            or not str(report.get("engine","")).startswith("4.7.2.stable.")):
        raise ValueError("Test-snapshot functional evidence is not complete and successful")
    revision, fingerprint = source_commit(root), source_fingerprint(root)
    if report.get("source_commit") != revision or report.get("motion_source_fingerprint") != fingerprint:
        raise ValueError("Test-snapshot evidence is stale or belongs to different source bytes")
    checks = report.get("checks")
    if not isinstance(checks,list) or any(not isinstance(row,dict) or not isinstance(row.get("check"),str) for row in checks):
        raise ValueError("Missing functional check records")
    actual = {row.get("check"):row for row in checks}
    selected = report.get("selected_checks")
    if (len(actual)!=len(checks) or set(actual)!=set(REQUIRED_CHECKS)
            or not isinstance(selected,list) or len(selected)!=len(REQUIRED_CHECKS)
            or any(not isinstance(name,str) for name in selected) or set(selected)!=set(REQUIRED_CHECKS)):
        raise ValueError("Incomplete or unexpected test-snapshot functional checks")
    logs = {}
    for name, marker in REQUIRED_CHECKS.items():
        row=actual[name]
        file=evidence/(name+".log")
        if (row.get("passed") is not True or type(row.get("exit_code")) is not int
                or row["exit_code"]!=0 or row.get("expected_marker")!=marker
                or row.get("log")!=file.name or not regular_file(evidence,file)):
            raise ValueError("Failed or missing test-snapshot check: "+name)
        body=file.read_text(encoding="utf-8")
        if not body.strip() or FAILURE.search(body) or (marker is not None and marker not in body):
            raise ValueError("Invalid functional log: "+name)
        validate_native_result(name, body, evidence)
        if name=="qa_real_walk" and ('"original_youth_active":true' not in body or '"mocap_active":true' not in body):
            raise ValueError("Original youth and recorded human motion were not proven")
        logs[name]=digest(file)
    capture = validate_evolution_capture(root, evidence / "evolution-capture")
    return {"source_commit":revision,"source_fingerprint":fingerprint,
            "status":"functional_test_snapshot_only","release_approved":False,
            "evolution_capture":capture,
            "result_sha256":{name:digest(evidence/file) for name,file in RESULT_FILES.items()},
            "log_sha256":logs,"validation_sha256":digest(path)}
