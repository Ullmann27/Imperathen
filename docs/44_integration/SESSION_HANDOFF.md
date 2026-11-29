# SESSION_HANDOFF — Taberna-Unterstützung, 29.11.2026

## Branch und Grundlage
Bestehender Draft PR #220, `fix/aeterna-support-validation-20261129`. Elternrevision dieses Folgepakets: `3b25036a63d0cb9bd3d68c1e6011ea1551528113`, Asset-Basis #219 `f1c8bff0f3c821a9c0c3f461efa5289e6a6a3f01`. Ergebnisrevision: der Commit, der diese Datei und die dokumentierten Quellhashes enthält; beim Fortsetzen den tatsächlichen Remote-Head abfragen. Keine Änderung unter `prototype/`, kein Main-Merge.

## Abgeschlossene Module
1. Hashgeprüfte Wiederherstellung des gesicherten Taberna-Pakets und neue Möbelkorrektur: zusätzliche 14 Translationen, insgesamt 35; `traversal_layout.json` und `traversal_from_clearance_layout.json`, neuer Export SHA-256 `c62ee8379303fe2dfabd0fd0818b4b08fc1b3d683ad5c7f71277c7cc5d9f5af7`.
2. `build_scene.gd`: gespeicherte Gebäudekollision aus 75.818 Originaldreiecken, endlicher Dreiecksboden, gebackenes NavMesh mit 808 Polygonen.
3. `verify_traversal.gd`: 45/45 echte Bewegungsfälle, 4.773 Physik-/Kameraproben, keine gemeldeten Überschneidungen; Originalfigur und Originalkamerasolver.
4. `review_controller.gd`, `taberna_review.tscn`, `verify_review_scene.gd`: bedienbare Prüfszene und bestandener Headless-Raumkommando-Test.
5. `verify_ground_contact.gd`: gleicher Bodenstand mit drei Formen; Boxvergleich 7,409 mm Untertritt, verwendeter Dreiecksboden 0 mm.
6. `run_taberna_review.py`, `audit_taberna_sources.py`, `taberna_traversal_capsules.json`: reproduzierbarer isolierter Import/Build/Prüflauf, begrenzter Typ-/Signal-/Pfadaudit; 178/178 bestehende CharacterCore-Checks, 15+3 statische Kapselproben, 18 Python-Tests, 14 Indexprüfungen bestanden.

## Signale, Nodes und Autoritäten
Keine neuen Gameplay-Signale, Sockets, Bone-Masks oder Animationsereignisse. Verwendet: CharacterCore `command_rejected`, `request_motion`, `stop_motion`, `is_character_ready`, `get_planar_speed`, `get_bone_world_transform`. Originalszene `scenes/character_core/imperathen_character.tscn`; `CollisionShape3D`, `RigRoot/OriginalRig`, `AnimationTree`, `FootPlacement`, `NavigationAgent3D`. Originalrig SHA-256 `03d36a8b00838c43017aaafd31c9ff5d73955e95f3125da33968f513b47c4d31`. Weltkollision Layer 1, Figur Layer 2 / Maske 1. Keine konkurrierenden WorldModel-, CharacterCore-, EquipmentComponent-, MeleeCore-, CombatFormula- oder RenderProfile-Änderungen.

## Belege und Wiederanlauf
Vollständige Anleitung: `TABERNA_TRAVERSAL_20261129.md`; neue Rohbelege: `evidence/taberna_traversal_20261129/`. Maßgeblich ist der komplett neu ausgeführte Lauf `recovery_03`. Die vor dem Umgebungsverlust beobachteten alten Laufwerte sind keine ersatzweise archivierten Nachweise; der damals abgebrochene Abschlusslauf bleibt unbekannt. Neue Quellen und Tests sind vollständig wiederhergestellt. Quellhashes stehen in `review_receipt.json` und `source_audit.json`.

## Nächstes konkretes Modul
Die erzeugte Prüfszene sichtbar begehen (Tastatur und Touch), danach vereinfachte Gebäudekollision erstellen und mit identischen unveränderten 45 Bewegungsfällen vergleichen. Erst anschließend reale Adreno/Mali-/Fold7-Messung und Anbindung an die bestehende Weltpräsentation prüfen. Die genaue Dreieckskollision ist eine Referenz, kein mobiles Performance-Budget. Schmiede-/Kampfmodule bleiben getrennte bestehende Aufträge und wurden in diesem Unterstützungsblock nicht als geliefert ausgegeben.

## Offen
GPU-Bild-/Shaderabnahme, Multitouch auf Gerät, optimierte Kollision, LOD/Streaming, Android-GPU/Temperatur, gemeinsame Kampagnenrevision und APK-Abnahme. Vorhandene unbenannte BlendSpace-Punkte erzeugen weiterhin Enginewarnungen; keine neue Animationsautorität angelegt.
