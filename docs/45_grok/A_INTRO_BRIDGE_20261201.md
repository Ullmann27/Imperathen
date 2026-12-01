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

## Sitzungsstatus
Die Brücke läuft einmal pro App-Sitzung und nur, wenn „Neues Leben“ I-00 frisch startet (`main.opening_bridge_seen`, `_opening_bridge_requested`, gesetzt in `_start_new_game`, verbraucht in `_begin_opening`). Fortsetzen bzw. Wiederherstellen aus dem Checkpoint, ein Neuaufbau nach Wechsel des Lesemodus und ein zweites „Neues Leben“ in derselben Sitzung gehen direkt in den Film. Geprüft in `opening_flow_test.gd`.

Halt im 2D-Atlas: Ein Stand-Bild gibt es noch nicht. B rendert eine 13. Spalte und meldet die Zellen mit geschlossenen Füßen. Bis dahin bleibt das Einfrieren in der jeweiligen Gangphase unverändert, kein Schildruck.

## Geänderte Stellen
- `scripts/ui/imperial_intro.gd`: `HALT_*`-Konstanten, `march_clock()`, `legion_halted()`, `show_halt_frame()`, `set_bridge_mix()`. Nur der Marschtakt der Kolonnen und Feldzeichen hält an; Wind, Nebel und Licht laufen weiter.
- `scripts/cinematic/opening_director.gd`: Einstellung `legions_halt` (in `SHOT_IDS`/`I00_SHOTS`), `begin_intro_bridge()`, `intro_bridge_mix()`, `sample_intro_bridge()`, `intro_bridge_active()`, `end_intro_bridge()`; `finish()` räumt die Brücke ab.
- `scripts/main.gd`: `opening_bridge_elapsed`; Einstieg in `_begin_opening`, Takt in `_opening_process`, `_end_intro_bridge()`, Abfangen in `_opening_next`/`_opening_skip`, Reset in `_release_opening`.
- Tests: `tests/intro_bridge_test.gd` (neu), `tests/opening_flow_test.gd` (Brückenschritte ergänzt, vorhandene Prüfungen unverändert).

## Grenzen / offen
- Die 2D-Legion ist ein seitlicher Silhouettenfries (Marsch quer durchs Bild), die 3D-Formation steht frontal. Gleich sind also Halt, Blickachse und Bildaufbau (Reihen unten, Himmel oben, Feldzeichen in der Mitte), nicht die Figurenansicht. Drei 2D-Blöcke mit Lücken bräuchten Lücken in `Fx.LegionColumn`; das ist bewusst nicht umgesetzt.
- Visuell nicht abgenommen (headless, kein GPU-Render). Ein Render-Review von `legions_halt` (Kamerahöhe, Ausschnitt auf dem Fold, Lagerkulisse) steht noch aus.
