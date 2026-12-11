# IMPERATHEN Motion_18 · selektive Godot-Übernahme

Aus der gelieferten Datei `IMPERATHEN_Motion_18.glb` werden sieben Bewegungsprofile gewonnen. Die Quelle enthält 18 in Blender bearbeitete Entwürfe auf Basis von Quaternius UAL Standard (CC0-1.0). Die Runtime nutzt daraus Rotationsdaten. Die Rohdateien und ihre Prüfsummen sind im [Übergabebericht](VALDORA_STORY_ACTING_20261202.md) dokumentiert.

| Clip | Ziel | Laufzeit | Einsatz |
| --- | --- | ---: | --- |
| `Caesar_ProudWalk` | `hist:caesar` | 1,333 s | Archiviertes Gangprofil bis zum Einbau eines geeigneten Caesar-Rigs |
| `Brutus_RestrainedWalk` | `hist:brutus` | 1,583 s | Eigenes Gehprofil, kein Laufzeitakteur |
| `Brutus_Guilt` | `hist:brutus` | 3,167 s | Eigenes Gestenprofil, kein Laufzeitakteur |
| `NPC_GreetWarm` | Flavia | 2,083 s | Begrüßung im Dorfgespräch |
| `NPC_ExplainMarket` | Livia | 3,083 s | Erklärt beim Ansprechen ihren Marktstand |
| `NPC_ForgeRest` | Sextus | 2,750 s | Unterbricht seine Arbeit an der Schmiede |
| `NPC_ListenConcern` | Aurelia | 2,583 s | Hört dem Jungen in I‑07 beim Bericht über den kranken Wachmann zu |

**Caesar.** Das frühere Offiziersmodell wurde aus Prolog und Galerie entfernt. Die Rotationsdaten sind als Prüfquelle erhalten. Für einen sichtbaren Caesar fehlen ein geeignetes Spielrig und eine unverzerrte Spielfassung des eigenen Modells. Die momentane Produktion der Dorfgesten richtet sich nach der [individuellen Besetzung](VALDORA_STORY_ACTING_20261202.md). Die drei Gestenproben mit generischen Bewohnern sind historische Funktionsbelege.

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

Der Extraktor prüft SHA-256 `4ebeb193f4ef97ccaef88e3f3765a656e4a0e2eda6f14ecc7f19e8ef43e145f0` für die Quelle und liest die ausgewählten Rotationskanäle aus glTF bei 24 Hz. Der erste Autorenkey liegt im GLB bei 1/24 s und wird der Zeitnullpunkt. Fehlende Zwischenknochen werden zu zusammenhängenden Rotationsketten zusammengefasst. Das Ergebnis enthält relative Modellachsen, kein Root Motion und keine Joint-Translationen/-Skalierungen. Der Native-Bind wandelt diese Achsen in die reale Ziel-Ruhepose um. Kleine Glättungen am Loopschluss sind auf höchstens drei Grad Quelldifferenz begrenzt. Die 131.245 Byte sind aus derselben Quelle byteidentisch wiederherstellbar (SHA-256 `eb79baa8ef00b3ca065f722cedac20e4a657e688934ca65f42f6e2ca6fcb92b6`).
