# I-01 Frühstück: native Familienprobe

Basierend auf `c08bff09d7fdd06335beb755e34c7828751fe621` (PR #257). Privater Werkstattstand. Tests, Vorschau, Missionsdaten und produktive Figurenregistrierung sind getrennt. Kein Spielstand wird geöffnet oder geschrieben. Kein neuer APK-Bau und keine Freigabe.

Die Probe instanziiert das Originalhaus `baker_home`, seinen echten `Fixture_Table`, das vorhandene Brot, den Krug und die drei namentlichen Becher. Zwei Hocker stammen aus dem bestehenden Innenraum-Kit. Figuren und Becher behalten die I‑01-Positionen. Julias Hocker erhält einen lokalen Bindungsversatz von −15,1 cm passend zur Sitzpose. `OpeningDirector` liefert originale Kameraperspektiven einschließlich Zweier-Einstellung. Der Figuren-Wrapper verwendet denselben 90-cm-Bezug wie die normale Figureninstanz, ohne die Fußposition relativ zum Boden zu verändern.

Zwei hashgebundene private GLBs enthalten die tatsächlichen Meshy-Modelle mit neuen Sitzanimationen. Bei der optionalen Greifprobe bleiben Tisch und Becher unverändert. Die Arme nähern sich auf Basis vorgegebener realer Knochenlängen, der vorwärts lehnende Oberkörper bleibt auf der Sitzpose. Hier gilt die Distanz der deformierten Handmesh-Vertices zu tatsächlichen Keramik-Vertices, nicht die Nähe des Handgelenks. Gemessen wurden 13 aufeinanderfolgende Proben bei Julia und 16 bei Silvanus. Diese Messung weist Annäherung nach, nicht einen kollisionsfreien Fingergriff, Greifkraft oder Anheben. Das Renderbild zeigt insbesondere bei Julia noch Überschneidungen am Becherrand. Eine Griffabnahme ist nicht erfolgt.

In der visuellen Zweier-Probe lagen beide Köpfe im Bild. Die Sole-Vertex-Messungen am Hocker decken den Sitzendzustand ab. Julias Stoff kann bei der Bewegung bis dahin örtlich den Hocker schneiden. Die isolierte Probe ersetzt keine vollständige Kampagnenprüfung.

## Reproduzieren

In einer getrennten Arbeitskopie mit importierten Originalressourcen arbeiten. Die privaten GLB-Dateien aus der Werkstattlieferung unter `prototype/private_breakfast/JuliaLap.glb` und `prototype/private_breakfast/Silvanus.glb` einsetzen. Diese Binärdateien gehören nicht in das öffentliche Repository.

```sh
IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype \
  --script res://tests/tools/i01_breakfast_rehearsal.gd -- \
  --julia=res://private_breakfast/JuliaLap.glb \
  --julia-sha256=ee5c900aae3faf14ecbf43c5f2147c86f2f594266cd84d47913c47f79e72ae1c \
  --julia-seat-offset-z=-.151 \
  --silvanus=res://private_breakfast/Silvanus.glb \
  --silvanus-sha256=3877eeaceb85cd0c73b3befbc9a3e4f903b1ed8e154029157964a68dd5b63c36 \
  --reach-ik=1 --julia-lean=13 --output=/tmp/i01-breakfast-rehearsal.json
```

Mit `--scene-only=1` werden nur die Einrichtung und Sitzgeometrie geprüft, eindeutig getrennt im Nachweis. `--youth=res://…` zusammen mit `--player-sha256=…` erwartet die tatsächlich geprüfte zivile Figur. Für echte Renderbilder die Probe mit einem grafischen Godot starten und `--shot=i01_two_shot --frame-reach=1 --frame=/tmp/i01-breakfast.png` ergänzen.

Die vollständige Probe muss mit Fehler enden, solange die geprüfte zivile Jugendfigur nicht bereitsteht und beide Eltern keinen funktionsfähigen Kiefer beziehungsweise Lippen-Morph für ihre vorhandenen Originalstimmen besitzen. Keine generische Ersatzfigur, kein Fallback auf unpassende Aufnahmen, keine abgeschwächte Produktionssperre.
