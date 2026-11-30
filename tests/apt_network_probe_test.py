"""Real Bash/DEB byte guards with explicitly simulated APT transport.

These tests make no network request and cannot establish an authentic Ubuntu
signature or an available mirror. The separately manual GitLab job does that.
"""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

import yaml


ROOT = Path(__file__).resolve().parents[1]
CONFIG = yaml.safe_load((ROOT / ".gitlab/ci/apt-network-probe.yml").read_text())
SCRIPT = CONFIG["apt-network-probe"]["script"][0]
FUNCTION = SCRIPT[SCRIPT.index("probe_route() {"):SCRIPT.index("export -f probe_route")]
PACKAGES = (("libraw1394-11", "2.1.2-2build3"),
            ("libavc1394-0", "0.5.4-5build3"),
            ("libunibreak5", "5.1-2build1"))

FAKE_APT = r'''#!/usr/bin/python3
import hashlib, json, os, shutil, sys
from pathlib import Path
args=sys.argv[1:]
opts=dict(args[i+1].split("=",1) for i,x in enumerate(args[:-1]) if x=="-o")
for key,value in {
    "APT::Get::AllowUnauthenticated":"false",
    "Acquire::AllowInsecureRepositories":"false",
    "Acquire::AllowDowngradeToInsecureRepositories":"false",
    "Acquire::Check-Date":"true", "Acquire::Check-Valid-Until":"true",
    "Acquire::https::Verify-Peer":"true", "Acquire::https::Verify-Host":"true",
    "Acquire::Retries":"1", "Acquire::http::Timeout":"20",
}.items():
    if opts.get(key)!=value: raise SystemExit("Fixture detected changed trust/timeout contract")
records=json.loads(Path(os.environ["FIXTURE_METADATA"]).read_text())
mode=os.environ.get("FIXTURE_MODE","valid")
if Path(sys.argv[0]).name=="apt-get":
    if "update" in args:
        if "--error-on=any" not in args: raise SystemExit("Missing strict update")
        if mode=="signature_failure":
            print("SIMULATED signature error; no actual Ubuntu signature was checked")
            raise SystemExit(100)
        for suite in ("noble","noble-updates","noble-backports","noble-security"):
            (Path(opts["Dir::State::lists"])/("fixture_dists_"+suite+"_InRelease")).write_text(
                "UNSIGNED LOCAL TEST FIXTURE\nOrigin: Fixture\nSuite: "+suite+"\n")
    elif "download" in args:
        requested=args[args.index("download")+1:]
        if len(requested)!=3: raise SystemExit("Wrong fixture package count")
        for index,(package,record) in enumerate(records.items()):
            if mode=="missing_download" and index==0: continue
            target=Path(record["path"]).name
            shutil.copyfile(record["path"],target)
            if mode=="altered_bytes" and index==0:
                with open(target,"ab") as out: out.write(b"tampered")
        if mode=="keyring_mutation":
            Path(os.environ["IMPERATHEN_APT_KEYRING"]).write_text("changed fixture keyring")
    else: raise SystemExit("Fixture forbids any APT operation except update/download")
else:
    if "policy" in args:
        print("Simulated policy; not an Ubuntu repository result")
    elif "show" in args:
        package=args[-1].split(":",1)[0]
        r=records[package]
        size=r["bytes"]+(1 if mode=="incorrect_size" else 0)
        row="Package: %s\nVersion: %s\nArchitecture: amd64\nSize: %s\nFilename: pool/fixture/%s\n"%(package,r["version"],size,Path(r["path"]).name)
        if mode!="missing_hash": row+="SHA256: "+r["sha256"]+"\n"
        print(row)
        if mode=="ambiguous_metadata": print(row.replace("Size: "+str(size),"Size: "+str(size+1)))
    else: raise SystemExit("Unexpected fixture cache query")
'''


class AptNetworkProbeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.shared = tempfile.TemporaryDirectory(prefix="imperathen-apt-probe-tests-")
        base = Path(cls.shared.name)
        cls.records = {}
        for package, version in PACKAGES:
            source = base / package
            (source / "DEBIAN").mkdir(parents=True)
            (source / "DEBIAN/control").write_text(
                f"Package: {package}\nVersion: {version}\nArchitecture: amd64\n"
                "Maintainer: Fixture <fixture@example.invalid>\n"
                "Description: Local diagnostic unit fixture, not an Ubuntu package\n")
            (source / "fixture.txt").write_text("Not a remotely authenticated package: " + package)
            deb = base / f"{package}_{version}_amd64.deb"
            subprocess.run(["dpkg-deb", "--build", "--root-owner-group", str(source), str(deb)],
                           check=True, capture_output=True)
            payload = deb.read_bytes()
            cls.records[package] = {"version": version, "path": str(deb), "bytes": len(payload),
                                    "sha256": hashlib.sha256(payload).hexdigest()}
        cls.metadata = base / "metadata.json"
        cls.metadata.write_text(json.dumps(cls.records))

    @classmethod
    def tearDownClass(cls):
        cls.shared.cleanup()

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="imperathen-apt-probe-case-")
        self.addCleanup(self.temporary.cleanup)
        self.base = Path(self.temporary.name)
        self.work = self.base / "work"
        self.work.mkdir()
        self.artifacts = self.base / "artifacts"
        self.artifacts.mkdir()
        self.keyring = self.base / "fixture-public-keyring.gpg"
        self.keyring.write_bytes(b"Not an Ubuntu trust anchor; local test fixture only.")
        (self.artifacts / "keyring-before.sha256").write_text(
            hashlib.sha256(self.keyring.read_bytes()).hexdigest() + "  " + str(self.keyring) + "\n")
        binaries = self.base / "bin"
        binaries.mkdir()
        for name in ("apt-get", "apt-cache"):
            path = binaries / name
            path.write_text(FAKE_APT)
            path.chmod(0o755)
        # No OS ownership changes are needed for this simulated downloader.
        (binaries / "chown").write_text("#!/bin/sh\nexit 0\n")
        (binaries / "chown").chmod(0o755)
        self.environment = dict(os.environ, PATH=str(binaries) + os.pathsep + os.environ["PATH"],
                                IMPERATHEN_APT_WORK_ROOT=str(self.work),
                                IMPERATHEN_APT_ARTIFACTS=str(self.artifacts),
                                IMPERATHEN_APT_KEYRING=str(self.keyring),
                                FIXTURE_METADATA=str(self.metadata))

    def route(self, mode="valid", route="azure"):
        environment = dict(self.environment, FIXTURE_MODE=mode)
        return subprocess.run(["bash", "-c", FUNCTION + '\nprobe_route "$1"\n', "fixture", route],
                              env=environment, text=True, capture_output=True, timeout=20)

    def test_job_is_manual_and_has_no_product_or_bootstrap_dependency(self):
        root = yaml.safe_load((ROOT / ".gitlab-ci.yml").read_text())
        self.assertEqual(root, {"include": [{"local": ".gitlab/ci/apt-network-probe.yml"}]})
        self.assertEqual(set(CONFIG), {"workflow", "stages", "apt-network-probe"})
        job = CONFIG["apt-network-probe"]
        for field in ("needs", "dependencies", "before_script", "after_script"):
            self.assertEqual(job[field], [])
        self.assertEqual(job["variables"]["GIT_STRATEGY"], "none")
        self.assertEqual(job["retry"], 0)
        self.assertEqual(job["rules"], [{"when": "manual", "allow_failure": True}])
        self.assertEqual(job["image"], "ubuntu:24.04@sha256:562111b88caa79c71391c0c4d3c2114a7d5c35915c20561fd893cb1e07929e6b")
        self.assertIn('"web" || $CI_PIPELINE_SOURCE == "api"', CONFIG["workflow"]["rules"][0]["if"])
        result = subprocess.run(["bash", "-n"], input=SCRIPT, text=True, capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_actual_deb_bytes_and_headers_match_fixture_metadata(self):
        result = self.route()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        evidence = self.artifacts / "azure"
        rows = (evidence / "package-proof.tsv").read_text().splitlines()
        self.assertEqual(len(rows), 4)
        for row in rows[1:]:
            fields = row.split("\t")
            self.assertEqual(fields[3], fields[4])
            self.assertEqual(fields[5], fields[6])
            self.assertEqual(fields[5], self.records[fields[0]]["sha256"])
        self.assertEqual(len(list(evidence.glob("*-InRelease"))), 4)
        self.assertEqual((evidence / "phase.txt").read_text(), "verified\n")
        self.assertFalse(list(self.artifacts.rglob("*.deb")))

    def test_both_fixed_routes_preserve_suites_components_and_keyring(self):
        for route in ("original", "azure"):
            with self.subTest(route=route):
                result = self.route(route=route)
                self.assertEqual(result.returncode, 0, result.stderr)
                sources = (self.artifacts / route / "ubuntu.sources").read_text()
                self.assertEqual(sources.count("Signed-By: " + str(self.keyring)), 2)
                self.assertIn("Suites: noble noble-updates noble-backports", sources)
                self.assertIn("Suites: noble-security", sources)
                self.assertEqual(sources.count("Components: main restricted universe multiverse"), 2)
                hosts = ("archive.ubuntu.com", "security.ubuntu.com") if route == "original" else ("azure.archive.ubuntu.com",) * 2
                for host in hosts:
                    self.assertIn("URIs: http://" + host + "/ubuntu/", sources)

    def test_failed_signature_update_stops_before_metadata_and_download(self):
        result = self.route("signature_failure")
        self.assertEqual(result.returncode, 100, result.stderr)
        evidence = self.artifacts / "azure"
        self.assertEqual((evidence / "phase.txt").read_text(), "signed_update\n")
        self.assertFalse((evidence / "apt-download.log").exists())
        self.assertFalse((evidence / "package-proof.tsv").exists())

    def test_untrusted_or_ambiguous_metadata_never_reaches_download(self):
        for mode in ("missing_hash", "ambiguous_metadata"):
            with self.subTest(mode=mode):
                result = self.route(mode, route="azure" if mode == "missing_hash" else "original")
                self.assertNotEqual(result.returncode, 0)
                route = "azure" if mode == "missing_hash" else "original"
                self.assertFalse((self.artifacts / route / "apt-download.log").exists())

    def test_corrupt_or_incomplete_download_cannot_be_verified(self):
        for mode in ("altered_bytes", "incorrect_size", "missing_download"):
            with self.subTest(mode=mode), tempfile.TemporaryDirectory(dir=self.base) as extra:
                environment = dict(self.environment, IMPERATHEN_APT_WORK_ROOT=extra, FIXTURE_MODE=mode)
                result = subprocess.run(["bash", "-c", FUNCTION + '\nprobe_route azure\n'],
                                        env=environment, text=True, capture_output=True, timeout=20)
                self.assertNotEqual(result.returncode, 0)
                self.assertNotEqual((self.artifacts / "azure/phase.txt").read_text(), "verified\n")

    def test_no_automatic_third_route(self):
        result = self.route(route="unreviewed")
        self.assertEqual(result.returncode, 2)
        self.assertEqual(list(self.work.iterdir()), [])
        self.assertEqual([x.name for x in self.artifacts.iterdir()], ["keyring-before.sha256"])

    def test_changed_keyring_blocks_an_otherwise_matching_download(self):
        result = self.route("keyring_mutation")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual((self.artifacts / "azure/phase.txt").read_text(), "keyring_immutability\n")


if __name__ == "__main__":
    unittest.main()
