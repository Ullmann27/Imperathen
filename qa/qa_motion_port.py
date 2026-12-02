"""Bind the unchanged arena motion assertions to the isolated QA menu."""
from __future__ import annotations

from hashlib import sha256
from pathlib import Path


EXACT_PRODUCTION_TEST = "f825474b440f9628c0d8546e57f89308bdc9b874e2141b5964f68f036b9c81e2"


def make_qa_motion_test(source: Path, destination: Path) -> None:
    original = source.read_bytes()
    if sha256(original).hexdigest() != EXACT_PRODUCTION_TEST:
        raise ValueError("Pinned arena motion test changed. Review QA menu adaptation first.")
    text = original.decode("utf-8")
    replacements = {
        'game = load("res://main.tscn").instantiate()': 'game = load("res://arena_qa.tscn").instantiate()',
        '\tgame.ui.action_requested.emit("intro_finished", {})\n\tawait process_frame\n\tvar before: Dictionary = game.model.data.duplicate(true)\n\tvar menu: Button = game.ui.find_child("MarcusArena", true, false)': '\tvar before := DirAccess.get_files_at("user://")\n\tvar menu: Button = game.start_button',
        '\tarena = game._marcus_arena': '\tarena = game.arena',
        'game.screen == "marcus_arena"': 'not game.menu.is_visible_in_tree()',
        'game.screen == "menu"': 'game.menu.is_visible_in_tree()',
        'menu = game.ui.find_child("MarcusArena", true, false)': 'menu = game.start_button',
        'before == game.model.data and not FileAccess.file_exists(game.SAVE_PATH)': 'before == DirAccess.get_files_at("user://") and not FileAccess.file_exists("user://imperathen_campaign.json")',
        '"native_arena_touch"': '"native_arena_qa_touch"',
        '"MARCUS_ARENA_NATIVE "': '"MARCUS_ARENA_QA_NATIVE "',
    }
    for anchor, replacement in replacements.items():
        count = 2 if anchor == '\tarena = game._marcus_arena' else 1
        if text.count(anchor) != count:
            raise ValueError(f"Arena menu adaptation anchor changed: {anchor}")
        text = text.replace(anchor, replacement)
    if text.count('\n\t_check(') != original.count(b'\n\t_check('):
        raise ValueError("Arena assertion count changed")
    destination.write_text(text, encoding="utf-8")
