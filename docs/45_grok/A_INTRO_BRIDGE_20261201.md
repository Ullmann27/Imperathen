# Bot A · Vorspann-Übergang 2D-Legion → I-00 (01.12.2026)

Branch `grok/a-intro-bridge-20261201`, Draft-PR #242 gegen #236. Regie-Entscheidung A nach Bs Antwort: Die 2D-Legion kommt zum Halt, danach Schnitt auf die **stehende** 3D-Formation, frontal. Kein 3D-Marsch, keine neuen Rigs oder Animationen, keine dritte Sequenz.

## Wie die Teile vorher zusammenhingen
`main._ready → ui.show_intro()` (ImperialIntro) → `intro_finished → _show_menu()` → „Neues Leben“ → `_start_new_game → _begin_opening(OpeningStory.historical_prologue())` → Beat 0 `aquileia_detail`. Zwischen Vorspann und I-00 liegt also das Hauptmenü. Der Übergang hängt sich deshalb an den I-00-Start in `_begin_opening`: Das erste Bild ist das Halt-Bild des Vorspanns.

## Schnittfolge
| Zeit | Bild | Normal | Weniger Bewegung |
|---|---|---|---|
| Vorspann 8,0–9,2 s (Karte 1,0–2,0 s) | 2D-Legion bremst ab und steht | Abbremsen (Gangtakt → 0) | steht die ganze Zeit |
| Brücke 0–0,6 s | 2D-Halt-Bild (ImperialIntro, ohne Titel, Motto, Adler) | gehalten | gehalten |
| 0,6–1,4 s | → stehende 3D-Formation `legions_halt` (frontal, statisch, 56° auf Augenhöhe vor den Feldherren) | Überblendung | harter Schnitt bei 0,6 s |
| bis 4,6 s | 3D-Formation, Idle/Atmen, Regen auf der Bühnenuhr | 4,0 s, kein Dialog (Band 1 I-00 SHOT 01: 4–7 s) | gleich |
| ab 4,6 s | I-00-Filmuhr, Beat 0 `aquileia_detail` | Bühnenuhr läuft durch, ohne Sprung | gleich |

Weiter/Antippen während der Brücke zeigt Beat 0 (überspringt ihn nicht). Zurück/Pause hält die Brücke an. Überspringen geht wie bisher zum Abschluss von I-00. Sequenz, Beat-IDs und Checkpoints bleiben unverändert: Die Brücke ist kein Beat, die Overlay-Darstellung nutzt den vorhandenen stillen Modus.

## Sitzungsstatus (Korrektur 14:26, Leitung)
`main.gd` gehört C und ist inhaltlich wieder auf dem Stand von 3474149a. Die Entscheidung fällt in `opening_director.begin_intro_bridge()` über das sitzungsweite Flag `ImperialIntro.halt_seen` (static var). Es wird gesetzt, sobald der Vorspann während der Wiedergabe seinen Halt erreicht (`advance`: `elapsed >= halt_mark()` und `legion_halted()`) oder `show_halt_frame()` aufgerufen wird, und `consume_halt_seen()` setzt es beim Verbrauch zurück. Ein vor dem Halt übersprungener Vorspann setzt es nicht.
- (a) Vorspann bis zum Halt gesehen: 2D-Halt-Bild 0,6 s, dann Überblendung (reduce_motion: harter Schnitt), `legions_halt` bis 4,6 s, dann Beat 0.
- (b) Vorspann übersprungen und (c) Start aus Menü oder Spielstand bei Beat 0: harter Schnitt direkt auf `legions_halt`, ohne 2D-Halt-Bild und ohne Überblendung, 4,6 s ohne Dialog, dann Beat 0.
- (d) Fortsetzen ab Beat > 0: keine Brücke, kein Halt-Bild (die vorhandene Bedingung `opening_index == 0` in main.gd).

Halt im 2D-Atlas (Bs Stand-Spalte, #240 @01b97b77, nicht gemergt, PNG nicht kopiert): `Fx.LegionColumn` läuft nach dem Halt jede Figur bis zur nächsten geschlossenen Zelle 3 oder 10 aus. Danach zeigt sie Zelle 12, wenn der geladene Atlas mindestens 13 Zellen breit ist (≥ 2496 px), sonst bleibt sie auf 3 bzw. 10. Bei reduce_motion steht die Legion von Anfang an (12, sonst 3). Der Zyklus bleibt bei 12 Zellen, die Zellbreite ist fest 192 px. Kein Schildruck. Getestet mit im Test erzeugten 2496- und 2304-px-Atlanten.

## Geänderte Stellen
- `scripts/ui/imperial_fx.gd`: `CLOSED_CELLS`, `STAND_CELL`, `LegionColumn.set_halt()`, `set_atlas()`, `has_stand_cell()`, `stand_cell()`, `closed_distance()`, Halt-Auswahl in `figure()`.
- `scripts/ui/imperial_intro.gd`: `HALT_*`-Konstanten, `march_clock()`, `legion_halted()`, `show_halt_frame()`, `set_bridge_mix()`. Nur der Marschtakt der Kolonnen und Feldzeichen hält an; Wind, Nebel und Licht laufen weiter.
- `scripts/cinematic/opening_director.gd`: Einstellung `legions_halt` (in `SHOT_IDS`/`I00_SHOTS`), `begin_intro_bridge()`, `intro_bridge_mix()`, `sample_intro_bridge()`, `intro_bridge_active()`, `end_intro_bridge()`; `finish()` räumt die Brücke ab.
- `scripts/main.gd`: `opening_bridge_elapsed`; Einstieg in `_begin_opening`, Takt in `_opening_process`, `_end_intro_bridge()`, Abfangen in `_opening_next`/`_opening_skip`, Reset in `_release_opening`.
- Tests: `tests/intro_bridge_test.gd` (neu), `tests/opening_flow_test.gd` (Brückenschritte ergänzt, vorhandene Prüfungen unverändert).

## Grenzen / offen
- Die 2D-Legion ist ein seitlicher Silhouettenfries (Marsch quer durchs Bild), die 3D-Formation steht frontal. Gleich sind also Halt, Blickachse und Bildaufbau (Reihen unten, Himmel oben, Feldzeichen in der Mitte), nicht die Figurenansicht. Drei 2D-Blöcke mit Lücken bräuchten Lücken in `Fx.LegionColumn`; das ist bewusst nicht umgesetzt.
- Visuell nicht abgenommen (headless, kein GPU-Render). Ein Render-Review von `legions_halt` (Kamerahöhe, Ausschnitt auf dem Fold, Lagerkulisse) steht noch aus.
