# IMPERATHEN – Texturwerkstatt und Cycles-Baker

Die vorhandene Texturwerkstatt bleibt die gemeinsame Implementierung für Bildverarbeitung, Prüfsummen und ORM-Packing. `bake_pbr.py` ergänzt tatsächliche High-/Low-Projektion in Blender. Originale werden nicht gespeichert oder überschrieben; jede Ausgabe benötigt ein neues Verzeichnis.

## Vorhandene Oberflächen aufbereiten

Python 3 mit NumPy und Pillow; quadratische, opake 8-Bit-Eingaben mit 128–2048 Pixeln. Albedo ist sRGB, Datenmaps sind linear. ORM: Rot = AO, Grün = Roughness, Blau = Metallic. AO wird nicht in die Albedo multipliziert.

```sh
python tools/art/asset_materials/prepare_pbr.py \
  --albedo oak.png --height oak_height.png --ao oak_ao.png \
  --roughness-map oak_roughness.png --output /new/oak01 \
  --source "Konkreter dokumentierter Ursprung" --license "Konkrete Lizenz"
```

Bereits vorhandene Tangent-Space-Normals werden mit `--normal-map oak_normal.png` weiterverwendet. `--normal-convention opengl` ist der Standard; `directx` invertiert den grünen Kanal genau einmal. Importierte Normalen müssen RGB, opak, endlich und annähernd normiert sein. Nahtblendung wird im signierten Vektorraum normalisiert. `--height`, `--infer-relief` und `--normal-map` schließen einander aus. Quellhash und Normal-Konvention stehen im Manifest.

`--infer-relief` und `--infer-roughness` sind ausdrücklich benannte Heuristiken. Ohne Height/Inference/Normal-Quelle entsteht eine flache Normalmap, ohne AO neutrales Weiß. Aus einem Farbfoto wird keine angeblich gemessene Geometrie-AO erfunden. Gegenüberliegende Kanten werden angenähert; eine nahtlose Kante bestätigt weder Schattenfreiheit des Fotos noch unauffälliges Tiling. Ergebnis: `albedo.png`, `normal.png`, `orm.png`, `manifest.json`.

## Tatsächliche High-/Low-Projektion

```sh
blender --background --factory-startup --python-exit-code 1 \
  --python tools/art/asset_materials/bake_pbr.py -- \
  --input /sources/asset.blend --low Low --high High \
  --asset-id authored_asset_01 --output /new/authored_asset_01 \
  --source "Konkrete Produktionsquelle und Revision" --license "Konkrete Rechte" \
  --size 1024 --samples 32 --threads 4 --margin 12 \
  --ray-distance 0.20 --ray-extrusion 0.08
```

Mehrere `--high`-Argumente sind zulässig. `--uv Name` wählt einen tatsächlich vorhandenen Atlas. Die Entfernungen sind Meter und müssen zum Asset passen. Der vorliegende Workflow ist unter Blender **4.3.2 / Cycles CPU** ausgeführt; ein vollständiger Bake unter Blender 5.x ist noch nicht nachgewiesen.

### Verbindlicher Eingabevertrag

- Statische, opake High-/Low-Meshes; ein Blender-Unit entspricht einem Meter. Unausgewertete Low-Modifier, Skinning, Vertex-Groups, Shape Keys und animierte oder constraintgesteuerte Low-Objekte werden abgewiesen. Dafür wird keine scheinbare Charakter-Bake-Freigabe ausgegeben.
- Der Low-Atlas liegt in [0,1], besitzt keine flächenpositiven Überlappungen und keine degenerierten UV-Dreiecke. Jedes Low-Dreieck muss bei der gewählten Auflösung mindestens ein Pixelzentrum im Inneren enthalten. Diese Mindestabdeckung ist keine künstlerische Texeldichte-Abnahme.
- Der gewählte Low-Atlas wird als einziger UV-Layer der Produktionskopie exportiert. Zusätzliche Quell-UV-Layer bleiben in der Originaldatei erhalten.
- Direkte Principled-Materialien mit Base Color, Roughness, Metallic und Normal. Abweichende oder verknüpfte weitere Principled-Eingänge werden gegen die tatsächlichen Blender-Defaults geprüft und abgewiesen: beispielsweise Transmission, Coat, Emission, Subsurface und abweichender Specular. Der Export erzeugt keine stillschweigend opake oder optisch vereinfachte Ersatzoberfläche.
- Effektive Materialslots mit `link=OBJECT` werden auf der temporären Kopie auf DATA normalisiert; Materialzuordnung und Quellwerte bleiben erhalten. Fehlende Slots und Materialgraphen außerhalb des Vertrags werden abgewiesen.
- Unanimierte Empty-Nachkommen des Low-Objekts dienen als bereits vorhandene Marker. Ihre Namen und Welttransformationen werden erhalten. Fremde Eltern-Meshes und sonstige Objekte der Quelldatei werden nicht in `.blend` oder GLB übernommen.

### Gemessene Projektion und Ausgabe

Cycles berechnet zuerst einen weißen Low-only-Pass ohne Padding. Der anschließende weiße High-to-Low-Pass muss **jeden** erfassten Zieltexel erreichen. Ein fehlender Texel verwirft die Produktion. Der zusätzliche dreiecksweise Raster-Gate verhindert, dass eine unprojizierte Fläche mit unsichtbar kleiner UV-Insel aus dieser Prüfung verschwindet.

Albedo wird unbeleuchtet aus den tatsächlichen Base-Color-Eingängen projiziert; damit bleiben auch metallische Flächen erhalten. Tangent-Normal und AO werden tatsächlich gebacken. Roughness und Metallic werden aus den vorhandenen Eingängen projiziert, nicht aus Albedo geschätzt. Albedo wird einmal von linear nach sRGB kodiert, Datenmaps bleiben linear. Normalen werden geprüft; nur unbenutzter Atlas-Hintergrund erhält eine flache Normalfarbe.

Die Ausgabe enthält sechs PNGs, isolierte `.blend`, selbständige `.glb` und `bake_report.json`. Der vorhandene GLB-Prüfer bestätigt Geometrie, eingebettete Texturen, Tangenten und die gemeinsame ORM-Bildressource. Die Objektmenge im GLB muss genau Low plus vorhandenen Markern entsprechen. Der Originalhash und verwendete externe Bildquellen werden nach dem Job erneut geprüft. Fehler hinterlassen kein abgeschlossenes Ausgabeasset.

## Tatsächlich ausgeführte Regressionen

```sh
python -m unittest discover -s tools/art/asset_materials -p 'test_*.py' -v

blender --background --factory-startup --python-exit-code 1 \
  --python tools/art/asset_materials/blender_bake_regression.py -- \
  --output /new/bake-regression
```

Am 29.11.2026: **27 Python-Tests bestanden**, Python 3.12.14, NumPy 2.3.5, Pillow 13.0.0. **Acht tatsächliche Blender/Cycles-Regressionen bestanden**: korrekte Projektion und PBR-Werte, verworfene Projektionslücke, ungültiger Atlas, geschützte Morphquelle, ungerasterte Fläche, nicht unterstützte Materialeigenschaften, OBJECT-Materialslots und konsistenter Mehrfach-UV-Export. Der positive Test benutzt zwei unterschiedlich metallische und raue Oberflächen sowie eine geometrisch gewellte High-Quelle. Er misst tatsächlich gebackene Pixel und Normalvariation.

Der Referenzlauf hat 13.456 Zieltexel und null Projektionslücken. Das ist eine synthetische Qualitätsprüfung der Pipeline, kein neu produziertes historisches Asset. Originalhashes, Marker und ausgeschlossene private Eltern-Geometrie werden geprüft. Ein unabhängiger Wiederholungslauf der ursprünglichen Fehlertests bestätigt die Reparaturen. Die historischen zwölf Tests des Ausgangsstands bleiben als Teil der erweiterten Suite erhalten.

Godot-Import wird mit dem bestehenden isolierten Asset-Gate ausgeführt:

```sh
python tools/art/valdora_taberna01/run_engine_gate.py \
  --asset /new/bake-regression/valid_baked/bake_fixture_01.glb \
  --output /new/baker-godot-gate --family generic
```

Ein Headless-Import bestätigt keinen GPU-Render. Historische Eignung, visuelle Materialabnahme, Gameplay-Anbindung, Android-Laufzeit und thermische Messungen bleiben separate Gates. Es wurden keine CC0-Fotos oder kostenpflichtigen Oberflächen für diesen Test bezogen; die Fixture ist originale analytische Testgeometrie.
