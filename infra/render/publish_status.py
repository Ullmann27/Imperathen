#!/usr/bin/env python3
"""Publish a bounded technical receipt; never expose APKs, logs or private inputs."""
import argparse
import json
from pathlib import Path
import re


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


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--result", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = public_status(json.loads(args.result.read_text()))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("x") as stream:
        json.dump(result, stream, indent=2)
        stream.write("\n")

