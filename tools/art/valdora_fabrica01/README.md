# Valdora Fabrica 01

Eigenständige Schmiedewerkstatt für das Asset-First-Produktionslager. Der Build
ersetzt kein platziertes Dorfgebäude und verändert weder den vorhandenen Nerva-
Standort noch WorldModel, CharacterCore, EquipmentComponent oder Save-Daten.

## Inhalt und Wiederverwendung

Der neue Grundriss misst 8,8 × 8,4 m. Zwei echte, durchgehend erreichbare
Türöffnungen und acht Fensteröffnungen belüften die Werkstatt. Das separat
modellierte Tegula-/Imbrices-Dach besitzt eine tatsächliche Öffnung über der
heißen Arbeitszone mit einer erhöhten, offenen Wetterschutzhaube. Die
historische Freigabe dieser konkreten Rekonstruktion bleibt ein eigener Gate.

Enthalten sind erhöhte Esse und Holzkohle, doppelte Blasebälge, Blockamboss auf
Holzstumpf, Löschbecken mit Wasseroberfläche, Werkbank, Werkzeughalter,
Vorratsregale, Metallstäbe und Eisenluppen, Brennholz, Holzkohlenbehälter,
Schleifstein, Hocker, Ersatzschürze, Öllampen, Werkstattkrüge und kleine
Beschläge. Der zentrale Durchgang und sechs Arbeitswege werden gegen die
tatsächlich exportierte Geometrie mit CharacterCore geprüft.

Wiederverwendete Produktionsbausteine:

| Quelle | Tatsächliche Verwendung |
| --- | --- |
| `art/architecture/valdora_family/family_kit.py` | Mesh-Akkumulator, metrische UVs, Fasen, Balken, Drehkörper und echte Dachziegel |
| `art/architecture/valdora_family/family_forge.py` | Geometrie der vorhandenen erhöhten Esse; Holzkohle als eigener Mesh getrennt |
| `tools/art/valdora_taberna01/materials.py` | Ausschließlich die reinen Funktionen `noise`, `png`, `maps`; die vorhandene szenenverändernde Hauptproduktion wird nicht ausgeführt |
| `tools/art/valdora_taberna01/build.py` | Tatsächlicher GLB/PBR-/ORM-Validator und neutraler technischer Render |
| `tools/art/valdora_taberna01/run_engine_gate.py` | Isolierter Godot-Import und vollständige Mesh-Kollisionen mit unverändertem CharacterCore |

Keiner dieser gemeinsam verwendeten Bausteine wird durch Fabrica01 verändert.
Die SHA-256-Werte sämtlicher gelesener Quellmodule stehen im Build-Bericht.

## Wiederverwendbare Werkzeuge und Bewegungsnachweis

Acht Werkzeuge werden zusätzlich als eigene GLBs ausgegeben: Kreuzschlaghammer,
Holzschlägel, lange Zange, Kaltmeißel, Durchschlag, Feile, Schürhaken und
Arbeitsmesser. Sie bleiben im Gebäude separate Objekte. Zange, Hände, Möbel und
Körper werden nicht miteinander verschmolzen.

Jeder Werkzeugexport besitzt genau einen tatsächlichen
`SOCKET_RIGHT_HAND`-Marker sowie einen `SOCKET_HIP`-Marker entsprechend der
bestehenden EquipmentComponent-/GearVisuals-Konvention. `Handle_Grip` verwendet
denselben lokalen Griffrahmen. Diese Marker allein registrieren noch keinen
neuen Katalogeintrag und autorisieren keinen Besitzwechsel. Eine Inventar- und
Smart-Object-Anbindung bleibt ausdrücklich bei den vorhandenen Autoritäten.

Die beiden Blasebalgdeckel sind eigene Gelenkobjekte. Die Lederkörper besitzen
je einen echten `Bellows_Open`-Shape-Key. Ein gemeinsamer, exportierter Clip
enthält Deckelrotation und Formveränderung; 49 Frames werden auf Rückkehr zur
Startpose und einen begrenzten Bewegungsbereich geprüft. Der linke Handkontakt
heißt `Handle_Grip`, der zweite `Secondary_Grip`. Diese Benennung vermeidet die
im ersten Diagnoselauf tatsächlich gefundene doppelte Exportbenennung.

## Herkunft und Materialraum

Sämtliche Oberflächen entstehen deterministisch aus der vorhandenen
prozeduralen PBR-Werkstatt. Es handelt sich um **photogrammetrie-inspirierte
prozedurale Nachbildungen, keine gescannten Materialien**. Keine fremden oder
privaten Charakterdateien, kostenpflichtigen Generationen oder Bild-Uploads
werden benötigt.

Jedes verwendete Material erhält Base Color in sRGB, Tangent-Space-Normaldaten
und lineare ORM-Daten mit Rot=AO, Grün=Roughness, Blau=Metallic. Die AO ist eine
gekennzeichnete Oberflächennäherung; sie wird nicht zusätzlich in die Albedo
multipliziert. Das Wasser ist eine opake mobile Oberflächennäherung. Sämtliche
Texturen werden in GLB und Blenderdatei eingebettet und zusätzlich als PNG
gesichert. Metrische, wiederholende UVs sind absichtlich kein eindeutiger
High-/Low-Bake-Atlas.

## Reproduzierbarer Build

Blender 4.3 oder neuer mit Cycles, NumPy und dem mitgelieferten glTF-Exporter
ist erforderlich. Der Build prüft die tatsächlich verwendete Version. Eine
erfolgreiche Ausführung unter einer Version bestätigt keine andere Version.

```bash
blender --background --factory-startup --python-exit-code 1 \
  --python tools/art/valdora_fabrica01/build.py -- \
  --output /absolute/new/fabrica01 \
  --render-engine cycles --views front,rear,side,three_quarter,cutaway,rear_cutaway \
  --samples 24 --threads 4 --texture-size 1024
```

Der Ausgabeordner darf noch nicht existieren. Der Prozess darf keine geöffnete
Blenderdatei enthalten. Vorhandene Originale und vorherige Revisionen werden
nicht überschrieben. Der Build erzeugt:

- `valdora_fabrica_01.blend` und `valdora_fabrica_01.glb`.
- `reusable_assets/` mit acht Werkzeug-GLBs und dem animierten Doppelblasebalg.
- `textures/` mit sämtlichen tatsächlichen PBR-Kanälen.
- Sechs neutrale CPU-Cycles-Ansichten bei 5500 K, 50 mm und f/11, darunter zwei Innenraum-Ausschnitte mit ausgeblendeten Wand-/Dachgruppen.
- `engine_contract.json`, `build_report.json` und `SHA256SUMS.txt`.

`--render-engine none` ist ausschließlich ein ausdrücklich gekennzeichneter
technischer Lauf. Er behauptet keine visuelle Prüfung.

## Echte Prüfungen

Der Blenderlauf prüft endliche Geometrie, UVs und Tangenten, unabhängige
Werkzeughierarchien, eindeutige Griffmarker, tatsächliche Blasebalgverformung,
Rückkehr zur Startpose, keine Shape-Key-Überschwinger und eingebettete GLB-PBR-
Kanäle. Beim Einzelexport wird die Gebäudeplatzierung anschließend verifiziert.

```bash
python tools/art/valdora_fabrica01/test_outputs.py \
  --output /absolute/new/fabrica01

python tools/art/valdora_taberna01/run_engine_gate.py \
  --asset /absolute/new/fabrica01/valdora_fabrica_01.glb \
  --family building --contract /absolute/new/fabrica01/engine_contract.json \
  --output /absolute/new/fabrica01_engine_report
```

Der Engine-Gate erstellt aus allen importierten Render-Meshes echte
Dreieckskollisionen. Die vorhandene CharacterCore-Kapsel ist 1,78 m hoch und
hat 0,29 m Radius; die Schrittgrenze beträgt 0,25 m. Ein Wand-Negativtest muss
die Bewegung tatsächlich stoppen. Es werden keine Möbel oder störenden
Flächen aus der Prüfung ausgenommen und keine Bewegungsabschnitte teleportiert.

Die vollständige Mesh-Kollision ist ein früher Integrationsnachweis. Sie ist
noch keine freigegebene Android-Kollisionsoptimierung. Optimierte Kollisionen,
LOD-Stufen, spielmechanische Registrierung, physische Android-Laufzeitmessung,
historische Detailabnahme und abschließende visuelle AAA-Abnahme bleiben
separat auszuweisende Gates. Tatsächliche Ergebnisse stehen im jeweiligen
Build-/Engine-Bericht; ein erfolgreiches Exportieren bedeutet keine Vollfreigabe.
