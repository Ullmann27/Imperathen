# IMPERATHEN – SESSION HANDOFF

Stand: 29.11.2026. Verbindlicher technischer Staffelstab dieses Asset-Produktionsabschnitts. Vollständige Belege: `AETERNA_PRODUCTION_20261129.md`, neuester `ASSET_FIRST_DEV_LOG.md`-Eintrag und `evidence/aeterna_20261129/`.

## Tatsächliche Grundlage und Sicherung

- Repository: https://github.com/Ullmann27/Imperathen
- Ausgangsbasis PR219: `f1c8bff0f3c821a9c0c3f461efa5289e6a6a3f01`; enthält PR218 `fec7bcbdb46213b1b0ab4b9e6e10edb353891441`.
- Entwicklungsbranch: `feature/aeterna-production-foundation-20261129`; Entwurfs-PR https://github.com/Ullmann27/Imperathen/pull/221 gegen den vorhandenen Asset-Branch. Kein Main-Merge.
- Erster gesicherter Produktionsstand: `477126320e31547992f757bbb0515077ccf6ee2a`. Letzter vollständig bestandener CI-Stand vor diesem Folgecommit: `e8384c73bbe09852608955e43937baae44efbcff`, Lauf https://github.com/Ullmann27/Imperathen/actions/runs/46272996073.
- Separater Wiederanlauf-Checkpoint: `checkpoint/aeterna-recovery-20261129`, Commit `12c7c34a7a18d3624970f8a7142f4031f42fb1af`. Seine damaligen offenen Befunde sind in `RECOVERY_CHECKPOINT.md` historisch dokumentiert; er ist keine Freigabe.
- Aktueller Arbeitsraum: `/mnt/data/imperathen_workspace/aeterna_20261129/`, unmittelbar die wiederhergestellte Git-Arbeitskopie. Downloads unter `/mnt/data/imperathen_workspace/aeterna_exports/`.
- Die zwei früher inventarisierten separaten Fixbranches für Jugend-Bodenkontakt und Marktbestände sind hier nicht integriert; exakte Heads stehen im Produktionsbericht.

Die ursprüngliche Build-Umgebung fiel tatsächlich aus. Im Ersatzsystem fehlten sowohl der alte `/tmp`-Baum als auch der Workspace-Alias. Der gesicherte GitHub-Stand wurde erneut geklont; die korrigierte Taberna wurde mit identischem SHA256 von Drive wiederhergestellt. Verlorene r4-Dateien wurden nicht als bytegleich wiederhergestellt behauptet. Der neue Fabrica-Lauf heißt r5b und hat neue eigene Hashes.

## Abgeschlossene Module mit echten Nachweisen

| Modul | Dateien und Ergebnis | Tatsächliche Prüfungen |
| --- | --- | --- |
| Backup-Rekonstruktion | `tools/art/restore_meshy_backup.py` | 29 Regressionen; reales Archiv aus 25 Teilen, 34 GLBs mit Teil-/ZIP-/Modell-SHA256 und CRC |
| Cleanup | `tools/art/cleanup_imperial_asset.py`, Cleanup-Vertrag | 26 Blender-Regressionen; Original-/ID-Isolation, Pivots, LOD, Gewichtsverlust wird blockiert |
| PBR/Cycles | `tools/art/asset_materials/` | 27 Python-Tests, 8 tatsächliche Cycles-Regressionen,13 Godot-PBR-Checks |
| Taberna | `tools/art/valdora_taberna01/` | 605 Godot-Prüfungen; exakt gleiche GLB-Datei zusätzlich 158 echte Compatibility-Renderchecks im genannten CI-Lauf |
| Fabrica Revision 2/r5b | `tools/art/valdora_fabrica01/`, eigene vollständige Einrichtung | 24 Blender-,9 Artefakt- und 548 Godot-Prüfungen; acht echte Cycles-Ansichten |
| Neun separate Fabrica-Exporte | Acht Werkzeuge und animierter Doppelblasebalg | Neun unabhängige Godot-Importe mit 188 Prüfungen; tatsächliche Clip-/Morphdaten inventarisiert |
| Produktions-Farbimport | `prototype/scripts/visuals/gltf_vertex_colors.gd`, `prototype/import/gltf_vertex_color_post_import.gd` | 48 reale Prüfungen, unabhängig erneut 48; echter EditorScenePostImport und unveränderte Eingabe-GLB |
| Statischer Quellaudit | `tools/integration/audit_changed_sources.py`, `dump_godot_contracts.gd` | 24 Regressionen; native ClassDB 1.067 Klassen; 34 geänderte Quellen, 0 Fehler, 189 explizit ungelöste Verweise |
| Quell-ZIP und Patch | `tools/integration/package_source_delta.py` | Acht reale Git-/ZIP-Regressionen; BASE/HEAD-Textprüfung, separater Index rekonstruiert exakten Zielbaum |
| Zehn Asset-Familien | `PRIORITY_ASSET_PROMPTS.md`, `tools/art/priority_asset_prompts.json` | Vollständige eigenständige Prompts und 31 geprüfte Wiederverwendungspfade; keine angeblich generierten Figuren |
| Architekturindex | `ARCHITEKTUR_INDEX.md` | Neu erzeugt: 276 Runtime-Skripte; 14 Generatorprüfungen und Aktualitätsprüfung bestanden |

Der Quellaudit ist ausdrücklich kein Godot-Compiler. Verschachtelte und dynamische Referenzen werden konservativ ungelöst gelassen; ein statisches PASS garantiert weder gültige Aufrufargumente noch Liveinstanzen. Die sieben neuen/geänderten GDScripts wurden zusätzlich tatsächlich durch Godot geladen oder kompiliert.

## Schnittstellen, Marker und Autoritäten

Neue öffentliche Schnittstelle: `GltfVertexColors.apply_to_scene(scene: Node) -> Dictionary`. Sie validiert sämtliche betroffenen Surfaces vor Mutation, kopiert gemeinsame Materialressourcen und normalisiert ausschließlich tatsächliche glTF-Farben auf lineare Albedonutzung. Der Editorhook ist opt-in und benutzt denselben Produktionscode.

Keine neuen Gameplay-Signale oder Autoloads. WorldModel, CharacterCore, EquipmentComponent, CombatActions, MeleeCore, CombatFormula und RenderProfile behalten ihre Zuständigkeiten. Der Gebäude-Gate verwendet die echte CharacterCore-Szene mit unveränderter 1,78-m-Kapsel und 0,29-m-Radius. Er teleportiert nicht durch die geprüften Wege und entfernt keine störenden Möbelkollisionen.

Die separaten Werkzeuge behalten `SOCKET_RIGHT_HAND`, `SOCKET_HIP` und `Handle_Grip`; der Doppelblasebalg besitzt `Handle_Grip` und `Secondary_Grip`. Sein Clip `Fabrica01_Bellows_Pump` enthält zwei Rotations- und zwei Morphkanäle mit je 49 Keys. Das erzeugt noch keine NPC-Reservierung, Handkontakttransaktion, Inventarübertragung oder autoritativen Schaden. Importierte Skelett-/Animationspfade bleiben dynamisch geprüft; keine bestehende Rig-Achsenkonvention wurde blind geändert.

## Konkrete Fehler und ihre Behandlung

- Taberna: echte Kapsel blieb an der Kochstelle hängen; vollständige Gruppe um 65 cm versetzt. Sockelspalt und schwebende Möbel geometrisch behoben; alter Fehlbeleg erhalten.
- Farbimport: fünf Fabrica-Materialflags trotz vorhandenem COLOR_0 falsch. Godot 4.7.2-Ursache entspricht https://github.com/godotengine/godot/pull/122315. Produktionsadapter behebt den Befund ohne Enginewechsel oder sRGB-Umweg.
- Fabrica-Veredelung: Werkbankfasern und zu weite Detailkamera korrigiert. Unnötige Tessellation von 113.813 auf 63.302 Dreiecke reduziert; alle erneuten Prüfungen bestanden.
- Quellaudit: StringName-Literale und falsche Klassen-/Receiver-Scope-Belege nach unabhängigen Reproducern korrigiert. Unsichere Scopes werden ehrlich ungelöst ausgewiesen.
- ZIP-Paketer: binäre BASE-Blobs konnten bei Löschung/Ersetzung in den Patch gelangen. Ursache reproduziert und vor jeder Ausgabe blockiert; beide Fehlerlogs und Gegenproben erhalten.
- CI: erster Lauf 46271383977 stoppte beim Blender-Download mit HTTP 403. Offiziell dokumentierter Mirror plus unabhängiger Hashpin behebt dies; Folge-CI vollständig bestanden.

## Aktuelle Freigabegrenzen

1. **Neuer Farb-Pixeltest:** Shader opt-in COLOR und An/Aus-Bildvergleich sind implementiert und tatsächlich kompiliert. Die GPU-Ausführung dieses neuen Folgecommits ist der unmittelbar nächste Schritt. Der ältere erfolgreiche CI-Lauf wird nicht als Beleg für diesen neuen Pfad ausgegeben.
2. **Adult-Cleanup zurückgezogen:** ein positiver Tunika-Boneeinfluss ging beim Blender-Export verloren. Neuer Cleanup bricht ab; Original unverändert. Direkter Rohimport bestand 150 Ressourcenchecks, separater PBR-Gate hatte zehn echte Befunde. Kein freigegebenes neues Charaktermodell.
3. **Visuelle Endabnahme offen:** technische Neutralansichten sind keine AAA-Freigabe. Die zwei gezielten Fabrica-Bildbefunde wurden geschlossen; weitere Materialindividualisierung bleibt nötig. Taberna-Shader-Testbild ist teilweise zu hell.
4. Historische Detailfreigabe, zusätzliche LODs, optimierte Android-Kollisionen, eigentliche Welt-/Smart-Object-Anbindung und vollständige humanoide Deformation bleiben offen.
5. Kein Android-/Adreno-/Mali-Gerät, keine Temperatur-/FPS-/Energie- oder Installationsmessung. Keine neue finale APK aus diesem Produktionsabschnitt.
6. Binäre Exportdateien werden je tatsächlichem Hash beurteilt. Zwischen zwei benachbarten Fabrica-Läufen unterschieden sich zwei Dach-Tangentenbytes bei identischem JSON; keine unbelegte Bitreproduzierbarkeit zusagen.

## Dauerhafte Produktionsartefakte

- Projektproduktion: https://drive.google.com/drive/folders/1GU_hg9Fda37OF58rSJ9jiJ4FQV-INRh2
- Rendergalerie: https://drive.google.com/drive/folders/19xmbr7XsrU794roIvENZxRjLgv0A3J_l
- Fabrica-Gesamtpaket: https://drive.google.com/file/d/1IfYkCXdxKoZJusN4-Aawp6ILBhbNeO6C/view
- Fabrica-GLB: `c7fe965308a3c0a5e478fa2be049918d055d5262067192e441e7348340c814c5`.
- Fabrica-BLEND: `ebd454adb5b357013b4bfb31278a23139f4e23ffb1dda5e681abae2a1eaeaa25`.
- Taberna-GLB: `7eeaf093535b5b2bd783a4f50f849af3fab1328ec9b2e755aaad451d8b360376`.
- Taberna-BLEND: `2c7b266a0bd7c9a6c97892914e1b6375462881d5aca31d63c522c5054890de1f`.

Fabrica-Paket/GLB/BLEND und Taberna-GLB/BLEND wurden nach Upload erneut vollständig heruntergeladen und per SHA256 bestätigt. Die acht neuen neutralen Fabrica-Ansichten liegen in der Galerie. Originalateliers und 34 Rohmodelle sind separat gesichert. Vollständige Dateinachweise stehen in `evidence/aeterna_20261129/artifact_delivery.json`. Keine privaten Charakteroriginale, Fremdprojekte, Signierschlüssel oder Zugangsdaten im öffentlichen Repository.

## Unmittelbar nächster Produktionsabschnitt

Den gesamten integrierten Quellenstand committen, tatsächlichen CI-Farbpixeltest einschließlich aller neun Einzelimporte ausführen, Befunde ursächlich beheben. Danach den exakten Commitdelta mit `package_source_delta.py` erzeugen, ZIP/Patch/Manifest prüfen und sichern. Den zugehörigen Stand im 20-Gate-Register sowie hier ergänzen. Anschließend bleiben historische/visuelle Materialabnahme und die vorbereitete Smart-Object-Anbindung konkrete nächste Arbeiten; vorhandene Gameplay-Autoritäten vorher erneut lesen.

## Aktiver Ursachenbefund nach finalem CI-Render

Der echte Lauf 46276064038 auf Quellenstand 0160afcb77e1f4e0c851fe5800a69d464da4c580 bestand alle automatischen Schritte. Beim anschließenden tatsächlichen Bildreview erkannte der Lead-Integrator jedoch fehlende Dachflächen im Fabrica-Compatibility-Bild bei geschlossenem Blender-Referenzdach. Der Shader-/Pixeltest ist keine geometrische oder visuelle Freigabe. Die Agents prüfen jetzt Winding, Normalen und Rückseitenverwerfung und ergänzen eine gegen diesen Befund wirksame Regression. Der unveränderte fehlerhafte GLB trägt SHA256 3b84a1b61fee7a4f2a9e5f9d9867ca2faac334ec3b721b435efd59aeb2e587e2. Fehlerbild und alle tatsächlichen CI-Berichte bleiben erhalten. Eine Primärlieferung der Schmiede wird erst nach ursächlicher Korrektur und neuem Engine-Render festgelegt.

### Dachmodul: neuer vollständiger Produktionsstand r6b

Der Generatorfix ist in `tools/art/valdora_fabrica01/surface_orientation.py`, `geometry.py`, `polish.py` und dem tatsächlichen Build integriert. Er erhält offene authored Schalen und ihre UV-Nähte und korrigiert ausschließlich geometrisch eindeutig geschlossene Komponenten. Neue geschlossene Bretter bilden die bisher fehlende Dachunterseite; die Rauchöffnung bleibt frei. Neun echte Blender-Regressionsfälle und zehn Artefaktprüfungen bestehen. Der unabhängige Gegenbeweis am unveränderten alten CI-Sparrenmesh beseitigt 609 gerichtete Kantenkonflikte ohne Änderung der Vertex-/Face-/Kantenmenge, UV-Ecken, Farben oder Marker.

Vollständiger lokaler r6b: 29 Authoringchecks, acht echte Cycles-Bilder, 67.267 Dreiecke, 82 Meshes, 113 Surfaces, 24 Materialien. GLB-SHA256 `6f8b924a9814571f87da5fa6a3c71729fdd5d5a49083256c8685eb9a00282b0f`; BLEND-SHA256 `862f4cc6a5544fadac20357c4a83873e68c6c840b50b21a03c6666694a1659c3`. Dieser lokale Export wartet auf seine aktuellen Engine-/GPU-Nachweise. Neue Prüfverträge kontrollieren Außenseite, gerichtete Kanten, Dachunterseite und technische Bildüberbelichtung; ein zusätzlicher Innenraum-Render wird tatsächlich ausgeführt.

Die alten C7-/CI3b84-Varianten sind wegen des nachgewiesenen Dachfehlers als Produktionskandidaten zurückgezogen. Ihre Originalbytes und historischen Ergebnisse bleiben erhalten. Der frühere r6-Renderlauf endete extern mit137; weitere lokale Importprozesse endeten extern mit9. Diese Infrastrukturereignisse enthalten keinen nachgewiesenen Assetfehler und werden nicht als bestandene Prüfungen gezählt. Vollständige Wiederholung erfolgt im vorhandenen sequenziellen CI-Gate; keine Qualitätsgrenzen werden dafür abgesenkt.

Der anschließende tatsächliche r6b-Godot-Gate besteht 558/558 Prüfungen auf dem oben benannten 6f8b-GLB. Sieben Dachbaugruppen zeigen keine gerichteten Kantenkonflikte, vier einseitige Unterseitenkontakte und die freie Rauchöffnung sind bestätigt. Die finale native Positiv-/Negativsuite besteht 26/26. Das Render-GDScript ist durch Godot tatsächlich kompiliert; die GPU-/Innenbildprüfung erfolgt nun auf dem gesicherten gemeinsamen CI-Stand.

### CI-Nachlauf und Originalschutz

Gemeinsamer Quellenstand 3576665fefbc41c9dc0691deab655c161b17dd3d ist auf dem Entwicklungsbranch gesichert. CI 46279408364 stoppte im unveränderten Vertexfarben-Prüfstand: 22 Adapter- und 12 Konfigurationsprüfungen bestanden, aber der folgende Editorlauf importierte die im gleichen Sekundenintervall geänderte Konfiguration nicht erneut. Fünf abschließende Prüfungen blieben deshalb rot; Modell- und Grafikstufen wurden übersprungen. Die zeitabhängige Reimport-Auslösung wird ursächlich korrigiert, ohne Cachedateien zu löschen oder den Produktionsadapter zu verändern. Fehlerlogs und unveränderte Quellen-/Fixture-Hashes sind unter `evidence/aeterna_20261129/ci_3576665_failed/` erhalten.

Das vollständige lokale r6b-Paket ist inzwischen dauerhaft gesichert und nach Upload vollständig erneut gelesen/SHA256-geprüft: https://drive.google.com/file/d/1JvblhX15qZ8KQQW0ULnW69fFxu15Puq5/view . Paket-SHA256 91a34cc213914ba12683347eabc5e0aabee877b98776f2216f90430c16a2ecd4. Diese Sicherung erfindet keine noch ausstehende GPU-Abnahme.

Der Reimportfix ist nun implementiert: ein ausschließlich im isolierten Prüfprojekt aktiviertes `EditorPlugin` ruft `EditorInterface.get_resource_filesystem().reimport_files` auf und verlangt die tatsächlichen Start-/Endsignale. Kein Cache wird gelöscht, keine Schlafzeit kaschiert das Zeitproblem. Die native Plugin-Probe besitzt echte Event-/Receipt-Nachweise ohne Fehler oder Leaks. Zwei vollständige lokale Folgeversuche endeten bereits beim initialen Editorstart extern mit Signal 9 und 0 Checks; sie sind keine positiven Gesamttests. Quellaudit: 41 Dateien, 0 Fehler, 311 ungelöste Referenzen. Der neue vollständige CI-Lauf ist die verbindliche nächste Abnahme.


## Nachfolge: CC0-Materialquellen angeschlossen

Eigener Branch `feature/cc0-source-foundation-20261129`, Basis `16b861e585cfbf58fa4e74da0ebf6637a2ac49cd`. Die neue Materialbank ist im normalen Projektstart ausgewählt; vorhandene Terrain-/Spielautoritäten bleiben bestehen. [CC0-Produktionsbericht](CC0_SOURCE_FOUNDATION_20261129.md) und `tools/art/cc0_foundation/README.md` beschreiben Quellen, native Importsettings, echten Datenpackboot, Bildnachweise, Rückwahl und offene Android-/Art-Direction-Gates. Lokaler Code und 1K-Ableitungen sind im persistenten Arbeitsraum gesichert; automatische Freigabeprüfung blockierte den GitHub-Push. Das Revisionspaket nennt verbindliche BASE/HEAD-Hashes.
