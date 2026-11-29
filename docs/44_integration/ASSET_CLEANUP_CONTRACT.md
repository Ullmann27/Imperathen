# Kontrollierte Asset-Aufbereitung

Stand: 2026-11-29. Ausgangsbasis: `f1c8bff0f3c821a9c0c3f461efa5289e6a6a3f01`.

**Korrektur nach gezielter Exportprüfung:** Die frühere technische Cleanup-Freigabe des Adult-Roundtrips ist zurückgenommen. Der installierte Blender-glTF-Exporter entfernte eine vorhandene positive Tunika-Gewichtung. Der aktuelle Cleanup-Stand sperrt diese Quelle vor Bearbeitung. Der unveränderte Original-GLB bleibt als eigenständiger Rohkandidat erhalten; dessen separate Godot-Ressourcenprüfung bestätigt keine Erhaltung durch Cleanup.

## Zuständigkeit und Aufruf

`tools/art/cleanup_imperial_asset.py` bereitet explizit ausgewählte Asset-Familien in einem neuen Produktionsverzeichnis auf. Das Werkzeug verwendet den vorhandenen binären GLB-Prüfer `inspect_meshy_glb.py` und den gemeinsamen UV-Prüfer `asset_materials/uv_audit.py`. PBR-Erzeugung und High-/Low-Baking bleiben unter `tools/art/asset_materials/`; Cleanup implementiert keinen zweiten Baker. WorldModel, CharacterCore und EquipmentComponent bleiben unverändert.

Das Werkzeug läuft ausschließlich in einem frischen Blender-Prozess:

```sh
blender -b --factory-startup --python-exit-code 1 \
  --python tools/art/cleanup_imperial_asset.py -- \
  --manifest /absolute/path/job.json \
  --output /absolute/path/new-production-directory
```

Das Zielverzeichnis darf noch nicht existieren. Es gibt keinen Überschreibschalter. Relative Quellen werden relativ zur Jobdatei aufgelöst. Zulässige Quellen sind `.blend` und eigenständige `.glb` ohne externe Ressourcen. Blender-Skripte in Quelldateien werden nicht automatisch ausgeführt.

Vollständige CLI und 26 tatsächliche Blender-Regressionen sind unter Blender 4.3.2 ausgeführt. Cleanup, Pivot, Materialprüfung und GLB-Export einer Kopie des vorhandenen Valdora-Arbeitstisches wurden außerdem unter gehostetem Blender 5.2.0 LTS ausgeführt. Der gehostete Dienst beendet bei `open_mainfile` seinen Ausführungskanal; deshalb besteht dort keine Abnahme der vollständigen CLI. Diese Grenze wird nicht durch eine simulierte Prüfung ersetzt.

## Jobmanifest

Das folgende Schema-Beispiel setzt die ausdrücklich genannten, tatsächlich im jeweiligen Produktionsfile anzulegenden Namen voraus; es behauptet keine vorhandenen Assets oder Marker:

```json
{
  "schema_version": 1,
  "source": "originals/weapon_family.blend",
  "provenance": "Konkreter Ursprung und Produktionsrevision",
  "license": "Konkrete Nutzungsgrundlage",
  "distribution": "private",
  "assets": [
    {
      "asset_id": "example_weapon",
      "kind": "weapon",
      "objects": ["AUTHORED_WEAPON_ROOT"],
      "pivot": "grip",
      "grip_marker": "Handle_Grip",
      "two_handed": true,
      "secondary_grip_marker": "Secondary_Grip",
      "required_markers": ["Handle_Grip", "Secondary_Grip"],
      "localize": false,
      "uv_mode": "repeat",
      "require_textures": true,
      "policy": {
        "merge_distance_m": 0.0,
        "remove_loose_vertices": false,
        "remove_degenerate_faces": false,
        "recalculate_normals": true,
        "preserve_custom_normals": true,
        "smooth_angle_degrees": 35.0,
        "apply_transforms": false,
        "bevel_m": 0.0,
        "weighted_normals": false
      },
      "mesh_policies": {},
      "lods": [],
      "actions": []
    }
  ]
}
```

`kind` ist `prop`, `building`, `weapon` oder `character`. Je Familie ist genau eine Auswahl durch `objects` oder `collection` erforderlich. Namen werden exakt geprüft; fehlende Objekte, unbekannte Optionen und doppelte Asset-IDs führen zum Abbruch. Objekt-Auswahl umfasst deren Nachkommen. Eine Collection-Auswahl umfasst ihre tatsächlichen Objekte einschließlich Untercollections. Mehrere Einträge erzeugen getrennte, jeweils aus derselben unveränderten Quelldatei geladene Familien.

`distribution` ist standardmäßig `private`. Private Ausgaben sind innerhalb eines Git-Checkouts verboten. `project_public_approved` ist eine bereits vorhandene Freigabe des konkreten Assets, kein Freigabeverfahren und keine durch das Werkzeug verliehene Lizenz. Herkunft und Lizenz sind Pflichtangaben. Private Figuren und fremde Projekte dürfen dadurch nicht als IMPERATHEN-Freigabe umetikettiert werden.

## Isolierung und Originalschutz

Vor Bearbeitung wird die ausgewählte Familie einschließlich notwendiger Armature-/Empty-Vorfahren in eine eigene temporäre Blender-Bibliothek geschrieben und wieder geladen. Ein impliziter Mesh-Vorfahr ist verboten: Die Auswahl einer Waffe unter einem Körpermesh darf den Körper nicht automatisch mitnehmen. Erforderliche Körpergeometrie muss ausdrücklich Teil der ausgewählten Familie sein.

Zusätzlich wird der tatsächliche Blender-ID-Verweisgraph geprüft. Nicht ausgewählte Objekte und Verweise auf andere Szenen werden abgelehnt. Das betrifft insbesondere Shader-Koordinatenobjekte, Objektzeiger in Custom Properties, Collection-Instanzen und externe Bone-Control-Meshes. Nach Reload muss die vollständige Menge aller `bpy.data.objects` genau der isolierten Szene entsprechen. Die Prüfung beschränkt sich nicht auf sichtbare Szenenobjekte.

Es gibt keine pauschale Löschung unerwarteter Abhängigkeiten. Ein betroffener Produktionsstand benötigt eine bewusst erstellte, dokumentierte Quelle. Objekt-/Morph-Drivers, Geometry Nodes und externe Constraint-Ziele werden nicht ungeprüft gebacken. Nicht unterstützte Abhängigkeiten brechen den Job ab.

Beim GLB-Import wird die tatsächlich verfügbare Importer-Option `disable_bone_shape` verwendet. Sie verhindert lediglich die zusätzliche Erzeugung eines Blender-Editor-Icosphere-Kontrollmeshes, das in der GLB-Quelle nicht enthalten ist. Bereits in einer `.blend` gespeicherte Kontrollmesh-Verweise werden weiterhin normal geprüft und nicht entfernt.

Der SHA-256-Wert der Quelldatei wird vor und nach dem Job verglichen. Bei Erfolg erscheinen isolierte `.blend`, `.glb`, einzelne Prüfberichte und zuletzt `manifest.json`. Der relative GLB-Pfad im Manifest schließt den Asset-Unterordner ein. Bei Fehler entsteht `FAILED.json`, kein Abschlussmanifest; temporäre Teilausgaben werden entfernt. Eine bereits existierende Ausgabe bleibt unverändert.

## Geometrie, Maßstab und Normals

Ein Blender-Unit muss einem Meter entsprechen. Andere `scale_length`-Werte werden abgelehnt; das Werkzeug skaliert keine unbekannte historische Quelle stillschweigend um. Transformationen, negative Determinanten, lose Elemente, degenerierte Flächen, Randkanten, nichtmannigfaltige Kanten und Mesh-Inseln werden protokolliert.

Standardmäßig werden weder Vertices verschmolzen noch lose Bestandteile oder kleine Inseln gelöscht. Eine kleine Insel kann ein absichtlicher Beschlag oder Griff sein. Eine explizit gewählte Merge-Toleranz wird in Weltmetern angewendet und berücksichtigt nichtuniforme Skalierung. Das Entfernen loser Vertices und degenerierter Flächen benötigt jeweils eine eigene Option. Grenzwerte werden validiert.

Bei statischen Meshes ohne eigene Custom Normals werden Normalen nach Vorgabe neu berechnet und scharfe Kanten mit der aktuellen `Mesh.set_sharp_from_angle`-API bei standardmäßig 35 Grad markiert. Die entfernte `use_auto_smooth`-API wird nicht benutzt. Vorhandene Custom Normals bleiben standardmäßig erhalten, damit eine bereits gebackene Tangentenbasis nicht unbeabsichtigt geändert wird. Topologieänderungen an solchen Meshes benötigen ausdrücklich `preserve_custom_normals: false` und eine erneute Normal-Map-Abnahme.

Bevel und Weighted Normals sind optionale, meshweise Einstellungen. Bevel benötigt eine positive einheitliche Skalierung; die reale Breite darf höchstens ein Zehntel der kleinsten positiven Objektausdehnung betragen. Eine Transformationsübernahme auf statischen, unmodifizierten Meshes prüft anschließend Weltgeometrie und Kindtransformationen. Bestehende statische Modifier werden auf der isolierten Kopie ausgewertet; skinned oder morphende Geometrie wird davon ausgeschlossen.

Die Existenz von Geometriefehlern im Audit wird nicht zu einer visuellen Freigabe umgedeutet. Bewusst unangetastete Befunde müssen vor dem zugehörigen Acceptance Gate geklärt werden.

## Pivot und Ausrüstungsvertrag

`pivot: ground` erzeugt einen Asset-Root am Bodenmittelpunkt der gesamten Familie. `pivot: grip` benutzt die Weltmatrix eines exakt benannten, bereits vorhandenen Empty-Griffmarkers. Ein zweihändiges Asset benötigt zusätzlich einen echten Zweithandmarker. Marker werden nicht erfunden.

Ein reiner Pivotwechsel muss die Weltgeometrie und Markertransformationen innerhalb der numerischen Toleranz unverändert lassen. `localize: true` ist eine davon getrennte, ausdrücklich gewünschte Translation der vollständigen Familie zum Ursprung. Beide Operationen werden separat berichtet. Die automatische Umparentung ist auf unanimierte statische Familien beschränkt.

Charaktere verwenden `pivot: preserve` und erhalten Skelettwurzel, Bindetransformation und Namen. Für die Gewichtungen gilt zusätzlich der folgende zwingende Exportvertrag. Grounding eines falsch platzierten Rigs gehört in einen eigens geprüften Rig-Adapter.

Die bestehenden Equipment-Namen haben Vorrang:

| Aufgabe | Vorhandener Name |
| --- | --- |
| Rechte Hand | `SOCKET_RIGHT_HAND` |
| Linke Hand | `SOCKET_LEFT_HAND` |
| Hüfte | `SOCKET_HIP` |
| Rücken | `SOCKET_BACK` |

Der Export verwendet die standardmäßige glTF-Umrechnung von Blender Z-up nach Y-up. Die vorhandene vorwärts gerichtete Modellachse bleibt erhalten: Das bestehende Art-System verwendet Blender −Y, entsprechend Godot +Z. Cleanup rotiert diese funktionierenden Rigs nicht blind nach einer neuen −Z-Konvention.

## UVs, Materialien, Animationen und Export

Jedes exportierte Primitive benötigt UV0, Normalen und Tangenten. Blender berechnet die Tangenten tatsächlich; nichtendliche Werte, fehlende UVs und flächenlose UV-Dreiecke scheitern. `uv_mode: unique` prüft zusätzlich den Bereich [0,1] und flächenpositive Überlappungen je Mesh über den gemeinsamen Baker-Prüfer. `repeat` erlaubt absichtliche Wiederholungs-UVs und meldet ausdrücklich keine bestandene einzigartige Atlasprüfung. Geteilte Atlanten zwischen mehreren Meshes benötigen die entsprechende gemeinsame Baking-Prüfung.

Materialslots, Polygonzuordnung, Node-Materialien, Bilddaten und eingebettete Texturen werden geprüft. UDIMs, Movies und Sequenzen werden nicht stillschweigend konvertiert. Der GLB-Prüfer verlangt eingebettete Bilder, eigenständige PBR-Ressourcen und keine externen URIs. Das bestätigt weder physikalische Texturwerte noch historischen Materiallook; beides bleibt ein separates Gate.

Bereits gepackte, dateipfadlose Bilder werden nicht erneut gepackt: Ein echter Blender-4.3-Test zeigte, dass das ihre Payload entfernen kann. Generierte Bilder werden über `image.save()` ohne View-Transform als Rohdaten gespeichert und erst danach gepackt; `image.pack()` allein packte diese Bilder in der getesteten Runtime nicht. Source-Dateien werden dabei nie gespeichert.

Topologie, Transformationen und automatische LODs von Armature-, Vertex-Group-, Action- oder Shape-Key-Meshes bleiben geschützt. Namen und Reihenfolge nichtbasaler Morphs werden am echten GLB gegengeprüft. Die vorhandenen Namen werden erhalten; es wird keine ARKit-Kompatibilität hinzuinterpretiert.

Aktive und NLA-gebundene Actions werden übernommen. Weitere, ungebundene Charakterclips brauchen eine exakte `actions`-Whitelist. Der Export prüft die tatsächlichen Clipnamen. Ein benannter NLA-Track mit einem einzelnen Strip liefert dessen Exportnamen, beispielsweise `idle` für `idle_FrontierRig`; mehrdeutige Zuordnungen und mehrteilige Tracks werden nicht geraten.

## Verbindlicher Skin-Gewichtsvertrag

Ein vorhandener GLB-Skin allein beweist keinen Erhalt der Gewichte. Der tatsächliche Blender-4.3-Exporter hat im unabhängigen Reproducer fünf Gewichte von jeweils 0,2 auf vier Gewichte von jeweils 0,25 reduziert. Ein zweiter Reproducer mit `export_all_influences=true` zeigte, dass ein Gewicht von 0,00005 trotzdem verschwindet: Der installierte glTF-Extractor verwirft positive Gewichte bis einschließlich 0,0001 bereits vor der späteren Anzahlbegrenzung. Für diese Schwelle existiert in der geprüften Exporter-RNA keine Option. Das Add-on wird nicht verändert.

Cleanup akzeptiert deshalb höchstens vier positive Gewichte auf tatsächlich deformierenden Bones je Vertex. Nicht-Bone-Gruppen, beispielsweise Auswahlmasken, zählen nicht als Skin-Influences. Endlichkeit und Nichtnegativität werden für alle vorhandenen Gruppengewichte geprüft. Positive Gewichte auf deaktivierten Kontrollbones, mehrdeutige Armature-Modifier, Envelope-Deformation und fehlende Vertex-Bindung werden nicht als nachgewiesene Skin-Erhaltung behandelt.

Positive Bonegewichte bis einschließlich 0,0001 führen ebenfalls zum Abbruch; sie werden weder gelöscht noch auf einen anderen Wert gerundet. Summen müssen innerhalb 0,00001 bei 1 liegen. Ungewichtete Skin-Vertices werden abgelehnt, weil Blender sonst einen zusätzlichen neutralen Bone erzeugen kann. Es gibt keine automatische Neuverteilung oder Gewichtungsreparatur.

Die Prüfung erfolgt vor dem Export an den realen Blender-Vertex-Groups. Für GLB-Eingänge werden außerdem vor dem Blender-Import die tatsächlichen Accessor-Bytes über den vorhandenen `validate_visual_assets.Inspection`-Decoder geprüft. Dadurch können Importkorrekturen ungültige Eingaben nicht vor der Prüfung verdecken. Normalisierte Integer-Gewichte werden entsprechend ihrer tatsächlichen Kodierung gelesen. Bei einem Export werden die erzeugten Skin-Accessors nochmals geprüft. Im Bericht stehen Influence-Histogramme, minimale positive Gewichte, Gewichtssummen und konkrete Befundbeispiele. Exportoptionen für die vier Gewichte werden ausdrücklich gesetzt.

Dieser konservative Vertrag ist keine Behauptung, Godot oder Android würden grundsätzlich nur vier Gewichte unterstützen. Ein anderer Vertrag benötigt einen eigenen tatsächlichen Erhaltungs- und Laufzeitnachweis.

## Statische LODs

LOD0 ist der geprüfte Basiskandidat. Optionale LOD1–LOD3 benötigen für jedes zu reduzierende Mesh explizit `ratio` und `max_surface_error_m`:

```json
{
  "level": "lod1",
  "meshes": {
    "AUTHORED_STATIC_MESH": {
      "ratio": 0.6,
      "max_surface_error_m": 0.005
    }
  }
}
```

Nicht genannte Meshes bleiben vollständig erhalten. Die Prüfung misst in beide Richtungen den Abstand aller Vertices zur jeweils anderen Dreiecksoberfläche. Eine überschrittene Grenze verwirft den Job. Das ist kein mathematisch vollständiger Hausdorff-Abstand und keine Silhouetten-, UV- oder Material-Abnahme. Geschützte deformierbare LODs benötigen separat erstellte Geometrie und eigene Bewegungsprüfungen; das Werkzeug decimiert weder Gesicht noch Finger automatisch.

## Tatsächliche Validierung am 29. November 2026

Reproduzierbarer Regressionaufruf:

```sh
blender -b --factory-startup --python-exit-code 1 \
  --python tools/art/cleanup_tests/test_cleanup_blender.py
```

Die 26 realen Blender-Tests prüfen Pivot-/Marker-Erhalt, ausdrückliche Lokalisierung, Ein-/Zweithand-Vertrag, kontrollierte Topologieänderungen, deformierbare Schutzregeln, messbare LOD-Grenzen, Blender-Bibliotheksisolation, verborgene Objektverweise, vorhandene Custom Normals, UV-Überlappungen, Dateisicherheit und einen tatsächlichen GLB-Roundtrip mit Skin, Morph und benanntem NLA-Clip. Hinzu kommen beide tatsächlich reproduzierten Gewichtsverluste, der Erhalt vier gültiger Gewichte trotz zusätzlicher Nicht-Bone-Gruppen, ein tatsächlich gespeichertes NaN-Gewicht und negative Gewichtsdaten in einer realen GLB-Datei.

Zusätzlich wurden vorhandene Produktionsquellen verwendet:

| Quelle | Tatsächlich erreicht | Verbleibende Grenze |
| --- | --- | --- |
| Valdora Prop-Atelier, Revision 7: Arbeitstisch | Blender-5.2-Kernfunktionen, 704 Dreiecke erhalten, 3 gepackte 1K-Bilder, UV/Normal/Tangent-GLB, Quelle unverändert | Export war nur temporärer Query-Test; vollständige CLI in gehosteter Umgebung nicht ausführbar; getesteter früherer Quellhash im Prüfbeleg |
| Früherer Adult-Cleanup-Roundtrip | Historisch ausgeführte CLI: 13 Meshes, 19.719 Dreiecke, 1 Skin mit 15 Gelenken, 11 Clips, 9 Morphs, 9 eingebettete Bilder | **Cleanup-Freigabe zurückgenommen:** Der Export verlor eine positive Tunika-Gewichtung; vorhandener Skin und unveränderte Restmatrizen waren als Erhaltungsnachweis unzureichend |
| Aktueller Adult-Cleanup-Gate auf `Original.glb` | Erwarteter Abbruch vor Bearbeitung und ohne Abschlussmanifest; Quelle unverändert | `HeroTunic`, Vertex 513, Joint 12: Gewicht 0,00004803941192221828 wäre verloren gegangen; keine automatische Korrektur |
| Unveränderte private Adult-Rohkopie, generischer Godot-Gate | Tatsächlicher Import unter Godot 4.7.2; 73 Prüfungen durchgeführt | **Gate fehlgeschlagen:** zehn Materialbefunde zu fehlenden Normal-/ORM-Daten oder Kanalverträgen an fünf vorhandenen Materialien |
| Dieselbe unveränderte Rohkopie, separate Godot-Ressourcenprüfung | 150 Prüfungen bestanden: 13 gebundene Meshes, 15 Bones, exakte 9 Morphnamen und 11 belegte Clips; valide endliche Skin-Daten | Belegt Ressourcenimport der Originalquelle, ausdrücklich keinen Cleanup-Erhalt, keine visuelle Deformation und keine Material-/Android-Freigabe |
| Figurenatelier `roman-adult/Figur.blend` | Verborgenen Editor-Control-Verweis auf `Icosphere` erkannt und vor Ausgabe blockiert | Authored Blender-Datei bleibt unverändert; GLB-Eingang mit deaktivierter Erzeugung zusätzlicher Editorformen verwendet |

Der erste `.blend`-Probelauf vor Einführung der erweiterten ID-Graph-Prüfung hatte einen außerhalb der Szene liegenden Icosphere-Datablock übernommen. Dieser Zwischenstand ist ausdrücklich kein Freigabekandidat. Auch der spätere GLB-basierte Rundlauf mit bestandener Isolation ist aufgrund des nachgewiesenen Gewichtverlusts zurückgenommen. Beide historischen Proben bleiben im Prüfbeleg eindeutig vom aktuellen Fail-Closed-Ergebnis getrennt.

Die zusätzliche wiederverwendbare `tools/art/cleanup_tests/character_resource_probe.gd` wird in einem eigenen Godot-Prozess mit `--asset`, `--expected` und `--report` ausgeführt. Der Erwartungsvertrag wird aus der unveränderten GLB-Quelle abgeleitet. Der reguläre generische Asset-Gate bleibt unverändert und seine fehlgeschlagenen Materialprüfungen werden nicht ersetzt. Godot behielt die kleine positive Tunika-Influence beim direkten Import bei; die gemessene Runtime-Gewichtung beträgt etwa 0,0000457771 nach Importkodierung. Auch dieser direkte Import wird nicht als bitgenauer Gewichtserhalt bezeichnet.

Das lokale Exporter-Paket meldet seine nicht vorhandene optionale Draco-Bibliothek. Die verwendeten Exporte haben Draco ausdrücklich deaktiviert und wurden als unkomprimierte GLB-Dateien erfolgreich gelesen. Diese Meldung wird im Rohlog erhalten.

`tools/art/cleanup_tests/validation_20261129.json` hält Quellhashes, Tool-/Testhashes, messbare Ergebnisse, Originalschutz und die Grenzen des Blender-5.2-Tests fest. Private Figuren-/Blender-Dateien und signierte Download-Links gehören nicht ins öffentliche Repository.

## Grenzen der Freigabe

Cleanup erteilt nur konkret ausgeführte technische Gates. Historische Eignung, anatomische Qualität, kontrollierte Deformation, Kollisionsgeometrie, tatsächlicher Godot-Render, Smart-Object-/Gameplay-Anbindung, Android-Laufzeit, Temperaturverhalten und visuelle Endabnahme bleiben separat. Ein bestandener Export erhält `final_acceptance: NOT_GRANTED`.

Der nächste konkrete Charakterabschnitt beginnt mit einem nachgewiesenen Exportweg ohne Verlust der vorhandenen Gewichte und der Behebung der tatsächlichen Materialbefunde. Daran schließen eine kontrollierte Rig-Erweiterung mit Fingern und Twist-Bones, ausreichende Gesichtsanatomie und tatsächliche Deformationsaufnahmen an. Das vorhandene 15-Bone-Skelett wird dafür nicht ungeprüft ersetzt. Für die Gebäudeproduktion kann Cleanup bereits ausgewählte statische Familien prüfen, ohne bestehende Gebäude der Welt auszutauschen.
