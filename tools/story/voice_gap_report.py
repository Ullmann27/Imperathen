"""Voice coverage of authored Band 1 mission texts (read-only report).

Matches every spoken text in prototype/assets/story/missions/band1/*.json
against prototype/assets/audio/voice/manifest.json exactly like
scripts/audio/voice_lines.gd: sha256(text)[:16] plus speaker id.
Usage: python tools/story/voice_gap_report.py [--markdown OUT] [--json OUT]
"""
import argparse
import hashlib
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MISSIONS = ROOT / "prototype/assets/story/missions/band1"
MANIFEST = ROOT / "prototype/assets/audio/voice/manifest.json"
ALIASES = {"chronik": "narrator", "wachmann": "severus"}
WAITING = "wartet auf Entscheidung Heinz"
NARRATION = {"", "narrator", "player", "chronik"}


def key(text):
    return hashlib.sha256(text.encode("utf-8")).hexdigest()[:16]


def speaker(label):
    label = (label or "").strip().lower()
    return ALIASES.get(label, label)


def authored_texts():
    """Yield (mission, location, speaker_id, text) for NPC-spoken texts."""
    for path in sorted(MISSIONS.glob("I-*.json")):
        doc = json.loads(path.read_text(encoding="utf-8"))
        mission = doc.get("mission", path.stem)
        for step in doc.get("steps", []):
            if step.get("npc") and step.get("text"):
                yield mission, f"steps/{step['id']}/text", speaker(step["npc"]), step["text"]
            if step.get("result"):
                yield mission, f"steps/{step['id']}/result", "narrator", step["result"]
        slice_doc = doc.get("slice", {}) or {}
        for step_id, step in (slice_doc.get("steps", {}) or {}).items():
            if isinstance(step, dict) and step.get("npc") and step.get("text"):
                yield mission, f"slice/steps/{step_id}/text", speaker(step["npc"]), step["text"]
        for line_id, line in (slice_doc.get("lines", {}) or {}).items():
            if isinstance(line, dict) and line.get("text"):
                yield mission, f"slice/lines/{line_id}", speaker(line.get("speaker_id")), line["text"]
        for who, text in (slice_doc.get("contact_lines", {}) or {}).items():
            if text:
                yield mission, f"slice/contact_lines/{who}", speaker(who), text


def prologue_texts():
    """I-00 lines live in scripts/story/opening_story.gd (historical_prologue)."""
    source = (ROOT / "prototype/scripts/story/opening_story.gd").read_text(encoding="utf-8")
    body = source[source.find("static func historical_prologue"):source.find("static func childhood")]
    for match in re.finditer(r'_beat\("(i00_[a-z]+)","[a-z_]+","([A-Za-z]+)",[^\n]*\n\s*"([^"]+)"', body):
        yield "I-00", f"opening_story.gd/{match.group(1)}", speaker(match.group(2)), match.group(3)


def report():
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    recorded = {}
    for line in manifest["lines"]:
        recorded.setdefault((line["text_key"], speaker(line["speaker_id"])), []).append(line)
    covered, gaps, bound = [], [], {}
    for mission, where, who, text in list(authored_texts()) + list(prologue_texts()):
        hits = recorded.get((key(text), who), [])
        for hit in hits:
            bound.setdefault(hit["line_id"], []).append(f"{mission}/{where}")
        if who in NARRATION:
            continue
        entry = {"mission": mission, "where": where, "speaker_id": who, "text": text,
                 "line_ids": [hit["line_id"] for hit in hits]}
        (covered if hits else gaps).append(entry)
    authored_ids = set()
    for mission, where, _who, _text in authored_texts():
        parts = where.split("/")
        authored_ids.add(f"{mission}.{parts[1]}" + (".result" if parts[-1] == "result" else ""))
        authored_ids.add(parts[-1] if parts[0] == "slice" else "")
    recordings = []
    for line in manifest["lines"]:
        sources = bound.get(line["line_id"], [])
        base = line["line_id"].rsplit(".", 1)[0] if len(line["line_id"].rsplit(".", 1)[-1]) == 16 else line["line_id"]
        status = "bound" if sources else ("stale_text" if base in authored_ids or line["line_id"] in authored_ids else "unbound")
        entry = {"line_id": line["line_id"], "speaker_id": line["speaker_id"], "file": line["file"],
                 "duration_s": line.get("duration_s"), "bound_to": sources, "status": status}
        if status == "stale_text":
            entry["decision"] = WAITING
        recordings.append(entry)
    return {"covered": covered, "gaps": gaps, "recordings": recordings}


def markdown(data):
    out = ["# Stimmen-Lückenliste Band 1 (generiert)", "",
           "Erzeugt mit `python tools/story/voice_gap_report.py --markdown <Datei>`. Abgleich wie `voice_lines.gd`: exakter Text (SHA-256, 16 Zeichen) und Sprecher.",
           "Erzähler/Chronik und Spielerzeilen sind ausgenommen. I-00 steht nicht in den Missions-JSONs (Texte in `opening_story.gd`), dessen Aufnahmen sind unten bei den nicht über Missionsdaten gebundenen Aufnahmen gelistet.", "",
           f"- NPC-Texte gesamt: {len(data['covered']) + len(data['gaps'])}",
           f"- mit passender Aufnahme: {len(data['covered'])}",
           f"- **ohne Aufnahme: {len(data['gaps'])}**",
           f"- Aufnahmen im Manifest: {len(data['recordings'])}, davon über Missionsdaten gebunden: {sum(r['status'] == 'bound' for r in data['recordings'])}", "",
           "## Wartet auf Entscheidung Heinz", "",
           "Ist-Zustand, nichts geändert: " + ", ".join(f"`{r['line_id']}`" for r in data["recordings"] if r.get("decision")) + " haben einen nach der Aufnahme geänderten Text und werden nicht abgespielt (Untertitel bleibt). Neu aufnehmen oder Text zurücksetzen entscheidet Heinz.", "",
           "## Lücken (NPC-Text ohne Aufnahme)", "", "| # | Mission | Stelle | Sprecher | Text |", "|---|---|---|---|---|"]
    for index, gap in enumerate(data["gaps"], 1):
        out.append(f"| {index} | {gap['mission']} | `{gap['where']}` | {gap['speaker_id']} | {gap['text'].replace('|', '/')} |")
    out += ["", "## Zuordnung der vorhandenen Aufnahmen", "", "Status: `bound` = exakter Text+Sprecher in den Daten; `stale_text` = Ziel-ID existiert, Text wurde nach der Aufnahme geändert (Aufnahme spielt nicht); `unbound` = keine passende Stelle in Missionsdaten/I-00 (z. B. Text aus `main.gd`/`village_childhood.gd`).", "", "| line_id | Sprecher | Dauer s | gebunden an | Status |", "|---|---|---|---|---|"]
    for rec in data["recordings"]:
        status = rec["status"] + (f" – **{rec['decision']}** (Aufnahme spielt nicht)" if rec.get("decision") else "")
        out.append(f"| `{rec['line_id']}` | {rec['speaker_id']} | {rec['duration_s']} | {', '.join('`'+s+'`' for s in rec['bound_to']) or '–'} | {status} |")
    return "\n".join(out) + "\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--markdown", type=Path)
    parser.add_argument("--json", type=Path)
    args = parser.parse_args()
    data = report()
    if args.markdown:
        args.markdown.write_text(markdown(data), encoding="utf-8")
    if args.json:
        args.json.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"VOICE_GAPS npc_texts={len(data['covered']) + len(data['gaps'])} covered={len(data['covered'])} gaps={len(data['gaps'])} recordings={len(data['recordings'])}")
