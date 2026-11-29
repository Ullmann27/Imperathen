# IMPERATHEN – aktueller Session-Handoff

Stand: 29.11.2026. Dieser Staffelstab ersetzt die früheren, chronologisch angehängten Zwischenstände dieser Datei. **Aktuell gibt es einen lokal geprüften Fabrica-r6b-Kandidaten, aber noch keinen bestandenen sichtbaren Engine-Render dieses neuen Gebäudestands.** Der jüngste vollständige CI-Versuch stoppte am neuen Belichtungsgate der Taberna. Historische Erfolgszahlen werden nicht auf spätere Exporte oder Shader übertragen.

## 1. Gemeinsame Quelle und Arbeitsraum

| Bezug | Tatsächlicher Stand |
| --- | --- |
| Repository | [Ullmann27/Imperathen](https://github.com/Ullmann27/Imperathen) |
| Ausgangsbasis dieses Produktionsabschnitts | PR #219, `f1c8bff0f3c821a9c0c3f461efa5289e6a6a3f01`; enthält die PR-218-Grundlage `fec7bcbdb46213b1b0ab4b9e6e10edb353891441` |
| Entwicklungsbranch | `feature/aeterna-production-foundation-20261129` |
| Entwurfs-PR | [#221](https://github.com/Ullmann27/Imperathen/pull/221), gegen den bestehenden Asset-Branch; kein Main-Merge |
| Letzter hier vollständig ausgewerteter CI-Quellstand | `16b861e585cfbf58fa4e74da0ebf6637a2ac49cd` |
| Zugehöriger CI-Lauf | [46280632004](https://github.com/Ullmann27/Imperathen/actions/runs/46280632004), fehlgeschlagen am Taberna-Render |
| Arbeitskopie | `/mnt/data/imperathen_workspace/aeterna_20261129/` |
| Wiederherstellung | GitHub-Quellenstand erneut hergestellt; das zugehörige CI-Artefakt erneut SHA-256-/CRC-geprüft. Beim letzten Ausfall gingen keine unveröffentlichten Quellen verloren. |

Die laufende Belichtungskorrektur gehört zum Folgecommit. Ihr bestandener Parserlauf ist kein bestandener CI-Render. Ein neuer Commit und dessen neues Ergebnis müssen nach tatsächlicher Ausführung in diesen Handoff aufgenommen werden. Die zwei früher inventarisierten separaten Fixbranches für Jugend-Bodenkontakt und Marktbestände sind hier weiterhin nicht als integriert ausgewiesen; ihre Herkunft steht im [Produktionsbericht](AETERNA_PRODUCTION_20261129.md).

## 2. Aktueller Blocker und bereits vorbereitete Korrektur

CI `16b861…` hat den vollständigen Vertexfarben-Reimport mit **56 Prüfungen**, die native Review-Suite mit **24 Prüfungen** und den Taberna-Import-/Physikgate mit **608 Prüfungen** bestanden. Der folgende sichtbare Taberna-Render enthält **307 Prüfungen und genau einen Fehler**: `clipped_channel_fraction = 0.0641087962962963`, bei einer unveränderten erlaubten Grenze von `0.01`. Der Gesamtgate ist deshalb fehlgeschlagen. Die nachfolgenden Fabrica-Stufen wurden nicht ausgeführt. [CI-Beleg](evidence/aeterna_20261129/ci_16b861_failed/receipt.json), [Taberna-Gesamtergebnis](evidence/aeterna_20261129/ci_16b861_failed/taberna-gate/summary.json), [Renderbefund](evidence/aeterna_20261129/ci_16b861_failed/taberna-gate/render_report.json).

Die neutrale Prüfbühne erhält eine festgesetzte Belichtung von **0,30 statt 1,0**. Materialien, Lichtenergien, Schatten, Renderer und beide Clippinggrenzen bleiben unverändert. Ein zusätzlicher tatsächlicher Kontrollrender bei 1,0 soll seine Pixelwerte, seinen Hash und das Clipping getrennt dokumentieren. Die Änderung ist im echten Godot-Parser geprüft; der neue sichtbare CI- und Bildnachweis steht aus. Der zugehörige Quellaudit erfasst 41 Dateien, keine Fehler und 314 ausdrücklich ungelöste Verweise. Diese ungelösten Referenzen sind keine geprüften Aufrufe. [Korrekturbeleg](evidence/aeterna_20261129/exposure_correction/report.json), [Audit](evidence/aeterna_20261129/exposure_correction/source_diff_audit.json).

Das vollständige unveränderte CI16-Fehlerpaket bleibt [auf Drive gesichert](https://drive.google.com/file/d/1ZDtZ0bfg86hM-dqCakTW4u8UkZBIn385/view). Seine ZIP-CRC und 75 sichere Mitglieder wurden geprüft, Paket-SHA-256 `184d65e1bddd61535bba30cdc17c5fc5b7d74d50c45a513ad3ecb6b64ada7176`. Ein vollständiger erneuter Download nach diesem Upload ist im Receipt **nicht** bestätigt und wird nicht behauptet.

## 3. Aktuelle tatsächliche Gebäudekandidaten

### Taberna 01

Der Haupt-GLB bleibt bytegleich:

`7eeaf093535b5b2bd783a4f50f849af3fab1328ec9b2e755aaad451d8b360376`

Er enthält 75.818 Dreiecke, 116 Meshes, 146 Surfaces, 18 Materialien und 54 eingebettete Bilder. Der aktuelle CI16 bestätigt 608 Import-/Physikprüfungen für genau diese Datei. Frühere sichtbare CI-Läufe bestanden ältere Renderprüfungen; das neue, strengere Belichtungsgate ist momentan rot. Eine frühere Renderzählung ersetzt diesen Befund nicht. Der aktuelle Shader im fehlgeschlagenen Lauf trägt SHA-256 `8cad9a6853d7bc49ef7ddcaad5f66fff0a37ec868656039d21fea8aa34cca346`.

Die Kochstelle, ein Sockelspalt und schwebende Möbel wurden zuvor geometrisch korrigiert. Der erste echte CharacterCore-Test fand dabei einen Durchgangsfehler, den die früheren 45 Türstrahlen nicht erfasst hatten. Historische und allgemeine visuelle AAA-Abnahme bleiben offen. Die [einzelne GLB-Datei](https://drive.google.com/file/d/1GST736z1Cq8qULcxQSBGsyXXQEcACEgv/view) ist separat gesichert; der BLEND-Hash des gesicherten lokalen Standes lautet `2c7b266a0bd7c9a6c97892914e1b6375462881d5aca31d63c522c5054890de1f`.

### Fabrica 01, Produktionsrevision 3, lokaler Lauf r6b

| Artefakt | SHA-256 |
| --- | --- |
| Haupt-GLB | `6f8b924a9814571f87da5fa6a3c71729fdd5d5a49083256c8685eb9a00282b0f` |
| Editierbare Blenderdatei | `862f4cc6a5544fadac20357c4a83873e68c6c840b50b21a03c6666694a1659c3` |
| Enginevertrag | `6c5e8b3a4a4e3768f555739a00098882baf8202138ff62f3d341d30c04a5d96e` |

Der vollständige lokale Build enthält **67.267 Dreiecke, 82 Meshes, 113 Surfaces, 24 Materialien und 72 Dateien**, einschließlich acht echter neutraler Cycles-Ansichten. 29 Authoringprüfungen, zehn Artefaktprüfungen und neun Blender-Orientierungsregressionen bestanden. Der unabhängige Gegenversuch am alten Sparrenmesh bestätigte 609 → 0 widersprüchliche gemeinsame Kanten bei erhaltenen Vertices, Faces, UV-Ecken, Farben und Markern.

Der exakte r6b-GLB bestand anschließend **558/558 tatsächliche Godot-4.7.2-Prüfungen**: alle sechs Wege mit zehn Abschnitten, reale Wandkontrolle, sieben Dachgruppen ohne gerichtete Kantenkonflikte, drei einseitige Kontakte an den Hauptdachbrettern, ein Kontakt an der Haubenunterseite und der freie Rauchweg. Die Wandbewegung stoppte bei 0,314369142 m Verschiebung und tatsächlicher Geschwindigkeit 0 m/s. Das war ein Headless-Gate, kein sichtbarer Engine-Render. [Gebundene Engine-Summary](evidence/aeterna_20261129/roof_correction/r6b_godot_summary.json), [vollständiger Bericht](evidence/aeterna_20261129/roof_correction/r6b_godot_engine_report.json), [Buildbericht](evidence/aeterna_20261129/roof_correction/r6b_build_report.json).

**Der sichtbare Außen-/Innenrender in Godot und die aktuellen neun Einzelimporte müssen im neuen vollständigen CI-Lauf noch bestanden werden.** Die früheren 188 Einzelprüfungen gehören zu den alten Werkzeug-/Blasebalgbytes. Die r6b-Einzelexporte haben neue Hashes; ihre Ergebnisse werden nicht übernommen. Ein lokaler Wiederholungsversuch endete extern und ist als [Infrastrukturversuch](evidence/aeterna_20261129/roof_correction/individual_local_infrastructure_attempt.json) erhalten.

Das vollständige [r6b-Paket](https://drive.google.com/file/d/1JvblhX15qZ8KQQW0ULnW69fFxu15Puq5/view) wurde nach Upload vollständig erneut gelesen und SHA-256-bestätigt: `91a34cc213914ba12683347eabc5e0aabee877b98776f2216f90430c16a2ecd4`, 83.165.557 Byte. [Readback-Beleg](evidence/aeterna_20261129/roof_correction/fabrica_r6b_drive_readback.json). Frühere lokale `artifacts/`-Pfade in Protokollen bezeichnen den damals geprüften Lauf; nach einem Workspace-Neustart beweist der Pfad allein nicht, dass die Binärdatei bereits erneut heruntergeladen wurde.

## 4. Geschlossene Fehlerfamilie und zurückgezogene Exporte

Die Fabrica-Dachfehler entstanden vor dem Export. Der Mesh-Akkumulator erzeugt je Face getrennte Vertices mit korrekt definierter Außenrichtung. Eine pauschale Normalenneuberechnung behandelte viele Facetten als offene Einzelinseln und kehrte sie um. Normale und Dreiecksorientierung stimmten anschließend miteinander überein, waren aber gemeinsam falsch ausgerichtet. Ein reiner Normalen-/Kreuzprodukttest erkannte das nicht.

`surface_orientation.py` verwendet jetzt einen Koordinaten-Adjazenzgraphen nur zur Analyse. Nur eindeutig geschlossene Komponenten erhalten eine über konsistente Kanten und Volumen belegte Außenrichtung. Offene Schalen, UV-Nähte und absichtlich mehrdeutige Kontakte bleiben erhalten; es gibt keine globale Verschweißung und keinen Culling-Trick. Geschlossene 26-mm-Holzbretter ergänzen die zuvor fehlende Dachunterseite, während die Rauchöffnung frei bleibt. Neun echte Blender-Gegenproben sichern diese Behandlung einschließlich sinnvoller unterschiedlicher UV-Ecken.

| Historischer Haupt-GLB | Status und Bedeutung |
| --- | --- |
| Lokal r5b `c7fe965308a3c0a5e478fa2be049918d055d5262067192e441e7348340c814c5` | **withdrawn_visual_roof_defect**; frühere 548 Engineprüfungen bleiben historische Beobachtungen; damaliges Gate16 offen |
| CI0160 `3b84a1b61fee7a4f2a9e5f9d9867ca2faac334ec3b721b435efd59aeb2e587e2` | **withdrawn_visual_roof_defect**; technischer Render bestand seine damaligen Funktionsprüfungen, tatsächliche Sichtprüfung scheiterte |
| Älterer CI-r3 `d9ebed498987e6121a88fc0d87fd6be67e001bfdbb09ecd8263d5d321085f62d` | Historischer Export; keine Belegübertragung auf r6b |

C7 und CI3b84 teilen alle 63.302 orientierten Position-Dreiecke. Der alte CI-GLB wird vom neuen Außenrichtungstest tatsächlich abgewiesen. Fehlerbilder und Berichte bleiben erhalten. [Tatsächlicher damaliger Bildreview](evidence/aeterna_20261129/ci_0160afc/visual_review.json), [semantischer Vergleich](evidence/aeterna_20261129/roof_correction/ci_semantic_comparison.json).

Das [20-Stufen-Register](ASSET_ACCEPTANCE_20261129.md) enthält noch den historischen Snapshot vor dieser Dachkorrektur. **Seine bisherigen Fabrica-Primärlinks sind keine Empfehlung des aktuellen Produktionskandidaten.** Der endgültige Austausch erfolgt erst anhand des tatsächlich bestandenen neuen CI-GLBs mit dessen Hash und Lieferlink. Elf stabile Asset-IDs und 220 einzelne Gate-Einträge bleiben erhalten; zurückgezogene Varianten werden als Historie geführt, nicht als zusätzliche Produktionseinheiten.

## 5. Weitere vorhandene Produktionsgrundlagen

| Modul | Gesicherter Umfang und belastbare Grenze |
| --- | --- |
| Backup-Rekonstruktion | `restore_meshy_backup.py`; 29 Regressionen, reales Archiv aus 25 Teilen mit SHA-256/CRC und 34 einzeln geprüften GLBs; Fremdprojekt und privater Junge ausgeschlossen |
| Cleanup | `cleanup_imperial_asset.py`; CI16 erneut 26 Blender-Regressionen bestanden; Original-/ID-Isolation, Pivots, LOD und Blockierung nachgewiesenen Gewichtsverlusts |
| PBR und Baking | `tools/art/asset_materials/`; CI16 erneut 27 Python- und acht echte Cycles-Regressionen bestanden; deklarierte opake Metall-/Roughness-Materialgrenze |
| Build-/Recovery-Schutz | CI16 33 kombinierte Regressionen bestanden, darunter die 29 Recovery-Fälle |
| Quell-ZIP/Patch | `package_source_delta.py`; CI16 acht echte Git-/ZIP-Regressionen bestanden; beide Commitseiten werden auf Text geprüft, separater Index erhält den normalen Index |
| Produktions-Farbimport | Gemeinsamer produktiver Adapter plus opt-in `EditorScenePostImport`; aktueller CI16 bestätigt 56 Prüfungen einschließlich echtem erzwungenem Editor-Reimport |
| Statischer Quellaudit | CI16: 41 Dateien, 0 Fehler, 311 ungelöste Verweise; vorbereiteter Belichtungsfolgepatch: 41/0/314. Kein Compilerersatz |
| Zehn Prioritätsfamilien | Vollständige [Renderprompts](PRIORITY_ASSET_PROMPTS.md) und `priority_asset_prompts.json`; keine Behauptung tatsächlich erzeugter Figuren aus diesen Prompts |
| Inventur und Atelierquellen | Drive-, Meshy- und Higgsfield-Bestände sind mit Herkunfts- und Hashbelegen im [Produktionsbericht](AETERNA_PRODUCTION_20261129.md) dokumentiert; Brutus blieb eine statische Studie ohne nachgewiesenes Produktionsrig |

Der Erwachsenen-Cleanup-Kandidat bleibt wegen des tatsächlich nachgewiesenen Verlusts eines positiven Tunika-Boneeinflusses zurückgezogen. Der neue Cleanup blockiert diesen Export. Der Originalkörper ist unverändert; weder ein unveränderter Rohimport noch ein Ressourcencheck ist eine vollständige Charakter-/Rig-/Deformationsfreigabe.

## 6. Architektur, Besitz und Zugriffsgrenzen

WorldModel, CharacterCore, EquipmentComponent, CombatActions, MeleeCore, CombatFormula und RenderProfile behalten ihre bestehenden Zuständigkeiten. Keine neue Save-Autorität, kein neues Autoload und kein Ersatz der platzierten Gebäude. Der Gebäudeprüfstand nutzt CharacterCore mit 1,78-m-Kapsel, 0,29-m-Radius und echten Kollisionen aller importierten Meshes. Störende Möbel werden nicht aus Tests entfernt, Wege nicht teleportiert.

`GltfVertexColors.apply_to_scene(scene: Node) -> Dictionary` bleibt der gemeinsame Produktionsadapter. Er validiert vor Mutation, schützt gemeinsame Originalmaterialien und nutzt glTF-Farben linear. Der isolierte Reimport-Prüfer nutzt tatsächliche `reimport_files`-Ereignisse; kein Cache wird gelöscht und keine Schlafzeit ersetzt den Nachweis.

Die acht separaten Werkzeuge verwenden `SOCKET_RIGHT_HAND`, `SOCKET_HIP` und `Handle_Grip`. Der Blasebalg besitzt `Handle_Grip`/`Secondary_Grip` und einen echten Clip mit zwei Rotation- und zwei Morphkanälen. Diese Präsentationsdaten autorisieren keine NPC-Reservierung, Inventartransaktion oder Trefferberechnung. Generische Mesh-Kollisionen sind kein Waffen-Sweep-Nachweis.

## 7. Offene Abnahmen und nächster konkreter Abschluss

Der unmittelbar nächste Abschluss ist der **vollständige sequenzielle CI-Lauf des Belichtungsfolgecommits**: Taberna-Render einschließlich Belichtungskontrolle; anschließend Fabrica-Authoring, Haupt-GLB, Außen-/Innenrender, Orientierung und Unterseiten, neun Einzelimporte sowie die restlichen Pipelineprüfungen. Der Lead-Integrator sieht die tatsächlichen neuen Bilder selbst an. Ein grüner Prozess ersetzt diesen Sichtreview nicht.

Danach müssen aktuelle Berichte und Binärdateien gegeneinander gehasht, dauerhaft gesichert und mit exakten Downloadlinks in die elf Primärvarianten des Registers eingetragen werden. Neue lokale und CI-GLBs werden nur bei tatsächlicher SHA-Identität gleichgesetzt. Der Quellen-Delta wird mit dem vorhandenen Paketer geprüft und gesichert; kein Merge nach `main`.

Weiterhin offen bleiben historische Detailfreigabe für 58 v. Chr., vollständiger Material-/AAA-Look, LODs, mobile Kollisionsoptimierung, eigentliche Welt-/Smart-Object-Anbindung, vollständige Charakterdeformation und Android-Geräteabnahme. Keine Adreno-/Mali-, Temperatur-, FPS-, Energie-, Installations- oder Signaturmessung wurde aus diesem Abschnitt abgeleitet. Es gibt daraus keine als final bezeichnete neue APK.

Frühere externe Prozessabbrüche mit 137 beziehungsweise Signal 9 bleiben dokumentiert; ihre Ursache wurde aus diesen Logs nicht gesichert. Fehlgeschlagene Tests, Fehlerbilder und Originaldateien werden nicht gelöscht. Private Charakteroriginale, Fremdprojekte, Zugangsdaten und Signierschlüssel bleiben außerhalb des öffentlichen Repositorys.
