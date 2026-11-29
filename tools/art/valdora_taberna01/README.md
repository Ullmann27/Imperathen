# Valdora Taberna 01 – reproduzierbare Produktions- und Engine-Prüfung

Ausgangsrevision: `f1c8bff0f3c821a9c0c3f461efa5289e6a6a3f01`, historisches Higgsfield-Atelier Revision 2. Die historischen Originalquellen bleiben in Git erhalten. Die neue lokale Produktion überschreibt weder das Atelier noch vorhandene Ausgabedateien. Sie ist ein Assetkandidat; die bestehende Dorfplatzierung wird nicht ersetzt.

## Blender-Reproduktion

Tatsächlich ausgeführt mit Blender **4.3.2**, Cycles CPU und Godot **4.7.2.stable.official.ed1daf0bf**. Die ursprünglichen Quellen stammen aus Blender 5.2; der neue Wrapper erlaubt 4.3+ beziehungsweise 5.x und prüft benötigte Fähigkeiten zur Laufzeit. Eine vollständige Wiederholung dieses neuen Wrappers unter allen zugelassenen Versionen ist damit nicht behauptet.

```sh
blender --background --factory-startup --python-exit-code 1 \
  --python tools/art/valdora_taberna01/build.py -- \
  --output /absolute/new-empty/taberna
```

Die Ausgabe enthält das tatsächliche GLB, die bearbeitbare BLEND-Datei, fünf PNG-Ansichten, `build_report.json` und `SHA256SUMS.txt`. Die fünf Ansichten sind Front, Rückseite, Seite, Dreiviertel und Cutaway. Die technischen Render verwenden 50 mm, f/11, 5500-K-Licht und einen neutralen Hintergrund. Kamera und Beleuchtung des ursprünglichen Ateliers bleiben in der gespeicherten Szene erhalten; die temporäre technische Renderausstattung wird entfernt. Die Ansichten werden tatsächlich durch Blender erzeugt; sie sind keine KI-Bildersetzung für Geometrie.

Standard: Cycles auf CPU, 1100 × 820 Pixel, 48 Samples, acht Renderthreads. Der optionale OpenImageDenoise-Dienst ist nicht vorausgesetzt, da die lokale Blender-Distribution Cycles ohne dessen Unterstützung enthält. `--render-engine eevee` wählt eine tatsächlich vorhandene Eevee-Kennung; dafür muss ein Grafik-Kontext verfügbar sein. `--render-engine none` exportiert dieselbe Modellfamilie und kennzeichnet Render ausdrücklich als nicht ausgeführt. `--include-blockout` ergänzt eine Blockout-Ansicht. `--views front,rear,side,three_quarter,cutaway` wählt eine eindeutige Teilmenge; wiederholte Namen werden vor Ausgabe zurückgewiesen.

Die optionale Ansicht `rear_cutaway` zeigt zusätzlich Küche und beide vollständigen Schlafkammern, die im vorderen Cutaway durch die Zwischenwand verdeckt sind. Eine bereits vorhandene finale BLEND kann dafür in einem frischen Prozess ausschließlich eingelesen werden:

```sh
blender --background --factory-startup --python-exit-code 1 \
  --python tools/art/valdora_taberna01/render_interior.py -- \
  --source /absolute/taberna/valdora_taberna_01.blend \
  --output /absolute/new-empty/interior-review
```

Diese Ergänzung erzeugt ein tatsächliches 1400 × 1000-Cycles-Bild mit 64 Samples und einen Hashbericht. Sie speichert keine BLEND, exportiert keine Geometrie und kontrolliert die Quelldatei vor/nach dem Render. Im Render werden ausschließlich die benannten hinteren Wand- und Dachkollektionen ausgeblendet; der Bericht enthält ihre tatsächlichen Objektnamen.

Die Wrapper-Sicherung verlangt Hintergrundbetrieb und `--factory-startup`, eine nicht geladene Arbeitsdatei und ein leeres Ausgabeverzeichnis. Existierende Ergebnisse, geöffnete Originale und ungültige/mehrfach benannte Ansichten werden abgewiesen. Diese Schutzregeln sind mit echten Blender-Prozessen getestet:

```sh
python -m unittest discover -s tools/art/tests -p 'test_taberna_build_safety.py' -v
```

## Konkrete geometrische Korrekturen

Der historische Export besitzt 116 Meshbaugruppen, 75.818 Dreiecke, 146 Materialprimitiven, 18 Materialfamilien und 54 eingebettete Texturen. Diese Mengen bleiben erhalten.

1. **Hinterer Küchenzugang:** Die früheren strukturbezogenen Strahlen konnten die Tür durchqueren, aber die tatsächliche CharacterCore-Kapsel blieb am Herd stehen. Der vollständige Herd einschließlich Kohlen und Kochgeschirr wurde 0,65 m in Blender-Y nach innen verschoben. Lokale Pivots, UVs, Objektidentitäten und relative Abstände innerhalb dieser Gruppe bleiben erhalten. Der Kapseltest verwendet unveränderte reale Meshkollisionen, keine Tür-Ausnahme.
2. **Sockelkontakt:** Die unterste vorhandene äußere Mauersteinreihe begann 81 mm über der Fundamentoberseite. Nur ihre Unterseite wurde bis Z=0 verlängert; ihre Oberkante und die höheren Reihen bleiben unverändert. Damit wird die im Referenzrender sichtbare schwarze Lücke geometrisch geschlossen.
3. **Möbelkontakt:** Die fünf vollständigen Innenausstattungsgruppen inklusive aufliegender Gegenstände wurden um 11,5 mm abgesenkt. Ihr gemeinsamer Ausgangspunkt liegt dadurch auf der höchsten tatsächlich erzeugten Bodenplattenhöhe von 0,0685 m. Die geringe Variation zwischen einzelnen Bodenplatten bleibt sichtbar.

Es wurden keine Türen aus Kollisionen entfernt, keine aktiven Tests gelöscht und keine Laufzeit-Bewegungsregeln geändert.

## Godot-Import und körperliche Begehung

```sh
python tools/art/valdora_taberna01/run_engine_gate.py \
  --asset /absolute/new-empty/taberna/valdora_taberna_01.glb \
  --output /absolute/new-empty/taberna-godot-check
```

Der Runner legt eine isolierte Projektkopie nur aus den tatsächlich erforderlichen Produktionsdateien an. Er importiert den öffentlichen `prototype/assets/characters/frontier_legionary_0.glb` und verwendet die unveränderte CharacterCore-Szene, den vorhandenen LocomotionGraph und die nativen Foot-/Body-Modifier. Er benötigt keinen privaten Marcus und erzeugt keine Ersatzfigur. Fehlende Quelldateien werden als Fehler gemeldet. Keine `.uid` wird manuell erzeugt; der Importcache entsteht ausschließlich durch Godot in der isolierten Projektkopie.

Der Test importiert das tatsächliche Taberna-GLB mit `GLTFDocument`, prüft sämtliche Meshattribute und PBR-/ORM-Kanäle und erzeugt aus **allen 116** realen Baugruppen konkave Kollisionen. CharacterCore führt seine eigene kollisionsaufgelöste Bewegung mit der existierenden Kapsel von 1,78 m Höhe und 0,29 m Radius aus. Geprüft werden Haupteingang, Küchentür, beide Gästezimmer und rückwärtiger Küchenzugang. Der Gästezimmerweg beginnt auf dem echten Boden, nicht auf einer Bank. Eine Negativkontrolle muss an einer tatsächlichen Außenwand stoppen; die gemessene Bewegung muss dort auslaufen.

Die festgelegte 60-Hz-Ausführung ist ein deterministischer Physiktest, **kein Performancebenchmark**. `summary.json` und `engine_report.json` enthalten den SHA-256 des geprüften GLB, die Hashes sämtlicher kopierter Produktionsquellen, Import-/Laufzeit-Exitcodes und die ungekürzten Logs. Eingabe-GLB und Produktionsquellen werden nach dem Lauf erneut auf Unverändertheit geprüft. Vorherige Ausgaben werden nicht überschrieben. Godot-Skriptfehler im Log führen auch bei Prozess-Exitcode 0 zum Fehlschlag; die Fehlererkennung wird vom bestehenden `tools/check_prototype.py` übernommen.

Der gleiche finale Prüfstand wurde an der ursprünglichen reproduzierten Datei und an der korrigierten Datei ausgeführt. Am Ausgangsmodell schlägt genau der hintere Küchenweg fehl. Am korrigierten Kandidaten bestehen alle 605 Prüfungen. Damit wird der verursachende Geometrieunterschied überprüft.

Für andere statische PBR-Modelle steht ein kleiner generischer Importpfad bereit:

```sh
python tools/art/valdora_taberna01/run_engine_gate.py \
  --family generic --asset /absolute/bake_fixture_01.glb \
  --output /absolute/new-empty/baker-godot-check
```

Dieser Pfad prüft tatsächliche GLB-Geometrie, Attribute, StandardMaterial3D, sämtliche ORM-Selektoren und reale Dreiecks-Kollisionen, ohne Taberna-Abmessungen oder Zimmerwege auf ein fremdes Modell anzuwenden. Er wurde auch am neu erzeugten Cycles-Baker-Prüfmodell ausgeführt.

## Wiederverwendung für weitere begehbare Gebäude

```sh
python tools/art/valdora_taberna01/run_engine_gate.py \
  --family building --asset /absolute/building.glb \
  --contract /absolute/engine_contract.json \
  --output /absolute/new-empty/building-godot-check
```

Der JSON-Vertrag hat `schema_version: 1`, eine nicht leere `asset_id`, die erwarteten positiven Ganzzahlen `expected.meshes`, `expected.surfaces`, `expected.triangles` und `expected.materials` sowie eine nicht leere Liste `routes`. Jede Route besitzt eine eindeutige `id`, eine `start`-Position und eine nicht leere Liste `waypoints`. Vektoren sind drei endliche Zahlen in Godot-Metern (+Y aufwärts). `wall_control` enthält `start`, eine horizontale `direction` und `max_displacement_m` größer 0 und höchstens 2 m. Vertragsdatei und Quellen werden vor/nach dem Lauf gehasht.

Dieser Prüfstand ist für die tatsächlichen Erdgeschosswege der ersten Gebäudefamilien ausgelegt: Startpositionen müssen auf Bodenhöhe unter 0,20 m liegen; ein unkontrollierter Höhenanstieg über 0,80 m gilt als Fehler. Er stellt keine Abnahme von Obergeschossen, Leitern oder Navigation dar. Sämtliche GLB-Baugruppen erhalten echte Meshkollisionen. Zwischen Wegpunkten bleiben Position und Bewegung vollständig bei der vorhandenen CharacterCore-Instanz. Die zusätzliche negative Wandkontrolle verhindert einen Scheinerfolg durch fehlende Kollisionen. Der neue Vertragsweg wurde am realen Taberna-Modell mit 592 Prüfungen ausgeführt; drei fehlerhaft typisierte Vertragsfelder wurden in tatsächlichen Godot-Prozessen zurückgewiesen.

## Tatsächlicher Compatibility-Render in CI

```sh
LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s '-screen 0 1280x960x24 -nolisten tcp' \
  python tools/art/valdora_taberna01/run_engine_gate.py \
  --asset /absolute/taberna/valdora_taberna_01.glb \
  --output /absolute/new-empty/compatibility-check --render
```

`--render` fordert zusätzlich einen echten X11-/OpenGL-Kontext mit Godots Compatibility-Renderer. Der Test weist den tatsächlichen importierten Flächen den vorhandenen Shaderkandidaten mit ihren Albedo-/Normal-/ORM-Texturen zu, zeichnet das Modell und speichert reale trockene und nasse/verschmutzte Viewportbilder. Sichtbarer Bildkontrast, Mindestauflösung und eine messbare Pixeländerung bei geänderten Shaderparametern werden geprüft. Fehler bei Shaderkompilierung, Prozessausführung oder Bildausgabe lassen das Gate fehlschlagen. Der Headless-/Dummy-Pfad wurde als negative Kontrolle tatsächlich zurückgewiesen; er kann keinen Render-PASS erzeugen. Software-OpenGL ist kein Nachweis von Adreno-/Mali-Laufzeit oder visueller AAA-Qualität.

Der Workflow `.github/workflows/aeterna-asset-production-gates.yml` verwendet die bereits im Repository festgelegten Actions-SHAs, Godot 4.7.2 und Blender 4.3.2. Beide offiziellen Downloads werden vor Ausführung anhand der vom jeweiligen Anbieter veröffentlichten vollständigen Checksummenliste geprüft. Der Workflow startet nur auf `feature/aeterna-production-foundation-20261129` oder durch einen manuellen Dispatch dieses Zweigs. Er sichert echte Produktionsdateien, Bilder und Logs; es wird kein privater Charakter hochgeladen. Ein lokal syntaktisch geprüfter Workflow ist erst nach einem tatsächlichen CI-Lauf als bestanden zu dokumentieren.

Blenders gebündelter Python-Interpreter wird separat nachgewiesen; Ubuntu-Pythonpakete gelten nicht als dessen Abhängigkeiten. Vorhandene NumPy-/Pillow-Versionen des geprüften Blender-Archivs werden protokolliert. Fehlende Pakete werden ausschließlich für diesen Interpreter aus PyPI installiert, mit festen Kandidaten `numpy==1.26.4` und `Pillow==11.0.0`, Binär-Wheels und Installationsbericht samt Downloadhashes. Ein neuer tatsächlicher Blender-Prozess muss anschließend beide Bibliotheken importieren und mit Pillow ein PNG schreiben. Die vollständige Recovery-Unittest-Suite sowie Cleanup-, UV-, PBR- und Blender-Produktionsprüfungen bleiben obligatorisch. Der sparse Checkout enthält die tatsächlich wiederverwendeten `family_kit.py`- und `family_forge.py`-Quellen für Fabrica.

## Tatsächlich verbleibende Freigaben

### Dach- und Belichtungsbefund des CI-Stands 0160afc

Der tatsächliche CI-Lauf `46276064038` bestand seine damaligen Import-, Bewegungs- und Shaderfunktionsprüfungen. Die anschließende Sichtprüfung der gespeicherten Compatibility-Bilder lehnte Fabrica wegen fehlender bzw. streifiger Dachflächen ab. Der unabhängige Vergleich mit der gespeicherten BLEND-Datei bestätigte widersprüchlich gerichtete Nachbarflächen bereits im Produktionsmesh. Übereinstimmende Vertexnormalen allein konnten diesen Fehler nicht erkennen. Der technische Render-PASS war deshalb **keine Geometrie- oder Sichtfreigabe**.

`asset_review_checks.gd` prüft jetzt die tatsächlichen importierten Dreiecke über alle Materialflächen: gemeinsame Kanten müssen bei genau zwei Nachbarn entgegengesetzt durchlaufen werden. Deklarierte offene Außenflächen werden zusätzlich gegen ihre autorenseitig festgelegte Welt-Richtung geprüft. `oriented_exterior_meshes` benötigt `mesh`, `direction`, `minimum_absolute_dot` und `minimum_triangles`; `winding_consistency_meshes` enthält eindeutige reale Meshnamen. Der Prüfer verändert weder Winding noch Normalen oder Material-Culling. Nichtmanifold-Kanten werden getrennt berichtet; dies ist kein vollständiger geometrischer Beweis.

Optionale `roof_underside_probes` enthalten eindeutige `id`, `from`, `to` und nicht leere `allowed_meshes`; `roof_opening_probes` benötigen `id`, `from`, `to`. Alle Strahlen verlaufen aufwärts in Godot-Metern und verwenden echte einseitige Meshkollisionen mit `hit_back_faces=false`. Unterseiten müssen den benannten Körper und eine abwärts gerichtete Normale treffen; die Rauchöffnung muss frei bleiben. `interior_review.position` und `.target` erzeugen zusätzlich `compatibility_interior_roof.png` aus dem echten Gebäudeinneren. Vier Strahlen ersetzen keine flächendeckende Dachprüfung; das Innenbild bleibt separat zu sichten.

Der echte r6b-Lauf auf Godot 4.7.2 bestand 558 Assertions gegen GLB-SHA256 `6f8b924a9814571f87da5fa6a3c71729fdd5d5a49083256c8685eb9a00282b0f`: 82 Meshes, 113 Surfaces, 67.267 Dreiecke, alle sieben deklarierten Dachbaugruppen ohne gerichtete Kantenkonflikte, vier bestätigte Unterseiten und eine freie Rauchöffnung. Belege liegen in `artifacts/engine_qa/fabrica01_r6b_complete_gate/`. Dieser Lauf ist ausdrücklich Headless; der anschließende tatsächliche Grafiklauf ist ein eigenes Gate.

### Sichtbarkeit und Shadernachweis je Variante

Der mitgelieferte Fixture-Adapter `prototype/scripts/tests/asset_render_materials.gd` verwendet den vollständigen versionierten `valdora_prop_mobile.gdshader` als gemeinsame Quelle. Er erhält das **tatsächlich importierte** Culling jedes Materials. Der Adapter verändert keine Importmaterialien. Nur bei `CULL_DISABLED` ersetzt er genau die einmal vorhandene `render_mode`-Deklaration; der restliche Shadertext einschließlich aller PBR-Berechnungen bleibt identisch. Transparente und Front-Cull-Materialien werden als nicht unterstützte Kandidaten zurückgewiesen.

| Tatsächliche Familie | Importierte Sichtbarkeit | Geprüfter Shader |
| --- | --- | --- |
| Fabrica r6b | 24 einseitige Materialfamilien | Unveränderter versionierter `CULL_BACK`-Kandidat |
| Taberna | 18 doppelseitige Materialfamilien | Aus derselben Quelle abgeleitete `CULL_DISABLED`-Variante |
| Baker-Testblatt | Ein doppelseitiges Material | Aus derselben Quelle abgeleitete `CULL_DISABLED`-Variante |

Jeder Renderbericht benennt den Fixture-Adapter mit Dateihash sowie die tatsächlich gezeichneten Varianten, ihre Surfacezahlen und getrennte Shadercode-SHA256-Werte. Ein Render der abgeleiteten Variante beweist nicht, dass der unveränderte einseitige Kandidat doppelseitige Modelle gleich darstellt. Die neuen Geometrieprüfungen laufen vor der Materialzuweisung; ein Fehler im Fabrica-Dach kann damit nicht durch Culling-Abschaltung verdeckt werden.

Die doppelseitige Normalbehandlung kommt aus dem tatsächlichen Godot-4.7.2-Renderer: [material_storage.cpp](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/storage/material_storage.cpp) setzt bei `cull_disabled` `DO_SIDE_CHECK`; [scene.glsl](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/shaders/scene.glsl) kehrt die rückseitige Normale vor dem Fragmentteil um. Der Kandidat fügt keine zweite Umkehr hinzu.

### Neutrale Prüfbühne und negative Kontrollen

Die alte Fabrica-Aufnahme hatte 76.161 von 691.200 Pixeln mit mindestens einem Kanal ab 254 und 29.602 nahezu weiße Pixel (alle RGB ab 250). Diese breiten Detailverluste sind im neutralen Technikbild unerwünscht. Der Bühnenpfad verwendet weißes Richtungslicht 0,65, weißes Umgebungslicht 0,35, Filmic-Tonemapping, feste Belichtung 0,30 und Weißpunkt 2; die Materialalbedo wird zur Belichtungskorrektur nicht verändert. Für diese konkrete Bühne gelten weiterhin höchstens 1 % kanalweise geclippte und 0,1 % nahezu weiße Pixel. Kleine Glanzpunkte bleiben zulässig. Diese Grenzen gelten nicht pauschal für Spielbeleuchtung oder stilistische Abnahme.

Der Zwischenlauf `46280632004` bestand die vollständigen 56 Vertex-/Reimport- und 24 Review-Fixtures sowie 608 Taberna-Engine-Assertions. Die tatsächliche Taberna-Aufnahme mit Belichtung 1,0 scheiterte anschließend unverändert an der Clippinggrenze: 44.312 von 691.200 Pixeln hatten einen roten Kanal ab 254, davon 5.173 zusätzlich einen grünen. Nahezu weiße Pixel gab es keine. Die eingebettete Dachalbedo selbst reichte im roten Kanal nur von 107 bis 198; breite Ausgabesättigung war daher kein bereits weißes Ausgangsbild. Der Befund wurde nicht durch höhere Grenzwerte freigegeben.

Die exakte [Compatibility-Shaderquelle von Godot 4.7.2](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/shaders/scene.glsl) führt im verwendeten Pfad Tonemapping und `linear_to_srgb` getrennt für Basis- und additives Licht aus und addiert die Ergebnisse danach. [rasterizer_scene_gles3.cpp](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/rasterizer_scene_gles3.cpp) weist schattierte Richtungslichter diesem additiven Pfad zu. Filmic allein begrenzt die anschließend addierte Summe deshalb nicht auf den darstellbaren Bereich.

Die feste Belichtung 0,30 folgt einer Rechnung mit den tatsächlichen [Filmic-/sRGB-Funktionen](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/shaders/tonemap_inc.glsl): Für ein vereinfachtes diffus weißes Referenzmaterial und die Beiträge 0,35 sowie 0,65 ergibt sich eine addierte sRGB-Komponente von ungefähr 0,959 statt 1,510 bei Belichtung 1. Dies ist eine begründete Ausgangseinstellung, kein Beweis für sämtliche BRDFs, Glanzlichter oder realen Pixel. Das eigentliche Clippinggate und die unabhängige Sichtprüfung entscheiden weiterhin über die Aufnahme. Materialdaten, Schatten und Renderer bleiben erhalten.

Der neue Renderlauf speichert zusätzlich `compatibility_reference_exposure_1.png` bei der vorherigen Belichtung. `exposure_pixel_gate` dokumentiert die tatsächlich gemessene Bildänderung, die Referenz-Clippingwerte und beide Einstellungen. Der Referenzframe ist ausdrücklich nur eine Diagnose und keine akzeptierte Neutralaufnahme. Seine Pixel oder Hashes werden nicht als korrigierter Render ausgegeben. Die Hauptaufnahme und die separate Innenaufnahme müssen die ursprünglichen Clippinggrenzen erfüllen.

`run_review_checks_gate.py` führt echte Godot-Fixtures aus: native Plane-Winding, vollständig invertierte Schale trotz passender Normalen, einzelne verdrehte Nachbarfläche, falsche Normalen, fehlendes Mesh, fehlende Vertragsfelder, endliche JSON-Zahlen mit Float32-Überlauf, reale Unterseiten-/Öffnungsstrahlen sowie erhaltene und nicht unterstützte Materialvarianten. Die Bildkontrollen akzeptieren kleine Glanzpunkte und lehnen weiße bzw. einzelne ausgebrannte Farbkanäle ab. Optional können `--negative-asset`, `--negative-contract` und `--negative-image` unveränderte frühere Fehlerdateien prüfen. Der Lauf mit den tatsächlichen alten CI-Dateien bestand 26 Assertions, gerade weil jene fehlerhaften Dateien zurückgewiesen wurden. Headless-Shader-Ressourcenprüfungen werden dabei ausdrücklich nicht als GPU-Kompilation ausgewiesen.

Der Shaderkandidat wird als Godot-Ressource geladen und seine opt-in Grundeinstellungen werden geprüft. Ein Headless-Lauf mit Dummy-Renderer beweist **keine GPU-Shaderkompilierung und keinen Engine-Render**. Der lokale Xorg-Versuch scheitert an der nicht erlaubten Unix-Socketerzeugung; es wurde keine unsichere Netzwerkfreigabe als Ersatz geöffnet.

Die neutralen Blender-Ansichten wurden geprüft. Materialaufbau, vollständige Raumaufteilung und Einrichtung sind sichtbar. Wiederholte Dach-/Bodenstruktur, teilweise scharfe Möbelkanten und feinere Gebrauchsspuren benötigen weitere Veredelung; deshalb gibt es noch keine AAA-Sichtfreigabe. Die prozedurale AO in den Taberna-Texturen bleibt ausdrücklich eine Oberflächennäherung; das separate neue Cycles-Baking-Werkzeug macht daraus nicht automatisch einen geometrisch gebackenen Taberna-Atlas.

Offen bleiben Navigation und NPC-Smart-Object-Anbindung im tatsächlichen Spiel, gameplaygerechte Kollisionsvereinfachung/LOD, Grafikprofile, Compatibility-/Mobile-Engine-Render, vollständige Spielintegration und reale Android-/Thermalabnahme. Vorhandene Warmlicht-Atelierbilder, technische Blender-Render und Engine-/Geräteabnahme werden getrennt geführt. Die lokalen Blender- und Engine-Berichte sind kein Ersatz für diese späteren Gates.
