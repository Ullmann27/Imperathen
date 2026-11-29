# SESSION_HANDOFF — Taberna-Kollision, 29.11.2026

## Aktueller Entwicklungszweig
Bestehender Draft PR #220, `fix/aeterna-support-validation-20261129`. Elternrevision dieses Kollisionspakets: `3f069768eef25a6a83c2692bb553f6d5a75536b7`; darunter `3b25036a63d0cb9bd3d68c1e6011ea1551528113`, Asset-Basis #219 `f1c8bff0f3c821a9c0c3f461efa5289e6a6a3f01`. Ergebnisrevision ist der Commit mit dieser Datei und den aktuellen Quellhashes; vor Fortsetzung tatsächlichen Remote-Head prüfen. Keine Änderungen unter `prototype/`, kein Main-Merge.

## Abgeschlossenes Kollisionsmodul
- `tools/art/valdora_taberna01/collision_profile.json`: exakt an GLB SHA-256 `c62ee8379303fe2dfabd0fd0818b4b08fc1b3d683ad5c7f71277c7cc5d9f5af7` gebunden, 116 reale Importnamen mit Quellnamenszuordnung, 43 vereinfachte und 73 exakt erhaltene Baugruppen, 1 mm Proxy-Rand, Zielgrenze 14.000 Dreiecke.
- `collision_mesh_builder.gd`: konservative Quader für benannte Möbel/Details, getrennte geneigte Hüllkörper für beide Dachseiten; keine Löschung sichtbarer Geometrie. 13.564 statt 75.818 Kollisionsdreiecke; einzelne zusammengefasste statische Gebäudekollision.
- `build_scene.gd`: optionaler Reduktionsmodus, gespeicherte reduzierte Kollision/NavMesh/Weltszene; vollständige Referenz-Ressource getrennt vom ausgelieferten Szenenbaum.
- `verify_traversal.gd`: dieselben 45 Bewegungsfälle und Grenzen; zusätzliche unabhängige Prüfung gegen volle Originalgeometrie auf Layer 20.
- `verify_reference_guard.gd`: echte Negativkontrolle; absichtlich fehlende physische Wand wird durchquert, Referenz meldet 41 Überschneidungsstichproben.
- `run_taberna_review.py`: optional `--collision-profile`; Standard bleibt vollständige Referenzkollision; sieben Engine-Stufen einschließlich Negativkontrolle.

## Tatsächliche neue Nachweise
`collision_20261129/reference_final` und `collision_20261129/reduced_final`: alle sieben Engine-Stufen bestanden. Jeweils 45/45 Bewegungsfälle, 4.773 Stichproben, 0 gemeldete Kapsel-/Kameraüberschneidungen, 178/178 originale CharacterCore-Checks. Alle 20 gemeinsamen Quelldateien identisch. Größte Endpositionsdifferenz 1,2 mm. NavMesh 808 → 606 Polygone; Kollisionsdatei 555.078 → 84.582 Bytes. Sieben neue/fortgeführte GDScript-Dateien und zwei Python-Werkzeuge im Quellaudit bestanden. Diese Zahlen ersetzen keine Geräte-FPS- oder Temperaturmessung. Rohlogs und Vergleich: `evidence/taberna_collision_20261129/`; vollständige Anleitung: `TABERNA_COLLISION_20261129.md`. Ältere Asset- und Begehungsbelege bleiben erhalten.

## Verträge
Originalszene `scenes/character_core/imperathen_character.tscn` und Originalrig SHA-256 `03d36a8b00838c43017aaafd31c9ff5d73955e95f3125da33968f513b47c4d31` erhalten. `request_motion`, `stop_motion`, `is_character_ready`, `get_planar_speed`, `get_bone_world_transform`, vorhandenes Signal `command_rejected`; keine neuen Gameplay-Signale/Sockets/Animationsevents. Welt-Layer 1, Figur Layer 2 / Maske 1. Layer 20 (524288) existiert ausschließlich im Prüfer und beeinflusst keine Bewegung/Kameraplatzierung. WorldModel, CharacterCore, EquipmentComponent, CombatActions, MeleeCore, CombatFormula und RenderProfile unverändert.

## Sichtprüfung: konkreter offener Befund
Die native Godot-4.7.2-Oberfläche wurde geöffnet. Die vorhandenen Projektpfade wurden im verfügbaren UI-Importablauf nicht importiert; kein Taberna-Viewport wurde angezeigt. Ein eigener Xorg-Dummy-Versuch scheiterte an lokalen Sockets. Ursache des UI-Importproblems nicht nachgewiesen. Nicht als bestandene Sichtprüfung darstellen. Details: `visual_review_status.json`.

## Nächstes konkretes Modul
Arbeitsfähigen Import des erzeugten Projekts in den sichtbaren Editor herstellen; anschließend sechs Raumziele, manuelle Bewegung und Kamera ansehen. Danach echtes Multitouch, Adreno/Mali/Fold7-Physikkosten und Temperatur prüfen. Bestehende Kampagnenpräsentation erst auf gemeinsamer Revision anbinden. Keine neue Bewegungs-/Schadensautorität anlegen.

## Weiter offen
Sicht-/GPU-/Multitouch-Abnahme, Gerätebudget, LOD/Streaming, gemeinsame Kampagnenintegration und APK. Schmiede-Werkstatt und Phase-5-Kampfmodule sind getrennte bestehende Aufträge; dieser ergänzende Kollisionsblock beansprucht deren Abschluss nicht.
