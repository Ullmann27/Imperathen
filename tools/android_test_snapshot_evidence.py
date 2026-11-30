"""Isolated test-snapshot proof; never a production Motion Quality Gate approval."""
import re
from pathlib import Path
from motion_quality_gate import json_read, regular_file, digest, source_commit, source_fingerprint

REQUIRED_CHECKS = {
    "import": None,
    "domain": "DOMAIN_TEST_PASS",
    "combat_model": "COMBAT_MODEL_PASS",
    "village_childhood": "VILLAGE_CHILDHOOD_PASS",
    "locomotion_regression": "LOCOMOTION_PASS",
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
    if not isinstance(checks,list) or any(not isinstance(row,dict) for row in checks):
        raise ValueError("Missing functional check records")
    actual = {row.get("check"):row for row in checks}
    if (len(actual)!=len(checks) or set(actual)!=set(REQUIRED_CHECKS)
            or set(report.get("selected_checks",[]))!=set(REQUIRED_CHECKS)):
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
        if name=="qa_real_walk" and ('"original_youth_active":true' not in body or '"mocap_active":true' not in body):
            raise ValueError("Original youth and recorded human motion were not proven")
        logs[name]=digest(file)
    return {"source_commit":revision,"source_fingerprint":fingerprint,
            "status":"functional_test_snapshot_only","release_approved":False,
            "log_sha256":logs,"validation_sha256":digest(path)}
