#!/usr/bin/env python3
"""Compare public Git refs and optionally copy safe upstream updates to GitLab."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

UPSTREAM = "https://github.com/Ullmann27/Imperathen.git"
DOWNSTREAM = "https://gitlab.com/Ullmann27/Imperathen.git"
PUSH_URL = "git@gitlab.com:Ullmann27/Imperathen.git"
OPS_REF = "refs/heads/ops/gitlab-sync-20261128"
KNOWN_HOST = "gitlab.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAfuCHKVTjquxvt6CM6tdG4SLp1Btn/nOeHHE5UOzRdf"

def git(*args, cwd=None, env=None, capture=True):
    return subprocess.run(
        ["git", *args], cwd=cwd, env=env, check=True, text=True,
        stdout=subprocess.PIPE if capture else None,
    ).stdout

def refs(url):
    result = {}
    for line in git("ls-remote", "--refs", "--heads", "--tags", url).splitlines():
        sha, ref = line.split("\t", 1)
        if not ref.startswith(("refs/heads/", "refs/tags/")):
            raise RuntimeError("Unexpected ref: " + ref)
        if len(sha) != 40 or any(c not in "0123456789abcdef" for c in sha):
            raise RuntimeError("Unexpected object ID: " + sha)
        if ref in result:
            raise RuntimeError("Duplicate ref: " + ref)
        result[ref] = sha
    if not result:
        raise RuntimeError("Remote returned no refs: " + url)
    return result

def report(source, target):
    missing = sorted(source.keys() - target.keys())
    changed = sorted(ref for ref in source.keys() & target.keys() if source[ref] != target[ref])
    extra = sorted(target.keys() - source.keys() - {OPS_REF})
    print(f"GitHub refs: {len(source)}; GitLab refs: {len(target)}", flush=True)
    for label, entries in (("MISSING", missing), ("CHANGED", changed), ("GITLAB_ONLY", extra)):
        print(f"{label}: {len(entries)}", flush=True)
        for ref in entries:
            print(f"  {ref} github={source.get(ref, '-')} gitlab={target.get(ref, '-')}", flush=True)
    return missing, changed

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    source, target = refs(UPSTREAM), refs(DOWNSTREAM)
    missing, changed = report(source, target)
    if not args.apply:
        return 0
    if os.environ.get("CI_PROJECT_ID") != "89577832" or os.environ.get("CI_COMMIT_REF_PROTECTED") != "true" or os.environ.get("CI_COMMIT_BRANCH") != OPS_REF.removeprefix("refs/heads/"):
        raise RuntimeError("Writes require the protected IMPERATHEN operations branch")
    conflicts = [ref for ref in changed if ref.startswith("refs/tags/") or ref == OPS_REF]
    updates = [ref for ref in missing + changed if ref not in conflicts and ref != OPS_REF]
    if not updates:
        return 1 if conflicts else 0
    key_path = os.environ.get("IMPERATHEN_SYNC_DEPLOY_KEY")
    if not key_path or not Path(key_path).is_file():
        raise RuntimeError("Protected file variable IMPERATHEN_SYNC_DEPLOY_KEY is not configured")
    with tempfile.TemporaryDirectory(prefix="imperathen-sync-") as directory:
        root = Path(directory)
        key = root / "key"
        known_hosts = root / "known_hosts"
        shutil.copyfile(key_path, key)
        key.chmod(0o600)
        known_hosts.write_text(KNOWN_HOST + "\n", encoding="utf-8")
        repo = root / "repo.git"
        git("init", "--bare", str(repo), capture=False)
        # Fetch only refs which need updating; never execute upstream content.
        git("fetch", "--no-tags", UPSTREAM, *(f"{ref}:{ref}" for ref in updates), cwd=repo, capture=False)
        for ref in updates:
            if git("rev-parse", "--verify", ref, cwd=repo).strip() != source[ref]:
                raise RuntimeError("Upstream changed during fetch; retry: " + ref)
        env = os.environ.copy()
        env["GIT_SSH_COMMAND"] = (
            f"ssh -F /dev/null -i {key} -o IdentitiesOnly=yes -o BatchMode=yes "
            f"-o StrictHostKeyChecking=yes -o UserKnownHostsFile={known_hosts}"
        )
        # No --force, --mirror, or deletions. The server rejects non-fast-forward branches.
        try:
            git("push", "--porcelain", PUSH_URL, *(f"{ref}:{ref}" for ref in updates), cwd=repo, env=env, capture=False)
        except subprocess.CalledProcessError:
            print("Push rejected or incomplete; checking actual state.", flush=True)
        missing_after, changed_after = report(refs(UPSTREAM), refs(DOWNSTREAM))
        return 1 if missing_after or changed_after or conflicts else 0

if __name__ == "__main__":
    raise SystemExit(main())
