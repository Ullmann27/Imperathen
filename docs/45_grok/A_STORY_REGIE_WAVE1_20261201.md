# Bot A · Story & Regie · Welle 1 (01.12.2026)

Branch `grok/a-story-wave1-20261201`, Draft-PR #238 gegen `grok/aeterna-continuity-20261201` (#237).
Quelle aller Zeilen und Regieangaben: Band 1 (nur gelesen, nicht im Repo). Keine Missions-ID, keine Schrittreihenfolge, kein Save-Code geändert.

## Schritt 1 · I-01 gegen Band 1
`prototype/assets/story/missions/band1/I-01.json` → neuer Block `screenplay_source` (nur ergänzt).
- Band-1-Zeilen 01–10 wörtlich mit Untertitel, Sprecher, Sinnwort und Bindung.
- 01 (Julia) steckt angepasst in `mother_morning.text`, 02 (Silvanus) wörtlich in `father_morning.text`.
- 03 (Spieler), 04 (Julia), 05 (Silvanus) haben im ersten Morgen keinen Spielplatz → `unbound`, nicht eingebaut.
- 06/09 (Spieler, „Ich habe verstanden … Sympathieleiste …“) zitiert das Primärziel der Mission → `review`, nicht vertont.
- 07, 08, 10 sind Wiederholungen von 01/05/01 im Drehbuch → `repeat` (nicht gestrichen, Entscheidung Heinz).
- Szenenfolge VID-A → Spiel → VID-B → Schritte → VID-C mit Lücken (SHOT 01 Establishing ohne Dialog fehlt).

## Schritt 2 · Elternhaus/Frühstück: Schuss-Gegenschuss
`prototype/scripts/story/i01_film.gd` (VID-A), nur Kameraschnitte innerhalb bestehender Beats (Zeile, Sprecher, Stimme bleiben am Beat; bei „Weniger Bewegung“ bleibt eine Einstellung):
| Beat | Schnitte (Anteil der Zeile) | Band-1-Bezug |
|---|---|---|
| `i01_a_table` | unverändert `i01_table_detail` | SHOT 03 Detail Hände/Becher/Brot |
| `i01_a_joke` | 0,00 `i01_shelf_cups` → 0,40 `i01_close_speaker` (Silvanus) → 0,74 `i01_react_boy` | SHOT 02 Eyeline + Gegenschuss |
| `i01_a_bed` | 0,00 `i01_bed` (über die Schulter des Jungen) → 0,56 `i01_react_boy` → 0,82 `i01_bed` | Schuss/Gegenschuss |
| `i01_a_react` | 0,00 `i01_close_speaker` (Julia) → 0,68 `i01_react_boy`; Mindestdauer 5,0 → 6,5 s | SHOT 04 Reaktion 1–2 s länger |
VID-B hatte schon Schnitte (Sextus-Zeile, Julias Reaktion) und bleibt unverändert.

### Gesten-Liste für Bot B (nicht von A gebaut)
Heute gibt es in `visuals/cc0_gestures.gd` nur `idle` und `talk`. Für die Frühstücksszene braucht die Regie (Band 1: Julia „arbeitsgewohnte ruhige Hände“, Silvanus „kleine Schonhaltungen nach Arbeit“, Junge „natürliche Gewichtsverlagerung, kleinere Reichweite“):
1. Julia · Tisch abräumen/Becher zurechtrücken (beidhändig, Sitz/Stand am Tisch) – `i01_a_table`, `mother_morning`.
2. Julia · auf das Regal zeigen (Blick + offene Hand) – `i01_a_choice`/I01_A_REACT_HELP.
3. Julia · Denar übergeben, Hand kurz auf der Hand des Jungen halten – `mother_morning`.
4. Julia · Zuhören mit kleinem Nicken, Hände ruhig auf dem Tisch – Reaktionsschnitte `i01_react_julia`.
5. Silvanus · Witz-Geste: schmunzeln, Kopf zum Regal, Schulter lockern – `i01_a_joke`.
6. Silvanus · Brot brechen und weiterreichen – VID-B `i01_b_table`.
7. Silvanus · Erzählen mit Werkzeughänden (kurze Formgeste „Angel/Tür“) – `I01_B_SEXTUS`, `I01_B_TOPIC_WORKSHOP`.
8. Silvanus · Krug annehmen und absetzen, Rücken leicht schonen – `father_morning`.
9. Junge · Becher vom Regal (Strecken, kleine Reichweite) und Abstellen – `i01_take_cups`/`i01_set_table` (Handgriffe `hero_hand_grip_*` vorhanden).
10. Junge · Einschenken aus dem Krug – `i01_pour` (Focus-Anker `cinematic_pour_focus` existiert).
11. Junge · Zuhören am Tisch: Gewichtswechsel, Blick zum Sprecher – alle `i01_react_boy`.
12. Familie · Übergänge Sitzen ↔ Stehen am Tisch (alle drei) – VID-B Anfang/Ende.

### Wer wertet `cuts` aus (Review der Leitung)
- Consumer: `prototype/scripts/main.gd` → `_beat_cut(beat, fraction)` (liest `beat.cuts`, wählt Shot und `actor_id` nach Anteil der Zeile); aufgerufen in `_opening_present()` (Beat-Start) und `_opening_process()` (laufend). Kein neuer Player.
- „Weniger Bewegung": dieselbe Funktion gibt bei `ui.opening_preferences().reduce_motion` den Beat-Shot unverändert zurück (eine Einstellung pro Zeile).
- Test beider Fälle: `prototype/tests/i01_flow_test.gd` (`_test_vid_a_normal`, drei neue Prüfungen für Schnitt an/aus).

## Schritt 3 · I-00-Prolog: Kamerafahrt, Regen- und Banner-Timing
- `scripts/story/opening_story.gd`: Caesar-Zeile → Schnitt auf Labienus bei 0,70 (Reaktion); Labienus-Zeile → Schnitt auf Caesar bei 0,74; Abmarsch-Zeile beginnt bei Caesar und läuft ab 0,42 über die abrückenden Reihen (`legions_depart`). Detail- und Regentotale bleiben ungeschnittene Fahrten (SHOT 01/03).
- `scripts/cinematic/opening_director.gd` `_change_speaker()`: Bei einem Gegenschnitt bleibt die Figur, die die Zeile spricht, der Sprecher (kein Lippensynchron am Zuhörer).
- `scripts/cinematic/i00_stage.gd`: Banner liefen schon an der Filmuhr (`sample_presentation` → `sample_wind`). Neu: Regen mit Vorlauf (`preprocess` 1,35 s, die erste Einstellung beginnt in fallendem Regen) und Neustart, wenn die Filmuhr zurückspringt (Überspringen/Wiederherstellen).
- Test: `prototype/tests/opening_story_test.gd` (Schnittstruktur I-00).

## Schritt 4 · I-03 Marcus-Treffen
- `scripts/story/i03_film.gd`: Gegenschüsse in der Erinnerungszeile (`i03_a_hook`), in Cassias Ergebnis (`i03_b_reply`) und in Marcus' Abschied (`i03_c_reply`); `i03_a_react` öffnet am Ende auf die Gasse (SHOT 05 Übergang).
- `scripts/story/i01_three_cups.gd` ist reine Domänenlogik ohne Kamera, daher unverändert. Das Marcus-Treffen am Brunnen in I-01 nutzt den Shot `well` im Director, ebenfalls unverändert.

## Schritt 5 · Stimmen
- `docs/45_grok/VOICE_GAP_LIST_20261201.md`, erzeugt mit `tools/story/voice_gap_report.py` (Abgleich wie `voice_lines.gd`): 92 NPC-Texte in den Missionsdaten, 28 mit Aufnahme, **64 ohne**. Von den 45 Aufnahmen sind 36 gebunden, 2 haben einen nachträglich geänderten Text (`stale_text`: `I-01.mother_morning`, `I-01.fill_water.result`), 7 haben keine Stelle in den Missionsdaten (Texte vermutlich in `village_childhood.gd`/`main.gd`).
- Die Zahl weicht von „27/34“ in der Bestandsaufnahme ab, weil hier alle Slice-Zeilen I-01 bis I-14 mitgezählt sind.

## Nachtrag 14:00 · VID-A SHOT 01 und offene Entscheidungen
- `i01_film.gd`: VID-A beginnt jetzt mit `i01_a_room`, einem stillen Raum-Shot (`i01_table_wide`, 5 s, ohne Zeile und Stimme). Danach folgen Detail, Witz, Bett und die Wahl wie bisher.
- `i01_flow_test.gd` liest Wahl-Index, Beat-Positionen und Shot-Reihenfolge aus dem Film (`_vid_a_index`, `_vid_a_authored_shots`) statt aus festen Zahlen. Die Stimme der ersten Zeile wird beim Beat `i01_a_table` geprüft. Ebenso angepasst: `operation_prima_story_test.gd` (Wahl-Index) und `operation_prima_table_capture.gd` (überspringt den stillen Beat).

### Wartet auf Entscheidung Heinz (Ist-Zustand, Inhalt unverändert)
| Punkt | Ist-Zustand | Markierung |
|---|---|---|
| I-01-Zeilen 03, 04, 05 | Originalwortlaut in `screenplay_source`, nicht im Spielablauf | `binding.decision` + `open_decisions` in `I-01.json` |
| I-01-Zeilen 06/09 (Meta-Satz) | nicht vertont, nicht gestrichen | `binding.decision` + `open_decisions` |
| Aufnahmen `I-01.mother_morning`, `I-01.fill_water.result` | Text nach der Aufnahme geändert; die Aufnahme passt nicht exakt und wird nicht abgespielt, Untertitel bleibt | `open_decisions` in `I-01.json`, Lückenliste (Abschnitt + Status) |

### Prüfung Nachtrag (Godot 4.7.2 headless, je Test frische XDG-Verzeichnisse, Stand 74b52d68)
opening_story 70/0, dialogue_lipsync 483/0, operation_prima_story 31/0, opening_director 455/0, childhood_integration 102/0, opening_flow 49/0, integration 79 PASS, i01_flow 282/0 (35 s), frontier_integration 122/0 – alle bestanden. i03_flow: 5 Prüfungen, 1 Fehler („I-01 water action settles naturally…“), schon vor dieser Änderung vorhanden. In allen Welttests zwei ERROR-Zeilen „Missing offline workplace bake“ (Umgebung).
Hinweis: Ein Lauf mit gemeinsam genutzten Speicherverzeichnissen verfälscht die Ergebnisse (Altspielstände). Das erklärt den früheren 120-s-Timeout von i01_flow.
