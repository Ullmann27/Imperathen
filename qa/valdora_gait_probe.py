"""Supplemental A/B proof. Reuse models, project imports and tools from the 45-group job."""
import hashlib
import html
import io
import json
import os
import re
import subprocess
import sys
import tempfile
import zipfile
from http.cookiejar import CookieJar
from pathlib import Path
from urllib.parse import urlencode, urlsplit
from urllib.request import HTTPCookieProcessor, Request, build_opener

PAGE = "https://quaternius.itch.io/universal-animation-library"
ARCHIVE_HASH = "cc73fc4e495b82958207316596317a3f40b9fa38065bde1027937452da537724"
ARCHIVE_BYTES = 15904933
HTTP = build_opener(HTTPCookieProcessor(CookieJar()))


def download(url, max_bytes, form=None, referer=PAGE):
    if urlsplit(url).scheme != "https":
        raise ValueError("An HTTPS source is required")
    request = Request(url, data=urlencode(form).encode() if form is not None else None,
                      headers={"Referer": referer, "User-Agent": "Mozilla/5.0"})
    with HTTP.open(request, timeout=30) as response:
        payload = response.read(max_bytes + 1)
    if len(payload) > max_bytes:
        raise ValueError("Source exceeded its size limit")
    return payload


def page_token(page):
    match = re.search(r'<meta name="csrf_token" value="([^"]+)', page)
    if not match:
        raise ValueError("The free download page has changed")
    return html.unescape(match[1])


def free_standard_edition():
    first = download(PAGE, 2000000).decode()
    url = json.loads(download(PAGE + "/download_url", 16000, {"csrf_token": page_token(first)}))["url"]
    if urlsplit(url).hostname != "quaternius.itch.io":
        raise ValueError("Unrecognised free download page")
    choice = download(url, 2000000).decode()
    options = re.findall(r'data-upload_id="(\d+)"[^>]*>Download</a>.*?<strong title="([^"]+)"', choice, flags=re.S)
    matches = [ident for ident, title in options if title == "Universal Animation Library[Standard].zip"]
    if len(matches) != 1:
        raise ValueError("Missing or ambiguous free Standard edition")
    file_info = json.loads(download(PAGE + "/file/" + matches[0], 16000, {"csrf_token": page_token(choice)}, url))
    payload = download(file_info["url"], ARCHIVE_BYTES, referer=url)
    if len(payload) != ARCHIVE_BYTES or hashlib.sha256(payload).hexdigest() != ARCHIVE_HASH:
        raise ValueError("Quaternius Standard archive digest or size mismatch")
    return payload


def run(cmd, env, log, cwd):
    with log.open("wb") as stream:
        completed = subprocess.run(cmd, env=env, cwd=cwd, stdout=stream, stderr=subprocess.STDOUT, timeout=300)
    if completed.returncode:
        raise RuntimeError(f"{log.stem} failed with status {completed.returncode}")


def main():
    controller = Path(os.environ["CI_PROJECT_DIR"])
    source = controller / "canonical-product"
    evidence = controller / "evidence/valdora-gait"
    evidence.mkdir(parents=True, exist_ok=True)
    godot = controller / "pinned-tools/engine/godot"
    project = source / "prototype"
    actors = {"marcus": project / "assets/characters/marcus_quality_0.glb",
              "boy": project / "assets/characters/hero_meshy_italia_civil_0.glb"}
    receipt = {"source_commit": os.environ["SOURCE_SHA"], "source_tree": os.environ["SOURCE_TREE"],
               "supplemental": True, "apk_approval": False, "status": "incomplete"}
    try:
        for target, expected in (("HEAD", receipt["source_commit"]), ("HEAD^{tree}", receipt["source_tree"])):
            observed = subprocess.check_output(["git", "-C", str(source), "rev-parse", target], text=True).strip()
            if observed != expected:
                raise RuntimeError("The independently materialised source differs from its pin")
        if not godot.is_file() or not all(p.is_file() for p in actors.values()):
            raise RuntimeError("The canonical build did not stage the two original models and Godot")
        with tempfile.TemporaryDirectory(prefix="valdora-gait-") as raw:
            tmp = Path(raw)
            archive = zipfile.ZipFile(io.BytesIO(free_standard_edition()))
            for name in ("UAL1_Standard.glb", "UAL1_Standard_RM.glb"):
                member = "Universal Animation Library[Standard]/Unreal-Godot/" + name
                (tmp/name).write_bytes(archive.read(member))
            env = dict(os.environ, IMPERATHEN_ISOLATED_TEST="1", IMPERATHEN_REQUIRE_MARCUS="1",
                       OPENBLAS_NUM_THREADS="2", OMP_NUM_THREADS="2")
            for tag in ("DATA", "CONFIG", "CACHE"):
                (tmp/tag).mkdir()
                env["XDG_"+tag+"_HOME"] = str(tmp/tag)
            for actor, target in actors.items():
                run([sys.executable, "-B", "tools/characters/fit_quaternius_gaits.py", "--source",
                     str(tmp/"UAL1_Standard.glb"), "--target", str(target), "--output", str(tmp/(actor+".json"))],
                    env, evidence/(actor+"-fit.log"), source)
            for variant in ("A", "B"):
                cmd = [str(godot), "--headless", "--path", str(project), "--fixed-fps", "60", "--script",
                       "res://tests/valdora_gait_comparison.gd", "--", "--variant="+variant, "--output="+str(evidence/(variant+".json"))]
                if variant == "B":
                    cmd += ["--baseline="+str(evidence/"A.json"),
                            "--marcus-profile="+str(tmp/"marcus.json"), "--boy-profile="+str(tmp/"boy.json")]
                run(cmd, env, evidence/(variant+".log"), source)
                checked = json.loads((evidence/(variant+".json")).read_bytes())
                if checked.get("variant") != variant or checked.get("failures") != []:
                    raise RuntimeError("Native A/B receipt did not validate")
                applied = checked.get("comparison", {})
                if variant == "A" and applied:
                    raise RuntimeError("The production baseline unexpectedly applied comparison data")
                if variant == "B":
                    if set(applied) != set(actors):
                        raise RuntimeError("Both original rigs must apply independent profiles")
                    digests = {}
                    for actor, original in actors.items():
                        track = (tmp / (actor+".json")).read_bytes()
                        profile = json.loads(track)
                        digests[actor] = hashlib.sha256(track).hexdigest()
                        if profile.get("target_sha256") != hashlib.sha256(original.read_bytes()).hexdigest() or applied[actor] != {"applied":True,"track_sha256":digests[actor]}:
                            raise RuntimeError("Native receipt did not apply the profile fitted to "+actor)
                    if len(set(digests.values())) != len(actors):
                        raise RuntimeError("The two comparison profiles must differ")
                    receipt["applied_profiles"] = digests
            receipt.update(status="native_comparison_recorded", archive_sha256=ARCHIVE_HASH)
    except Exception as error:
        receipt.update(status="blocked", failure_class=type(error).__name__)
        if isinstance(error,(RuntimeError, ValueError)) and "http" not in str(error).lower():
            receipt["detail"] = str(error)
    (evidence/"status.json").write_text(json.dumps(receipt, indent=2)+"\n")
    print("VALDORA_SUPPLEMENTAL", receipt["status"])
    return 0 if receipt["status"] == "native_comparison_recorded" else 1


if __name__ == "__main__":
    raise SystemExit(main())
