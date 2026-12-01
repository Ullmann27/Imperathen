#!/usr/bin/env python3
"""Preserve an existing isolated QA key as an encrypted, source-bound CMS backup.

This never generates a key and never claims a decryption or device-update test.
Only the existing project recovery recipient is accepted. Private key bytes and
the signing password stay outside the product source and public receipts.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess


DIRECTORY = "artifacts/signing-recovery"
RECIPIENT = "tools/android_signing_recovery_public.crt"
RECIPIENT_SHA256 = "8244758115f8c88e14acc8d4b441833aa005e924edaadbb9369b08009eabf8c2"
FILES = ("qa-keystore.cms", "qa-signer-certificate.txt", "recovery-recipient-certificate.txt")
RECEIPT = "recovery-receipt.json"
SCHEMA = "imperathen.qa-signing-recovery/v1"


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def sha256(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def command(arguments: list[str]) -> bytes:
    result = subprocess.run(arguments, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                            check=False, timeout=30)
    # Do not echo a process environment, private-key contents or raw diagnostics.
    require(result.returncode == 0, "Signing recovery command failed: " + Path(arguments[0]).name)
    return result.stdout


def certificate_sha256(path: Path) -> str:
    text = path.read_text(encoding="ascii")
    require(re.fullmatch(r"\s*-----BEGIN CERTIFICATE-----\r?\n[A-Za-z0-9+/=\r\n]+-----END CERTIFICATE-----\s*", text)
            is not None, "Signing recovery certificate must contain only one public PEM certificate")
    return hashlib.sha256(command(["openssl", "x509", "-in", str(path), "-outform", "DER"])).hexdigest()


def validate(root: Path, source_commit: str | None = None) -> dict:
    directory = root / DIRECTORY
    require(directory.is_dir() and not directory.is_symlink(), "Missing regular signing recovery directory")
    require({path.name for path in directory.iterdir()} == {*FILES, RECEIPT},
            "Signing recovery contains missing or unexpected files")
    for path in directory.iterdir():
        require(path.is_file() and not path.is_symlink() and path.resolve().is_relative_to(root.resolve())
                and 0 < path.stat().st_size <= 131_072, "Signing recovery path or file size is invalid")
    value = json.loads((directory / RECEIPT).read_text())
    require(isinstance(value, dict) and set(value) == {"schema", "source_commit", "key_alias", "password_policy",
            "qa_signer_sha256", "recovery_recipient_sha256", "private_key_recovery_tested", "files"}
            and value.get("schema") == SCHEMA
            and bool(re.fullmatch(r"[0-9a-f]{40}", str(value.get("source_commit", ""))))
            and value.get("key_alias") == "imperathen-qa"
            and value.get("password_policy") == "existing_snapshot_debug_password"
            and value.get("private_key_recovery_tested") is False,
            "Signing recovery identity or acceptance boundary differs")
    require(source_commit is None or value["source_commit"] == source_commit,
            "Signing recovery belongs to another product commit")
    records = value.get("files")
    require(isinstance(records, dict) and set(records) == set(FILES), "Signing recovery file manifest differs")
    for name in FILES:
        path = directory / name
        require(records[name] == {"bytes": path.stat().st_size, "sha256": sha256(path)},
                "Signing recovery bytes differ from their receipt: " + name)
    recipient = certificate_sha256(directory / "recovery-recipient-certificate.txt")
    signer = certificate_sha256(directory / "qa-signer-certificate.txt")
    require(recipient == RECIPIENT_SHA256 == value.get("recovery_recipient_sha256"),
            "Signing recovery recipient differs from the existing project certificate")
    require(signer == value.get("qa_signer_sha256"), "Signing recovery signer certificate differs")
    envelope = command(["openssl", "cms", "-cmsout", "-print", "-inform", "DER",
                        "-in", str(directory / "qa-keystore.cms")]).decode("ascii", errors="replace")
    require("contentType: id-smime-ct-authEnvelopedData" in envelope
            and "algorithm: aes-256-gcm" in envelope,
            "Signing recovery is not an authenticated AES-256-GCM CMS envelope")
    return value


def backup(root: Path, keystore: Path, keytool: Path, source_commit: str) -> dict:
    require(bool(re.fullmatch(r"[0-9a-f]{40}", source_commit)), "Expected an exact product commit")
    require(keystore.is_file() and not keystore.is_symlink()
            and not keystore.resolve().is_relative_to(root.resolve()),
            "Private QA keystore must remain outside product source")
    require(0 < keystore.stat().st_size <= 131_072, "Unexpected QA keystore size")
    require(os.environ.get("GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD") == "android",
            "Expected the existing isolated snapshot debug-password policy")
    recipient = root / RECIPIENT
    require(recipient.is_file() and not recipient.is_symlink()
            and certificate_sha256(recipient) == RECIPIENT_SHA256,
            "Existing project recovery certificate differs")
    directory = root / DIRECTORY
    require(not directory.exists() and not directory.is_symlink(), "Signing recovery output already exists")
    directory.mkdir(parents=True, mode=0o700)
    before = sha256(keystore)
    certificate = command([str(keytool), "-exportcert", "-rfc", "-keystore", str(keystore),
                           "-storepass:env", "GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD", "-alias", "imperathen-qa"])
    (directory / "qa-signer-certificate.txt").write_bytes(certificate)
    shutil.copyfile(recipient, directory / "recovery-recipient-certificate.txt")
    command(["openssl", "cms", "-encrypt", "-binary", "-aes-256-gcm", "-in", str(keystore),
             "-outform", "DER", "-out", str(directory / "qa-keystore.cms"), str(recipient)])
    require(sha256(keystore) == before, "QA keystore changed while preserving its encrypted backup")
    value = {"schema": SCHEMA, "source_commit": source_commit, "key_alias": "imperathen-qa",
             "password_policy": "existing_snapshot_debug_password",
             "qa_signer_sha256": certificate_sha256(directory / "qa-signer-certificate.txt"),
             "recovery_recipient_sha256": RECIPIENT_SHA256, "private_key_recovery_tested": False,
             "files": {name: {"bytes": (directory / name).stat().st_size, "sha256": sha256(directory / name)}
                       for name in FILES}}
    (directory / RECEIPT).write_text(json.dumps(value, indent=2) + "\n")
    return validate(root, source_commit)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--keystore", type=Path, required=True)
    parser.add_argument("--keytool", type=Path, required=True)
    parser.add_argument("--source-commit", required=True)
    args = parser.parse_args()
    result = backup(Path.cwd(), args.keystore, args.keytool, args.source_commit)
    print(json.dumps({"encrypted_backup_preserved": True, "source_commit": result["source_commit"],
                      "qa_signer_sha256": result["qa_signer_sha256"], "private_key_recovery_tested": False}))


if __name__ == "__main__":
    main()
