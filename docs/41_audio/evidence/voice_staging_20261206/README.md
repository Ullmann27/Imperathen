# Stimmen fest übernommen (06.12.2026)

Anlass: Gerätetest der APK 8907e124 durch Heinz: „Die NPCs haben keine Stimme, der junge Markus auch nicht“ (bis zur Mission mit dem Holz für Sextus).

Ursache: Die deutschen Aufnahmen ab I-01-Kontaktzeilen, I-03 und I-04 bis I-13 wurden am 28./29.11.2026 mit der gepinnten Pipeline (Qwen3-TTS, Whisper-Rücklauf, Lippenspur; siehe `docs/41_audio/LICENSES.md`) erzeugt und geprüft. Die GitHub-Bauwege (`.github/workflows/fold7-*.yml`) haben sie nur beim APK-Bau eingespielt. Der heutige GitLab-Bauweg tut das nicht; im Repository lagen nur 45 Aufnahmen.

Quelle (unverändert, per SHA-256 geprüft): Zweig `asset-payload/nullstand-voices-20261130`, `voice_inputs/input-files.json`, Artefakte der Läufe 46131134266 und 46147196180 (allgemein), 46156428119 (Sextus gezielt), 46195488078 (Wiederholung), 46300809848 (vier nachgeprüfte Zeilen). Reihenfolge wie in `fold7-playable-snapshot.yml`.

Ablauf (vorhandene Werkzeuge, nichts neu erzeugt):

1. `tests/tools/export_dialogue_lines.gd`: aktueller Laufzeittext (170 Zeilen).
2. `tools/audio/stage_verified_dialogue.py` je Lauf: exakter aktueller Text, Sprecher, SHA-256 von Ogg und Lippenspur, Vollständig-Dekodierung, Ausrichtung ≤ 16,7 ms; vorhandene Aufnahmen werden nie ersetzt. Ergebnis: 130 übernommen (`staged.json`), 0 offen.
3. Godot-Import, `tests/dialogue_lipsync_test.gd --measure-staged-onsets`: `IMPORTED_VOICE_ONSETS_PASS count=130` (`imported-onsets.json`).
4. `tools/audio/reanchor_imported_voice_onsets.py`: 126 Lippenspuren am gemessenen Einsatz verankert (nur erste Phonemgrenze, höchstens 16,7 ms; Tonbytes unverändert) (`onset-derivation.json`).
5. `tools/audio/audit_german_dialogue.py`: 170/170, 0 fehlend oder ungültig (`coverage.json`).

Tests danach: dialogue_lipsync 613/0, live_npc_voice 20/0, mission_result_voice 11/0, `test_voice_contract.py` OK, `test_reanchor_imported_voice_onsets.py` OK; jede der 170 Zeilen liefert in der Engine Tonstrom und Lippenspur.

Neu je Sprecher: Chronik 54, Marcus 21, Sextus 19, Cassia 10, Silvanus 7, Julia 4, Decimus 4, Wachmann 4, Aurelia 3, Aelia 2, Varro 1, Fabius 1.

Grenzen: Technische Prüfung, nicht angehört und nicht auf dem Gerät bestätigt. Vier Schritttexte aus `slice/steps` (I-01 `i01_topic`, I-03 `i03_coin`, I-04 `i04_note_give`, `i04_topic`) stehen nicht im Laufzeitexport und haben keine Aufnahme (`tools/story/voice_gap_report.py`).
