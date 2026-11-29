# Atelier-Export und echte Godot-Importprüfung

Diese Werkzeuge prüfen statische GLBs in einem eigenen temporären Godot-Projekt.
Sie verändern keine Spielszene, keine bestehenden Import-Caches und keine
CharacterCore-/WorldModel-Autorität. Getestete Umgebung: Godot
`4.7.2.stable.official.ed1daf0bf`, Python 3 und Blender 4.3.2.

## Produktionskopie erstellen

Aus dem Repository-Root ausführen. `taberna_r2.glb` ist der unveränderte
Gesamtszenenexport des Taberna-Ateliers Revision 2; die erwartete SHA-256 steht
in `../valdora_taberna01/clearance_layout.json`. Neue Ausgabepfade verwenden.

```bash
python3 tools/art/export_static_atelier.py \
  --source taberna_r2.glb \
  --output review/valdora_taberna_01_clearance.glb \
  --report review/taberna_export.json \
  --layout-patch tools/art/valdora_taberna01/clearance_layout.json

python3 tools/art/export_static_atelier.py \
  --source props_r7.glb \
  --output review/valdora_props_r7.glb \
  --report review/props_export.json
```

Der Exporter entfernt Studio-Kamera-/Lichtkomponenten und deren leere Blattknoten.
Elterntransformationen, Meshes und explizite Marker bleiben erhalten. Das optionale
Layoutprofil verschiebt ausschließlich die 21 benannten Root-Mesh-Baugruppen des
exakten Taberna-Quellhashes. Unbekannte Erweiterungen, Skinning und Animationen
werden abgewiesen, damit keine fremden Node-Indizes umgeschrieben werden.
Mesh-/Material-/Bilddaten und der gesamte BIN-Block bleiben unverändert.
Vorhandene Ziele, auch Symlinks, werden nicht überschrieben; die Veröffentlichung
der Datei erfolgt exklusiv aus einer vollständig geschriebenen temporären Datei.

## In Godot prüfen

```bash
python3 tools/art/asset_acceptance/run.py \
  --asset review/valdora_taberna_01_clearance.glb \
  --output review/taberna_godot \
  --capsule-profile tools/art/asset_acceptance/taberna_clearance_capsules.json

python3 tools/art/asset_acceptance/run.py \
  --asset review/valdora_props_r7.glb \
  --output review/props_godot
```

`--godot` kann einen anderen ausführbaren Engine-Pfad angeben. Die Ergebnisdatei
enthält die tatsächlich ausgeführte Version. Jeder Lauf braucht einen neuen
Ausgabeordner. `run.py` führt zuerst den vorhandenen statischen Validator, dann
den echten Editorimport und schließlich `verify_import.gd` gegen die importierte
PackedScene aus. Engine-Fehlermeldungen gelten auch bei Exit-Code 0 als Fehler.
Exit-Code 0 bedeutet nur, dass die ausdrücklich angeforderten Prüfungen bestanden
wurden. Ohne `--capsule-profile` findet keine Durchgangsprüfung statt.

Die Prüfung kontrolliert Mesh-/Surface-/Dreieckzahlen, endliche Vertexattribute,
Normalen, Tangenten, UVs, Materialbelegung, dekodierbare Texturen und ORM-Kanäle.
Das Shader-Resource wird geparst; die Pflicht-Uniforms werden geprüft. Ein
Headless-Lauf bestätigt keine GPU-Kompilierung.

Das Taberna-Profil enthält 15 Türspuren und drei Gegenproben an geschlossenen
Wänden. Eine Kapsel mit Radius 0,29 m und Höhe 1,78 m wird bei Y = 1,05 m über
temporäre, aus den echten importierten Meshes erzeugte Dreieckskollision geprüft.
Der untere Kapselpunkt liegt bei Y = 0,16 m, also 0,01 m über der 0,15-m-Schwelle.
Start- und Endüberlappungen werden zusätzlich zum Sweep geprüft, weil
[`cast_motion`](https://docs.godotengine.org/en/stable/classes/class_physicsdirectspacestate3d.html#class-physicsdirectspacestate3d-method-cast-motion)
anfängliche Überlappungen ignoriert. Dies ist eine lokale Durchgangsprüfung oberhalb
der Schwelle, kein Laufversuch mit CharacterCore, keine Wegsuche und keine Freigabe
der Produktionskollision. Die Vorher-/Nachher-Profile unterscheiden sich nur im
erlaubten Asset-Hash; die Prüfspuren sind identisch.

## Regression und Diagnosebild

```bash
python3 -m unittest discover -s tools/art/asset_acceptance -p 'test_*.py' -v

blender --background --factory-startup --python-exit-code 1 \
  --python tools/art/asset_acceptance/render_overview.py -- \
  --asset review/valdora_taberna_01_clearance.glb \
  --engine-report review/taberna_godot/godot_report.json \
  --output review/taberna_korrigiert.png
```

Das Diagnosebild rendert die tatsächliche GLB in Blender auf der CPU. Zehn
Dachbaugruppen werden ausschließlich für diese Ansicht ausgeblendet. Grün zeigt
eine Türgruppe mit drei bestandenen Spuren; Rot zeigt mindestens eine gescheiterte
Spur. Das Bild ist kein Godot-Screenshot und kein visueller Android-Nachweis.
Nur den zum Asset gehörenden Engine-Bericht verwenden.

## Nachweise und verbleibende Abnahme

Die geprüften Dateien, Hashes und Vorher-/Nachher-Befunde stehen in
[`TABERNA_ASSET_ACCEPTANCE_20261129.md`](../../../docs/44_integration/TABERNA_ASSET_ACCEPTANCE_20261129.md).
GPU-Rendering, Charakterbewegung, NavMesh, Kamerakollision, LODs, Streaming,
ASTC/ETC2, Android-Leistung und Temperatur sowie die APK-Abnahme sind eigene
noch offene Prüfschritte. Der Prop-Export ist weiterhin eine Atelier-Sammelszene
mit 16 Modellen; er ersetzt keine individuellen Prop-Szenen oder Smart Objects.
