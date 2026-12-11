# IMPERATHEN – Runway-3D und Figuren: verifizierter Integrationsstand
Datum: 1. Dezember 2026. **Entwicklungszwischenstand – keine neue APK und keine Freigabe.**

## Technisch ausgeführte Arbeiten
- Neun Runway-Tripo-H3.1-Aufträge sind als echte texturierte GLB-Ausgaben verfügbar: fünf Gebäude (ca. 220.000–235.000 Dreiecke) und vier Props (ca. 92.000–97.000 Dreiecke). Task-IDs stehen in RUNWAY_3D_SOURCE_REGISTRY_20261201.json. **Die Binärdateien sind noch nicht im GitHub-/GitLab-Quellstand.**
- Importer: tools/integration/stage_runway_3d.py verweigert fehlende, beschädigte und unvollständige GLBs und protokolliert SHA-256, Dreiecke und Materialien.
- Blender: tools/art/runway_lod_bake.py erzeugt eine GLB-Variante. tools/art/build_runway3d_pack.py orchestriert neun Originale plus 18 LODs, bewahrt die unveränderten Sourcebytes und untersagt unbemerkte Überschreibungen. Detailraten 0,36 und 0,12 des Originals, Texturgrenzen 1024 und 512 Pixel.
- Das Paket muss tools/ci/runway_3d_pack_gate.py bestehen (identische Originaltask-IDs/Originalhashes und nachweislich unterschiedliche Dreieckzahlen).
- prototype/scripts/world/runway3d_quality_loader.gd wählt für very_high, high, balanced und low unter Berücksichtigung der Kameradistanz Original, LOD1 oder LOD2. **Der Lader ist bisher bewusst nur opt-in, nicht in der produktiven Valdora-Welt verdrahtet.**
- prototype/tests/runway_3d_import_acceptance.gd ist als isolierter Godot-4.7.2-Test für alle 27 importierten Ressourcen registriert (tools/check_prototype.py, Gruppe runway3d_import). Er braucht die GLBs und erteilt keine Bild-/Gerätefreigabe. Der Parser wurde auf der Originalengine geprüft.

## Tatsächlich ausgeführte unabhängige CI-Belege
| Prüfung | Produkt-Commit | Pipeline | Ergebnis |
| --- | --- | --- | --- |
| 13 Python-Regressionen (Input, Pack, Builder) | 887fa21bb808645e75d078435ff0d597f53f116b | [3136496343](https://gitlab.com/Ullmann27/Imperathen/-/pipelines/3136496343) | bestanden |
| Godot 4.7.2: 107 HeadGaze-Mathematik + 55 LOD-Auswahl, Asset-Testparser | 728cea4a352a9a5f740d83050aeb84d99e920ea6 | [3136498446](https://gitlab.com/Ullmann27/Imperathen/-/pipelines/3136498446) | bestanden, archivierte Logs |
| Vorheriger vollständiger Android-Prozess | 59d9b41c97988747752031ccb7ef3c1ccd95be33 | [3136139577](https://gitlab.com/Ullmann27/Imperathen/-/pipelines/3136139577) | fehlgeschlagen: altes instance_tracks im Bewegungstest, keine APK |

Godot-Prüfung bedeutet echte Engineausführung, **nicht** das Rendering des vollständigen originalen Marcus-Skins auf einem Telefon. Der zuvor fehlgeschlagene I-00-Test wurde unter Commit 770bbc70 auf die 54 realen, geriggten Originalfiguren umgestellt. Vollständiger 42-Gruppen-Gegenlauf am neuen Stand steht aus. Die HeadGaze-Korrektur richtet den ungerichteten Blick schon beim Modellstart auf die Spielvorwärtsachse aus; der Godot-Mathematiktest ersetzt keine Silhouettenkontrolle. Der Youth-Skin-Test prüft nun Arm-/Unterarm-/Hand-Hautgewichtung beidseitig und die prozeduralen Ellbogen-/Kopfstoß-/Kick-Posen. Die ursprüngliche Rig-/Skin-Gesamtprüfung ist noch nicht wiederholt.

## Nach einer echten GLB-Binärübertragung aus Runway
Die neun Originaldateien nach ihrer ID aus der JSON-Registry benennen und in einen neu angelegten, separaten Originalordner legen. Kurzlebige signierte Downloadlinks niemals in Git, Logs oder Quellcode speichern. Den folgenden Vorgang im Checkout nach Kontrolle des echten Blender-Pfads ausführen:

    python3 tools/art/build_runway3d_pack.py --source-dir ORIGINALORDNER --destination NEUER_PAKETORDNER --blender /usr/bin/blender --install

Dieser Vorgang bereitet geprüfte GLBs vor, **nicht** fertig platziertes Gameplay. Danach: originale Importpfade, Lage und Skalierung in Metern prüfen, Collider aus echter Geometrie bauen, Navmesh/Markt/Brunnen-Interaktionen abnehmen und Detailstufen für Fold7 in tatsächlichen Kameras vergleichen. Godot neu importieren und den neu registrierten Test ausführen:

    godot --headless --path prototype --import --quit
    IMPERATHEN_ISOLATED_TEST=1 python3 tools/check_prototype.py --godot godot --only import runway3d_import --report artifacts/runway3d/native-import

Erst nach diesen Abnahmen und dem vollständigen originalen 42er-Gegenlauf den geprüften GitHub-Produktref und den isolierten GitLab-Controller auf eine neue, eindeutige APK-Revision ausrichten. **Kein zweiter paralleler Vollbuild ohne Prüfung des vorherigen aktuellen Status.**

## Verbleibende Releaseblocker
1. Alle neun originalen Runway-GLB-Binärdateien fehlen in der Bauumgebung. Runway-Connector liefert Task-Metadaten/URLs, nicht materialisierte Dateien in diesem Host. Google Drive enthält bei gezielter Suche keine Kopien. GitLab erlaubt keine Pipeline-Variablenüberschreibung (no_one_allowed); keine Umgehung dieser Einstellung.
2. Keine automatische Weltplatzierung/Kollision/Begehbarkeit und kein visueller Fold7-Beweis für die Runway-Szenen.
3. Der vollständige Original-Godot-42er-Test ist nach der Korrektur des früheren Android-Abbruchs neu auszuführen.
4. Gemäß dem versionierten Sprachmanifest fehlen bei sieben benannten Sprechern eigene Sprachzeilen; die 48 vorgesehenen Begrüßungs-/Alarmaufnahmen des NPC-Pools fehlen ebenfalls. Prüfer: tools/ci/first_pass_voice_audit.py --strict.
5. Die 3D-Modelle sind reine statische Architektur/Props; **kein Runway-Asset ersetzt Marcus, die Kinder, Eltern, Legionär-Rigs oder deren Animationen**. Die menschliche Bewegung, Armvolumen, Hals-/Augenrichtung und Sprechlippensynchronisation brauchen eigene Renderer- und Geräteabnahme.

**Go/No-Go: Keine neue APK freigegeben.** Offener Entwicklungszweig: fix/evolution-completion-20261201, Draft PR #235. Main bleibt unangetastet.
