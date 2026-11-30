#!/usr/bin/env python3
"""Independently transcribe the four archived recovery lines, without synthesis.

All raw attempts are reported in seed order. Authored words are used only for
scoring after inference, never as an ASR prompt. This diagnostic does not emit a
runtime manifest: alignment, imported onsets and listening remain separate gates.
"""
import argparse
import ast
import hashlib
import importlib.metadata
import json
import math
import os
from pathlib import Path
import re
import time
import wave

RAW_RUN = 46293976387
RAW_SOURCE = "ba78eb001458a10275cbc8b1bc43d969c7bba4d6"
ASR_MODEL = "openai/whisper-large-v3"
ASR_REVISION = "06f233fe06e710322aca913c1bc4249a0d71fce1"
ASR_LICENSE = "apache-2.0"
SMALL_ASR = ("openai/whisper-small", "973afd24965f72e36ca33b3055d56a652f456b4d")
MAX_WER = 0.12
TARGETS = {
    "I-04.apprentice_permission": ("silvanus", "658ea4d01962a6e0"),
    "I-04.smith_trial.result": ("narrator", "6b5c0b77226917d3"),
    "I04_A_SILVANUS": ("silvanus", "015293a485c7989f"),
    "I-07.borrow_gear.result": ("narrator", "649afd94ecee6fac"),
}
REFERENCES = {
    "silvanus": {"line_id": "I01_B_TOPIC_WORKSHOP", "sha256": "80665a72fe16788f9d27c2332985a26372c3b959c36d31c3668aa3c1319a163e", "reference_seed": 4902},
    "narrator": {"line_id": "I-01.village_lives", "sha256": "84980bdba21a4ab9d06b7d888837510b780a412230322f7575a0d5bb6ab1dff1", "reference_seed": 5511},
}
GENERATE_KWARGS = {"language": "german", "task": "transcribe", "do_sample": False,
                   "num_beams": 1, "condition_on_prev_tokens": False}


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def read_json(path):
    def pairs(items):
        result = {}
        for key, value in items:
            if key in result:
                raise ValueError("Duplicate JSON key: " + key)
            result[key] = value
        return result

    def invalid(value):
        raise ValueError("Non-finite JSON constant: " + value)

    return json.loads(Path(path).read_text(), object_pairs_hook=pairs, parse_constant=invalid)


def speakable(text):
    """Remove typographic quotes; the subtitle keeps them, the voice must not read them."""
    t = text.replace("»", "").replace("«", "").replace("„", "").replace("“", "").replace("”", "")
    t = t.replace("–", ", ").replace("—", ", ").replace("·", ",")
    t = re.sub(r"\s+", " ", t).strip()
    return t


def norm_words(text):
    t = text.lower().replace("’", "'").replace("ß", "ss")
    t = re.sub(r"[^a-zäöü0-9' ]+", " ", t)
    return t.split()


def wer(ref, hyp):
    r, h = norm_words(ref), norm_words(hyp)
    d = list(range(len(h) + 1))
    for i in range(1, len(r) + 1):
        prev, d[0] = d[0], i
        for j in range(1, len(h) + 1):
            cur = min(d[j] + 1, d[j - 1] + 1, prev + (r[i - 1] != h[j - 1]))
            prev, d[j] = d[j], cur
    return d[len(h)] / max(1, len(r))


def too_long(seconds, text):
    return seconds > len(text) / 9.0 * 1.6 + 1.5


def verify_existing_policy():
    """Fail if the diagnostic differs from the existing scoring implementation."""
    producer = Path(__file__).with_name("generate_voices.py")
    expected = ast.parse(producer.read_text())
    actual = ast.parse(Path(__file__).read_text())
    for name in ("speakable", "norm_words", "wer", "too_long"):
        old = next(node for node in expected.body if isinstance(node, ast.FunctionDef) and node.name == name)
        new = next(node for node in actual.body if isinstance(node, ast.FunctionDef) and node.name == name)
        if ast.dump(old, include_attributes=False) != ast.dump(new, include_attributes=False):
            raise ValueError("Diagnostic changed the existing scoring policy: " + name)
    constants = {node.targets[0].id: ast.literal_eval(node.value) for node in expected.body
                 if isinstance(node, ast.Assign) and isinstance(node.targets[0], ast.Name)
                 and node.targets[0].id in {"ASR", "MAX_WER"}}
    if constants != {"ASR": SMALL_ASR, "MAX_WER": MAX_WER}:
        raise ValueError("Original ASR policy changed; review the diagnostic explicitly")
    return sha(producer)


def validate_bundle(directory, canonical, manifest, audio):
    """Bind every waveform to the archived source, exact text and original voice."""
    from produce_dialogue_candidates import select_reference, verify

    directory = Path(directory)
    canonical = list(canonical)
    if directory.is_symlink() or not directory.is_dir():
        raise ValueError("Diagnostics must be a regular artifact directory")
    for name in ("diagnostic-receipt.json", "four-lines.json", "wanted.json", "refs.json", "generation.log"):
        if (directory / name).is_symlink() or not (directory / name).is_file():
            raise ValueError("Diagnostic metadata must be regular files")
    receipt = read_json(directory / "diagnostic-receipt.json")
    inventory = read_json(directory / "four-lines.json")
    wanted = read_json(directory / "wanted.json")
    refs = read_json(directory / "refs.json")
    line_id = receipt.get("line_id")
    if (line_id not in TARGETS or receipt.get("source_commit") != RAW_SOURCE
            or inventory.get("source_commit") != RAW_SOURCE
            or receipt.get("diagnostic_only") is not True or receipt.get("not_for_runtime_staging") is not True
            or inventory.get("references") != REFERENCES):
        raise ValueError("Wrong recovery identity, source or reference receipt")
    rows = inventory.get("lines", [])
    if len(rows) != 4 or {row.get("line_id") for row in rows} != set(TARGETS):
        raise ValueError("Archived inventory must contain exactly the four requested lines")
    identities = ("line_id", "speaker_id", "text_key", "text")
    for row in rows:
        speaker, key = TARGETS[row["line_id"]]
        matches = [item for item in canonical if item["line_id"] == row["line_id"]]
        if (len(matches) != 1 or (row.get("speaker_id"), row.get("text_key")) != (speaker, key)
                or hashlib.sha256(row["text"].encode()).hexdigest()[:16] != key
                or any(row.get(field) != matches[0].get(field) for field in identities)):
            raise ValueError("Current authored text/cast differs from archived recovery: " + row["line_id"])
    line = next(row for row in rows if row["line_id"] == line_id)
    if (len(wanted.get("lines", [])) != 1
            or any(wanted["lines"][0].get(field) != line[field] for field in identities)):
        raise ValueError("Wanted line differs from the actual runtime inventory")
    speaker = line["speaker_id"]
    pin = REFERENCES[speaker]
    selected = select_reference(manifest, speaker, pin["line_id"], pin["sha256"])
    verify(selected, "file", "sha256", Path(audio))
    ref = refs.get(speaker, {})
    if (set(refs) != {speaker} or ref.get("line_id") != pin["line_id"]
            or ref.get("seed") != pin["reference_seed"] or selected.get("reference_seed") != pin["reference_seed"]
            or not re.fullmatch(r"[0-9a-f]{64}", str(ref.get("sha256", "")))):
        raise ValueError("Archived fictional voice reference changed")
    raw_rows = receipt.get("raw_attempts")
    if not isinstance(raw_rows, list) or not 1 <= len(raw_rows) <= 8:
        raise ValueError("Expected one to eight existing raw attempts")
    pattern = re.compile(r"^line " + re.escape(line_id) + r" \[" + re.escape(speaker)
                         + r"\] seed=([0-9]+) wer=([0-9.]+) gen=[0-9]+s :: (.*)$")
    original = {}
    for log_line in (directory / "generation.log").read_text().splitlines():
        match = pattern.fullmatch(log_line)
        if match:
            seed = int(match[1])
            if seed in original:
                raise ValueError("Duplicate original transcription seed")
            original[seed] = (match[3], float(match[2]))
    attempts, paths = [], set()
    base_seed = int(hashlib.sha256(line_id.encode()).hexdigest()[:6], 16)
    for row in raw_rows:
        name = row.get("file", "")
        match = re.fullmatch(r"raw/" + re.escape(line_id) + r"_([0-9]+)\.wav", name)
        if not match or name in paths:
            raise ValueError("Unsafe or duplicate raw waveform path")
        seed = int(match[1])
        if not base_seed + 32 <= seed < base_seed + 40 or seed not in original:
            raise ValueError("Raw attempt is outside the original recovery seed block")
        path = directory / name
        if (path.is_symlink() or path.parent.is_symlink() or not path.is_file()
                or type(row.get("bytes")) is not int or path.stat().st_size != row["bytes"]
                or not 0 < row["bytes"] < 50_000_000 or sha(path) != row.get("sha256")):
            raise ValueError("Raw waveform bytes differ from their archive receipt")
        with wave.open(str(path), "rb") as wav:
            if wav.getnchannels() != 1 or wav.getsampwidth() != 2 or wav.getcomptype() != "NONE":
                raise ValueError("Expected original mono PCM16 recovery audio")
            rate, frames = wav.getframerate(), wav.getnframes()
            if len(wav.readframes(frames)) != frames * 2:
                raise ValueError("Truncated original PCM16 waveform")
        if not 8000 <= rate <= 192000 or frames <= 0:
            raise ValueError("Invalid raw waveform dimensions")
        seconds = frames / rate
        small_text, logged_wer = original[seed]
        original_text = speakable(line["text"])
        small_wer = wer(original_text, small_text) + float(too_long(seconds, original_text))
        if not math.isfinite(logged_wer) or abs(small_wer - logged_wer) > 0.011:
            raise ValueError("Original Small-ASR log disagrees with the unchanged scoring rule")
        paths.add(name)
        attempts.append({"file": name, "sha256": row["sha256"], "bytes": row["bytes"], "seed": seed,
                         "sample_rate": rate, "duration_s": seconds, "small_asr_text": small_text,
                         "small_asr_wer": small_wer, "small_logged_wer": logged_wer})
    if ({path.relative_to(directory).as_posix() for path in (directory / "raw").iterdir()} != paths
            or set(original) != {row["seed"] for row in attempts}):
        raise ValueError("Every archived waveform and original transcript must be accounted for")
    return {"line": line, "reference": {**pin, "decoded_reference_sha256": ref["sha256"]},
            "source_commit": RAW_SOURCE, "source_run_id": RAW_RUN,
            "diagnostic_receipt_sha256": sha(directory / "diagnostic-receipt.json"),
            "generation_log_sha256": sha(directory / "generation.log"),
            "raw_attempts": sorted(attempts, key=lambda row: row["seed"])}


class WhisperReviewer:
    def __init__(self):
        import torch
        from huggingface_hub import hf_hub_download
        from transformers import AutoModelForSpeechSeq2Seq, AutoProcessor, pipeline

        card = Path(hf_hub_download(ASR_MODEL, "README.md", revision=ASR_REVISION))
        if not re.search(r"^license:\s*apache-2\.0\s*$", card.read_text(), re.M):
            raise ValueError("Pinned ASR model card does not declare the reviewed license")
        torch.set_num_threads(min(os.cpu_count() or 2, 4))
        torch.manual_seed(0)
        model = AutoModelForSpeechSeq2Seq.from_pretrained(
            ASR_MODEL, revision=ASR_REVISION, torch_dtype=torch.float32,
            low_cpu_mem_usage=True, use_safetensors=True, trust_remote_code=False)
        if model.config._commit_hash != ASR_REVISION:
            raise ValueError("Loaded ASR model differs from its pinned revision")
        processor = AutoProcessor.from_pretrained(ASR_MODEL, revision=ASR_REVISION, trust_remote_code=False)
        self.pipeline = pipeline("automatic-speech-recognition", model=model,
                                 tokenizer=processor.tokenizer, feature_extractor=processor.feature_extractor,
                                 torch_dtype=torch.float32, device="cpu")
        self.provenance = {"model": ASR_MODEL, "revision": ASR_REVISION, "license": ASR_LICENSE,
                           "model_card_url": f"https://huggingface.co/{ASR_MODEL}/blob/{ASR_REVISION}/README.md",
                           "model_card_sha256": sha(card), "device": "cpu", "dtype": "float32",
                           "authored_text_prompt": False, "generate_kwargs": dict(GENERATE_KWARGS),
                           "libraries": {name: importlib.metadata.version(name)
                                         for name in ("torch", "transformers", "huggingface-hub")}}

    def transcribe(self, path):
        # This boundary accepts only audio. No reference or authored text is
        # supplied to the recognizer, including through prompt/decoder IDs.
        result = self.pipeline(str(path), return_timestamps=True, generate_kwargs=dict(GENERATE_KWARGS))
        text = result.get("text")
        if not isinstance(text, str) or not text.strip():
            raise ValueError("Independent recognizer returned no transcription")
        return text


def review_attempts(directory, bundle, transcribe):
    for raw in bundle["raw_attempts"]:
        started = time.monotonic()
        text = transcribe(Path(directory) / raw["file"])
        if not isinstance(text, str) or not text.strip():
            raise ValueError("Missing actual independent transcription")
        original_text = speakable(bundle["line"]["text"])
        error = wer(original_text, text)
        penalty = float(too_long(raw["duration_s"], original_text))
        yield {**raw, "independent_asr_text": text, "independent_asr_wer": error,
               "duration_penalty": penalty, "scored_error": error + penalty,
               "asr_within_existing_limit": error + penalty <= MAX_WER,
               "inference_seconds": round(time.monotonic() - started, 3)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--diagnostics", required=True, type=Path)
    parser.add_argument("--report", required=True, type=Path)
    parser.add_argument("--validate-only", action="store_true")
    args = parser.parse_args()
    from produce_dialogue_candidates import AUDIO, canonical_lines

    policy_sha = verify_existing_policy()
    bundle = validate_bundle(args.diagnostics, canonical_lines("band1"), read_json(AUDIO / "manifest.json"), AUDIO)
    report = {"schema_version": 1, "diagnostic_only": True, "not_for_runtime_staging": True,
              "complete": False, "mode": "preflight" if args.validate_only else "independent_asr",
              "existing_max_wer": MAX_WER, "existing_scoring_source_sha256": policy_sha,
              "original_asr": {"model": SMALL_ASR[0], "revision": SMALL_ASR[1]},
              "pending_acceptance": ["forced_alignment", "Godot_imported_onsets", "listening"],
              **bundle, "measurements": []}
    args.report.parent.mkdir(parents=True, exist_ok=True)

    def save():
        args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")

    save()
    if args.validate_only:
        print("RECOVERY_RAW_PREFLIGHT", bundle["line"]["line_id"], len(bundle["raw_attempts"]))
        return
    reviewer = WhisperReviewer()
    report["independent_asr"] = reviewer.provenance
    save()
    for measured in review_attempts(args.diagnostics, bundle, reviewer.transcribe):
        report["measurements"].append(measured)
        save()
        print(json.dumps({"line_id": bundle["line"]["line_id"], **measured}, ensure_ascii=False), flush=True)
    report["complete"] = True
    report["attempts_within_existing_limit"] = sum(row["asr_within_existing_limit"] for row in report["measurements"])
    save()
    print("INDEPENDENT_ASR_COMPLETE", bundle["line"]["line_id"],
          report["attempts_within_existing_limit"], "/", len(report["measurements"]), flush=True)


if __name__ == "__main__":
    main()
