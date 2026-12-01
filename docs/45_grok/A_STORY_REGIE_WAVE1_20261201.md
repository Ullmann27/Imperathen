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
