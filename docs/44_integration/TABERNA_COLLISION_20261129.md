# Taberna 01 — reduzierte statische Kollision

29.11.2026. Fortsetzung von PR #220 auf der geprüften Elternrevision `3f069768eef25a6a83c2692bb553f6d5a75536b7`. Das eingerichtete GLB und alle bestehenden Spielautoritäten bleiben unverändert. Dieses Paket reduziert die Kollision im isolierten Taberna-Prüfstand und vergleicht beide Varianten mit identischen Bewegungsfällen.

## Ergebnis des tatsächlichen Vergleichs

Godot `4.7.2.stable.official.ed1daf0bf`, neue vollständige Läufe `collision_20261129/reference_final` und `collision_20261129/reduced_final`.

| Messwert | Vollständige Referenz | Reduzierter Kandidat |
| --- | ---: | ---: |
| Gebäudekollision, Dreiecke | 75.818 | 13.564 |
| Gespeicherte Kollisionsdatei | 555.078 Bytes | 84.582 Bytes |
| Navigation, Polygone | 808 | 606 |
| Gespeicherte Navigationsdatei | 8.167 Bytes | 6.070 Bytes |
| Gespeicherte Weltszene | 1.634 Bytes | 1.635 Bytes |
| Bestandene Bewegungsfälle | 45/45 | 45/45 |
| Physik-/Kamerastichproben | 4.773 | 4.773 |
| Gemeldete Kapsel-/Kameraüberschneidungen | 0 / 0 | 0 / 0 |
| Nicht verfügbare Kamerapositionen | 0 | 0 |
| Originale CharacterCore-Regression | 178/178 | 178/178 |
| Treffer der absichtlich fehlerhaften Negativkontrolle | 41 | 41 |

Die Kollisionsdreieckszahl sinkt um **82,1098 %**. Die größte Differenz der endgültigen Figurenpositionen zwischen denselben Fällen beträgt **0,001200 m**. Beide Läufe verwenden dieselben 20 gemeinsamen Quelldateien bytegenau; nur das explizite Kollisionsprofil unterscheidet den reduzierten Lauf. Dies ist ein struktureller und funktionaler Vergleich, keine gemessene Android-FPS-, RAM- oder Temperatureinsparung.

## Gezielte Vereinfachung

`tools/art/valdora_taberna01/collision_profile.json` ist an die GLB-SHA-256 `c62ee8379303fe2dfabd0fd0818b4b08fc1b3d683ad5c7f71277c7cc5d9f5af7` gebunden. Das Profil benennt alle 116 importierten Mesh-Instanzen. 73 Baugruppen bleiben mit ihren vollständigen Kollisionsdreiecken erhalten; 43 ausdrücklich ausgewählte Möbel- und Detailbaugruppen erhalten konservative Hüllkörper.

Bodenplatten, Fundament, Türschwelle, tragende Wände, Tür-/Fensterrahmen, Raumteiler, Bänke und Sockelmauerwerk bleiben geometrisch erhalten. Tischbeine und -aufbauten, Gefäße, Reliefs, Stoffauflagen und andere ausgewählte Details werden durch eng umschließende Quader ersetzt. Diese können kleine Hohlräume, etwa zwischen Details oder unter einer Tischplatte, füllen. Die aktuelle Figur besitzt hier keinen Kriech-/Durchgreifmodus; künftige bewegliche oder greifbare Einzelobjekte benötigen ihre eigene bestehende Komponenten-/Kollisionsanbindung.

Bei `TAB_Tegulae` und `TAB_Imbrices` werden beide Dachseiten getrennt behandelt. Die Hüllkörper folgen der tatsächlich im ursprünglichen Generator verwendeten Dachneigung `1.69 / 4.72`. Ein einzelner Quader über beide Dachseiten wird nicht erzeugt. Alle Hüllkörper haben 1 mm geometrischen Sicherheitsrand. Der Generator kontrolliert für jede Quellbaugruppe, dass sämtliche Quelldreiecke von ihrem zugewiesenen Hüllkörper eingeschlossen bleiben; unbekannte Namen, fehlende Dachhälften, nicht endliche Daten, ungültige Parameter und ein Überschreiten von 14.000 Kollisionsdreiecken führen zum Abbruch. Diese Grenze ist ein Prüfziel dieses Kandidaten, kein zugesichertes Gerätebudget.

Alle Proxy-Dreiecke werden zu einer einzigen ConcavePolygonShape3D unter einem StaticBody3D auf Welt-Layer 1 zusammengefasst. Es entstehen keine 43 ständig getrennt zu prüfenden Physikkörper. Die Navigation wird offline aus genau dieser tatsächlich verwendeten Kollision und dem unveränderten endlichen Prüfboden gebacken. Referenzmodus und reduzierte Variante bleiben über dieselbe Runner-Schnittstelle verfügbar.

Die Godot-Dokumentation beschreibt vereinfachte Dreieckskollision für statische Levels und weist auf die Kosten zahlreicher Shapes in einem Body hin: [Collision shapes (3D)](https://docs.godotengine.org/en/stable/tutorials/physics/collision_shapes_3d.html). Die konkrete Eignung dieses Kandidaten wird hier durch die dokumentierten Engine-Läufe begrenzt; ein Geräteprofil folgt daraus nicht automatisch.

## Tatsächlicher Namenskonflikt behoben

Der erste Versuch wurde abgewiesen, weil die 20 glTF-Namen mit Punkt-Suffixen von Godot mit Unterstrichen importiert werden, beispielsweise `TAB_Bed.001` → `TAB_Bed_001` und `TAB_Wall_plaster.004` → `TAB_Wall_plaster_004`. Das Profil wurde anschließend gegen die echten Mesh-Namen der importierten PackedScene abgeglichen. Es enthält die ausdrückliche Quell-/Importnamen-Zuordnung. Der ursprüngliche Ablehnungslog und das vollständige Importinventar bleiben im Belegordner erhalten. Keine Node-Pfade wurden aus bloßer Annahme freigegeben.

## Unabhängige Kontrolle gegen die Originalgeometrie

Ein nur gegen vereinfachte Kollision prüfender Test könnte fehlende Hindernisse übersehen. Deshalb speichert der Builder zusätzlich die vollständige Originalgeometrie in `assets/taberna_reference_collision.res`. Die normale Weltszene referenziert diese Diagnose-Ressource nicht.

Erst `verify_traversal.gd` fügt die vollständige Geometrie auf einem separaten **Prüf-Layer 20** (Bitmaske `1 << 19`, 524288) hinzu. CharacterCore und CameraObstruction bleiben auf ihrer ursprünglichen Weltmaske 1 und bewegen sich ausschließlich gegen die ausgewählte tatsächliche Kollision. Die nachgeschalteten Überschneidungsabfragen prüfen beide Masken. So kann die vollständige Referenz Fehler erkennen, ohne die reduzierte Kollision durch versteckte zusätzliche Hindernisse zu ersetzen.

Die neue Negativkontrolle `verify_reference_guard.gd` entfernt in ihrer eigenen kurzlebigen Testszene absichtlich die physische Gebäudewand. Die echte Figur geht durch deren Position; der Prüf-Layer meldet 41 Überschneidungsstichproben. Der Test fordert gleichzeitig einen freien Start und die tatsächliche Wandquerung. Er besteht nur, wenn die Referenz das Durchdringen erkennt und die Bewegung selbst nicht blockiert. Die Testszene ist kein ausgelieferter Weltzustand.

Die bestehenden 45 Bewegungsfälle, Start-/Zielpunkte, Geschwindigkeitsgrenze, 2-mm-Kontaktspielraum der Prüfkapsel und Kameramaße bleiben erhalten. Die Prüfung wird durch die zusätzliche Referenzabfrage verstärkt. Die originale CharacterCore-Regression bleibt bytegenau unverändert. Es gibt keine Änderungen an WorldModel, CharacterCore, EquipmentComponent, CombatActions, MeleeCore, CombatFormula, RenderProfile, Animationen oder Gameplay-Signalen.

## Erzeugung und Wiederholung

Voraussetzungen: aktualisierter Repository-Stand, Python-Standardbibliothek, Godot 4.7.2, originales Legionär-GLB aus dem Repository und das Taberna-GLB mit der oben angegebenen SHA-256. Neue Ausgabeordner verwenden; bestehende Ausgaben werden nicht gelöscht.

```sh
python3 tools/art/asset_acceptance/run_taberna_review.py \
  --asset /pfad/valdora_taberna_01.glb \
  --collision-profile tools/art/valdora_taberna01/collision_profile.json \
  --output /pfad/neuer_reduzierter_prueflauf

python3 tools/art/asset_acceptance/run_taberna_review.py \
  --asset /pfad/valdora_taberna_01.glb \
  --output /pfad/neuer_referenz_prueflauf
```

Ein abweichender Speicherort des Originalrigs kann mit `--rig /pfad/frontier_legionary_0.glb` angegeben werden; seine Bytes werden weiterhin gegen den Repository-Blob geprüft. Beide Befehle führen Editorimport, Szenenbau, Referenz-Negativkontrolle, 45 Begehungsfälle, Prüfszenenkommando, Bodenkontaktvergleich und den ursprünglichen CharacterCore-Test aus. Reale Enginefehler und fehlende Ergebnisberichte führen zu einem fehlgeschlagenen Runner-Ergebnis.

Das separate Kollisions-Update enthält die wirklich geprüften `assets/taberna_collision.res`, `assets/taberna_navigation.res` und `assets/taberna_world.tscn`. Es ergänzt das bereits bereitgestellte vollständige Asset-Paket `IMPERATHEN_Taberna_Traversal_Assets_20261129.zip`; das unveränderte GLB wird im kleinen Update nicht nochmals mitgeliefert. Die normale Szene benötigt nur diese drei Ressourcen und das passende GLB. Der Runner baut die vollständige Referenzgeometrie für seine Prüfungen bei Bedarf erneut.

## Drei fachliche Abnahmen und offene Sichtprüfung

1. **Godot Architect:** vorhandene Autoritäten und Masken erhalten; voller Referenzmodus bleibt Standard; vereinfachte Kollision erfordert ein ausdrückliches, hashgebundenes Profil. Originalbilder und Originalmeshes unverändert. Neue Generator- und Prüfdateien liegen außerhalb von `prototype/scripts/`.
2. **Bug Hunter / QA:** beide finalen Engine-Läufe bestanden mit gleicher Quellbasis und gleichen Bewegungsfällen. Negativkontrolle belegt den unabhängigen Detektor. Der Python-Quellaudit umfasst sieben GDScript-Dateien und die beiden Python-Werkzeuge; reale Godot-Kompilierung bleibt separat dokumentiert. Rohlogs werden nicht durch zusammenfassende Behauptungen ersetzt.
3. **Lead Integrator:** bestehender Draft #220 wird fortgeführt; DEV_LOG, SESSION_HANDOFF, Vergleichsbericht, Code-ZIP, Asset-Update und exakter Commit-Patch gehören zum Paket. Kein Main-Merge und keine zusätzliche Agent-Pipeline.

Die native Godot-4.7.2-Oberfläche wurde tatsächlich geöffnet. Der bereitgestellte Projektpfad wurde über die verfügbare UI-Steuerung nicht importiert; es erschien kein Taberna-Spielviewport. Ein separater lokaler Xorg-Versuch scheiterte bereits an seinen lokalen Sockets. Daher wird **keine sichtbare Begehung oder GPU-/Multitouch-Abnahme behauptet**. Der genaue Befund steht in `visual_review_status.json`; eine Ursache des UI-Importproblems ist damit noch nicht nachgewiesen.

Nächster Schritt: den sichtbaren Editorimport herstellen, alle sechs Raumziele und die Kamera bei normaler Bewegung ansehen, danach Touch und tatsächliche Adreno-/Mali-/Fold7-Kosten messen. Die Kampagnenanbindung, Streaming/LOD, APK und die getrennten Schmiede-/Kampfaufträge werden durch diesen Kollisionsblock nicht als abgeschlossen ausgegeben.

Alle aktuellen Rohbelege: `docs/44_integration/evidence/taberna_collision_20261129/`. `comparison.json` enthält die Zahlen aus beiden finalen Läufen; `source_audit.json` und die jeweiligen `review_receipt.json` binden sie an die überprüften Quelldateien.
