#!/usr/bin/env python3
"""Master and align existing, independently reviewed German recovery recordings.

This is a finite recovery of four pinned archives, not a new voice generator.
The original failed small-ASR receipts remain intact. Independent raw and final
Ogg recognition use the same 0.12 word-error limit and exact authored words.
Output stays isolated until the existing staging and actual Godot gates pass.
"""
import argparse
import ast
import gc
import hashlib
import io
import json
import math
import os
from pathlib import Path, PurePosixPath
import shutil
import stat
import subprocess
import sys
import urllib.request
import zipfile

import recheck_recovery_asr as review
from produce_dialogue_candidates import AUDIO, ROOT, canonical_lines
from voice_contract import recording_errors, track_errors

REPOSITORY = "Ullmann27/Imperathen"
REVIEW_RUN = 46298093178
REVIEW_SOURCE = "5bca9f61b5452e702c7e38bb9f2e0d757725a214"
# ID and archive digest are GitHub's actual completed artifacts, not inferred
# from a successful job status. JSON digests bind the exact reviewed results.
ARCHIVES = {
    "I-04.apprentice_permission": {
        "raw_id": 15324451125,
        "raw_sha256": "13958ea8b25b659bf97e432c411d178afed8bd3c6af19a77c62336c857209d52",
        "review_id": 15325186364,
        "review_sha256": "9a633fe3300831deea780fe015a32aaf9d4b565423d7429b50aac588cc6aab48",
        "report_sha256": "f1866ea1e912624bfd06c7068fc51baf0a583f783eeaeb25c61d985e8c6589ec",
    },
    "I-04.smith_trial.result": {
        "raw_id": 15323339169,
        "raw_sha256": "9dc7f5c7890ae19f5edde6a110e24fbeac2f63f4ac4c3e369429187c1d33ab69",
        "review_id": 15325061672,
        "review_sha256": "eb69e52abcc9ecd469f3d6179af91fe4da0367f4a30b69e85e46ca6696bc4a98",
        "report_sha256": "b3283e9da934893df3cbd9d52787ebeb108ab2780fe940bad102bf652183511d",
    },
    "I04_A_SILVANUS": {
        "raw_id": 15323514706,
        "raw_sha256": "628207aff450751969287e5f0bb925b7ab1324f527f854e72d35c1110309e5e1",
        "review_id": 15325495477,
        "review_sha256": "16151d90f7edbf1fd760dca7c1e8d97a9dac69c74654ae34854db3f618f5ff2a",
        "report_sha256": "5ad4494ea9290a6f57469e0c7643a9ee246a607feab81ead62376f4c0dd9d771",
    },
    "I-07.borrow_gear.result": {
        "raw_id": 15324592008,
        "raw_sha256": "a6744decba64c5c57a920c2b5375f49e5cc8291112e0b1798a2dc52fe7a98c9f",
        "review_id": 15325301165,
        "review_sha256": "6573740c6bd2f38195161b82549ce4a89092039780c1f57675b1f6252861d2e4",
        "report_sha256": "bbdef167013bc1561d1ec6de0c07fb2ea0390ef4ca66335fded713de4237c68b",
    },
}


def save(path, data):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_text(json.dumps(data, ensure_ascii=False, indent=2, allow_nan=False) + "\n")
    temporary.replace(path)


def unpack_archive(data, expected_digest, destination):
    """Validate the whole ZIP before extracting any regular, contained member."""
    if hashlib.sha256(data).hexdigest() != expected_digest:
        raise ValueError("Downloaded archive differs from its pinned digest")
    destination = Path(destination)
    if destination.exists():
        raise ValueError("Archive destination must be new")
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        infos = archive.infolist()
        if not infos or len(infos) > 64 or sum(item.file_size for item in infos) > 100_000_000:
            raise ValueError("Unexpected archive inventory or expanded size")
        names = set()
        for item in infos:
            path = PurePosixPath(item.filename)
            kind = stat.S_IFMT(item.external_attr >> 16)
            if (path.is_absolute() or ".." in path.parts or "\\" in item.filename
                    or not path.parts or item.filename in names
                    or kind not in (0, stat.S_IFREG, stat.S_IFDIR)):
                raise ValueError("Unsafe or duplicate archive member")
            names.add(item.filename)
        if archive.testzip() is not None:
            raise ValueError("Archive CRC validation failed")
        destination.mkdir(parents=True)
        archive.extractall(destination)


def download_inputs(destination):
    """Download only the eight authorized archives through GitHub's read API."""
    destination = Path(destination)
    if destination.exists():
        raise ValueError("Input download directory must be new")
    token = os.environ.get("GH_TOKEN")
    if not token:
        raise ValueError("Read-only GitHub Actions token is required")
    base = "https://api.github.com/repos/" + REPOSITORY
    headers = {"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json",
               "X-GitHub-Api-Version": "2022-11-28"}

    def fetch(path):
        with urllib.request.urlopen(urllib.request.Request(base + path, headers=headers), timeout=60) as response:
            return json.load(response)

    for run_id, source, workflow in ((review.RAW_RUN, review.RAW_SOURCE, "nullstand-voice-recovery.yml"),
                                    (REVIEW_RUN, REVIEW_SOURCE, "nullstand-voice-asr-review.yml")):
        run = fetch("/actions/runs/" + str(run_id))
        if (run["head_sha"] != source or run["status"] != "completed"
                or run["path"] != ".github/workflows/" + workflow
                or run["head_branch"] != "integration/nullstand-four-chats-20261129"
                or (run_id == REVIEW_RUN and run["conclusion"] != "success")):
            raise ValueError("Archived run identity or completion differs")
    receipts = []
    for line_id, pin in ARCHIVES.items():
        for kind, run_id, source, prefix in (
                ("raw", review.RAW_RUN, review.RAW_SOURCE, "nullstand-voice-diagnostics-"),
                ("review", REVIEW_RUN, REVIEW_SOURCE, "nullstand-independent-asr-")):
            artifact_id = pin[kind + "_id"]
            artifact = fetch("/actions/artifacts/" + str(artifact_id))
            expected_name = prefix + line_id + "-" + str(run_id)
            digest = pin[kind + "_sha256"]
            if (artifact["id"] != artifact_id or artifact["name"] != expected_name or artifact["expired"]
                    or artifact["digest"] != "sha256:" + digest
                    or artifact["workflow_run"]["id"] != run_id
                    or artifact["workflow_run"]["head_sha"] != source):
                raise ValueError("Archived artifact identity differs")
            # urllib's cross-host redirect must not forward a GitHub credential.
            class Redirect(urllib.request.HTTPRedirectHandler):
                def redirect_request(self, req, fp, code, msg, response_headers, newurl):
                    redirected = super().redirect_request(req, fp, code, msg, response_headers, newurl)
                    if redirected is not None:
                        redirected.remove_header("Authorization")
                    return redirected
            opener = urllib.request.build_opener(Redirect())
            request = urllib.request.Request(base + "/actions/artifacts/" + str(artifact_id) + "/zip", headers=headers)
            with opener.open(request, timeout=60) as response:
                data = response.read(50_000_001)
            if len(data) != artifact["size_in_bytes"] or len(data) > 50_000_000:
                raise ValueError("Archived ZIP length differs")
            unpack_archive(data, digest, destination / kind / line_id)
            receipts.append({"kind": kind, "line_id": line_id, "run_id": run_id,
                             "source": source, "artifact_id": artifact_id, "sha256": digest,
                             "bytes": len(data)})
    save(destination / "download-receipts.json", receipts)


def validated_review(path, bundle):
    """Bind every recognition measurement to the exact preserved waveform."""
    path = Path(path)
    line_id = bundle["line"]["line_id"]
    if path.is_symlink() or review.sha(path) != ARCHIVES[line_id]["report_sha256"]:
        raise ValueError("Independent report differs from the reviewed artifact")
    report = review.read_json(path)
    if (report.get("schema_version") != 1 or report.get("complete") is not True
            or report.get("diagnostic_only") is not True or report.get("not_for_runtime_staging") is not True
            or report.get("mode") != "independent_asr" or report.get("existing_max_wer") != review.MAX_WER
            or report.get("existing_scoring_source_sha256") != review.verify_existing_policy()
            or any(report.get(key) != value for key, value in bundle.items())):
        raise ValueError("Independent report has changed source, scoring or completeness")
    provenance = report.get("independent_asr", {})
    if (provenance.get("model") != review.ASR_MODEL or provenance.get("revision") != review.ASR_REVISION
            or provenance.get("license") != review.ASR_LICENSE
            or provenance.get("authored_text_prompt") is not False
            or provenance.get("generate_kwargs") != review.GENERATE_KWARGS):
        raise ValueError("Independent recognizer provenance changed")
    measured = report.get("measurements", [])
    if not isinstance(measured, list) or len(measured) != len(bundle["raw_attempts"]):
        raise ValueError("Missing recognition attempts")
    eligible = []
    for raw, row in zip(bundle["raw_attempts"], measured):
        if any(row.get(key) != value for key, value in raw.items()):
            raise ValueError("Recognition changed an original attempt or its order")
        text = row.get("independent_asr_text")
        if not isinstance(text, str) or not text.strip():
            raise ValueError("Missing independent recognition text")
        canonical = review.speakable(bundle["line"]["text"])
        error = review.wer(canonical, text)
        penalty = float(review.too_long(raw["duration_s"], canonical))
        score = error + penalty
        if (row.get("independent_asr_wer") != error or row.get("duration_penalty") != penalty
                or row.get("scored_error") != score
                or row.get("asr_within_existing_limit") is not (score <= review.MAX_WER)):
            raise ValueError("Independent score disagrees with the unchanged policy")
        if score <= review.MAX_WER:
            eligible.append(row)
    if report.get("attempts_within_existing_limit") != len(eligible) or not eligible:
        raise ValueError("No independently accepted original recording")
    return sorted(eligible, key=lambda row: (row["scored_error"], row["seed"]))


def validate_inputs(raw_root, report_root):
    manifest = review.read_json(AUDIO / "manifest.json")
    canonical = list(canonical_lines("band1"))
    result = {}
    for line_id in ARCHIVES:
        raw = Path(raw_root) / line_id
        if (raw / line_id).is_dir():
            raw = raw / line_id
        report = Path(report_root) / line_id / "independent-asr.json"
        bundle = review.validate_bundle(raw, canonical, manifest, AUDIO)
        if bundle["line"]["line_id"] != line_id:
            raise ValueError("Archive directory contains another requested identity")
        eligible = validated_review(report, bundle)
        result[line_id] = {"raw_root": raw, "review_path": report,
                           "bundle": bundle, "eligible": eligible}
    return result


def verify_output_locations(work, output):
    work, output = Path(work), Path(output)
    if (work.exists() or output.exists() or work.is_symlink() or output.is_symlink()
            or work.resolve() == output.resolve()
            or work.resolve().is_relative_to(output.resolve())
            or output.resolve().is_relative_to(work.resolve())
            or work.resolve().is_relative_to((ROOT / "prototype").resolve())
            or output.resolve().is_relative_to((ROOT / "prototype").resolve())):
        raise ValueError("Work and candidate output must be new isolated sibling directories")


def recover(inputs, work, output):
    """Reuse the existing mastering/phoneme pipeline; never initialize TTS."""
    verify_output_locations(work, output)
    import numpy as np
    import soundfile as sf
    import torch
    # Importing the module defines the existing mastering functions. Its TTS
    # initialization is inside main(), which this recovery never calls.
    from generate_voices import BASE, DESIGN, trim_and_master, split_exact_phrases
    from voice_metrics import measure

    cast = review.read_json(Path(__file__).with_name("voice_cast.json"))["speakers"]
    if any(cast[speaker].get("post") for speaker in review.REFERENCES):
        raise ValueError("Archived adult voices unexpectedly request a pitch transform")
    work, output = Path(work), Path(output)
    (work / "master").mkdir(parents=True)
    (work / "stage" / "lines").mkdir(parents=True)
    output.mkdir(parents=True)
    report = {"schema_version": 1, "technical_only": True, "synthesis_performed": False,
              "listening_approved": False, "source_raw_run": review.RAW_RUN,
              "source_review_run": REVIEW_RUN, "existing_max_wer": review.MAX_WER,
              "pending": ["forced_alignment", "Godot_imported_onsets", "listening"],
              "encoded_attempts": [], "selected": [], "complete": False}
    save(output / "recovery-report.json", report)
    recognizer = review.WhisperReviewer()
    report["encoded_recognizer"] = recognizer.provenance
    meta = {}
    for line_id, source in inputs.items():
        line = source["bundle"]["line"]
        speaker = line["speaker_id"]
        accepted = None
        for candidate in source["eligible"]:
            original = source["raw_root"] / candidate["file"]
            if review.sha(original) != candidate["sha256"]:
                raise ValueError("Original waveform changed after validation")
            wave, rate = sf.read(original)
            if wave.ndim != 1 or not np.isfinite(wave).all() or not np.any(wave):
                raise ValueError("Invalid original voice waveform")
            mastered, lufs = trim_and_master(wave, rate)
            if not math.isfinite(lufs) or not np.isfinite(mastered).all():
                raise ValueError("Invalid mastered waveform")
            master = work / "master" / (line_id + ".wav")
            sf.write(master, mastered, rate, subtype="PCM_16")
            ogg = work / "stage" / "lines" / (line_id + ".ogg")
            subprocess.run(["ffmpeg", "-nostdin", "-y", "-loglevel", "error", "-i", str(master),
                            "-c:a", "libvorbis", "-q:a", "6", "-map_metadata", "-1", "-fflags", "+bitexact",
                            "-flags:a", "+bitexact", str(ogg)], check=True)
            text = recognizer.transcribe(ogg)
            spoken = review.speakable(line["text"])
            error = review.wer(spoken, text)
            penalty = float(review.too_long(len(mastered) / rate, spoken))
            score = error + penalty
            attempt = {"line_id": line_id, "seed": candidate["seed"], "raw_sha256": candidate["sha256"],
                       "raw_independent_wer": candidate["scored_error"],
                       "original_small_wer": candidate["small_asr_wer"],
                       "ogg_sha256": review.sha(ogg), "encoded_asr_text": text,
                       "encoded_asr_wer": error, "duration_penalty": penalty, "scored_error": score,
                       "within_existing_limit": score <= review.MAX_WER}
            report["encoded_attempts"].append(attempt)
            save(output / "recovery-report.json", report)
            print(json.dumps(attempt, ensure_ascii=False), flush=True)
            if score > review.MAX_WER:
                rejected = work / "rejected_encoded" / (line_id + "_" + str(candidate["seed"]) + ".ogg")
                rejected.parent.mkdir(exist_ok=True)
                shutil.copyfile(ogg, rejected)
                continue
            reference = source["bundle"]["reference"]
            phrases = split_exact_phrases(spoken)
            accepted = {**line, "spoken_text": spoken, "kind": "story", "seed": candidate["seed"],
                        "file": "lines/" + ogg.name, "sha256": review.sha(ogg), "sample_rate": rate,
                        "duration_s": round(len(mastered) / rate, 3), "master_wav_sha256": review.sha(master),
                        "model": BASE[0] + "@" + BASE[1][:12],
                        "voice_design_model": DESIGN[0] + "@" + DESIGN[1][:12],
                        "reference_seed": reference["reference_seed"], "reference_line_id": reference["line_id"],
                        "reference_audio_sha256": reference["decoded_reference_sha256"],
                        "asr_wer": score, "asr_text": text.strip(),
                        "asr_model": review.ASR_MODEL + "@" + review.ASR_REVISION,
                        "asr_original_small_wer": candidate["small_asr_wer"],
                        "asr_original_small_text": candidate["small_asr_text"],
                        "generation_mode": "exact_joined_phrases", "generation_phrases": phrases,
                        "segment_seeds": [candidate["seed"] + index * 1000003 for index in range(len(phrases))],
                        "lufs_integrated": round(lufs, 2), "metrics": measure(str(master)), "post": None,
                        "recovery": {"raw_run": review.RAW_RUN, "raw_source": review.RAW_SOURCE,
                                     "review_run": REVIEW_RUN, "review_source": REVIEW_SOURCE,
                                     "raw_sha256": candidate["sha256"],
                                     "review_report_sha256": review.sha(source["review_path"]),
                                     "raw_independent_wer": candidate["scored_error"],
                                     "encoded_independent_wer": score, "synthesis_performed": False}}
            break
        if accepted is None:
            raise ValueError("No encoded recording meets the unchanged limit: " + line_id)
        meta[line_id] = accepted
        report["selected"].append({"line_id": line_id, "seed": accepted["seed"], "sha256": accepted["sha256"]})
        save(work / "lines_meta.json", meta)
        save(output / "recovery-report.json", report)
    del recognizer
    gc.collect()
    torch.set_num_threads(min(os.cpu_count() or 2, 4))
    subprocess.run([sys.executable, "-I", str(Path(__file__).with_name("align_visemes.py")),
                    "--work", str(work), "--out", str(work / "stage")], check=True)
    meta = review.read_json(work / "lines_meta.json")
    for line_id, row in meta.items():
        track_path = work / "stage" / row["visemes"]
        track = review.read_json(track_path)
        if (recording_errors(row, cast) or track_errors(track, row)
                or not row.get("alignment", {}).get("phonemes")
                or abs(row["alignment"].get("onset_delta_ms", math.inf)) > 16.7
                or review.sha(track_path) != row["visemes_sha256"]):
            raise ValueError("Existing recording/alignment gate failed: " + line_id)
        candidate = output / line_id
        for field, digest_field in (("file", "sha256"), ("visemes", "visemes_sha256")):
            path = work / "stage" / row[field]
            if review.sha(path) != row[digest_field] or (AUDIO / row[field]).exists():
                raise ValueError("Changed payload or attempted existing-recording overwrite")
            target = candidate / row[field]
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(path, target)
        entry = {key: value for key, value in row.items() if key not in ("metrics", "source", "scope")}
        entry["f0_median_hz"] = row["metrics"].get("f0_median_hz")
        save(candidate / "manifest.fragment.json", {"language": "de", "lines": [entry]})
        save(candidate / "report.json", {"speaker": row["speaker_id"], "status": "candidate_only",
                                         "accepted": [line_id], "rejected": [], "listening_approved": False,
                                         "synthesis_performed": False, "source_review_run": REVIEW_RUN})
        save(candidate / "source-receipt.json", row["recovery"])
    report["complete"] = True
    report["pending"] = ["Godot_imported_onsets", "listening"]
    save(output / "recovery-report.json", report)
    print("FOUR_REVIEWED_VOICES_ALIGNED", len(meta), "LISTENING_STILL_OPEN", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--download-inputs", type=Path)
    parser.add_argument("--raw-root", type=Path)
    parser.add_argument("--review-root", type=Path)
    parser.add_argument("--preflight-report", required=True, type=Path)
    parser.add_argument("--validate-only", action="store_true")
    parser.add_argument("--work", type=Path)
    parser.add_argument("--out", type=Path)
    args = parser.parse_args()
    if args.download_inputs is not None:
        if args.raw_root is not None or args.review_root is not None:
            parser.error("Use either archived input paths or a fresh download destination")
        download_inputs(args.download_inputs)
        args.raw_root, args.review_root = args.download_inputs / "raw", args.download_inputs / "review"
    if args.raw_root is None or args.review_root is None:
        parser.error("Both raw and independent review directories are required")
    inputs = validate_inputs(args.raw_root, args.review_root)
    preflight = {"raw_run": review.RAW_RUN, "review_run": REVIEW_RUN, "existing_max_wer": review.MAX_WER,
                 "diagnostic_only": True, "synthesis_performed": False,
                 "lines": [{"line_id": key, "review_report_sha256": review.sha(value["review_path"]),
                            "eligible_seeds": [row["seed"] for row in value["eligible"]],
                            "preferred_seed": value["eligible"][0]["seed"]} for key, value in inputs.items()]}
    save(args.preflight_report, preflight)
    print("REVIEWED_VOICE_PREFLIGHT", len(inputs), flush=True)
    if not args.validate_only:
        if args.work is None or args.out is None:
            parser.error("Recovery requires isolated work and output directories")
        recover(inputs, args.work, args.out)


if __name__ == "__main__":
    main()
