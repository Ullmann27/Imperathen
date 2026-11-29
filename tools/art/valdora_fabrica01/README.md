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

## Produktionsrevision 2: nachvollziehbare Veredelung

`polish.py` ergänzt lokal begrenzte Ruß- und Hitzespuren an der Esse, eine
plausible Rauchfahne an der angrenzenden Rückwand, Feuchtigkeit und wechselnde
Putzalterung am Sockel, Kohlenstaub im Arbeitsbereich sowie abgegriffene
Werkbankkanten. Elf tatsächlich vorhandene Meshes tragen dafür die lineare
Farbebene `FabricaWeather`. Der Export wird anhand der realen `COLOR_0`-Bytes
geprüft; eine ausschließlich in Blender sichtbare Maske reicht nicht aus.
Schwarze koplanare Decal-Flächen werden nicht erzeugt.

Drei eigenständige Werkstücke, eine Abfalllade mit getrennten Metallresten
und kleine räumliche Kohle-/Aschefragmente ergänzen die Arbeitsnutzung. Sie
liegen außerhalb der bestehenden Lauf- und Annäherungswege. Die acht separaten
Werkzeuge und ihre Griffrahmen bleiben erhalten. Der Ambossstumpf besitzt
Hirnholz auf seiner oberen Schnittfläche.

Die UV-Konventionen der wiederverwendeten Quellen unterscheiden sich:
`family_kit` legt Fasern entlang V an, die Taberna-Eichenkarte erzeugt sie
entlang U. Die Werkbank und die in Revision 3 ergänzten Dachbretter erhalten
deshalb einen gezielten U/V-Tausch.
Tatsächliche Tangenten an Beinen, langen Tischplanken und Längsstrebe werden
gegen ihre tragende Faserrichtung gemessen; der unabhängige Artefakttest
kontrolliert zusätzlich die exportierten Tangenten der Beine und Tischfläche.

`detail_review.py` rendert die heiße Arbeitszone und die Werkbank aus temporären
Kopien. Der Perspektiv-Ausschnitt wird an den Arbeitsobjekten bei 50 mm
berechnet. Beschnittene Kontextkopien von Boden und Rückwand vergrößern den
Ausschnitt nicht. Originalgeometrie und Export werden dabei nicht verändert.
Die belegte Bildbelegung und die Kamera stehen im Renderbericht.

Die erste lokale r4-Veredelung ging bei einem Ausführungsumgebungsreset vor
ihrer Quellsicherung verloren. Produktionsrevision 2 wird deshalb in einem
neuen Lauf `r5` aus dem gesicherten r3-Quellstand rekonstruiert. Eine
Byteidentität mit den verlorenen r4-Artefakten wird nicht behauptet. Neue
SHA-256-Werte und sämtliche Prüfungen müssen aus der tatsächlichen neuen
Ausgabe stammen.

## Produktionsrevision 3: tatsächliche Außen- und Dachunterseiten

Die spätere Sichtprüfung des echten CI-Renders fand im Dach große fehlende
Flächen. Der lokale r5b-GLB und der CI0160-GLB enthalten dieselben fehlerhaft
orientierten Position-Dreiecke; beide früheren Hauptgebäudevarianten sind als
Produktionskandidaten zurückgezogen. Ihre historischen Prüfergebnisse bleiben
erhalten, sind aber keine gültige geometrische oder visuelle Dachfreigabe.

Die Ursache lag vor dem Export: `family_kit.Mesh.face` erstellt bewusst
getrennte Vertices je Face und richtet die Polygone explizit nach außen. Die
bisherige Normalenneuberechnung behandelte zahlreiche dieser Facetten als
unabhängige offene Inseln und drehte sie willkürlich. Im unveränderten alten
CI-GLB weist die neue unabhängige Prüfung 2.132 stark nach unten gerichtete
Dach-Dreiecke nach. Auch geschlossene Sparren waren betroffen. Blender-Cycles
zeigt solche Rückseiten trotzdem; der einseitige Godot-Render offenbarte sie.

`surface_orientation.py` analysiert identische Koordinaten in einem virtuellen
Adjazenzgraphen. Er verbindet keine Rendervertices und bewahrt UV-Nähte sowie
absichtlich berührende Teile. Nur eindeutig geschlossene orientierbare
Komponenten werden über konsistente Kanten und signiertes Volumen nach außen
gerichtet. Offene und nicht-manifold Komponenten behalten ihre authored
Ausrichtung. `polish.py` kehrt diese Korrektur nicht durch eine spätere globale
Normalenneuberechnung um.

Exakt redundante Ecken dürfen nur innerhalb desselben isolierten Polygons
entfallen. Unterschiedliche sinnvolle UV-Ecken werden vor jeder Änderung
abgewiesen. Für 16 bereits degenerierte, planare Polflächen der übernommenen
Esse ist eine ausdrücklich begrenzte metrische UV-Neuprojektion dokumentiert.

Die wiederverwendeten Ziegelschalen setzen eine verdeckende Holzunterlage
voraus. Revision 3 ergänzt diese tatsächlich: geschlossene 26-mm-Bretter unter
dem Hauptdach und unter der Wetterschutzhaube, mit 2-mm-Fugen und freier
Rauchöffnung. Innenstrahlen prüfen die echte Unterseite; eine separate
Öffnungsprobe verhindert ein versehentliches Verschließen des Rauchwegs.
Materialien bleiben einseitig. `doubleSided` oder `cull_disabled` ersetzen
diese geometrische Korrektur nicht.

### Godot 4.7.2 und Vertexfarben

Der erste tatsächliche r4-Engine-Gate stellte auf fünf Surfaces korrekt
importierte Farbdaten, aber deaktivierte `vertex_color_use_as_albedo`-Flags
fest. Der offizielle [Godot-Befund #120625](https://github.com/godotengine/godot/issues/120625)
und [Fix #122315](https://github.com/godotengine/godot/pull/122315/files)
beschreiben die falsche Reihenfolge von Materialprüfung und `COLOR_0`-Abfrage.
Der Fix wurde laut [Maintainerkommentar](https://github.com/godotengine/godot/pull/122315)
für 4.7.3 übernommen. Der vorhandene Projektprüfstand verwendet 4.7.2.

Eine Enginefreigabe erfordert deshalb die reale Wiederholungsprüfung des
produktiven Importwegs einschließlich korrekter Materialflags und linearer
Farbinterpretation. Ein erfolgreicher GLB-Binärtest allein schließt diesen
Fehler nicht aus. Das Materialsuffix `-vcol` ist kein geeigneter Ersatz, weil
es zusätzlich die sRGB-Auslegung verändert. Aktuelle Adapter- und
Engineergebnisse werden separat protokolliert.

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
- Zwei zusätzliche eng gerahmte Detailansichten der heißen Arbeitszone und der Werkbank unter demselben neutralen Referenzstandard.
- `engine_contract.json`, `build_report.json` und `SHA256SUMS.txt`.

`--render-engine none` ist ausschließlich ein ausdrücklich gekennzeichneter
technischer Lauf. Er behauptet keine visuelle Prüfung.

## Historischer r5b-Nachweis – Dachfreigabe zurückgezogen

Der vollständige Lauf r5b erzeugte 63.302 Dreiecke, 80 Meshes, 111 Surfaces
und 24 Materialien. Er bestand 24 Blender-Prüfungen und neun unabhängige
Artefakttests. Auf exakt dem Haupt-GLB mit SHA-256 `c7fe965308a3c0a5e478fa2be049918d055d5262067192e441e7348340c814c5`
bestand anschließend der separate Godot-4.7.2-Gate 548 reale Prüfungen,
einschließlich aller sechs Wege und der verlangten Vertexfarben. Der
produktive Adapter reparierte fünf Importflags; Originalmaterialien und
Texturen blieben bewahrt.

Diese Tests erfassten die später entdeckte Dachorientierung nicht. Die
historischen Messwerte werden nicht auf Revision 3 übertragen. Der tatsächliche
neue Haupt-GLB und alle neun Einzelexporte erhalten eigene Hashbindungen und
erneute Prüfungen.

Der [Handoff](HANDOFF.md) enthält die vollständigen Dateinamen, tatsächlichen
Hashes, geschlossenen konkreten Sichtbefunde und verbleibenden Gates. Das
[maschinenlesbare Produktionsprotokoll](production_evidence.json) ist aus
den wirklichen r5b-Dateien, Testlogs und dem exakt gebundenen Enginebericht
erzeugt. Kein früherer r3-/r4- oder anderer CI-GLB wurde als Nachweis für diesen
Hash übernommen. Headless-Engineprüfungen sind keine GPU-/Android-Abnahme.

## Echte Prüfungen

Der Blenderlauf prüft endliche Geometrie, UVs und Tangenten, unabhängige
Werkzeughierarchien, eindeutige Griffmarker, tatsächliche Blasebalgverformung,
Rückkehr zur Startpose, keine Shape-Key-Überschwinger und eingebettete GLB-PBR-
Kanäle. Beim Einzelexport wird die Gebäudeplatzierung anschließend verifiziert.

```bash
python tools/art/valdora_fabrica01/test_outputs.py \
  --output /absolute/new/fabrica01

blender --background --factory-startup --python-exit-code 1 \
  --python tools/art/valdora_fabrica01/test_surface_orientation.py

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
