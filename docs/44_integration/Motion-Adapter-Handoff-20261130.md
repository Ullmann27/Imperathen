# Motion-Adapter: Übergabe 30.11.2026

## Integrationsstand und Freigabegrenze

Der abgeschlossene **Prüfproduzenten-Pass** liegt im gemeinsamen Checkout `/home/agent/imperathen_nullstand_20261130`. Alle unten genannten Quellen sind zur Versionierung an Root übergeben und werden von diesem Agenten nicht weiter verändert. Keine Runtime-Skripte, Qualitätsgrenzen, Familienpflichten, Original-GLBs, Quellengewichte oder Animationen wurden in diesem Pass geändert. Die zusätzlichen privaten GLBs wurden ausschließlich hashgeprüft in die vorgesehenen Stagingpfade kopiert und nativ importiert; sie gehören **nicht** zum öffentlichen Quellpatch.

Der vollständige neue Native-Lauf erfolgte auf `e651910b48ad314c94a16dfe3539c4ecd1b214ed` mit dokumentiertem Dirty-Snapshot. Der tatsächlich berechnete Projektfingerprint war vor und nach dem Lauf identisch:

`5376ad76b9216dc1f2861bb240007b476538e38a3ae549426ea316779da29b6e`

Die belegten numerischen Produktionsfehler bleiben offen. Weder diese Übergabe noch ein abgeschlossener Messprozess ist eine Familien-, Bild-, Android- oder Gesamtfreigabe. Der gemeinsame CI-Lauf muss den danach von Root versionierten Stand erneut prüfen.

## Quellumfang

| Datei unter dem gemeinsamen Checkout | Tatsächliche Änderung |
|---|---|
| `prototype/tests/motion_battle_sources.gd` | Exakte Roman-Fallback- und ValleyTribalSoldier-Auswahl, Rollen aus TroopCatalog, echte 0/1-Paare und Far-Meshes. |
| `prototype/tests/motion_core_sources.gd` | Vorhandener MeshyCore-Factorypfad für drei Militärfamilien; echte Sextus-/Vibius-Bindung für zwei Besitzerfamilien; ausschließlich öffentliche Core-Kommandos. |
| `prototype/tests/motion_core_loops.gd` | Lesender Beobachter echter nativer Graph-Wraps mit vier gespeicherten, ausgewerteten Posen. |
| `prototype/tests/motion_core_observer.gd` | Tatsächliche finale Core-Skin-/Pose-/Kontaktmessung bei `Skeleton3D.skeleton_updated`, Gegenprobe zu `FootPlacement.solved_ankle`, erste ausgewertete Übergangspose. |
| `prototype/tests/motion_core_measurement.gd` | Echter Physikboden und Core mit einem externen Tick je echtem Physikframe; keine direkte AnimationPlayer-Ansteuerung. |
| `prototype/tests/motion_quality_measurement.gd` | Erweiterte battle/owner/core-Produzentenbindung und tatsächliche LOD-Vergleiche. |
| `prototype/tests/motion_quality_review.gd` | Entsprechende tatsächliche Tribal-/Owner-/Core-Renderadapter; Core-Aktionen ausdrücklich obere Ebene und LODs nebeneinander. |
| `prototype/tests/motion_world_measurement.gd` | Sieben echte Far-Ressourcen mit tatsächlichem Gegenmodell und korrektem Raumbezug; statischer Phasenvergleich über vorhandenes reset_presentation. |
| `tools/check_prototype.py` | Echte Checks `tribal_lod_contract`, `formation_stride_contact`, `youth_motion_constraints` und `meshy_core`; alle anderen Einträge erhalten. Root hat den Workplace-Prozessrahmen anschließend auf 300 s gesetzt. |

Aktuelle SHA256-Werte stehen vollständig in `motion-adapter-source-manifest.json`. Die beim Native-Lauf tatsächlich verwendeten Quellen sind zusätzlich unveränderlich in `additional-native-receipt.json` gebunden. Dateien für die zuvor fertiggestellte Jugend-Reparatur bleiben separat über `MOTION_REPAIR_HANDOFF.md` und `motion-source.patch` dokumentiert.

## Modellautoritäten

- `unit_legacy_mail_soldier`, `unit_legacy_roman_legionary_segmentata`, `unit_legacy_gladiator`, jeweils LOD 0–3: bestehende `MeshyCore.instantiate_family`-Factory, originaler RigRoot, vorhandener CharacterCore/EquipmentComponent, AnimationTree und native Modifikatoren. Die Gladiator-Factory-/Testbindung wird nicht als belegte aktive Stadtpatrouille ausgegeben.
- `unit_legacy_blacksmith`, LOD 0–3: wirkliche Owner-Auswahl `vil:sextus`.
- `unit_legacy_tunic_villager`, LOD 0–3: wirkliche Owner-Auswahl `vil:vibius`.
- Beide Owner-Pfade benutzen ihre ursprüngliche `VillagePerson.configure_resident`-Auswahl; der Test-Source-Override ist dort leer. Eine fehlende oder falsche Owner-Bindung kann daher nicht durch den Test überdeckt werden.
- Die vorhandene Core-API hat keine Ganzkörper-Fallfunktion und keinen Laufzeit-LOD-Hotswap. Der Renderbeleg nennt obere Aktionsschicht bzw. gleichzeitigen Vergleich aller ursprünglichen LODs ausdrücklich. Die unveränderte Raw-Clip-Prüfung umfasst weiterhin alle elf importierten Clips, einschließlich Death und sämtlicher ursprünglicher Loop-Pflichten.

## Tatsächlich abgeschlossene Prüfungen

1. Erster zusätzlicher Import: SIGKILL nach 5,225 s, ohne Skript-/Parsefehler; nur drei neue Modelle fertig. Dieser Fehlversuch bleibt in `additional-import.log` und `additional-import-process.json` erhalten.
2. Nach der durch Root belegten Speicherfreigabe genau ein zusätzlicher, begrenzter Import: `editor/import/use_multiple_threads=false`, `threading/worker_pool/max_threads=1`, beide durch einen nativen ProjectSettings-Readback bestätigt. Exit 0 nach 28,14 s. Die temporäre `override.cfg` wurde danach bytegeprüft entfernt; kein `.godot`-Cache wurde manuell verändert. Belege: `additional-import-bounded-process.json`, `additional-import-bounded.log`, `additional-import-settings.log`, reproduzierbarer Readback `import_settings_readback.gd`.
3. Alle 20 Quelldateien sind über tatsächliche native Source-MD5 und importierte Scene-SHA256 an die Rohbytes gebunden: `additional-import-bindings.json`. Stagingquelle und Quelle-SHA256 stehen in `additional-character-staging.json`.
4. Unveränderter vorhandener `meshy_character_core_test.gd`: **1.821 Prüfungen, 0 Fehler**, 5,226 s. Jede der fünf Familien mit allen vier LODs, tatsächliches Gehen/Stoppen, native Fußbelege, Filterebene und externer Core-Takt. Belege: `additional-meshy-core-process.json`, `additional-meshy-core.log`. Das ist eine begrenzte Kernregression, keine vollständige Motionabnahme.
5. Finale Mess- und Renderfixture: echte Godot-4.7.2-Parserprüfungen ohne Fehler. Logs: `final-core-motion_quality_measurement-parser.log`, `final-core-motion_quality_review-parser.log`. Die zwei früheren neuen Parserfehler (Skin-Namenskollision und statischer Script-resource_path-Zugriff) sind korrigiert, frühere Logs bleiben erhalten.
6. Fokussierter tatsächlicher Native-Lauf aller 20 neuen Originalmodelle: **Exit 0, 90,568 s, 20 exakte Quellen, 0 Samplerfehler, 0 fatale Fehler**. 220 Raw-Clips mit 15.220 Posen; sämtliche unveränderten Raw-Rig-Gates bestanden. 196 tatsächliche Runtimeclips mit 18.996 Posen: 108 Core-Kommandos und 88 Owner-Clips. Die klassifizierte Familiensumme 70.508 zählt Mehrfachzuordnungen zu Szenarien und ist ausdrücklich nicht die Zahl unterschiedlicher Engineposen.
7. Sämtliche Core-Ankle-Rücklesewerte stimmen beim finalen nativen Signal exakt mit dem bereits vorhandenen `FootPlacement.solved_ankle` überein (maximale Abweichung 0 m). 156 echte Graph-Wraps wurden mit tatsächlichen Posen gesichert.

Hauptbelege: `additional-native.json`, `additional-native-receipt.json`, `additional-native.log`, `additional-native-summary.json`, `additional-native-gate.json`. Reproduktion durch die im Receipt enthaltene exakte Command-Line mit `additional_runtime_probe.gd` und dem unveränderten Snapshot `additional-contract.json`. Der Produzent setzt `complete=false`, da dies ein ausdrücklich begrenzter Diagnoselauf und kein Gesamt-CI-Beleg ist.

## Methodik und unverändert rote Ergebnisse

Die Vor-/Nach-Intent-Abfrage allein wäre unzureichend gewesen: Core-Kommandos ändern zunächst Absichten und Graphparameter. Der neue Übergangsbeleg vergleicht daher die letzte ausgewertete Pose vor dem Kommando mit der **ersten tatsächlich ausgewerteten nativen Pose danach**. Körperfahrt und -drehung stehen separat im Receipt; Posegeschwindigkeiten übernehmen auch den vorherigen echten Frame. Die tatsächliche erste Wirkung kann damit nicht ungemessen bleiben.

Native IK-Posen werden ausschließlich im finalen `skeleton_updated`-Signal gelesen. Ein unmittelbares Lesen nach `advance_external_tick` würde die noch ausstehende Modifikatorverarbeitung verfehlen. Die offizielle Skeleton3D-Dokumentation beschreibt diese verzögerte Verarbeitung und den finalen Signalzeitpunkt: https://docs.godotengine.org/en/stable/classes/class_skeleton3d.html .

Die zusammengesetzte Core-Pose hat wegen verschiedener Clip- und Fußphasen keinen behaupteten einzigen Gesamtzyklus. An echten Graph-Wraps speichert der Beobachter vier tatsächlich ausgewertete 60-Hz-Posen, deren native Graphzeiten und den unverrechneten Nachbarframe-Schritt. Die Loop-Grenze wird mit zwei einseitigen Sekanten an der tatsächlichen Wrapzeit geschätzt; diese diskrete Schätzung ist im JSON ausdrücklich so bezeichnet. Fehlende oder unvollständige Wrapbelege erzeugen Fehler. Raw-Clip-Seams werden nicht als Runtimewerte übernommen. Diese Methode ändert keine numerische Grenze und stellt keine visuelle Abnahme dar.

| Tatsächlich gemessener Fehler der 20 Modelle | Maximum | Bestehende Grenze |
|---|---:|---:|
| Kontinuierlicher Core-Sohlen-Slip | 1,970227 m | 0,015 m |
| Owner-Sohlenpenetration, Blacksmith LOD3 Death | 0,0137498 m | 0,010 m |
| Native Core-Übergangsverschiebung | 0,309573 m | 0,060 m |
| Native Core-Übergangsdrehung | 36,4803° | 20° |
| Native Core-Bonegeschwindigkeit | 18,5744 m/s | 12 m/s |
| Eingefrorene erforderliche Runtime-Kommandos | 36 (Block/Attack/Hit je 12 Core-Rigs) | 0 |
| Größte diskrete native Loop-Grenzschätzung | 0,0308540 m | 0,030 m |

Schwere Skin-Edge-Verstöße: 0. Maximale anatomische Segmentabweichung: 7,16e-7 m. Trotzdem weist der unveränderte Familien-Gate-Validator **173 Fehlerbeiträge** aus; viele sind die gleiche Grenzverletzung auf Aggregat- und Szenarioebene. Das ist kein Zähler unabhängiger Bugs. Die Familie ist nicht freigegeben.

Zusätzlich bleiben die zuvor isoliert gemessenen Tribal-Death-/Skirmisher-Shoot-Kontaktverstöße und Skirmisher-Far-Jump 0,04065188 m über seiner 0,04-m-Grenze offen. Belege: `tribal-native.json`, `tribal-native-receipt.json`, `tribal-native-gate.json`, `tribal-far-initialization.json`, `tribal-far-initialization-gate.json`. Sie werden nicht mit den behobenen Jugend-Grenzen verrechnet.

## Unabhängige Ursachenprüfung und verbleibende Arbeit

Der Workplace-Agent bestätigte lesend, dass ein internes Neuverankern bei weiterhin bestehendem physischem Bodenkontakt keinen Anlass bietet, den tatsächlich gemessenen Slip zu nullen. Er fand außerdem eine Abweichung zwischen authored Standphasen-Geschwindigkeiten und der unretimten Core-Fahrt sowie zu lange planted-Phasen durch die aktuelle swing_threshold. Der UpperBody-Setter ersetzt den Clip bei bereits hoher Blendgewichtung; clear und set ohne zwischengeschalteten Tick bewirken keine reale Übergangsblendung. Diese Befunde gehen als **offene Produktionsreparaturen** an Root; in diesem Adapterpass wurde nichts an der Runtime geändert.

Für die zusätzlichen 20 Modelle wurde der neue Renderadapter tatsächlich kompiliert, aber noch keine neue Bild-/Videoaufnahme hergestellt. Die vorhandenen echten Jugend-Bilder und -Videos bleiben eigene historische Belege. Es besteht keine vollständige visuelle, Android-, Leistungs-, Wärme- oder APK-Freigabe.

Der nächste ausführbare Schritt ist der echte GitLab-Gesamtlauf auf Roots gemeinsamer Integrationsrevision. Die bekannten roten Produktionswerte und fehlenden weiteren Produzenten bleiben als konkrete Blocker sichtbar; sie dürfen nicht durch eine Registrierung, den Kernelbindungs-PASS oder ältere Belege ersetzt werden.

## Dauerhafte Ablage dieses Diagnoselaufs

Die kompakten Originalprotokolle, das vollständige Contract-Snapshot und die
ausgeführte Probe sind unter `evidence/gitlab_recovery_20261130/motion_adapters/`
versioniert. Das vollständige Roh-JSON ist dort verlustfrei als
`additional-native.json.gz` abgelegt; `raw-evidence-encoding.json` bindet
komprimierte und unkomprimierte Bytes sowie deren SHA256. Die zwei Parserlogs
sind ebenfalls bytegleich als `.log.gz` gesichert. Die ältere
Tribal-Diagnose bleibt gesondert unter `tribal_diagnostic_findings.json`.
