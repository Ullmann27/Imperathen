# Taberna 01 — CharacterCore, Kollision und Navigation

Nachfolger desselben Tages: [Reduzierte statische Kollision](TABERNA_COLLISION_20261129.md). Die folgenden Messwerte dokumentieren den ursprünglichen vollständigen Kollisionsprüfstand; der Nachfolger vergleicht ihn mit einem getrennt aktivierbaren reduzierten Kandidaten.

29.11.2026. Ergänzender, tatsächlich ausgeführter Prüfblock im bestehenden Draft-PR #220. Basis dieses Nachfolgers: `3b25036a63d0cb9bd3d68c1e6011ea1551528113`; gemeinsame Asset-Basis #219: `f1c8bff0f3c821a9c0c3f461efa5289e6a6a3f01`. Keine Änderung an `prototype/`, kein Ersatz der Kampagnenwelt und keine zusätzliche Agent-Pipeline.

## Ergebnis

Die originale CharacterCore-Figur geht in einer gespeicherten Taberna-Prüfszene durch alle 15 untersuchten Türspuren in beide Richtungen. Sechs NavigationAgent-Routen funktionieren jeweils vorwärts und rückwärts. Drei Versuche gegen geschlossene Wände bleiben blockiert. Der bestehende Kamera-Obstruction-Solver liefert über denselben Lauf überprüfte kollisionsfreie Kamerapositionen.

| Tatsächlich ausgeführte Prüfung | Ergebnis |
| --- | --- |
| Engine | Godot `4.7.2.stable.official.ed1daf0bf` |
| Bewegungsfälle | 45/45: 30 Türbegehungen, 3 Wandkontrollen, 12 Raumrouten |
| Physik-/Kamerastichproben | 4.773; 0 Kapselüberschneidungen, 0 Kameraüberschneidungen, 0 fehlende Kamerapositionen |
| Maximal gemessene Gehgeschwindigkeit im Begehungslauf | 1,464643 m/s; unveränderte Prüfgrenze 1,50 m/s |
| Navigation | 808 gebackene Polygone; Innenrouten bleiben innerhalb des Gebäudes |
| Bedienbare Prüfszene | Tatsächlich instanziiert; Raumkommando „Halle“ erreicht das Ziel bis auf 0,013379 m |
| Vorhandene CharacterCore-Regression | 178 Prüfungen, 0 Fehler; Originaltest unverändert |
| Statische Tür-/Wandprüfung am neuen GLB | 15/15 freie Kapselspuren und 3/3 korrekt blockierte Wandkontrollen |
| Python-Quellaudit | 5 neue GDScript-Dateien, 2 Python-Dateien; keine gemeldeten Vertragsfehler |
| Vorhandene Exporter-Regression | 18 Tests bestanden |
| Architekturindex | 14 Generatorprüfungen bestanden; 275 Runtime-Skripte; Aktualitätsprüfung bestanden |

Diese Zahlen stammen aus dem erneut vollständig ausgeführten Lauf `recovery_03`. Beim vorherigen Umgebungsverlust gingen unveröffentlichte Dateien und Logs verloren. Der dort zuletzt beobachtete Zwischenlauf und der unterbrochene Abschlusslauf ersetzen keinen der hier abgelegten aktuellen Nachweise.

## Asset und Möbelkorrektur

Das neue GLB hat SHA-256 `c62ee8379303fe2dfabd0fd0818b4b08fc1b3d683ad5c7f71277c7cc5d9f5af7`. Es enthält weiterhin 116 Mesh-Instanzen, 146 Surfaces, 75.818 Dreiecke, 18 Materialien und 54 dekodierte Texturen. Der BIN-Inhalt ist gegenüber dem bereits gelieferten bereinigten GLB identisch. Kein Original wurde überschrieben.

Die erste Durchgangskorrektur verschob 21 Baugruppen. Die Navigation erforderte zusätzlich zusammenhängenden Platz zwischen Möblierung und Raumzugängen. Deshalb werden neun Bestandteile von Tisch 01 einschließlich beider Bänke um `[0.65, 0.0, -0.85]` m versetzt. Fünf Bestandteile der Küchenvorbereitung werden um `[0.1, 0.0, 0.0]` m versetzt. Geschirr, Speisen, Schnitzereien und bemalte Bänder bleiben bei ihren Möbeln. Die exakten 14 Namen stehen im Folgeprofil; das vollständige Profil enthält alle 35 Translationen.

Zwei getrennte, quellhashgebundene Reproduktionswege sind verfügbar:

| Eingabedatei | SHA-256 | Layoutprofil |
| --- | --- | --- |
| Originaler Atelierexport R2 | `5117c29832c2ca34ca7ac696f33deca8b57726b97fc8130b7141c1f2debf97b6` | `tools/art/valdora_taberna01/traversal_layout.json` (35 Translationen) |
| Bereits gelieferter korrigierter Export | `1a857237fb733876012d98567e31687ad4cf782d064d313c0968857a042d813f` | `tools/art/valdora_taberna01/traversal_from_clearance_layout.json` (14 weitere Translationen) |

In diesem Wiederaufnahmelauf wurde der zweite Weg wirklich ausgeführt. Das Ergebnis stimmt bytegenau mit dem vor dem Umgebungsverlust beobachteten Kandidaten überein. Der erste Weg ist ein zusätzliches vollständiges Profil für die ursprüngliche Quelle; er wurde in diesem Wiederaufnahmelauf nicht erneut mit der originalen Rohdatei ausgeführt.

## Bestehende Verträge

Der Prüfer kopiert die tatsächlichen Dateien dieser Branchrevision in ein neues Projekt. Er vergleicht die kopierten Autoritäts- und Regressionsdateien gegen den Git-Stand und den originalen Rig-Blob gegen Git. Abweichungen werden abgewiesen. Der Rig-SHA-256 lautet `03d36a8b00838c43017aaafd31c9ff5d73955e95f3125da33968f513b47c4d31`.

Die Figur bleibt `scenes/character_core/imperathen_character.tscn` mit `RigRoot/OriginalRig`, `AnimationTree`, `FootPlacement`, `CollisionShape3D` und `NavigationAgent3D`. Kapsel: Radius 0,29 m, Höhe 1,78 m, Mitte Y=0,89 m; Character-Layer 2, Weltmaske 1; Schrittgrenze 0,25 m. Das bereits vorhandene `path_desired_distance=0.35` bleibt bestehen. Nur im isolierten Navigationstest werden Zielabstand 0,10 m und maximaler Pfadabstand 0,40 m gesetzt.

Die Prüfsteuerung ruft `request_motion`, `stop_motion`, `is_character_ready`, `get_planar_speed` und `get_bone_world_transform` auf. `command_rejected` wird als vorhandenes Signal überwacht. Es werden keine neuen Gameplay-Signale, Ausrüstungssockets, Animationsereignisse, Bone-Masks oder Smart-Object-Marker erfunden. WorldModel, CharacterCore, EquipmentComponent, CombatActions, MeleeCore, CombatFormula und RenderProfile bleiben unverändert. Die Prüfszenensteuerung ist ein Werkzeug außerhalb von `prototype/scripts/`.

## Gespeicherte Kollision und Navigation

`build_scene.gd` erzeugt vor dem Prüflauf `assets/taberna_world.tscn`, `assets/taberna_collision.res` und `assets/taberna_navigation.res`. Die Weltszene referenziert die beiden gespeicherten Ressourcen extern; die endgültige TSCN ist 1.631 Bytes groß und enthält keine zweite Kopie der Gebäudedreiecke. Das Gebäude hat eine statische Kollision aus allen 75.818 Originaldreiecken, auf Layer 1. Sie dient als genaue Referenz. Eine optimierte mobile Produktionskollision wird damit ausdrücklich noch nicht freigegeben.

Der externe Prüfboden ist ein endliches 18 × 18 m PlaneMesh auf Y=0. Sichtfläche und Kollision verwenden dieselbe Geometrie. Die Vergleichsprüfung an gleich hohen Bodenformen fand beim BoxShape einen maximalen Untertritt von 7,408759 mm; der Dreiecksboden und WorldBoundary zeigten in diesem Versuch keinen Untertritt. Die Spielfigur und die Überschneidungsgrenze wurden deshalb nicht verändert. Der Box-Vergleich bleibt als gemessener Diagnosefall erhalten; seine Spalte `passed` bezeichnet einen vollständig ausgeführten Vergleich, keine Bodenfreigabe. Der ausgelieferte Prüfstand verwendet den Dreiecksboden.

Navigation wird offline aus dem Gebäudebestand und dem Prüfboden gebacken: Zellgröße 0,05 m, Zellhöhe 0,025 m, Radius/Höhe/Schrittgrenze aus der Originalszene. Die Engine rundet Radius und Höhe konservativ auf Voxeleinheiten auf. Raumziele sind Eingang/Halle, Tresen, Küche, Zimmer A, Zimmer B und Hintereingang. Innenrouten dürfen die Außenkontur nicht verlassen; ein Umweg durch Außentüren zählt nicht als erfolgreicher Innenzugang.

Der Begehungstest setzt eine Figur nur beim Spawn. Danach erfolgen keine Test-Teleports. Die innere Prüfkapsel verwendet einen 2-mm-Kontaktspielraum; die sichtbare/physische CharacterCore-Kapsel bleibt unverändert. Die Kamera wird tatsächlich als Camera3D positioniert und mit Radius 0,24 m plus 0,015 m Sicherheitsrand geprüft. Headless-Kamerapositionen sind kein Nachweis gerenderter Bilder.

## Wiederholen

Vom Repository-Root; alle Ausgabeordner und Exportdateien müssen neu sein. Python verwendet nur die Standardbibliothek. Godot 4.7.2 muss im Pfad liegen, alternativ `--godot /pfad/zur/godot-datei` angeben. Der originale Legionär muss im vollständigen Checkout unter `prototype/assets/characters/frontier_legionary_0.glb` vorhanden sein, alternativ `--rig /pfad/zum/original.glb` verwenden.

```sh
python3 tools/art/export_static_atelier.py \
  --source /pfad/valdora_taberna_01_clearance.glb \
  --output /pfad/neu/valdora_taberna_01_traversal.glb \
  --layout-patch tools/art/valdora_taberna01/traversal_from_clearance_layout.json \
  --report /pfad/neu/traversal_export.json

python3 tools/art/asset_acceptance/audit_taberna_sources.py \
  --output /pfad/neu/source_audit.json

python3 tools/art/asset_acceptance/run_taberna_review.py \
  --asset /pfad/neu/valdora_taberna_01_traversal.glb \
  --output /pfad/neu/taberna_review

python3 tools/art/asset_acceptance/run.py \
  --asset /pfad/neu/valdora_taberna_01_traversal.glb \
  --capsule-profile tools/art/asset_acceptance/taberna_traversal_capsules.json \
  --output /pfad/neu/static_acceptance

godot --path /pfad/neu/taberna_review/project --editor
```

Im erzeugten Projekt startet F5 `taberna_review.tscn`. WASD/Pfeile bewegen die Originalfigur; Umschalt wählt ihre bestehende Laufgangart; R setzt die Prüffigur zurück. Ziehen mit rechter Maustaste oder ein nicht von UI belegter Bildschirmzug bewegt die Kamera. Große Richtungsknöpfe und sechs Raumziele sind vorhanden. Der aktuelle Nachweis prüft das echte Szeneninstanzieren und das Raumkommando headless. Es liegt noch kein Bildschirm-, Multitouch- oder Android-Gerätenachweis für diese Bedienoberfläche vor.

## Prüfgrenzen, Warnungen und Abnahme

1. **Godot Architect:** Alle produktiven Autoritäten bleiben unverändert. Eingangs-GLB und Rig sind hashgebunden. Reale Originalszene, Originalnavigation und Originalkamerasolver werden verwendet; gespeicherte Prüfszenen ersetzen keine bestehende Welt.
2. **Bug Hunter / QA:** Engineimport, 45 Bewegungsfälle, Prüfszene, Bodendiagnose, 178 ursprüngliche Regressionen, statische Assetprüfung, Quellaudit und Indexprüfung bestanden. Der Python-Audit kontrolliert einen klar begrenzten Satz von Typdeklarationen und literalen Verträgen; die tatsächliche Syntax-/Laufzeitprüfung erfolgt separat in Godot. Die Original-AnimationGraph-Warnung zu unbenannten Blendpunkten bleibt sichtbar. Absichtlich ungültige Figuren in der Originalregression erzeugen erwartete Warnungen. Die Offline-Navigation meldet Voxelrundung und Zugriff auf RenderingServer-Geometrie; im Prüfszenenbetrieb findet kein NavMesh-Neubacken statt.
3. **Lead Integrator:** Ergänzung im bestehenden Draft #220, exakte Quellhashes in den Receipts, unveränderte Originale, vollständige neue Logs, aktualisiertes SESSION_HANDOFF und DEV_LOG. Die drei Schritte sind fachliche Reviews, keine Behauptung dreier zusätzlich gestarteter unabhängiger Agents.

Aktuelle Rohbelege: `docs/44_integration/evidence/taberna_traversal_20261129/`. Kein Nachweis für GPU-Shaderkompilierung, Bildqualität, Produktions-LOD/Streaming, optimierte Kollision, Adreno/Mali-FPS, Fold7-Temperatur oder eine abgenommene APK. Keine bestehende Stadt, Kampagne, Schmiede oder Kampfmechanik wird durch diesen ergänzenden Taberna-Prüfstand als fertig erklärt. Nächster Schritt: sichtbare Begehung und Messung der bereitgestellten Szene, danach eine vereinfachte Kollision gegen dieselben unveränderten Bewegungsproben prüfen.
