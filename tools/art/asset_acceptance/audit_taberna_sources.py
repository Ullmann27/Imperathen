#!/usr/bin/env python3
"""Bounded source-contract audit; real Godot compilation remains mandatory."""
from __future__ import annotations

import argparse
import ast
import hashlib
import json
from pathlib import Path
import re
from typing import Any

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
FORBIDDEN = re.compile(r"\b(?:Spatial|KinematicBody|KinematicBody2D|SkeletonIK3D|Pool\w+Array|yield)\b|\.instance\s*\(|^\s*(?:onready|export)\s+var\b|\bsetget\b", re.M)
AUTHORITIES = (
    "prototype/scripts/character_core/character_core.gd",
    "prototype/scenes/character_core/imperathen_character.tscn",
    "prototype/scripts/character_core/equipment_component.gd",
    "prototype/scripts/domain/melee/melee_core.gd",
    "prototype/scripts/world/camera_obstruction.gd",
)


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def audit() -> dict[str, Any]:
    errors: list[str] = []
    core = (REPO / AUTHORITIES[0]).read_text(encoding="utf-8")
    scene = (REPO / AUTHORITIES[1]).read_text(encoding="utf-8")
    methods = set(re.findall(r"^func (\w+)\(", core, re.M))
    signals = set(re.findall(r"^signal (\w+)\(", core, re.M))
    nodes: set[str] = set()
    for line in scene.splitlines():
        if not line.startswith("[node "):
            continue
        fields = dict(re.findall(r'(\w+)="([^"]+)"', line))
        if "parent" in fields:
            nodes.add(fields["name"] if fields["parent"] == "." else fields["parent"] + "/" + fields["name"])
    native = {"get_node", "get_node_or_null", "get_rid", "get", "free", "is_on_floor"}
    gd_files: list[dict[str, Any]] = []
    used_methods: set[str] = set()
    used_signals: set[str] = set()
    used_nodes: set[str] = set()
    for path in sorted((HERE / "taberna_review").glob("*.gd")):
        text = path.read_text(encoding="utf-8")
        relative = str(path.relative_to(REPO))
        code = "\n".join(line.split("#", 1)[0] for line in text.splitlines())
        if FORBIDDEN.search(code):
            errors.append(f"{relative}: legacy Godot API")
        if re.search(r"^\s*pass\s*$", code, re.M) or re.search(r"#\s*TODO\b", text, re.I):
            errors.append(f"{relative}: incomplete implementation marker")
        for match in re.finditer(r"\bvar\s+(\w+)\s*([^\n]*)", code):
            if not match.group(2).lstrip().startswith(":") or match.group(2).lstrip().startswith(":="):
                errors.append(f"{relative}: explicit variable type missing: {match.group(1)}")
        for match in re.finditer(r"\bfor\s+(\w+)([^\n]*?)\bin\b", code):
            if not re.fullmatch(r"\s*:\s*[\w\[\], ]+\s*", match.group(2)):
                errors.append(f"{relative}: explicit loop type missing: {match.group(1)}")
        declarations = list(re.finditer(r"\bfunc\s*(?:\w+\s*)?\(([^)]*)\)([^:\n]*)", code))
        for match in declarations:
            if not re.fullmatch(r"\s*->\s*[\w\[\], ]+\s*", match.group(2)):
                errors.append(f"{relative}: explicit return type missing")
            for parameter in filter(None, (p.strip() for p in match.group(1).split(","))):
                if not re.match(r"\w+\s*:\s*\w", parameter):
                    errors.append(f"{relative}: parameter type missing: {parameter}")
        for method in re.findall(r"\b(?:actor|_actor)\.(\w+)\(", code):
            used_methods.add(method)
            if method not in methods | native:
                errors.append(f"{relative}: method absent from actual CharacterCore/native allowlist: {method}")
        for signal in re.findall(r"\b(?:actor|_actor)\.(\w+)\.connect\(", code):
            used_signals.add(signal)
            if signal not in signals:
                errors.append(f"{relative}: signal absent from CharacterCore: {signal}")
        for node in re.findall(r'\b(?:actor|_actor)\.get_node(?:_or_null)?\("([^"]+)"\)', code):
            used_nodes.add(node)
            if node not in nodes:
                errors.append(f"{relative}: node absent from original character scene: {node}")
        gd_files.append({"path": relative, "sha256": digest(path), "typed_function_declarations": len(declarations)})
    python_files: list[dict[str, str]] = []
    for path in (Path(__file__), HERE / "run_taberna_review.py"):
        tree = ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
        for node in ast.walk(tree):
            if isinstance(node, ast.Pass):
                errors.append(f"{path.name}: empty Python implementation")
            if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)):
                args = node.args.posonlyargs + node.args.args + node.args.kwonlyargs
                if node.args.vararg is not None:
                    args.append(node.args.vararg)
                if node.args.kwarg is not None:
                    args.append(node.args.kwarg)
                if node.returns is None or any(argument.annotation is None for argument in args):
                    errors.append(f"{path.name}: Python function annotations missing: {node.name}")
        compile(tree, str(path), "exec")
        python_files.append({"path": str(path.relative_to(REPO)), "sha256": digest(path)})
    return {
        "status": "passed" if not errors else "failed", "errors": errors,
        "gd_files": gd_files, "python_files": python_files,
        "character_methods_used": sorted(used_methods), "character_signals_used": sorted(used_signals),
        "character_node_paths_used": sorted(used_nodes),
        "authority_sha256": {name: digest(REPO / name) for name in AUTHORITIES},
        "scope": "Explicit type declarations, forbidden legacy APIs, incomplete-body markers, literal CharacterCore methods/signals/node paths and Python AST",
        "limits": "This bounded source audit is not a GDScript compiler, proof of all dynamic paths, runtime physics test, GPU test or device test.",
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = audit()
    args.output.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"TABERNA_SOURCE_AUDIT_{result['status'].upper()} files={len(result['gd_files'])} errors={len(result['errors'])}")
    for error in result["errors"]:
        print(error)
    return 0 if result["status"] == "passed" else 1


if __name__ == "__main__":
    raise SystemExit(main())
