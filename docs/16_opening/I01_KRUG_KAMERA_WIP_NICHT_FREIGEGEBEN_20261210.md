# I-01 Krug und Kamera – Arbeitsstand, NICHT FREIGEGEBEN (10.12.2026)

Dieser Zweig sichert einen unfertigen Zwischenstand, damit er beim Containerwechsel
nicht verloren geht. Er ist **nicht freigegeben**, **nicht abgenommen** und darf
nicht in den Integrationszweig oder nach `main` übernommen werden, bevor die zwei
roten Prüfungen behoben und am Bild abgenommen sind.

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

## Offene rote Prüfungen (lokal, Godot 4.7.2, `i01_flow_test.gd`)

```
I01_FLOW_FAIL: Real pickup gives the empty jug
I01_FLOW_FAIL: Empty family pitcher: measured GLB handle within 2 mm of the hand's grip point (0.59230518341064)
I01_FLOW_FAILED checks=351 failures=2
```

Beide bleiben offen und werden anschließend repariert. Grenzwerte werden nicht gelockert.

## Was nicht nachgewiesen ist

- keine gerenderte Abnahme des Krug-Griffs
- keine Geräteprüfung auf Android
- `camera_lens_feeler` ist eine Physik-Regression, keine Bildabnahme
