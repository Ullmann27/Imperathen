#!/usr/bin/env python3
"""Stage existing, source-bound Nullstand inputs before final Android gates.

This downloads no generated substitutes and grants no release approval. The
workplace builder must already be integrated. Reviewed voice outputs still
pass the existing current-dialogue, decode, imported-onset and lipsync gates.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import tempfile
import urllib.request
import zipfile


ROOT = Path(__file__).resolve().parents[2]
REPOSITORY = "Ullmann27/Imperathen"
VOICE_BRANCH = "integration/nullstand-four-chats-20261129"
VOICE_WORKFLOW = ".github/workflows/nullstand-reviewed-voice-runtime.yml"
VOICE_RUN = 46300809848
VOICE_SOURCE = "e5e1ae6b356655cd76c1e8cfd09aa74cb9b923eb"
VOICE_ARCHIVES = {
    "proof": {"id": 15325699676, "bytes": 30111,
              "sha256": "8669f7bc6c8fd33170f273fd571ba280449c5869cc63e1a8b6e57013c0c7a7a7"},
    "candidates": {"id": 15325967585, "bytes": 282104,
                   "sha256": "c3d146de545a939e7b670b951762ebf8f2ae97d644b5746c9c32886c433c0006"},
}
WORKPLACE_ARTIFACT = 15318821940
WORKPLACE_ARCHIVE_SHA256 = "0423192f39308ad5747ffd0e48839df0b1c0683fcafa2c7343bfa281096692e9"
WORKPLACE_ARCHIVE_BYTES = 140825581
WORKPLACE_FILES = {
    "valdora_taberna_01.glb": ("7eeaf093535b5b2bd783a4f50f849af3fab1328ec9b2e755aaad451d8b360376", 27904796),
    "valdora_fabrica_01.glb": ("3f0693b5186000fc8c326d830f0150415cb83900d537e243ac27a12358188c31", 26173932),
}
FABRICA_MANIFEST = "prototype/assets/architecture/workplaces/fabrica_r4_manifest.json"
FABRICA_DIRECTORY = "prototype/assets/architecture/workplaces/"
FABRICA_PARTS = "production_payloads/fabrica_r4/"
FABRICA_IDS = {"valdora_fabrica_01", "fabrica01_cold_chisel", "fabrica01_cross_peen_hammer",
               "fabrica01_double_bellows", "fabrica01_hearth_poker", "fabrica01_iron_file",
               "fabrica01_long_tongs", "fabrica01_round_punch", "fabrica01_wooden_mallet",
               "fabrica01_work_knife"}
REQUIRED_SOURCES = (
    "prototype/scripts/world/village/authored_workplace_catalog.gd",
    "prototype/scripts/world/village/authored_workplaces.gd",
    "prototype/tests/authored_workplaces_test.gd",
    "tools/world/build_authored_workplaces.gd",
    "tools/world/bake_valdora_route_grid.gd",
)
VOICE_SCRIPTS = ("tests/dialogue_lipsync_test.gd", "tests/tools/export_dialogue_lines.gd")
HASH = re.compile(r"[0-9a-f]{64}")


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def read_json(data: bytes) -> dict:
    def pairs(items):
        result = {}
        for key, value in items:
            if key in result:
                raise ValueError("Duplicate JSON key: " + key)
            result[key] = value
        return result

    def invalid(value):
        raise ValueError("Nonfinite JSON value: " + value)

    value = json.loads(data, object_pairs_hook=pairs, parse_constant=invalid)
    if not isinstance(value, dict):
        raise ValueError("Expected a JSON object")
    return value


def save(path: Path, value: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    data = json.dumps(value, ensure_ascii=False, indent=2, allow_nan=False) + "\n"
    with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=path.parent,
                                     prefix=path.name + ".", delete=False) as stream:
        temporary = Path(stream.name)
        stream.write(data)
    try:
        temporary.replace(path)
    finally:
        temporary.unlink(missing_ok=True)


def regular(root: Path, relative: str) -> Path:
    path = PurePosixPath(relative)
    if (not path.parts or path.is_absolute() or ".." in path.parts
            or "\\" in relative or ":" in relative):
        raise ValueError("Unsafe input path: " + relative)
    target = root.joinpath(*path.parts)
    if (not target.is_file() or target.is_symlink()
            or not target.resolve().is_relative_to(root.resolve())):
        raise ValueError("Missing or unsafe regular input: " + relative)
    return target


def preflight(root: Path) -> dict:
    tracked = set(subprocess.check_output(
        ["git", "ls-files", "--", *REQUIRED_SOURCES], cwd=root, text=True).splitlines())
    missing = sorted(set(REQUIRED_SOURCES) - tracked)
    if missing:
        raise ValueError("Nullstand integration is incomplete; required tracked sources: " + ", ".join(missing))
    files = {}
    for relative in REQUIRED_SOURCES:
        data = regular(root, relative).read_bytes()
        if not data:
            raise ValueError("Empty integration source: " + relative)
        files[relative] = sha(data)
    runner = regular(root, "tools/check_prototype.py").read_text()
    if '"authored_workplaces"' not in runner or '"res://tests/authored_workplaces_test.gd"' not in runner:
        raise ValueError("The full regression suite does not include authored workplaces")
    if 'assets/architecture/workplaces/*.json' not in regular(root, "prototype/export_presets.cfg").read_text():
        raise ValueError("The authored workplace manifest is not selected for export")
    return {"required_integration_sources": files, "release_approved": False}


class ReadOnlyGitHub:
    def __init__(self, token: str):
        if not token:
            raise ValueError("Read-only GH_TOKEN is required for archived build inputs")
        self.base = "https://api.github.com/repos/" + REPOSITORY
        self.headers = {"Authorization": "Bearer " + token,
                        "Accept": "application/vnd.github+json",
                        "X-GitHub-Api-Version": "2022-11-28"}

    def fetch(self, suffix: str, limit: int) -> bytes:
        class Redirect(urllib.request.HTTPRedirectHandler):
            def redirect_request(self, request, fp, code, msg, headers, newurl):
                if not newurl.startswith("https://"):
                    raise ValueError("Insecure GitHub artifact redirect")
                redirected = super().redirect_request(request, fp, code, msg, headers, newurl)
                if redirected is not None:
                    redirected.remove_header("Authorization")
                return redirected

        request = urllib.request.Request(self.base + suffix, headers=self.headers)
        opener = urllib.request.build_opener(Redirect())
        with opener.open(request, timeout=60) as response:
            data = response.read(limit + 1)
        if len(data) > limit:
            raise ValueError("Archived response exceeds its bounded size")
        return data

    def json(self, suffix: str) -> dict:
        return read_json(self.fetch(suffix, 5_000_000))


def archive_files(data: bytes, *, max_files: int, max_bytes: int) -> dict[str, bytes]:
    """Validate the entire ZIP before exposing any contained regular files."""
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        infos = archive.infolist()
        if not infos or len(infos) > max_files or sum(item.file_size for item in infos) > max_bytes:
            raise ValueError("Unexpected expanded archive inventory")
        seen = set()
        for item in infos:
            path = PurePosixPath(item.filename)
            name = path.as_posix()
            kind = stat.S_IFMT(item.external_attr >> 16)
            if (not path.parts or path.is_absolute() or ".." in path.parts
                    or "\\" in item.filename or ":" in item.filename or name in seen
                    or kind not in (0, stat.S_IFREG, stat.S_IFDIR)):
                raise ValueError("Unsafe or duplicate archive member")
            seen.add(name)
        if archive.testzip() is not None:
            raise ValueError("Archive CRC mismatch")
        return {PurePosixPath(item.filename).as_posix(): archive.read(item)
                for item in infos if not item.is_dir()}


def fabrica_manifest(root: Path) -> dict:
    """Read the committed R4 inventory; no external or predecessor substitutions."""
    manifest = read_json(regular(root, FABRICA_MANIFEST).read_bytes())
    files = manifest.get("files")
    if (manifest.get("schema_version") != 1 or manifest.get("asset_id") != "valdora_fabrica_01"
            or manifest.get("revision") != 4 or not isinstance(files, list)
            or len(files) != len(FABRICA_IDS) or not all(isinstance(row, dict) for row in files)
            or {row.get("id") for row in files} != FABRICA_IDS):
        raise ValueError("Incomplete or unsupported Fabrica R4 inventory")
    all_parts = set()
    for row in files:
        identity = row["id"]
        relative = (identity + ".glb" if identity == "valdora_fabrica_01"
                    else "fabrica_r4/" + identity + ".glb")
        if (row.get("path") != FABRICA_DIRECTORY + relative
                or type(row.get("bytes")) is not int or not 0 < row["bytes"] <= 64_000_000
                or not HASH.fullmatch(str(row.get("sha256", "")))):
            raise ValueError("Invalid Fabrica R4 destination or byte identity")
        if identity == "valdora_fabrica_01" and (row["sha256"], row["bytes"]) != WORKPLACE_FILES[identity + ".glb"]:
            raise ValueError("Fabrica R4 manifest differs from the runtime building pin")
        parts = row.get("parts")
        if not isinstance(parts, list) or not 1 <= len(parts) <= 64:
            raise ValueError("Missing Fabrica R4 production parts")
        offset = 0
        for index, part in enumerate(parts):
            source_name = "valdora_fabrica_01_r4" if identity == "valdora_fabrica_01" else identity
            expected_path = FABRICA_PARTS + source_name + f".glb.part{index:03d}"
            if (not isinstance(part, dict) or part.get("repository_path") != expected_path
                    or expected_path in all_parts or part.get("offset") != offset
                    or type(part.get("bytes")) is not int or not 0 < part["bytes"] <= 2_097_144
                    or not HASH.fullmatch(str(part.get("sha256", "")))):
                raise ValueError("Invalid, duplicated or discontinuous Fabrica R4 part")
            all_parts.add(expected_path)
            offset += part["bytes"]
        if offset != row["bytes"]:
            raise ValueError("Fabrica R4 parts do not cover the complete original")
    return manifest


def fabrica_payload(root: Path) -> dict[str, bytes]:
    """Assemble every original from this checkout, validating all bytes before writes."""
    payload = {}
    for row in fabrica_manifest(root)["files"]:
        blocks = []
        for part in row["parts"]:
            path = regular(root, part["repository_path"])
            if path.stat().st_size != part["bytes"]:
                raise ValueError("Fabrica R4 production part size differs: " + part["repository_path"])
            data = path.read_bytes()
            if sha(data) != part["sha256"]:
                raise ValueError("Fabrica R4 production part checksum differs: " + part["repository_path"])
            blocks.append(data)
        data = b"".join(blocks)
        if len(data) != row["bytes"] or sha(data) != row["sha256"]:
            raise ValueError("Fabrica R4 assembled original differs: " + row["id"])
        payload[row["path"]] = data
    return payload


def workplace_input_files(root: Path) -> dict[str, tuple[str, int]]:
    pins = dict(WORKPLACE_FILES)
    if "valdora_fabrica_01.glb" in pins:
        for row in fabrica_manifest(root)["files"]:
            pins[row["path"][len(FABRICA_DIRECTORY):]] = (row["sha256"], row["bytes"])
    return pins


def stage_workplace_files(root: Path, payload: dict[str, bytes]) -> dict:
    directory = root / "prototype/assets/architecture/workplaces"
    if directory.exists() and (directory.is_symlink() or not directory.resolve().is_relative_to(root.resolve())):
        raise ValueError("Unsafe workplace destination")
    pending = {}
    records = []
    for name, (expected, size) in workplace_input_files(root).items():
        target = directory / name
        for parent in (target, *target.parents):
            if parent == root:
                break
            if parent.is_symlink():
                raise ValueError("Unsafe workplace destination")
            if parent != target and parent.exists() and not parent.is_dir():
                raise ValueError("Workplace destination parent is not a directory")
        matches = [data for path, data in payload.items() if PurePosixPath(path).name == PurePosixPath(name).name]
        if len(matches) > 1:
            raise ValueError("Ambiguous authored asset in archive: " + name)
        if target.exists() or target.is_symlink():
            data = regular(root, target.relative_to(root).as_posix()).read_bytes()
        elif len(matches) == 1:
            data = matches[0]
            pending[name] = data
        else:
            raise ValueError("Required original authored asset is missing: " + name)
        if len(data) != size or sha(data) != expected:
            raise ValueError("Refuse to replace or accept another authored asset revision: " + name)
        if matches and matches[0] != data:
            raise ValueError("Archive and staged source differ: " + name)
        records.append({"path": target.relative_to(root).as_posix(), "bytes": size, "sha256": expected})
    # Validate both buildings and all nine reusable R4 originals before writes.
    directory.mkdir(parents=True, exist_ok=True)
    for name, data in pending.items():
        (directory / name).parent.mkdir(parents=True, exist_ok=True)
        with (directory / name).open("xb") as output:
            output.write(data)
    return {"files": records, "release_approved": False}


def stage_workplaces(root: Path, api: ReadOnlyGitHub) -> dict:
    directory = root / "prototype/assets/architecture/workplaces"
    if all((directory / name).is_file() for name in workplace_input_files(root)):
        return {"origin": "verified_checkout", **stage_workplace_files(root, {})}
    payload = fabrica_payload(root)
    if (directory / "valdora_taberna_01.glb").is_file():
        return {"origin": "verified_checkout_and_committed_r4_parts", **stage_workplace_files(root, payload)}
    data = api.fetch(f"/actions/artifacts/{WORKPLACE_ARTIFACT}/zip", WORKPLACE_ARCHIVE_BYTES)
    if len(data) != WORKPLACE_ARCHIVE_BYTES or sha(data) != WORKPLACE_ARCHIVE_SHA256:
        raise ValueError("Production workplace archive differs from its fixed size or SHA-256")
    archive = archive_files(data, max_files=300, max_bytes=800_000_000)
    # The historical artifact remains the Taberna source only. Its R3 Fabrica
    # must never compete with or silently replace the committed R4 originals.
    payload.update({path: data for path, data in archive.items()
                    if PurePosixPath(path).name == "valdora_taberna_01.glb"})
    return {"source_run": 46282150368, "source_artifact": WORKPLACE_ARTIFACT,
            "archive_sha256": WORKPLACE_ARCHIVE_SHA256, **stage_workplace_files(root, payload)}


def validate_workplace_bake(root: Path) -> dict:
    original = stage_workplace_files(root, {})
    directory = root / "prototype/assets/architecture/workplaces"
    manifest = read_json(regular(directory, "build_manifest.json").read_bytes())
    sites = manifest.get("sites", [])
    expected = {Path(name).stem: checksum for name, (checksum, _) in WORKPLACE_FILES.items()}
    if (manifest.get("passed") is not True or manifest.get("errors") != []
            or manifest.get("scope") != "offline_exact_authored_geometry_bake"
            or not isinstance(sites, list) or len(sites) != len(expected)
            or {site.get("id") for site in sites} != set(expected)):
        raise ValueError("Authored workplace bake is incomplete or failed")
    for site in sites:
        name = site["id"]
        if (site.get("source_sha256") != expected[name]
                or site.get("collision_mode") != "all_transformed_source_triangles"
                or site.get("static_bodies") != 1 or not isinstance(site.get("triangles"), int)
                or site["triangles"] <= 0 or site.get("collision_triangles") != site["triangles"]):
            raise ValueError("Authored collision bake changed its original geometry contract")
        for suffix, field in ((".tscn", "scene_sha256"), ("_collision.tres", "collision_sha256")):
            if sha(regular(directory, name + suffix).read_bytes()) != site.get(field):
                raise ValueError("Authored scene or collision differs from the actual bake receipt")
    if "valdora_fabrica_01.glb" in WORKPLACE_FILES:
        r4 = fabrica_manifest(root)
        proof = manifest.get("fabrica_r4", {})
        records = proof.get("files") if isinstance(proof, dict) else None
        expected_resources = {row["id"]: row for row in r4["files"] if row["id"] != "valdora_fabrica_01"}
        if (not isinstance(proof, dict) or proof.get("manifest_sha256") != sha(regular(root, FABRICA_MANIFEST).read_bytes())
                or not isinstance(records, list) or len(records) != len(expected_resources)
                or not all(isinstance(row, dict) for row in records)
                or {row.get("id") for row in records} != set(expected_resources)):
            raise ValueError("Missing or stale native Fabrica R4 reusable resource proof")
        for record in records:
            expected_resource = expected_resources[record["id"]]
            if (record.get("passed") is not True or record.get("source_sha256") != expected_resource["sha256"]
                    or any(record.get(key) != expected_resource[key] for key in
                           ("meshes", "surfaces", "triangles", "required_markers", "animations"))):
                raise ValueError("Native Fabrica R4 geometry, grip or animation contract differs")
    return {"originals": original, "bake_manifest_sha256": sha((directory / "build_manifest.json").read_bytes()),
            "sites": sites, "release_approved": False}


def validate_voice_run(run: dict, run_id: int) -> None:
    if (run_id != VOICE_RUN or run.get("id") != run_id or run.get("status") != "completed"
            or run.get("conclusion") != "success" or run.get("path") != VOICE_WORKFLOW
            or run.get("head_branch") != VOICE_BRANCH
            or run.get("head_sha") != VOICE_SOURCE
            or run.get("head_repository", {}).get("full_name") != REPOSITORY):
        raise ValueError("Reviewed voice run is not a successful exact production run")


def fetch_voice_artifact(api: ReadOnlyGitHub, metadata: dict, run: dict, name: str) -> dict[str, bytes]:
    digest = str(metadata.get("digest", ""))
    size = metadata.get("size_in_bytes")
    kind = next((kind for kind in VOICE_ARCHIVES
                 if name == f"nullstand-reviewed-voice-{kind}-{VOICE_RUN}"), None)
    if kind is None:
        raise ValueError("Unpinned reviewed voice archive")
    pin = VOICE_ARCHIVES[kind]
    if (metadata.get("id") != pin["id"] or metadata.get("name") != name
            or size != pin["bytes"] or digest != "sha256:" + pin["sha256"]
            or metadata.get("expired") is not False
            or not isinstance(size, int) or not 0 < size <= 100_000_000
            or not digest.startswith("sha256:") or not HASH.fullmatch(digest[7:])
            or metadata.get("workflow_run", {}).get("id") != run["id"]
            or metadata.get("workflow_run", {}).get("head_sha") != run["head_sha"]):
        raise ValueError("Reviewed voice artifact identity, lifetime or digest differs")
    data = api.fetch(f"/actions/artifacts/{int(metadata['id'])}/zip", size)
    if len(data) != size or sha(data) != digest[7:]:
        raise ValueError("Reviewed voice archive differs from GitHub's immutable digest")
    return archive_files(data, max_files=512, max_bytes=200_000_000)


def proof_file(files: dict[str, bytes], name: str) -> bytes:
    candidates = [data for path, data in files.items() if PurePosixPath(path).name == name]
    if len(candidates) != 1:
        raise ValueError("Missing or ambiguous voice proof: " + name)
    return candidates[0]


def production_script_hashes(root: Path) -> dict[str, str]:
    queue = list(VOICE_SCRIPTS)
    hashes = {}
    while queue:
        relative = queue.pop()
        if relative in hashes:
            continue
        data = regular(root / "prototype", relative).read_bytes()
        hashes[relative] = sha(data)
        queue.extend(re.findall(r'(?:preload|load)\s*\(\s*"res://([^"\n]+\.gd)"\s*\)', data.decode()))
    return hashes


def recovery_targets(root: Path) -> dict:
    source = regular(root, "tools/audio/recheck_recovery_asr.py")
    spec = importlib.util.spec_from_file_location("nullstand_existing_voice_targets", source)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module.TARGETS


def validate_voice_outputs(root: Path, run: dict, proof: dict[str, bytes], candidates: dict[str, bytes]) -> dict:
    receipt = validate_voice_archive_contents(root, run, proof, candidates)
    if read_json(proof_file(proof, "production-script-hashes.json")) != production_script_hashes(root):
        raise ValueError("Reviewed production audio scripts differ from the current checkout")
    return receipt


def validate_voice_archive_contents(root: Path, run: dict, proof: dict[str, bytes],
                                    candidates: dict[str, bytes]) -> dict:
    """Check immutable upstream evidence without granting current-runtime approval."""
    receipt_bytes = proof_file(proof, "runtime-receipt.json")
    if candidates.get("runtime-receipt.json") != receipt_bytes:
        raise ValueError("Candidate and proof runtime receipts differ")
    receipt = read_json(receipt_bytes)
    if (receipt.get("technical_runtime_verified") is not True
            or receipt.get("source_commit") != run["head_sha"] or receipt.get("run_id") != run["id"]
            or proof_file(proof, "source-commit.txt").decode().strip() != run["head_sha"]):
        raise ValueError("Voice runtime receipt is not bound to the successful source")
    hashes = read_json(proof_file(proof, "production-script-hashes.json"))
    if (not set(VOICE_SCRIPTS).issubset(hashes)
            or any(not isinstance(value, str) or not HASH.fullmatch(value) for value in hashes.values())):
        raise ValueError("Invalid historic production audio script hashes")
    for field, filename in (("onset_derivation_sha256", "onset-derivation.json"),
                            ("lipsync_log_sha256", "lipsync.log")):
        if receipt.get(field) != sha(proof_file(proof, filename)):
            raise ValueError("Runtime proof hash mismatch: " + filename)
    log = proof_file(proof, "lipsync.log").decode()
    if "DIALOGUE_LIPSYNC_PASS" not in log or re.search(r"SCRIPT ERROR:|Parse Error:|^ERROR:", log, re.MULTILINE):
        raise ValueError("Reviewed lipsync log is not a clean passed engine run")
    targets = recovery_targets(root)
    coverage = read_json(proof_file(proof, "coverage-four.json"))
    staged = read_json(proof_file(proof, "staged.json"))
    if (coverage.get("accepted") != len(targets) or coverage.get("missing_or_invalid") != 0
            or staged.get("staged") != len(targets) or staged.get("remaining_unrecorded") != 0):
        raise ValueError("Reviewed line coverage is incomplete")
    lines = receipt.get("lines", [])
    if (not isinstance(lines, list) or len(lines) != len(targets)
            or {row.get("line_id") for row in lines} != set(targets)):
        raise ValueError("Runtime receipt changed the existing recovery target set")
    fragments = {name for name in candidates if name.endswith("/manifest.fragment.json")}
    if fragments != {line_id + "/manifest.fragment.json" for line_id in targets}:
        raise ValueError("Reviewed candidates contain missing or unrelated fragments")
    for entry in lines:
        line_id = entry["line_id"]
        fragment = read_json(candidates[line_id + "/manifest.fragment.json"])
        report = read_json(candidates[line_id + "/report.json"])
        if fragment.get("language") != "de" or len(fragment.get("lines", [])) != 1:
            raise ValueError("Invalid reviewed line fragment")
        row = fragment["lines"][0]
        if (row.get("line_id") != line_id or (row.get("speaker_id"), row.get("text_key")) != targets[line_id]
                or sha(str(row.get("text", "")).encode())[:16] != row.get("text_key")
                or report.get("accepted") != [line_id] or report.get("speaker") != row.get("speaker_id")):
            raise ValueError("Reviewed line identity, words or accepted receipt differ")
        for field, checksum, directory, suffix in (("file", "sha256", "lines", ".ogg"),
                                                   ("visemes", "visemes_sha256", "visemes", ".json")):
            relative = PurePosixPath(str(row.get(field, "")))
            if (relative.parts != (directory, relative.name) or relative.suffix != suffix
                    or not re.fullmatch(r"[A-Za-z0-9_.-]+", relative.name)):
                raise ValueError("Unsafe reviewed voice payload path")
            data = candidates.get(line_id + "/" + relative.as_posix())
            if data is None or sha(data) != row.get(checksum) or row.get(checksum) != entry.get(checksum):
                raise ValueError("Reviewed candidate payload is not byte-bound to its runtime receipt")
    return receipt


def stage_voices(root: Path, api: ReadOnlyGitHub, run_id: int, output: Path, *,
                 godot: str | None = None, evidence: Path | None = None) -> dict:
    if output.exists():
        raise ValueError("Reviewed candidate output must be a new directory")
    run = api.json(f"/actions/runs/{run_id}")
    validate_voice_run(run, run_id)
    listing = api.json(f"/actions/runs/{run_id}/artifacts?per_page=100")
    if listing.get("total_count", 0) > 100:
        raise ValueError("Unexpected reviewed voice artifact inventory")
    selected = {}
    payloads = {}
    for kind in ("proof", "candidates"):
        name = f"nullstand-reviewed-voice-{kind}-{run_id}"
        matches = [item for item in listing.get("artifacts", []) if item.get("name") == name]
        if len(matches) != 1:
            raise ValueError("Missing or ambiguous successful reviewed voice artifact: " + name)
        selected[kind] = matches[0]
        payloads[kind] = fetch_voice_artifact(api, matches[0], run, name)
    proof, candidates = payloads["proof"], payloads["candidates"]
    historical_hashes = read_json(proof_file(proof, "production-script-hashes.json"))
    current_hashes = production_script_hashes(root)
    fresh_receipt = None
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".reviewed-voice-", dir=output.parent) as temporary:
        staged = Path(temporary) / "candidates"
        staged.mkdir()
        for relative, data in candidates.items():
            target = staged / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
        if historical_hashes == current_hashes:
            receipt = validate_voice_outputs(root, run, proof, candidates)
        else:
            # The pinned archives are still the originals, not a proof for this checkout.
            receipt = validate_voice_archive_contents(root, run, proof, candidates)
            if not godot or evidence is None:
                raise ValueError("Reviewed production audio scripts differ from the current checkout; "
                                 "fresh native Godot proof and an evidence directory are required")
            program = regular(root, "tools/integration/reprove_nullstand_voices.py")
            spec = importlib.util.spec_from_file_location("nullstand_current_voice_proof", program)
            reprove = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(reprove)
            fresh_receipt = reprove.verify(root, staged, godot, evidence, current_hashes,
                                         historical_hashes, recovery_targets(root), receipt)
            if (fresh_receipt.get("technical_runtime_verified") is not True
                    or fresh_receipt.get("production_script_hashes") != production_script_hashes(root)):
                raise ValueError("Fresh native voice receipt is not bound to the current script closure")
        staged.rename(output)
    return {"run_id": run_id, "source_commit": run["head_sha"], "artifacts": {
        kind: {key: item[key] for key in ("id", "name", "digest", "size_in_bytes")}
        for kind, item in selected.items()}, "runtime_receipt": receipt,
        "current_runtime_receipt": fresh_receipt,
        "release_approved": False, "next_gate": "existing current-authored decode, onset, coverage and lipsync gates"}


def merge_receipts(base: Path, extra: Path) -> dict:
    previous = read_json(base.read_bytes())
    additional = read_json(extra.read_bytes())
    rows = []
    for report in (previous, additional):
        entries = report.get("rows", [])
        if (not isinstance(entries, list) or report.get("staged") != len(entries)
                or report.get("technical_only") is not True):
            raise ValueError("Invalid staging receipt; no lines may be silently omitted")
        rows.extend(entries)
    if len({row["line_id"] for row in rows}) != len(rows):
        raise ValueError("Duplicate staged recording receipt")
    remaining = additional.get("remaining_unrecorded")
    if not isinstance(remaining, int) or remaining < 0:
        raise ValueError("Missing current authored coverage count")
    return {**previous, "staged": len(rows), "remaining_unrecorded": remaining,
            "rows": rows, "skipped": previous.get("skipped", []) + additional.get("skipped", [])}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("preflight")
    workplaces = commands.add_parser("workplaces")
    workplaces.add_argument("--report", type=Path, required=True)
    bake = commands.add_parser("verify-workplace-bake")
    bake.add_argument("--report", type=Path, required=True)
    voices = commands.add_parser("voices")
    voices.add_argument("--run-id", type=int, default=VOICE_RUN)
    voices.add_argument("--output", type=Path, required=True)
    voices.add_argument("--report", type=Path, required=True)
    merge = commands.add_parser("merge-receipts")
    merge.add_argument("--base", type=Path, required=True)
    merge.add_argument("--extra", type=Path, required=True)
    args = parser.parse_args()
    root = args.root.resolve()
    if args.command == "preflight":
        print(json.dumps(preflight(root), sort_keys=True))
    elif args.command == "merge-receipts":
        save(args.base, merge_receipts(args.base, args.extra))
    elif args.command == "verify-workplace-bake":
        save(args.report, validate_workplace_bake(root))
        print("NULLSTAND_WORKPLACE_BAKE_VERIFIED")
    else:
        api = ReadOnlyGitHub(os.environ.get("GH_TOKEN", ""))
        if args.command == "workplaces":
            result = stage_workplaces(root, api)
        else:
            if args.run_id <= 0:
                parser.error("--run-id must identify an actual reviewed voice run")
            result = stage_voices(root, api, args.run_id, args.output.resolve(),
                                  godot=os.environ.get("GODOT_BIN"),
                                  evidence=args.report.resolve().parent / "recovered-current")
        save(args.report, result)
        print("NULLSTAND_INPUTS_VERIFIED " + args.command)


if __name__ == "__main__":
    main()
