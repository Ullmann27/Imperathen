#!/usr/bin/env python3
"""Read-only diff audit: actual Python compilation and lexical Godot contracts.

Never executes changed Python/GDScript. Dynamic references remain unresolved.
Native contracts may be supplied by the actual dump_godot_contracts.gd process.
"""
from __future__ import annotations

import argparse
import ast
from dataclasses import dataclass, field
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys
import tokenize
from typing import Any

SOURCE_SUFFIXES = {".gd", ".tscn", ".py"}
AUTHORITY_FILES = (
    "prototype/scripts/character_core/character_core.gd",
    "prototype/scripts/character_core/equipment_component.gd",
    "prototype/scripts/domain/melee/melee_core.gd",
)
AUTHORITY_SCENES = (
    "prototype/scenes/character_core/imperathen_character.tscn",
    "prototype/scenes/character_core/equipment_character.tscn",
)
LEGACY_NAMES = {"Spatial", "KinematicBody", "KinematicBody2D", "MeshInstance", "SpatialMaterial",
                "Reference", "PoolByteArray", "PoolIntArray", "PoolRealArray", "PoolStringArray",
                "PoolVector2Array", "PoolVector3Array", "PoolColorArray", "RayCast",
                "NavigationMeshInstance", "SkeletonIK3D"}
MARKER = re.compile(r"\bTODO\b", re.I)


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def git(root: Path, *args: str, allowed: tuple[int, ...] = (0,)) -> str:
    result = subprocess.run(["git", "--no-replace-objects", "-C", str(root), *args],
                            capture_output=True, text=True, encoding="utf-8", errors="surrogateescape", timeout=60)
    if result.returncode not in allowed:
        raise RuntimeError("Git inspection failed: " + result.stderr.strip())
    return result.stdout


@dataclass(frozen=True)
class Token:
    value: str
    kind: str
    line: int
    start: int
    end: int


def lex(source: str) -> tuple[list[Token], list[Token]]:
    tokens: list[Token] = []
    comments: list[Token] = []
    cursor, line = 0, 1
    while cursor < len(source):
        start, first_line = cursor, line
        char = source[cursor]
        if char.isspace():
            line += char == "\n"
            cursor += 1
            continue
        if char == "#":
            end = source.find("\n", cursor)
            cursor = len(source) if end < 0 else end
            comments.append(Token(source[start:cursor], "comment", first_line, start, cursor))
            continue
        if char in {"'", '"'}:
            quote = char * 3 if source.startswith(char * 3, cursor) else char
            cursor += len(quote)
            closed = False
            while cursor < len(source):
                if source[cursor] == "\\":
                    cursor += 2
                elif source.startswith(quote, cursor):
                    cursor += len(quote)
                    closed = True
                    break
                else:
                    cursor += 1
            text = source[start:cursor]
            line += text.count("\n")
            tokens.append(Token(text, "string" if closed else "unclosed_string", first_line, start, cursor))
            continue
        if char.isalpha() or char == "_":
            cursor += 1
            while cursor < len(source) and (source[cursor].isalnum() or source[cursor] == "_"):
                cursor += 1
            kind = "identifier"
        else:
            cursor += 2 if source[start:start + 2] in {"->", ":="} else 1
            kind = "symbol"
        tokens.append(Token(source[start:cursor], kind, first_line, start, cursor))
    return tokens, comments


def literal(parts: list[Token]) -> str | None:
    if len(parts) == 2 and parts[0].value in {"&", "^"}:
        parts = parts[1:]
    if len(parts) != 1 or parts[0].kind != "string":
        return None
    try:
        value = ast.literal_eval(parts[0].value)
    except (SyntaxError, ValueError):
        return None
    return value if isinstance(value, str) else None


def closing(tokens: list[Token], start: int) -> int | None:
    pairs = {"(": ")", "[": "]", "{": "}"}
    stack: list[str] = []
    for index in range(start, len(tokens)):
        token = tokens[index]
        if token.kind == "string":
            continue
        if token.value in pairs:
            stack.append(pairs[token.value])
        elif token.value in pairs.values():
            if not stack or token.value != stack.pop():
                return None
            if not stack:
                return index
    return None


def arguments(tokens: list[Token]) -> list[list[Token]]:
    if not tokens:
        return []
    result: list[list[Token]] = [[]]
    depth = 0
    for token in tokens:
        if token.kind != "string":
            depth += int(token.value in {"(", "[", "{"}) - int(token.value in {")", "]", "}"})
        if token.value == "," and depth == 0:
            result.append([])
        else:
            result[-1].append(token)
    return result[:-1] if not result[-1] else result


def leading(source: str, position: int) -> str:
    return source[source.rfind("\n", 0, position) + 1:position]


@dataclass
class Function:
    name: str
    start: int
    end: int
    line: int
    parameters: list[list[Token]]
    return_type: list[Token]
    body: list[Token]
    text: str
    top_level: bool


def functions(source: str, tokens: list[Token]) -> list[Function]:
    found: list[Function] = []
    for index, token in enumerate(tokens):
        if token.value != "func" or token.kind != "identifier":
            continue
        cursor = index + 1
        name = tokens[cursor].value if cursor < len(tokens) else ""
        if name != "(":
            cursor += 1
        else:
            name = "<lambda>"
        if cursor >= len(tokens) or tokens[cursor].value != "(":
            continue
        end = closing(tokens, cursor)
        if end is None:
            continue
        after, return_type = end + 1, []
        if after < len(tokens) and tokens[after].value == "->":
            after += 1
            while after < len(tokens) and tokens[after].value != ":":
                return_type.append(tokens[after])
                after += 1
        if after >= len(tokens) or tokens[after].value != ":":
            continue
        prefix = leading(source, token.start)
        indent = len(re.match(r"[ \t]*", prefix).group().expandtabs(4))
        last = after + 1
        while last < len(tokens):
            candidate = tokens[last]
            if candidate.line > tokens[after].line and len(leading(source, candidate.start).expandtabs(4)) <= indent:
                break
            last += 1
        finish = tokens[last].start if last < len(tokens) else len(source)
        found.append(Function(name, token.start, finish, token.line, arguments(tokens[cursor + 1:end]),
                              return_type, tokens[after + 1:last], source[token.start:finish].strip(),
                              indent == 0 and prefix.strip() in {"", "static"} and name != "<lambda>"))
    return found


@dataclass
class Contract:
    name: str
    source: str
    inherits: str = ""
    signals: set[str] = field(default_factory=set)
    methods: set[str] = field(default_factory=set)


def script_contract(source: str, label: str) -> Contract:
    tokens, _ = lex(source)
    name, inherits = label, ""
    signals: set[str] = set()
    for index, token in enumerate(tokens[:-1]):
        if leading(source, token.start) != "":
            continue
        if token.value == "class_name":
            name = tokens[index + 1].value
        elif token.value == "extends":
            inherits = tokens[index + 1].value
        elif token.value == "signal":
            signals.add(tokens[index + 1].value)
    methods = {entry.name for entry in functions(source, tokens) if entry.top_level}
    return Contract(name, label, inherits, signals, methods)


@dataclass
class Scene:
    path: str
    nodes: set[str] = field(default_factory=lambda: {"."})
    types: dict[str, str] = field(default_factory=dict)
    scripts: dict[str, str] = field(default_factory=dict)
    imported: set[str] = field(default_factory=set)
    errors: list[tuple[int, str]] = field(default_factory=list)
    connections: list[tuple[int, dict[str, str]]] = field(default_factory=list)


def node_path(base: str, path: str) -> str | None:
    if path.startswith("/") or "%" in path or ":" in path:
        return None
    parts: list[str] = []
    for part in (PurePosixPath(base) / path).parts:
        if part == ".":
            continue
        if part == "..":
            if not parts:
                return None
            parts.pop()
        else:
            parts.append(part)
    return "/".join(parts) or "."


class Contracts:
    def __init__(self, root: Path, engine_api: Path | None = None) -> None:
        self.root = root
        self.hashes: dict[str, str] = {}
        self.classes: dict[str, Contract] = {}
        self.scripts: dict[str, Contract] = {}
        self.scenes: dict[str, Scene] = {}
        self.api_version: dict[str, Any] | None = None
        self.native_complete = False
        if engine_api is not None:
            data = json.loads(engine_api.read_text())
            self.native_complete = data.get("metadata_source") == "ClassDB"
            self.api_version = data.get("header", {})
            self.hashes[engine_api.relative_to(root).as_posix()] = digest(engine_api)
            for value in data["classes"]:
                self.classes[value["name"]] = Contract(value["name"], "engine_api:" + value["name"], value.get("inherits", ""),
                    {item["name"] for item in value.get("signals", [])}, {item["name"] for item in value.get("methods", [])})
        for path in AUTHORITY_FILES:
            self.load_script(path)
        for path in AUTHORITY_SCENES:
            self.load_scene(path)

    def read(self, relative: str) -> str:
        path = (self.root / relative).resolve(strict=True)
        if not path.is_relative_to(self.root):
            raise ValueError("Contract leaves repository: " + relative)
        self.hashes[relative] = digest(path)
        return path.read_text(encoding="utf-8")

    def resource(self, value: str) -> str | None:
        if not value.startswith("res://"):
            return None
        path = (self.root / "prototype" / value[6:]).resolve()
        return path.relative_to(self.root).as_posix() if path.is_relative_to(self.root / "prototype") else None

    def load_script(self, path: str) -> Contract:
        if path not in self.scripts:
            contract = script_contract(self.read(path), path)
            self.scripts[path] = contract
            if contract.name != path:
                self.classes[contract.name] = contract
        return self.scripts[path]

    def members(self, contract: Contract, member: str, seen: set[str] | None = None) -> tuple[set[str], bool]:
        visited = set() if seen is None else seen
        values = set(getattr(contract, member))
        if contract.name in visited:
            return values, False
        visited.add(contract.name)
        if not contract.inherits:
            return values, self.native_complete
        parent = self.classes.get(contract.inherits)
        if parent is None:
            return values, False
        inherited, complete = self.members(parent, member, visited)
        return values | inherited, complete

    def load_scene(self, path: str) -> Scene:
        if path in self.scenes:
            return self.scenes[path]
        scene = Scene(path)
        self.scenes[path] = scene
        resources: dict[str, str] = {}
        current = "."
        for number, line in enumerate(self.read(path).splitlines(), 1):
            section = re.match(r"^\[(\w+)\s*(.*?)\]\s*$", line)
            if section:
                kind, data = section.groups()
                attrs = {key: json.loads(value) for key, value in re.findall(r'(\w+)=("(?:[^"\\]|\\.)*")', data)}
                if kind == "ext_resource":
                    relative = self.resource(attrs.get("path", ""))
                    if relative is not None:
                        resources[attrs.get("id", "")] = relative
                        if not (self.root / relative).is_file():
                            scene.errors.append((number, "Missing external resource: " + relative))
                elif kind == "node":
                    parent = attrs.get("parent")
                    current = "." if parent is None else node_path(parent, attrs.get("name", ""))
                    if current is None:
                        scene.errors.append((number, "Escaping serialized parent"))
                        current = "."
                        continue
                    scene.nodes.add(current)
                    if "type" in attrs:
                        scene.types[current] = attrs["type"]
                        if attrs["type"] in LEGACY_NAMES:
                            scene.errors.append((number, "Legacy node type: " + attrs["type"]))
                    instance = re.search(r'instance=ExtResource\("([^\"]+)"\)', data)
                    if instance:
                        target = resources.get(instance[1])
                        if target and target.endswith(".tscn") and (self.root / target).is_file():
                            inherited = self.load_scene(target)
                            for child in inherited.nodes:
                                combined = node_path(current, child)
                                if combined is not None:
                                    scene.nodes.add(combined)
                                    if child in inherited.types:
                                        scene.types[combined] = inherited.types[child]
                                    if child in inherited.scripts:
                                        scene.scripts[combined] = inherited.scripts[child]
                            for child in inherited.imported:
                                combined = node_path(current, child)
                                if combined is not None:
                                    scene.imported.add(combined)
                        else:
                            scene.imported.add(current)
                elif kind == "connection":
                    scene.connections.append((number, attrs))
            else:
                match = re.match(r'^script\s*=\s*ExtResource\("([^\"]+)"\)', line)
                if match:
                    if match[1] in resources:
                        scene.scripts[current] = resources[match[1]]
                    else:
                        scene.errors.append((number, "Missing script resource ID: " + match[1]))
        for child in scene.nodes - {"."}:
            parent = str(PurePosixPath(child).parent)
            if parent not in scene.nodes:
                scene.errors.append((1, "Serialized parent is absent: " + parent))
        return scene

    def node_contract(self, scene: Scene, path: str) -> Contract | None:
        script = scene.scripts.get(path)
        return self.load_script(script) if script and (self.root / script).is_file() else self.classes.get(scene.types.get(path, ""))


class Audit:
    def __init__(self, contracts: Contracts) -> None:
        self.contracts = contracts
        self.findings: list[dict[str, Any]] = []
        self.proofs: list[dict[str, Any]] = []
        self.files: list[dict[str, Any]] = []

    def finding(self, path: str, line: int, code: str, message: str, severity: str = "error") -> None:
        self.findings.append(dict(path=path, line=line, code=code, severity=severity, message=message))

    def proof(self, path: str, line: int, kind: str, target: str, source: str) -> None:
        self.proofs.append(dict(path=path, line=line, kind=kind, target=target, source=source))

    def python(self, path: str, source: str) -> None:
        try:
            tree = ast.parse(source, filename=path)
            compile(tree, path, "exec", dont_inherit=True)
        except (SyntaxError, ValueError) as error:
            self.finding(path, getattr(error, "lineno", 1) or 1, "PYTHON_COMPILE", str(error))
            return
        for node in ast.walk(tree):
            if isinstance(node, ast.Pass):
                self.finding(path, node.lineno, "EMPTY_PASS", "Executable pass statement")
            elif isinstance(node, ast.Expr) and isinstance(node.value, ast.Constant) and node.value.value is Ellipsis:
                self.finding(path, node.lineno, "EMPTY_ELLIPSIS", "Executable ellipsis placeholder")
            elif isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)):
                if not any(not (isinstance(item, ast.Expr) and isinstance(item.value, ast.Constant) and isinstance(item.value.value, str)) for item in node.body):
                    self.finding(path, node.lineno, "EMPTY_FUNCTION", "Docstring-only function")
            elif isinstance(node, ast.Raise):
                raised = node.exc.func if isinstance(node.exc, ast.Call) else node.exc
                if isinstance(raised, ast.Name) and raised.id == "NotImplementedError":
                    self.finding(path, node.lineno, "UNIMPLEMENTED_RAISE", "Unimplemented function")
        for token in tokenize.generate_tokens(io.StringIO(source).readline):
            if token.type == tokenize.COMMENT and MARKER.search(token.string):
                self.finding(path, token.start[0], "UNFINISHED_COMMENT", "Unfinished-work source comment")
        self.proof(path, 1, "python_ast_and_compile", path, "Python " + sys.version.split()[0])

    def member(self, path: str, token: Token, contract: Contract | None, member: str, name: str) -> None:
        if contract is None:
            self.finding(path, token.line, "UNRESOLVED_RECEIVER", "Cannot prove receiver for " + name, "unresolved")
            return
        names, complete = self.contracts.members(contract, member)
        if name in names:
            self.proof(path, token.line, member, name, contract.source)
        elif complete:
            self.finding(path, token.line, "UNKNOWN_" + member.upper(), name + " is absent from " + contract.name + " and inspected inheritance")
        else:
            self.finding(path, token.line, "UNRESOLVED_INHERITANCE", name + " is undeclared; native metadata is incomplete", "unresolved")

    def scene_path(self, path: str, token: Token, context: tuple[Scene, str] | None, value: str | None) -> None:
        if value is None or context is None:
            self.finding(path, token.line, "UNRESOLVED_NODE_PATH", "Dynamic path or unknown receiver scene", "unresolved")
            return
        scene, base = context
        target = node_path(base, value)
        if target is None:
            self.finding(path, token.line, "UNRESOLVED_NODE_PATH", "Absolute, unique-name or subresource path needs runtime resolution", "unresolved")
        elif target in scene.nodes:
            self.proof(path, token.line, "serialized_node", target, scene.path)
        elif any(prefix == "." or target.startswith(prefix + "/") for prefix in scene.imported):
            self.finding(path, token.line, "UNRESOLVED_IMPORTED_SUBTREE", "Imported descendants require actual engine inspection: " + target, "unresolved")
        else:
            self.finding(path, token.line, "MISSING_NODE", target + " is absent from " + scene.path)

    def gdscript(self, path: str, source: str, old_source: str) -> None:
        tokens, comments = lex(source)
        parsed = functions(source, tokens)
        old_tokens, _ = lex(old_source)
        unchanged = {entry.text for entry in functions(old_source, old_tokens)}
        for comment in comments:
            if MARKER.search(comment.value):
                self.finding(path, comment.line, "UNFINISHED_COMMENT", "Unfinished-work source comment")
        for index, token in enumerate(tokens):
            if token.kind == "unclosed_string":
                self.finding(path, token.line, "UNCLOSED_LITERAL", "Unterminated string")
            if token.kind == "identifier" and token.value in LEGACY_NAMES:
                self.finding(path, token.line, "LEGACY_GODOT_API", "Legacy/prohibited API: " + token.value)
            if token.kind == "identifier" and token.value == "pass":
                self.finding(path, token.line, "EMPTY_PASS", "Executable pass statement")
            if token.kind == "identifier" and token.value in {"yield", "export", "onready", "tool"} and not (index and tokens[index - 1].value == "@"):
                self.finding(path, token.line, "LEGACY_GODOT_SYNTAX", "Godot 3 syntax candidate: " + token.value)
            if token.value == "instance" and index and tokens[index - 1].value == "." and index + 1 < len(tokens) and tokens[index + 1].value == "(":
                self.finding(path, token.line, "LEGACY_GODOT_API", "PackedScene.instance() candidate")
        for function in parsed:
            if function.text in unchanged:
                continue
            for parameter in function.parameters:
                head = parameter[:next((i for i, part in enumerate(parameter) if part.value in {"=", ":="}), len(parameter))]
                colon = next((i for i, part in enumerate(head) if part.value == ":"), -1)
                if colon < 1 or colon + 1 >= len(head):
                    self.finding(path, function.line, "UNTYPED_PARAMETER", "New/modified parameter lacks explicit type: " + function.name)
            if not function.return_type:
                self.finding(path, function.line, "UNTYPED_RETURN", "New/modified return type missing: " + function.name)
            if not any(token.kind != "string" for token in function.body):
                self.finding(path, function.line, "EMPTY_FUNCTION", "GDScript function lacks executable body: " + function.name)
        self.references(path, source, tokens, parsed)

    def references(self, path: str, source: str, tokens: list[Token], parsed: list[Function]) -> None:
        own = script_contract(source, path)
        aliases: list[tuple[str, Contract, int]] = []
        scene_aliases: list[tuple[str, Scene, int]] = []
        declarations: list[tuple[str, str, int]] = []
        scene_variables: list[tuple[str, Scene, int]] = []

        def scope(position: int) -> Function | None:
            candidates = [entry for entry in parsed if entry.start <= position < entry.end]
            return max(candidates, key=lambda entry: entry.start) if candidates else None

        def outer_context(position: int) -> bool:
            current = scope(position)
            if current is not None:
                return current.top_level
            # Nested-class initializers and ambiguous multiline expressions
            # have no fully resolved lexical owner in this bounded audit.
            return len(re.match(r"[ \t]*", leading(source, position)).group()) == 0

        def visible(position: int, at: int) -> bool:
            if not outer_context(at):
                return False
            declared = scope(position)
            current = scope(at)
            if declared is not None:
                return declared is current and position <= at
            # A field outside a function can still belong to a nested class.
            # Only actual column-zero declarations belong to the outer script.
            prefix = leading(source, position)
            return len(re.match(r"[ \t]*", prefix).group()) == 0 and position <= at

        for index, token in enumerate(tokens[:-2]):
            if token.value not in {"var", "const"}:
                continue
            name = tokens[index + 1].value
            end = next((i for i in range(index + 2, len(tokens)) if tokens[i].line > token.line), len(tokens))
            parts = tokens[index + 2:end]
            if len(parts) > 1 and parts[0].value == ":":
                declarations.append((name, parts[1].value, token.start))
            assign = next((i for i, part in enumerate(parts) if part.value in {"=", ":="}), None)
            if assign is None:
                continue
            expression = parts[assign + 1:]
            if len(expression) >= 4 and expression[0].value in {"preload", "load"} and expression[1].value == "(":
                value = literal(expression[2:-1])
                relative = self.contracts.resource(value or "")
                if relative and (self.contracts.root / relative).is_file():
                    if relative.endswith(".gd"):
                        aliases.append((name, self.contracts.load_script(relative), token.start))
                    elif relative.endswith(".tscn"):
                        scene_aliases.append((name, self.contracts.load_scene(relative), token.start))
            elif len(expression) >= 3 and expression[1].value == "." and expression[2].value == "instantiate":
                matching = [scene for alias, scene, position in scene_aliases if alias == expression[0].value and visible(position, token.start)]
                if len({scene.path for scene in matching}) == 1:
                    scene_variables.append((name, matching[0], token.start))
        self_scenes = [(scene, node) for scene in self.contracts.scenes.values() for node, script in scene.scripts.items() if script == path]

        def owner(name: str, token: Token) -> Contract | None:
            if not outer_context(token.start):
                return None
            current = scope(token.start)
            if name == "self":
                return own if current is None or current.top_level else None
            matching = [contract for alias, contract, position in aliases if alias == name and visible(position, token.start)]
            if len({contract.source for contract in matching}) == 1:
                return matching[0]
            if name in self.contracts.classes:
                return self.contracts.classes[name]
            types = {kind for variable, kind, position in declarations if variable == name and visible(position, token.start)}
            if current:
                for parameter in current.parameters:
                    if len(parameter) >= 3 and parameter[0].value == name and parameter[1].value == ":":
                        types.add(parameter[2].value)
            return self.contracts.classes.get(next(iter(types))) if len(types) == 1 else None

        def scene_for(name: str, token: Token) -> tuple[Scene, str] | None:
            if not outer_context(token.start):
                return None
            if name == "self":
                current = scope(token.start)
                return self_scenes[0] if len(self_scenes) == 1 and (current is None or current.top_level) else None
            candidates = [scene for variable, scene, position in scene_variables if variable == name and visible(position, token.start)]
            return (candidates[0], ".") if len({scene.path for scene in candidates}) == 1 else None

        handled_signals: set[int] = set()
        for index, token in enumerate(tokens):
            if index + 5 < len(tokens) and token.kind == "identifier" and tokens[index + 1].value == "." and tokens[index + 3].value == "." and tokens[index + 4].value in {"connect", "disconnect", "emit", "is_connected"} and tokens[index + 5].value == "(":
                self.member(path, token, owner(token.value, token), "signals", tokens[index + 2].value)
                handled_signals.add(index + 4)
        for index, token in enumerate(tokens):
            if index + 1 < len(tokens) and tokens[index + 1].value == "(":
                end = closing(tokens, index + 1)
                parts = arguments(tokens[index + 2:end]) if end is not None else []
                value = literal(parts[0]) if parts else None
                receiver = tokens[index - 2].value if index >= 2 and tokens[index - 1].value == "." else "self"
                if token.value in {"load", "preload"} and value and value.startswith("res://"):
                    relative = self.contracts.resource(value)
                    if relative is None or not (self.contracts.root / relative).is_file():
                        self.finding(path, token.line, "MISSING_RESOURCE", "Absent literal resource: " + value)
                    else:
                        self.proof(path, token.line, "literal_resource", relative, relative)
                elif token.value in {"get_node", "get_node_or_null", "has_node"}:
                    self.scene_path(path, token, scene_for(receiver, token), value)
                elif token.value in {"connect", "disconnect", "emit_signal", "is_connected", "emit"} and index not in handled_signals:
                    contract = owner(receiver, token)
                    if token.value == "emit" and receiver != "self":
                        self.member(path, token, owner("self", token), "signals", receiver)
                    elif value is not None:
                        self.member(path, token, contract, "signals", value)
                    elif receiver in own.signals:
                        self.member(path, token, owner("self", token), "signals", receiver)
                    else:
                        self.finding(path, token.line, "UNRESOLVED_SIGNAL", "Dynamic signal name or receiver requires runtime resolution", "unresolved")
            if token.value == "$" or (token.value == "%" and (index == 0 or tokens[index - 1].value in {"=", ":=", "(", "[", ",", ":", "return", "await"})):
                end = index + 1
                while end < len(tokens) and tokens[end].line == token.line and (tokens[end].kind in {"identifier", "string"} or tokens[end].value == "/"):
                    end += 1
                parts = tokens[index + 1:end]
                value = literal(parts) if parts and parts[0].kind == "string" else "".join(part.value for part in parts)
                self.scene_path(path, token, scene_for("self", token), value if token.value == "$" else "%" + str(value))
            if index + 3 < len(tokens) and tokens[index + 1].value == "." and tokens[index + 2].kind == "identifier" and tokens[index + 3].value == "(":
                contract = owner(token.value, token)
                if contract and not contract.source.startswith("engine_api:"):
                    self.member(path, token, contract, "methods", tokens[index + 2].value)
                elif contract is None and any(name == token.value for name, _value, _position in declarations + aliases):
                    self.finding(path, token.line, "UNRESOLVED_RECEIVER", "Receiver declaration is ambiguous or outside the current lexical scope", "unresolved")

    def tscn(self, path: str, source: str) -> None:
        _, comments = lex(source)
        for comment in comments:
            if MARKER.search(comment.value):
                self.finding(path, comment.line, "UNFINISHED_COMMENT", "Unfinished-work scene comment")
        scene = self.contracts.load_scene(path)
        for number, message in scene.errors:
            self.finding(path, number, "SCENE_CONTRACT", message)
        for number, item in scene.connections:
            token = Token("connection", "identifier", number, 0, 0)
            for key in ("from", "to"):
                self.scene_path(path, token, (scene, "."), item.get(key))
            self.member(path, token, self.contracts.node_contract(scene, node_path(".", item.get("from", "")) or ""), "signals", item.get("signal", ""))
            self.member(path, token, self.contracts.node_contract(scene, node_path(".", item.get("to", "")) or ""), "methods", item.get("method", ""))

    def check_file(self, relative: str, old_source: str = "") -> None:
        path = (self.contracts.root / relative).resolve(strict=True)
        if not path.is_relative_to(self.contracts.root):
            raise ValueError("Changed source leaves repository: " + relative)
        source, before = path.read_text(encoding="utf-8"), len(self.findings)
        if path.suffix == ".py":
            self.python(relative, source)
        elif path.suffix == ".gd":
            self.gdscript(relative, source, old_source)
        elif path.suffix == ".tscn":
            self.tscn(relative, source)
        self.files.append(dict(path=relative, sha256=digest(path), language=path.suffix[1:], findings=len(self.findings) - before))


def inspect_diff(root: Path, base: str, engine_api: Path | None) -> dict[str, Any]:
    revision = git(root, "rev-parse", "--verify", "--end-of-options", base + "^{commit}").strip()
    changed = git(root, "diff", "--name-only", "-z", "--diff-filter=ACMRT", revision, "--").split("\0")
    untracked = git(root, "ls-files", "--others", "--exclude-standard", "-z").split("\0")
    selected = sorted({name for name in changed + untracked if name and Path(name).suffix in SOURCE_SUFFIXES})
    contracts = Contracts(root, engine_api)
    audit = Audit(contracts)
    for relative in selected:
        audit.check_file(relative, git(root, "show", revision + ":" + relative, allowed=(0, 128)))
    intact = all(digest(root / entry["path"]) == entry["sha256"] for entry in audit.files)
    intact = intact and all(digest(root / name) == expected for name, expected in contracts.hashes.items())
    errors = [entry for entry in audit.findings if entry["severity"] == "error"]
    return dict(schema_version=1, base_commit=revision, head_commit=git(root, "rev-parse", "HEAD").strip(),
                scope="Git base-to-working-tree diff plus nonignored untracked .gd/.tscn/.py files",
                passed=not errors and intact, source_files_unchanged=intact, checked_files=audit.files,
                findings=audit.findings, static_proofs=audit.proofs, contracts_sha256=contracts.hashes,
                engine_api_header=contracts.api_version, python_compiler=sys.version,
                godot_compilation="NOT_PERFORMED_BY_THIS_AUDIT", error_count=len(errors),
                unresolved_count=sum(entry["severity"] == "unresolved" for entry in audit.findings),
                limitations=["Lexical GDScript/TSCN checks do not compile or execute Godot code.",
                             "Dynamic paths, imported subtrees, nested-class receivers and ambiguous provenance remain unresolved.",
                             "Source declarations are not guarantees about live instances.",
                             "Native inheritance requires actual ClassDB metadata.",
                             "Actual Godot import/physics/render gates remain separate mandatory evidence."])


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--base", required=True)
    parser.add_argument("--engine-api", type=Path)
    parser.add_argument("--report", required=True, type=Path)
    args = parser.parse_args()
    root, output = args.root.resolve(strict=True), args.report.resolve()
    if not output.is_relative_to(root) or output.exists():
        parser.error("report must be a new file inside this repository workspace")
    api = args.engine_api.resolve(strict=True) if args.engine_api else None
    if api is not None and not api.is_relative_to(root):
        parser.error("native metadata must be inside this repository workspace")
    report = inspect_diff(root, args.base, api)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"SOURCE_DIFF_AUDIT {'PASS' if report['passed'] else 'FAIL'} files={len(report['checked_files'])} errors={report['error_count']} unresolved={report['unresolved_count']}")
    print("Godot compilation: not performed here; actual engine gates remain required.")
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
