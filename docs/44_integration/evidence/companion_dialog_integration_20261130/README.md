# Native Integrationsvorprüfung: Dialogkamera auf WIP92cf

Stand: 30. November 2026. **Die kleine Kameraanpassung besteht denselben unveränderten 140er-Dialogtest auf zwei vollständig bezeichneten Quellkombinationen.** Dies ist eine begrenzte native Integrationsvorprüfung; sie ist keine vollständige Spiel-, Bild-, Geräte- oder APK-Abnahme.

## Ergebnis und konkrete Korrektur

| Geprüfte Quellkombination | Augenlinie | Native Prüfungen | Fehler | Exit |
|---|---:|---:|---:|---:|
| WIP `92cf09078d54e28a2310851b0d3dbf7a48272c1d` + ursprünglicher abgeschlossener Kamerapatch | 16 % | 140 | 1 | 1 |
| Derselbe WIP + Kamerapatch + minimale Kompositionsanpassung | 14 % | 140 | 0 | 0 |
| Support `001d671571c9207292a294cb4b5baa6fbd10d705` + identische Kompositionsanpassung | 14 % | 140 | 0 | 0 |

Die drei regulären Godot-Editorimporte waren jeweils erfolgreich. Beide finalen Testläufe enthalten **keine `ERROR`, `SCRIPT ERROR`, Warnungs- oder Leakmeldungen**. Der ursprüngliche WIP-Lauf enthält genau den erwartungswidrigen UI-Kompositionsfehler und keine Script- oder Importfehler. Alle Originalprotokolle bleiben erhalten.

Der ursprüngliche Fehler trat nur mit der tatsächlichen Wandverkürzung und dem vorhandenen mobilen Layoutfall auf: Viewport 1280 × 2986, Dichtefixture 3,14 und UI-Skala 1,25. Die native `DialogStage`-Oberkante lag bei y = 1250,387. Der unveränderte Rumpf-Referenzpunkt wurde auf y = 1272,257 projiziert, also 21,870 Pixel innerhalb des Dialogpanels. Seine Frustum- und 4-%-Randprüfungen bestanden; der echte Augenanker lag bei y = 477,760.

Die vorhandene Kameraautorität setzt die Augenlinie jetzt auf **14 %** der Bildhöhe. Der Projektionsausdruck verwendet entsprechend `0.72` statt `0.68`: `1 − 2 × 0.14 = 0.72`. Der Ausdruck liest weiterhin die echte Camera3D-Projektion einschließlich Seitenverhältnis. Geändert wurden ausschließlich diese Konstante und der zugehörige Kommentar. Kameralinse, Kollision, Gaze-/Dialogbesitz, freie Benutzerkamera und Testgrenzen erhielten keine neuen Regeln.

| Kritischer Wand-/Portraitfall | Augenanker y | Rumpf-Referenzpunkt y | Abstand des Referenzpunkts oberhalb der Panelkante |
|---|---:|---:|---:|
| WIP, ursprüngliche 16 % | 477,760 | 1272,257 | −21,870 px: innerhalb des Panels |
| WIP, korrigierte 14 % | 418,040 | 1218,899 | 31,488 px |
| Support001d, korrigierte 14 % | 418,040 | 1146,988 | 103,399 px |

Die protokollierte WIP-Kameralinse im Wandfall ist vor und nach der Anpassung identisch. Nur die Blickkomposition wurde verändert.

**Messdefinition:** Der Augenpunkt ist der tatsächliche `VillagePerson.gaze_anchor()`. Der zweite Punkt ist unverändert `companion_body.global_position + Vector3.UP * 0.95`. Er ist ein Rumpf-Referenzpunkt, kein Chest-Bone, kein vermessener Hautpunkt und kein Beweis, dass die gesamte anatomische Rumpffläche sichtbar bleibt. Der unabhängige lesende Gegenreview bestätigte diese Grenze. Die neue WIP-Ausrichtung der Modellfüße macht den festen Referenzpunkt gegenüber dem Modell etwas niedriger und damit für die untere UI-Grenze strenger. Eine einzelne ursächliche WIP-Änderung wurde nicht durch weitere Variantenläufe isoliert.

## Quellen und unveränderte Testbytes

Die WIP-Produktionsquellen wurden direkt aus dem genannten unveränderlichen lokalen Commitobjekt übernommen: `scripts`, `scenes`, `shaders`, `data`, `import` und `main.tscn`. `sources.json` inventarisiert 549 Produktionseinträge sowie die zwei vorhandenen Dateien des zunächst vorgesehenen Groundtests. Danach wurde ausschließlich der abgeschlossene Kamerapatch `/tmp/imperathen-dialog-camera-runtime-20261130.patch` angewandt; dessen SHA-256 ist `4ba1b4527c05bc73903ff96a38ce9adf20ed8f4015d2235d46d81847d693303d`. Die abschließende 14-%-Variante ist separat in `sources-wip14.json` gebunden.

Für den Supportgegenlauf wurden alle **543 bereits vorhandenen Code-/Testdateien** gegen die in Support001d committed `final-inputs.json` des vorigen Abschlusses geprüft. Erst nach vollständiger Bytegleichheit wurde der private Prüfstand aus diesen lokalen Bytes wiederhergestellt und allein dieselbe 14-%-Anpassung ergänzt. `support001d-local-input-verification.json` und `sources-support14.json` belegen diesen Weg. Zwei zusätzlich vorhandene, durch den Test nicht ausgeführte Hilfsdateien (`main.tscn`, GLTF-Postimportskript) wurden anhand ihrer identischen Git-Blob-IDs dem Supporttree zugeordnet; dafür wurden keine fehlenden Objekte heruntergeladen.

| Quelle | SHA-256 |
|---|---|
| WIP + ursprünglicher 16-%-Kamerapatch: GameWorld | `5c1e2dd36abdaa044ab723441ed5f58150885d8351aaebb6bbd4b719c6ba9f7e` |
| WIP + korrigierter 14-%-Kamerapatch: GameWorld | `72970f0defabfe7a9b903e9cf57e79a5940ea0335e4bc7c9491efb0a2ca28428` |
| Support001d + korrigierte 14 %: GameWorld | `40f4c4f55f13f16eb1daa84f61c9a8a596d138db214034f909f937b81af4bd00` |
| Unveränderter Dialogtest in allen drei Läufen | `e49cfa88a2368bb4fa72c9597fe82dba39b75efa05343fc8b2ae9e3bccc1ea60` |

Nach beiden grünen Läufen wurden genau die zwei geprüften Zeilen in `/tmp/imperathen-support-20261130/prototype/scripts/world/game_world.gd` übernommen. Die tatsächliche Supportdatei ist bytegleich mit der getesteten Supportvariante. `applied-support-diff.patch` enthält den vollständigen neuen Produktdiff. Der Hauptcheckout wurde nicht verändert; es wurden keine Commits oder Remoteänderungen durchgeführt.

## Rohressourcen und normaler Engine-Import

Alle Läufe verwenden denselben bereits regulär importierten privaten Rohsatz: **206 eindeutige Rohdateien, 113.878.508 Bytes**, Satz-SHA-256 `d4bfbaee901b398cf6af0bd48ef73310ed66de96aaa3124cd95ce6f5f9a8a0a8`. Vor und nach jedem Lauf blieben diese Dateien unverändert. **Keine Rohressource wurde ergänzt oder ersetzt.** Auch die mit WIP eingeführte `shared_humanoid_gaits.json` war schon im eingefrorenen Rohsatz und ist bytegleich mit dem WIP-Gitblob.

Die Marcus-Rigs sind die schon belegten materialisierten abgeleiteten Rohressourcen aus dem vorherigen Export-/Recovery-Nachweis. Sie werden nicht als direkt versionierte Baseline-GLB-Blobs ausgegeben. Die vorhandenen acht Marcus-/Jugend-Rig-Importpaare wurden auf unveränderte Bytes und passende enginegenerierte Quell-/Ziel-MD5 kontrolliert.

Engine: `4.7.2.stable.official.ed1daf0bf`, SHA-256 `8d106cbe6144c2dc7e881d61d2429c1a8a76e6b22ef48bd5e48dcf934953f71e`.

Privates Prüfprojekt: `/tmp/imperathen-dialog-import-qa`. Es behält die dokumentierte minimale Projektkonfiguration mit `editor/import/use_multiple_threads=false` und `threading/worker_pool/max_threads=1` bei. Jeder Quellwechsel erhielt einen **normalen** `--headless --editor --import --quit`-Lauf. Vorhandene, zuvor durch Godot selbst erzeugte private Importressourcen wurden weiterverwendet. Es wurde kein `.godot`-Cache kopiert, eingefroren oder manuell geändert; dies ist keine Behauptung, alle unveränderten Rohassets bei jedem Quellwechsel erneut importiert zu haben.

Die tatsächlichen Laufbefehle und UTC-Zeitpunkte stehen in den jeweiligen JSON-Quittungen. Der unveränderte Dialogtest wurde immer mit `--fixed-fps 60 --script res://tests/companion_dialog_camera_test.gd` ausgeführt. Er nutzt vollständige Produktionsklassen und tatsächliche Main-Interaktion, WorldModel, UI, native Kamera, Physik und importierte Figuren. Seine beiden Fixture-Unterklassen ersetzen nur den vollständigen Welt-/Menüstart. Kein Produktionsmethodentext wurde extrahiert und keine Kamerafunktion nachgebildet.

## Offener Groundtest und übrige Abnahmegrenzen

`unmet_companion_ground_test.gd` samt unverändertem `motion_skin_measurement.gd` wurde aus WIP übernommen, aber **nicht ausgeführt**. Er baut über `World.new()` und `world.setup()` die vollständige Welt auf. Im kleinen privaten Prüfstand fehlen dafür konkret die ungeguardet geladenen `atrium_house.glb`, `village_well.glb`, drei Familienbecher und beispielsweise `valdora_t2_render.glb`. `ground-input-status.json` bindet diese Befunde an die Produktionsaufrufe und vorhandenen Eingänge. Die Liste ist keine vollständige Weltressourceninventur. Es wurden weder Ersatzmodelle eingeführt noch ein unterbestückter Weltlauf als Produktfehler ausgegeben.

Die autonome Vor-Bekanntschaft-Schwerkraft und die Wasserannäherung sind deshalb durch diese beiden Dialogläufe nicht dynamisch abgenommen. Der Test übt den echten Dialog-/Gaze-/Bewegungsweg aus, baut aber keine vollständige Wasserwelt auf. Es gibt hier keine gerenderte Gesamtbildprüfung, Hautflächenabnahme, Android-/Fold-Geräteprüfung oder neue APK-Freigabe. Andere Kameratests wurden für die ausschließlich dialogbezogene Konstante auf ausdrückliche Umfangsbegrenzung nicht erneut ausgeführt.

## Lokales Infrastrukturereignis

Der erste Versuch, den Supportstand einschließlich zweier für den Test unnötiger Zusatzdateien per `git archive` zu lesen, wurde von der automatischen Freigabeprüfung wegen eines unerwarteten HTTPS-Zugriffs auf github.com abgelehnt. Die Aufgabe erlaubte nur lokale Arbeit. Der Wortlaut bleibt in `support-archive-auto-review-rejection.txt` erhalten. Der Versuch erzeugte lediglich ein leeres TAR; Godot wurde dabei nicht gestartet.

Die ausschließlich lokale Inventur mit abgeschaltetem Promisor-Nachladen und gesperrten Git-Netzprotokollen fand genau zwei fehlende lokale Gitobjekte im `blob:none`-Supportclone. Anschließend wurde auf ausdrückliche Koordination der oben beschriebene vollständig lokale 543-Dateien-Abgleich verwendet. Die erfolgreiche Wiederherstellung benötigte **keine Git-/Netzaufrufe**. Es gab keinen alternativen Remotezugang und keine Änderung von Rechten, Konten oder Transportregeln.

## Belegübersicht

- `final-result.json`: maßgeblicher Abschluss beider grünen Kompositionen, Quellen-/Rohsatzbindung, unveränderte frühere Belege und verbleibende Grenzen.
- `dialogue-140.log` / `.json` und `result.json`: unveränderter erster roter WIP-Befund mit 140/1.
- `wip14-dialogue-140.log` / `.json`: korrigierte WIP-Komposition, 140/0.
- `support14-dialogue-140.log` / `.json`: korrigierte Supportkomposition, 140/0.
- `normal-import`, `wip14-import`, `support14-import`: jeweils originale Importlogs und Laufquittungen.
- `sources.json`, `sources-wip14.json`, `sources-support14.json`: exakte unterschiedliche Quellkompositionen; Originalbelege wurden nicht umgeschrieben.
- `raw-before.json`, `prior-evidence-before.json`: ursprüngliche Rohdatei- und Beleginventuren. Alle **33 früher committed Belegdateien** sind nach Abschluss bytegleich.
- `ground-input-status.json`: konkret belegte fehlende Eingänge; kein Groundtest gestartet.
- `applied-support-diff.patch`: vollständige Zwei-Zeilen-Produktanpassung.

Lokale Sicherungsarchive und Vorbereitungsprogramme bleiben als rekonstruierbare Arbeitsbelege erhalten. Sie sind weder Produktionspakete noch APKs und werden nicht als Abnahme einer anderen Revision bezeichnet.
