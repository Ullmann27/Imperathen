#!/usr/bin/env python3
"""Per-clip ledger of the Meshy animation library (assets/meshy/motions/catalog.json).

Every clip is counted exactly once as
  aktiv            referenced directly by game code or story data,
  aktiv_bewegungssatz  used through assets/meshy/motions/move_sets.json,
  aktiv_namensgleich   a single-word key that is also an internal action name,
  eingeplant       suitable; target state named, not yet triggered in game,
  zurueckgestellt  suitable only once a named game system exists,
  ungeeignet       concrete reason why it does not fit IMPERATHEN.

"aktiv" means a code path names the clip, not that a figure was seen
playing it in a rendered game; that acceptance stays separate.
Usage: python3 tools/art/meshy_clip_ledger.py [--check]
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
PROTOTYPE = ROOT / "prototype"
CATALOG = PROTOTYPE / "assets/meshy/motions/catalog.json"
MOVE_SETS = PROTOTYPE / "assets/meshy/motions/move_sets.json"
OUT_JSON = ROOT / "docs/20_meshy_assets/MESHY_CLIP_LEDGER.json"
OUT_MD = ROOT / "docs/20_meshy_assets/MESHY_CLIP_LEDGER.md"
SCAN_DIRS = ("scripts", "assets/story", "data", "missions")
# Files that merely enumerate every clip (per-figure ground offsets, the
# catalog itself) do not make a clip part of the game.
ENUMERATIONS = {"assets/meshy/characters/ground.json", "assets/meshy/motions/catalog.json",
                "assets/meshy/motions/bridges.json"}

MODERN = "Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend"
POP_DANCE = "Moderner Popkultur-Tanz, im römischen Setting unpassend"
MAGIC = "Zauber- oder Fantasygeste ohne historische Entsprechung"
STUNT = "Akrobatik- oder Showstunt ohne passende Spielsituation"
COMIC = "Comic- oder Horrorfigur (Zombie, Mumie, Pinguin), stilfremd"
FITNESS = "Modernes Fitnessgerät oder moderne Sportart"

# (regular expression on the clip key, reason). First match wins.
UNUSABLE = [
    (r"gun|rifle|pistol|shooting|run_and_shoot|side_shot|and_fire|reload|grenade|cowboy|electrocut|cannon", MODERN),
    (r"phone|texting|umbrella|walker_support|checkout_gesture|handbag|red_carpet|stage_walk|unicycle", MODERN),
    (r"^(?:all_night_dance|arm_circle_shuffle|bass_beats|boom_dance|bubble_dance|cardio_dance|cherish_pop_dance|"
     r"crystal_beads|denim_pop_dance|dont_you_dare|fast_lightning|funny_dancing_\d|gangnam_groove|hip_hop_dance.*|"
     r"jazz_danc|love_you_pop_dance|magic_genie|omg_groove|pod_baby_groove|pop_dance_lsa2|shake_it_off_dance|"
     r"superlove_pop_dance|ymca_dance|you_groove|breakdance_1990|step_hip_hop_dance|funky_walk|groovy_walk|indoor_swing|squat_stance|"
     r"jazz_hands|big_heart_gesture|thomas_flair_to_jump_up|hot_walk|flirty_strut|stylish_walk.*|cherish.*)$", POP_DANCE),
    (r"spell|mage_soell|charged_ground_slam", MAGIC),
    (r"^(?:backflip.*|handstand_flip|one_arm_handstand|wall_flip|wall_push_jump_and_flip|sprint_roll_and_flip|"
     r"360_power_spin_jump|ground_flip_and_sweep_up|jumping_head_scissor_takedown|rising_flying_kick|"
     r"flying_fist_kick|backflip_and_.*|rope_hang_backflip_to_crouch|diagonal_wall_run|leap_of_faith)$", STUNT),
    (r"zombie|mummy|penguin|frankenstein|(?:^|_)orc(?:_|$)", COMIC),
    (r"^(?:kettlebell_swing.*|golf_drive|bicycle_crunch|circle_crunch|sumo_high_pull|bicep_curl|burpee_exercise|"
     r"baseball_pitching)$", FITNESS),
]

LADDER = "Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang)"
PARKOUR = "Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt"
CRAWL = "Erst mit Schleich- oder Deckungssystem (Nachtwache, Kundschafter)"
DEFERRED = [
    (r"ladder|stair|climb|rope|wall_support|grab_wall|bar_hang|hang_and|fall_from_bar|grab_bar|"
     r"upside_down_rope|swing_on_rope|jump_and_hang|jump_down_from_wall|quad_(?:climb|jump)", LADDER),
    (r"parkour|vault|roll_behind_cover|jump_over_obstacle|dive_down_and_land|climb_attempt_and_fall|^fall_\d$|"
     r"^fall_down$|leap_right_and_catch|run_and_leap.*|jump_to_catch_and_fall|stand_on_pole_and_balance|tightrope", PARKOUR),
    (r"crouch_walk|cautious_crouch|crawl|prone_|sidelying_", CRAWL),
]

# Checked before every other rule: names that would otherwise match a broader
# pattern although the motion fits (a bow is drawn, not a gun; a skipping rope).
EARLY = [
    (r"archery|draw_and_shoot_from_back|draw_and_shoot_left|bow_aimed|bow_charge", "Bogen, Wurf, Ringen",
     "Jäger, Bogenschützen; Name nennt Schuss, Bogen vor Einsatz am Bild prüfen"),
    (r"^shot_and_|^shot_in_the_back|^gunshot_reaction$", "Getroffen werden, Stürzen, Sterben",
     "Pfeil- oder Speertreffer; Name nennt Schuss, Bewegung vor Einsatz am Bild prüfen"),
    (r"^jump_rope$|^kick_a_soccer_ball$|^indoor_play$", "Springen, Spielen, Übungen", "Kinderspiel (Seil, Ball)"),
    (r"^boxing_", "Kampf, Abwehr, Training", "Faustkampf (pugilatus) in Arena und Training"),
    (r"^burpee_exercise$", "Springen, Spielen, Übungen", "Rekruten im Training"),
    (r"^chest_pound_taunt$", "Gesten, Zuhören, Gefühle", "Arenakämpfer, Herausforderung"),
    (r"^rhythmic_dance$", "Feste und Tanz", "Dorffest; vor Einsatz am Bild prüfen, ob die Bewegung zeitlos wirkt"),
    (r"^sliding_rool$", "Laufen, Ansturm, Ausrutschen", "Ausrutschen auf nassem Boden"),
    (r"torch", "Ruheposen und Wachehalten", "Nachtwache mit Fackel"),
]

# (regular expression, German target state, figures/roles it suits).
STATES = [
    (r"turn", "Drehen auf der Stelle und im Gehen", "alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung"),
    (r"run_to_walk|sprint_and_sudden_stop|^step_back$|crouch_and_step_back", "Anlaufen, Abbremsen, Zurückweichen", "alle Menschen"),
    (r"sit|stand_up|kneel|walk_to_sit|step_to_sit|look_back_and_sit|spin_down_and_stand", "Hinsetzen, Aufstehen, Knien", "Familie, Dorfbewohner, Gäste der Taberna"),
    (r"sleep|doze|toss_and_turn|wake_up|lie_|lying|lie$|arise", "Liegen, Schlafen, Aufwachen", "Familie im Haus, Kranke, Wachablösung"),
    (r"carry|push_and_walk|push_forward|step_forward_and_push|crouch_and_push", "Tragen und Schieben", "Träger, Bauern, Baustelle, Wasserholen"),
    (r"pick|collect|pull_radish|reaping|hammer", "Aufheben, Ernten, Handwerk", "Bauern, Mutter, Schmied, Kinder"),
    (r"limp|injured|stumble|unsteady|elderly|head_hold_in_pain|hit_in_back|left_hand_bitten|groan|cough", "Verletzt, krank, alt oder betrunken", "Verwundete, Alte, Gäste der Taberna"),
    (r"hit|punch_reaction|slap|knock_down|fall|dying|dead|strangled|falling_down|behit|stand_dodge|sit_dodge|roll_dodge", "Getroffen werden, Stürzen, Sterben", "Kampffiguren und angegriffene Dorfbewohner"),
    (r"open_door", "Tür öffnen", "alle Menschen an Haustüren"),
    (r"drink", "Trinken", "Familie, Taberna"),
    (r"swim", "Schwimmen", "Fluss und Hafen"),
    (r"wave|bow|cheer|clap|victory|fist_pump|agree|shrug|gesture|talk|chat|discuss|listen|answering|finger_wag|"
     r"shout|call_gesture|scheming|headache|angry|stomp|motivational|tantrum|hand_on_hip|neck_slashing|"
     r"show_both_arm|happy|excited|hop_with|joyful|sway|half_squat|confused|mirror|dumbfounded|alert|look", "Gesten, Zuhören, Gefühle", "sprechende Figuren, Zuschauer der Arena, Familie"),
    (r"idle|breath|stance|combat_idel|crouchlookaroundbow|axe_breathe|torch_look|walk_slowly_and_look|walking_scan", "Ruheposen und Wachehalten", "alle Menschen; Wachen und Kämpfer"),
    (r"walk|strut|skip_forward|thoughtful|quick_walk", "Gehen in Varianten", "rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen"),
    (r"run|charge|sprint|slide|touch_and_run|hello_run|jump_run", "Laufen, Ansturm, Ausrutschen", "Kinder, Boten, Legionäre im Ansturm"),
    (r"archery|bow_aimed|draw_and_shoot_from_back|crouch_pull_and_throw|over_shoulder_throw|grip_and_throw_down|"
     r"crouch_charge_and_throw|throwing", "Bogen, Wurf, Ringen", "Jäger, Bogenschützen, Ringkampf in der Arena"),
    (r"punch|jab|hook|uppercut|kick|knee|elbow|sweep|counter|dodge_and_counter|combo|slash|chop|attack|thrust|"
     r"judgment|double_blade|block|parry|shield_push|spartan|kung_fu|strike|axe|sword|skill_\d|quick_step_and_spin_dodge|"
     r"step_step_turn_kick|large_step_then_high_kick|double_kick|horse_stance|lunge", "Kampf, Abwehr, Training", "Arena- und Kampffiguren, Legionstraining"),
    (r"jump|leap|squat|push_up|situps|jumping_jacks|exercise|jump_rope|indoor_play|punch_pose|victory_cheer", "Springen, Spielen, Übungen", "Kinder, Rekruten im Training"),
    (r"swing|catching", "Bewegung mit Gegenstand", "Arbeit und Spiel"),
]


def references() -> tuple[set[str], set[str], dict[str, list[str]]]:
    clips = json.loads(CATALOG.read_text(encoding="utf-8"))["clips"]
    texts = []
    for base in SCAN_DIRS:
        directory = PROTOTYPE / base
        if not directory.is_dir():
            continue
        for path in sorted(directory.rglob("*")):
            relative = path.relative_to(PROTOTYPE).as_posix()
            if path.suffix in (".gd", ".json", ".tres", ".tscn") and relative not in ENUMERATIONS:
                texts.append((relative, path.read_text(encoding="utf-8", errors="ignore")))
    move_sets = MOVE_SETS.read_text(encoding="utf-8")
    direct, by_set, where = set(), set(), {}
    for key in clips:
        pattern = re.compile(r"[\"'&]" + re.escape(key) + r"[\"']")
        hits = [relative for relative, text in texts if pattern.search(text)
                and relative != "assets/meshy/motions/move_sets.json"]
        if hits:
            direct.add(key)
            where[key] = hits
        elif pattern.search(move_sets):
            by_set.add(key)
            where[key] = ["assets/meshy/motions/move_sets.json"]
    return direct, by_set, where


def classify(key: str) -> tuple[str, str, str]:
    for pattern, state, figures in EARLY:
        if re.search(pattern, key):
            return "eingeplant", state, figures
    for pattern, reason in UNUSABLE:
        if re.search(pattern, key):
            return "ungeeignet", "", reason
    for pattern, reason in DEFERRED:
        if re.search(pattern, key):
            return "zurueckgestellt", "", reason
    for pattern, state, figures in STATES:
        if re.search(pattern, key):
            return "eingeplant", state, figures
    return "zu_sichten", "", "Keine Regel; einzeln sichten"


def build() -> dict:
    clips = json.loads(CATALOG.read_text(encoding="utf-8"))["clips"]
    direct, by_set, where = references()
    rows = []
    for key in sorted(clips):
        clip = clips[key]
        status, state, note = classify(key)
        if key in direct and "_" not in key:
            # A single word (attack, dead, alert, idle) is also an internal
            # action name; a match does not prove the library clip plays.
            status = "aktiv_namensgleich"
        elif key in direct:
            status = "aktiv"
        elif key in by_set:
            status = "aktiv_bewegungssatz"
        if status.startswith("aktiv"):
            # Keep the planned target state for the record when a rule names one.
            files = where[key]
            note = ", ".join(files[:3]) + (f" (+{len(files) - 3} weitere)" if len(files) > 3 else "")
        rows.append({"key": key, "name": clip.get("name", ""), "action_id": clip.get("action_id"),
                     "sub_category": clip.get("sub_category", ""), "seconds": clip.get("seconds"),
                     "loop": bool(clip.get("loop", False)), "status": status, "state": state, "note": note})
    counts = {}
    for row in rows:
        counts[row["status"]] = counts.get(row["status"], 0) + 1
    return {"schema": "imperathen.meshy-clip-ledger/v1", "source": "prototype/assets/meshy/motions/catalog.json",
            "total": len(rows), "counts": dict(sorted(counts.items())), "clips": rows}


def markdown(ledger: dict) -> str:
    labels = {"aktiv": "aktiv (Code)", "aktiv_bewegungssatz": "aktiv (Bewegungssatz)",
              "aktiv_namensgleich": "namensgleich im Code, Bibliotheksnutzung nicht belegt", "eingeplant": "eingeplant",
              "zurueckgestellt": "zurückgestellt", "ungeeignet": "ungeeignet", "zu_sichten": "zu sichten"}
    lines = ["# Meshy-Clipbibliothek: Hauptbuch", "",
             "Erzeugt von `tools/art/meshy_clip_ledger.py` aus `prototype/assets/meshy/motions/catalog.json`.",
             "„aktiv“ heißt: ein Codepfad nennt den Clip. Gesehen im gerenderten Spiel ist eine getrennte Abnahme.", "",
             f"Gesamt: {ledger['total']} Clips", ""]
    lines += ["| Status | Anzahl |", "|---|---|"]
    lines += [f"| {labels.get(k, k)} | {v} |" for k, v in ledger["counts"].items()]
    groups = {}
    for row in ledger["clips"]:
        groups.setdefault(row["status"], []).append(row)
    for status in ("aktiv", "aktiv_bewegungssatz", "aktiv_namensgleich", "eingeplant", "zurueckgestellt", "ungeeignet",
                   "zu_sichten"):
        rows = groups.get(status, [])
        if not rows:
            continue
        lines += ["", f"## {labels[status]} ({len(rows)})", "", "| Clip | Gruppe | Sek. | Zielzustand | Beleg / Grund |", "|---|---|---|---|---|"]
        for row in rows:
            lines.append(f"| `{row['key']}` | {row['sub_category']} | {row['seconds']:.1f} | {row['state']} | {row['note']} |")
    return "\n".join(lines) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="fail when the committed ledger is stale")
    args = parser.parse_args()
    ledger = build()
    data = json.dumps(ledger, ensure_ascii=False, indent=1) + "\n"
    text = markdown(ledger)
    if ledger["counts"].get("zu_sichten"):
        print("MESHY_CLIP_LEDGER_UNCLASSIFIED " + str(ledger["counts"]["zu_sichten"]), file=sys.stderr)
        return 1
    if args.check:
        if OUT_JSON.read_text(encoding="utf-8") != data or OUT_MD.read_text(encoding="utf-8") != text:
            print("MESHY_CLIP_LEDGER_STALE", file=sys.stderr)
            return 1
    else:
        OUT_JSON.write_text(data, encoding="utf-8")
        OUT_MD.write_text(text, encoding="utf-8")
    print("MESHY_CLIP_LEDGER " + json.dumps(ledger["counts"], ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
