#!/usr/bin/env python3
"""Audit or fast-forward development refs from GitHub to GitLab without deletion.

Normal invocation only reads the remotes. --apply is an explicit Git write and
requires an already configured credential helper. It never creates credentials,
changes project permissions, force-pushes, updates main, or discards divergence.
Git tree identity is recorded separately from binary/LFS materialization proof.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from typing import Callable
from urllib.parse import urlsplit
import uuid

SHA = re.compile(r"[0-9a-f]{40}\Z")
GITHUB = "https://github.com/Ullmann27/Imperathen.git"
GITLAB = "https://gitlab.com/Ullmann27/Imperathen.git"


def git(root: Path, *args: str) -> str:
    result = subprocess.run(["git", "-C", str(root), *args], capture_output=True,
                            text=True, timeout=600,
                            env={**os.environ, "GIT_TERMINAL_PROMPT": "0"})
    if result.returncode:
        # Never reproduce arbitrary credential-helper output in a public report.
        raise RuntimeError(f"git {args[0]} failed (exit {result.returncode}); inspect the local Git transport")
    return result.stdout


def validate_url(value: str, host: str) -> None:
    parsed = urlsplit(value)
    if (parsed.scheme != "https" or parsed.hostname != host or parsed.username
            or parsed.password or parsed.query or parsed.fragment
            or parsed.path != "/Ullmann27/Imperathen.git"):
        raise ValueError("Only the configured credential-free IMPERATHEN HTTPS URL is permitted")


def heads(root: Path, url: str) -> dict[str, str]:
    result: dict[str, str] = {}
    for line in git(root, "ls-remote", "--heads", url).splitlines():
        oid, ref = line.split("\t", 1)
        if not SHA.fullmatch(oid) or not ref.startswith("refs/heads/"):
            raise ValueError("Invalid remote reference advertisement")
        name = ref[len("refs/heads/"):]
        if name in result:
            raise ValueError("Duplicate remote branch")
        result[name] = oid
    if not result:
        raise ValueError("Remote has no development references")
    return result


def plan(source: dict[str, str], target: dict[str, str],
         ancestor: Callable[[str, str], bool]) -> list[dict]:
    rows = []
    for name in sorted(source.keys() | target.keys()):
        src, dst = source.get(name), target.get(name)
        if src == dst:
            status = "identical"
        elif src is None:
            status = "gitlab_only_preserved"
        elif name == "main":
            status = "main_requires_separate_authorization"
        elif dst is None:
            status = "create_missing"
        elif ancestor(dst, src):
            status = "fast_forward"
        elif ancestor(src, dst):
            status = "gitlab_ahead_preserved"
        else:
            status = "diverged_preserved"
        rows.append({"branch": name, "github": src, "gitlab": dst, "status": status})
    return rows


def push_arguments(rows: list[dict], url: str) -> list[str]:
    refs = []
    for row in rows:
        if row["status"] in {"create_missing", "fast_forward"}:
            if row["branch"] == "main" or not SHA.fullmatch(row["github"]):
                raise ValueError("Unsafe synchronization entry")
            refs.append(row["github"] + ":refs/heads/" + row["branch"])
    return ["push", "--atomic", "--porcelain", url, *refs]


def unchanged(expected: dict[str, str], observed: dict[str, str], platform: str) -> None:
    if observed != expected:
        raise ValueError(platform + " references changed after planning; recompute the audit")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    root = args.root.resolve()
    validate_url(GITHUB, "github.com")
    validate_url(GITLAB, "gitlab.com")
    report = {"schema_version": 1, "observed_at": datetime.now(timezone.utc).isoformat(),
              "github": GITHUB, "gitlab": GITLAB, "applied": False,
              "release_approved": False, "asset_materialization_verified": False}
    args.report.parent.mkdir(parents=True, exist_ok=True)
    try:
        source, target = heads(root, GITHUB), heads(root, GITLAB)
        namespace = "refs/sync-audit/" + uuid.uuid4().hex
        for label, url in (("github", GITHUB), ("gitlab", GITLAB)):
            git(root, "fetch", "--quiet", "--filter=blob:none", "--no-tags", url,
                "refs/heads/*:" + namespace + "/" + label + "/*")

        def ancestor(older: str, newer: str) -> bool:
            result = subprocess.run(["git", "-C", str(root), "merge-base", "--is-ancestor", older, newer],
                                    capture_output=True, timeout=60)
            if result.returncode not in (0, 1):
                raise ValueError("Incomplete commit ancestry; synchronization is blocked")
            return result.returncode == 0

        rows = plan(source, target, ancestor)
        trees = {oid: git(root, "rev-parse", oid + "^{tree}").strip()
                 for oid in set(source.values()) | set(target.values())}
        for row in rows:
            row["github_tree"] = trees.get(row["github"])
            row["gitlab_tree"] = trees.get(row["gitlab"])
            row["trees_identical"] = bool(row["github"] and row["gitlab"]
                                            and row["github_tree"] == row["gitlab_tree"])
        report.update({"github_branch_count": len(source), "gitlab_branch_count": len(target),
                       "branches": rows})
        if args.apply:
            # A second advertisement protects work that arrived during analysis.
            unchanged(source, heads(root, GITHUB), "GitHub")
            unchanged(target, heads(root, GITLAB), "GitLab")
            candidates = [row for row in rows if row["status"] in {"create_missing", "fast_forward"}]
            if candidates:
                # No ref deletion, '+' refspec, --force or --mirror is generated.
                # A non-fast-forward race also fails at the receiving server.
                git(root, *push_arguments(candidates, GITLAB))
            after = heads(root, GITLAB)
            for row in candidates:
                if after.get(row["branch"]) != row["github"]:
                    raise ValueError("GitLab readback differs from the synchronized source")
            for name, oid in target.items():
                if name not in {row["branch"] for row in candidates} and after.get(name) != oid:
                    raise ValueError("A preserved GitLab branch changed; inspect concurrent work")
            report["applied"] = True
            report["transferred_branch_count"] = len(candidates)
            report["gitlab_after"] = after
        report["status"] = "applied" if args.apply else "audited"
        return 0
    except (ValueError, RuntimeError, OSError, subprocess.TimeoutExpired) as error:
        report["status"] = "blocked"
        report["error"] = str(error)
        return 1
    finally:
        args.report.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(json.dumps({key: value for key, value in report.items()
                          if key not in {"branches", "gitlab_after"}}, indent=2))


if __name__ == "__main__":
    raise SystemExit(main())
