#!/usr/bin/env python3
"""Publish a bounded receipt and, when requested, the byte-verified APK only."""
import argparse
import hashlib
import html
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


def public_status(value: dict) -> dict:
    if (value.get("repository") != "Ullmann27/Imperathen" or value.get("provider") != "render"
            or value.get("passed") is not True or value.get("release_approved") is not False
            or value.get("same_commit_dual_platform_acceptance") is not False
            or not re.fullmatch(r"[0-9a-f]{40}", value.get("product_source_commit", ""))
            or not re.fullmatch(r"[0-9a-f]{40}", value.get("product_source_tree", ""))):
        raise ValueError("Only a genuine completed Render technical job can publish this receipt")
    return {"schema_version": 1, "repository": "Ullmann27/Imperathen", "provider": "render",
            "product_source_commit": value["product_source_commit"], "product_source_tree": value["product_source_tree"],
            "recipe": value["recipe"], "job": value["job"], "technical_job_completed": True,
            "release_approved": False, "same_commit_dual_platform_acceptance": False,
            "physical_device_test": "not_run", "apk_published": False}


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def checked_candidate(root: Path, value: dict, toolchain: Path) -> tuple[Path, dict]:
    public_status(value)
    specification = importlib.util.spec_from_file_location("render_cloud", root / "tools/ci/cloud_workflow.py")
    module = importlib.util.module_from_spec(specification)
    specification.loader.exec_module(module)
    verified = module.verify_candidate(root, value, value["recipe"])
    if verified != value.get("candidate"):
        raise ValueError("Current APK differs from the completed workflow receipt")
    apk = root / verified["path"]
    tools = json.loads(toolchain.read_text())["toolchain"]
    sdk = Path(tools["android_sdk_root"]) / "build-tools/35.0.1"
    environment = {**os.environ, "JAVA_HOME": tools["java_home"]}
    signature = subprocess.run([str(sdk / "apksigner"), "verify", "--verbose", "--print-certs", str(apk)],
                               env=environment, capture_output=True, text=True, check=True, timeout=120)
    certificates = re.findall(r"^Signer #\d+ certificate SHA-256 digest: ([0-9a-fA-F]{64})$",
                              signature.stdout, flags=re.MULTILINE)
    if sorted(cert.lower() for cert in certificates) != sorted(verified["signer_certificates_sha256"]):
        raise ValueError("Actual APK certificate differs from the verified builder")
    manifest = subprocess.run([str(sdk / "aapt"), "dump", "badging", str(apk)],
                              env=environment, capture_output=True, text=True, check=True, timeout=120)
    package = re.search(r"^package: name='([^']+)' versionCode='([0-9]+)' versionName='([^']*)'",
                        manifest.stdout, flags=re.MULTILINE)
    if not package or package[1] != verified["package"] or package[1] not in (
            "at.heinz.imperathen", "at.heinz.imperathen.qa"):
        raise ValueError("Actual APK package differs from the verified builder")
    return apk, {
        "filename": "IMPERATHEN-" + verified["sha256"] + ".apk",
        "sha256": verified["sha256"], "bytes": verified["bytes"],
        "package": package[1], "version_code": int(package[2]), "version_name": package[3],
        "signer_certificates_sha256": [cert.lower() for cert in certificates],
        "separate_qa_application": package[1] == "at.heinz.imperathen.qa",
        "physical_device_test": "not_run",
    }


def publish(value: dict, output: Path, apk: Path | None = None, identity: dict | None = None) -> None:
    result = public_status(value)
    if (apk is None) != (identity is None):
        raise ValueError("APK and verified identity are required together")
    directory = output.parent
    if output.name != "status.json" or directory.exists():
        raise ValueError("Publication requires a fresh directory and status.json")
    directory.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="imperathen-public-", dir=directory.parent) as temporary:
        stage = Path(temporary) / "public"
        stage.mkdir(mode=0o755)
        message = "Technischer Prüflauf abgeschlossen. Kein APK-Download in diesem Prüflauf."
        link = ""
        if apk is not None:
            name = identity.get("filename", "")
            if (not re.fullmatch(r"IMPERATHEN-[0-9a-f]{64}\.apk", name)
                    or not apk.is_file() or apk.is_symlink()
                    or apk.stat().st_size != identity.get("bytes")
                    or digest(apk) != identity.get("sha256")
                    or name != "IMPERATHEN-" + identity["sha256"] + ".apk"):
                raise ValueError("APK bytes or destination identity changed before publication")
            shutil.copyfile(apk, stage / name)
            if digest(stage / name) != identity["sha256"]:
                raise ValueError("Published APK readback differs")
            result.update({"apk_published": True, "apk": identity})
            (stage / "SHA256SUMS.txt").write_text(identity["sha256"] + "  " + name + "\n")
            message = ("Separate Android-Prüffassung. Die reguläre IMPERATHEN-App bleibt getrennt."
                       if identity["separate_qa_application"] else "Android-Prüffassung mit Originalsignatur.")
            message += " Technischer Bau geprüft; Geräteabnahme und Gesamtfreigabe ausstehend."
            link = '<p><a download href="/' + name + '">APK herunterladen</a></p>'
        (stage / "status.json").write_text(json.dumps(result, indent=2) + "\n")
        (stage / "index.html").write_text(
            '<!doctype html><html lang="de"><meta charset="utf-8">'
            '<meta name="viewport" content="width=device-width,initial-scale=1">'
            '<title>IMPERATHEN Android</title><body><h1>IMPERATHEN</h1><p>'
            + html.escape(message) + "</p>" + link
            + '<p><a href="/status.json">Buildnachweis</a></p></body></html>\n'
        )
        for path in stage.iterdir():
            path.chmod(0o644)
        os.rename(stage, directory)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--result", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--source-root", type=Path)
    parser.add_argument("--toolchain-receipt", type=Path)
    args = parser.parse_args()
    value = json.loads(args.result.read_text())
    if bool(args.source_root) != bool(args.toolchain_receipt):
        parser.error("--source-root and --toolchain-receipt must be supplied together")
    apk, identity = (checked_candidate(args.source_root.resolve(), value, args.toolchain_receipt)
                     if args.source_root else (None, None))
    publish(value, args.output, apk, identity)


