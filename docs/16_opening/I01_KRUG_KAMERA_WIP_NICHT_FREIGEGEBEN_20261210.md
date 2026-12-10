# I-01 Krug und Kamera – Arbeitsstand, NICHT FREIGEGEBEN (10.12.2026)

Dieser Zweig sichert einen unfertigen Zwischenstand, damit er beim Containerwechsel
nicht verloren geht. Er ist **nicht freigegeben**, **nicht abgenommen** und darf
nicht in den Integrationszweig oder nach `main` übernommen werden, bevor er am
Bild abgenommen ist.

Basis: `claude/charming-heisenberg-lthxhy` bei `b805553d685830020b3a448ac5dc88031e6a6922`.

## Inhalt

| Datei | Zweck |
|---|---|
| `prototype/scripts/world/village/i01_props.gd` | Krug im Haus: der Junge greift den leeren Familienkrug am gemessenen Henkel statt ins Leere; `owns_figure_pose()` während des Griffs |
| `prototype/scripts/world/game_world.gd` | Figur nicht doppelt animieren, solange der Krug-Griff die Pose führt; Bildwinkel an die Kamerahindernis-Prüfung übergeben |
| `prototype/scripts/world/camera_obstruction.gd` | Linsenfühler: eine offene Türblattkante neben der Linse verdeckt nicht mehr bis zur Hälfte des Bildes |
| `prototype/scripts/visuals/village_person.gd` | `cue()` mit optionaler Überblendzeit |
| `prototype/tests/i01_flow_test.gd` | zusätzliche Krug-Prüfungen |
| `prototype/tests/camera_lens_feeler_test.gd` | neue Physik-Regression für die Linsenfühler (kein Render- oder Gerätenachweis) |
| `tools/check_prototype.py` | Eintrag `camera_lens_feeler` |
| `ARCHITEKTUR_INDEX.md` | aus diesem Stand erzeugt |

## Korrektur 10.12.2026: Herkunft der zwei roten Prüfungen

Die zuvor hier gemeldeten zwei roten Prüfungen stammen **nicht** aus dem Test
dieses Stands, sondern aus einem Lauf des unveränderten alten Tests
(`i01_flow_test.gd` bei `b805553d6`) gegen den neuen Krug-Code. Das war ein
Fehler meiner Meldung.

Nachgestellt in einer getrennten Prüfkopie dieses Stands (Godot 4.7.2, headless):

| Lauf | Ergebnis |
|---|---|
| Test dieses Stands (`0348bb0c`) | `I01_FLOW_PASS checks=360 failures=0`, Griff leerer Krug 0,0 mm |
| Alter Test (`b805553d6`) gegen diesen Stand | `I01_FLOW_FAILED checks=351 failures=2`, 0,5923 m, 0 Skriptfehler |
| Test dieses Stands, gerendert 1280×720 (10:54) | `I01_FLOW_PASS checks=414 failures=0` |

Ursache: Der alte Test prüft den Krug sofort nach der Interaktion. In diesem
Stand nimmt der Junge den Krug mit dem Meshy-Clip `collect_object` auf (gut
4 s). Bis dahin steht der Krug noch am Boden, `jug_in_hand()` ist bewusst
falsch, und der Abstand zum Griffpunkt beträgt 0,59 m. Der Test dieses Stands
behält dieselbe Prüfung „Real pickup gives the empty jug“ und denselben
2-mm-Grenzwert, prüft aber nach dem Ende des Aufhebens (`_check_bench_pickup`).
Kein Grenzwert wurde gelockert.

## Was nicht nachgewiesen ist

- keine Bildabnahme des Griffmoments: In der Spielkamera verdeckt der Körper des Jungen Hand und Krug beim Greifen; sichtbar ist erst, dass er den Krug am Henkel trägt. Eine eigene Nahaufnahme steht aus.
- keine Geräteprüfung auf Android
- `camera_lens_feeler` ist eine Physik-Regression, keine Bildabnahme
