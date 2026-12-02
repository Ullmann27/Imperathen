# IMPERATHEN Motion_18 · selektive Godot-Übernahme

Aus der gelieferten Datei `IMPERATHEN_Motion_18.glb` werden genau sechs Bewegungen gewonnen. Ausgangsbasis sind lokale Bearbeitungen von Quaternius UAL Standard (CC0-1.0), keine Rokoko-Aufnahmen. Mesh-, Skin-, Bild- oder Audiobestände des Pakets werden nicht ins Projekt übernommen. Die externe 74er-/12er-Liste ist kein zusätzlicher Bewegungsbestand.

| Clip | Ziel | Laufzeit | Einsatz |
| --- | --- | ---: | --- |
| `Caesar_ProudWalk` | `hist:caesar` | 1,333 s | Hauptmenü → Figuren → Historische Bewegungsprobe |
| `Brutus_RestrainedWalk` | `hist:brutus` | 1,583 s | Eigenes Gehprofil, kein Laufzeitakteur |
| `Brutus_Guilt` | `hist:brutus` | 3,167 s | Eigenes Gestenprofil, kein Laufzeitakteur |
| `NPC_GreetWarm` | Erwachsene im Dorf | 2,083 s | Kontextgebundene einmalige Überlagerung |
| `NPC_ExplainMarket` | Erwachsene im Dorf | 3,083 s | Kontextgebundene einmalige Überlagerung |
| `NPC_ForgeRest` | Erwachsene im Dorf | 2,750 s | Kontextgebundene einmalige Überlagerung |

**Caesar.** Die animierte Galerie benutzt dieselbe Charakterfamilie, dieselbe Detailstufe 0 und dieselbe Offiziersvariante wie der echte Caesar in I-00. Dieses Modell ist weiterhin ein vorläufiges Offiziersmodell. „Angepasste Bewegung“ schaltet acht abgeleitete Oberkörperkanäle ein oder aus. Dabei bleiben Gangphase, Kamera, native Beine und Godot-Koordinaten unverändert. Dies ist eine Gangstudie auf der Stelle, kein Beleg über Vorwärtsbewegung, Sohlenkontakt am Hang oder eine neue Hauptmissionsszene. Der berittene Auftritt bleibt unverändert. Die Schockreaktion wird nicht aktiviert, weil hier kein erreichbarer Produktionsanlass vorliegt.

**Brutus.** Die vorhandene [Atelierfassung](AETERNA_PRODUCTION_20261129.md) hat keine Armature. Die Bewegungen bleiben ausschließlich für `hist:brutus` selektierbar, bis ein identifiziertes Produktionsrig und ein erreichbares passendes Kapitel vorliegen. Die Prüfung benutzt ein nacktes Test-Skelett ohne Mesh für 14 Lauf-/acht Gestenkanäle. Es wird kein vorhandener Darsteller oder das neutrale Quellmesh als Brutus ausgegeben.

**Dorf.** Die gemeinsame Schicht bindet ausschließlich an Erwachsene mit vollständigen Zielgelenkketten, blendet zwischen Grundbewegung und Geste über und überlässt Gesichtsblick und Füße ihren bestehenden Autoritäten. Saison, Tagesablauf, Wegfindung, Besitz und Save-Daten liegen außerhalb der Schicht. Bei einem Detailstufenwechsel derselben Modellfamilie und Identität bindet die Schicht erneut an die Gelenke und behält die abgelaufene Zeit. Ein Rollen- oder Modellwechsel stoppt die Überlagerung. Die jeweilige Spielsituation bestimmt, wann eine Geste nutzbar ist.

## Wiederholung

```sh
python3 tools/characters/extract_motion18.py \
  --source /pfad/zur/IMPERATHEN_Motion_18.glb \
  --output prototype/assets/animations/motion18_profiles.json

XDG_DATA_HOME="$(mktemp -d)" IMPERATHEN_ISOLATED_TEST=1 \
  godot --headless --path prototype --script res://tests/motion18_gallery_test.gd
```

Der Extraktor prüft SHA-256 `4ebeb193f4ef97ccaef88e3f3765a656e4a0e2eda6f14ecc7f19e8ef43e145f0` für die Quelle und liest die ausgewählten Rotationskanäle aus glTF bei 24 Hz. Der erste Autorenkey liegt im GLB bei 1/24 s und wird der Zeitnullpunkt. Fehlende Zwischenknochen werden zu zusammenhängenden Rotationsketten zusammengefasst. Das Ergebnis enthält relative Modellachsen, kein Root Motion und keine Joint-Translationen/-Skalierungen. Der Native-Bind wandelt diese Achsen in die reale Ziel-Ruhepose um. Kleine Glättungen am Loopschluss sind auf höchstens drei Grad Quelldifferenz begrenzt. Die 114.600 Byte sind aus derselben Quelle byteidentisch wiederherstellbar (SHA-256 `80ce98c0f63407090d42b53d0acb1e4138323838a0e9c70d564e9ab66f512433`).

Optionale Bilder aus echtem OpenGL-Godot statt Headless. `IMPERATHEN_MOTION18_CAPTURE` ist ein vorhandenes Zielverzeichnis und `IMPERATHEN_MOTION18_FRAMES=32` nimmt exakt einen verwertbaren 24-Hz-Zyklus für beide Varianten auf.

```sh
capture="$(mktemp -d)"
XDG_DATA_HOME="$(mktemp -d)" IMPERATHEN_ISOLATED_TEST=1 \
  IMPERATHEN_MOTION18_CAPTURE="$capture" IMPERATHEN_MOTION18_FRAMES=32 \
  xvfb-run -a godot --rendering-method gl_compatibility --audio-driver Dummy \
  --path prototype --resolution 960x540 --fixed-fps 24 \
  --script res://tests/motion18_gallery_test.gd -- --capture-gallery-only
```
