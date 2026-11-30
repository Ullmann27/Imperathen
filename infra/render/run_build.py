#!/usr/bin/env python3
"""Run the existing IMPERATHEN recipe on Render and publish verified outputs."""
from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

SIGNING_KEYS = (
    "IMPERATHEN_UPDATE_KEYSTORE_B64", "IMPERATHEN_UPDATE_SIGNER_SHA256",
    "IMPERATHEN_UPDATE_KEY_ALIAS", "IMPERATHEN_UPDATE_KEY_PASSWORD",
)


def signing_environment(path: Path, inherited: dict[str, str]) -> dict[str, str]:
    """Read only a BuildKit secret mount; never print or persist its values."""
    environment = dict(inherited)
    if path.exists():
        if not path.is_file() or path.is_symlink() or path.stat().st_size > 2_000_000:
            raise ValueError("Invalid signing secret file")
        try:
            value = json.loads(path.read_text())
            if not isinstance(value, dict) or set(value) != set(SIGNING_KEYS):
                raise ValueError()
            if any(not isinstance(value[key], str) or not value[key] for key in SIGNING_KEYS):
                raise ValueError()
            if any(environment.get(key) and environment[key] != value[key] for key in SIGNING_KEYS):
                raise ValueError()
            if not re.fullmatch(r"[0-9a-fA-F]{64}", value[SIGNING_KEYS[1]]):
                raise ValueError()
            if not base64.b64decode(value[SIGNING_KEYS[0]], validate=True):
                raise ValueError()
        except (ValueError, UnicodeError, KeyError):
            raise ValueError("Invalid or conflicting original signing configuration") from None
        environment.update(value)
    present = [bool(environment.get(key)) for key in SIGNING_KEYS]
    if any(present) and not all(present):
        raise ValueError("Original signing configuration is incomplete")
    return environment


def expected_commit(environment: dict[str, str]) -> str:
    commit = environment.get("RENDER_GIT_COMMIT", "")
    if (environment.get("RENDER") != "true"
            or environment.get("RENDER_GIT_REPO_SLUG") != "Ullmann27/Imperathen"
            or not re.fullmatch(r"[0-9a-f]{40}", commit)
            or environment.get("IMPERATHEN_EXPECTED_SOURCE_SHA", commit) not in ("", commit)):
        raise ValueError("Render source identity or optional commit pin differs")
    return commit


def build(root: Path, cache: Path, public: Path, secret: Path) -> None:
    environment = signing_environment(secret, dict(os.environ))
    commit = expected_commit(environment)
    recipe = environment.get("IMPERATHEN_CLOUD_RECIPE", "release")
    kind = environment.get("IMPERATHEN_CLOUD_JOB", "build")
    if recipe not in ("release", "playable-snapshot") or kind not in ("build", "visual"):
        raise ValueError("Unsupported original workflow selection")
    if recipe == "playable-snapshot" and any(environment.get(key) for key in SIGNING_KEYS):
        raise ValueError("A snapshot cannot receive the installed application's signer")
    if cache.resolve().is_relative_to(root.resolve()) or public.resolve().is_relative_to(root.resolve()):
        raise ValueError("Tools and public output must remain outside source")
    if public.exists():
        raise ValueError("Public output already exists; refusing stale artifacts")
    locks = root / "config"
    pins = json.loads((locks / "local-android-toolchain.json").read_text())
    sdk_lock = root / pins["android_sdk_lock"]
    if not sdk_lock.resolve().is_relative_to(root.resolve()):
        raise ValueError("SDK lock escaped source")
    digest = hashlib.sha256(
        (locks / "local-android-toolchain.json").read_bytes() + b"\0" + sdk_lock.read_bytes()
    ).hexdigest()
    namespace = cache / digest
    namespace.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="imperathen-render-") as temporary:
        receipt = Path(temporary) / "toolchain.json"
        subprocess.run([
            sys.executable, "-B", str(root / "tools/ci/bootstrap_local_android.py"),
            "--provider", "render", "--tool-root", str(namespace / "tools"),
            "--download-cache", str(namespace / "downloads"),
            "--receipt", str(receipt), "--components", "engine", "jdk", "sdk", "templates",
        ], cwd=root, env=environment, check=True)
        result = root / "artifacts/cloud/result.json"
        subprocess.run([
            sys.executable, "-B", str(root / "tools/ci/cloud_workflow.py"),
            "--provider", "render", "--source-root", str(root),
            "--expected-source-sha", commit, "--recipe", recipe, "--kind", kind,
            "--toolchain-receipt", str(receipt), "--output", str(result.parent),
        ], cwd=root, env=environment, check=True)
        command = [
            sys.executable, "-B", str(root / "infra/render/publish_status.py"),
            "--result", str(result), "--output", str(public / "status.json"),
        ]
        if kind == "build":
            command += ["--source-root", str(root), "--toolchain-receipt", str(receipt)]
        subprocess.run(command, cwd=root, env=environment, check=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", type=Path, required=True)
    parser.add_argument("--public", type=Path, required=True)
    parser.add_argument("--secret", type=Path, default=Path("/run/secrets/imperathen-signing.json"))
    args = parser.parse_args()
    try:
        build(Path(__file__).resolve().parents[2], args.cache.resolve(), args.public.resolve(), args.secret)
    except (ValueError, OSError, subprocess.CalledProcessError):
        # Original workflow output carries the failed gate. Never stringify
        # arbitrary exceptions that could include a signing payload.
        print("IMPERATHEN_RENDER_BLOCKED: source, signing, toolchain or required workflow failed", file=sys.stderr)
        raise SystemExit(1)
