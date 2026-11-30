# Konsolidierung der Cloud- und APK-Produktion — 30. November 2026

Diese Ergänzung dokumentiert ausgeführte Integration und abgegrenzte Nachweise.
Sie ist keine Gesamtfreigabe, kein Nullstand und noch kein Nachweis einer neuen APK.

## Bewahrte Quellen

GitHub bleibt die führende Quelle; der isolierte Integrationszweig und Draft-PR 227
führen die Reparaturen nachvollziehbar zusammen. GitLab-Projekt 89577832 behält
seine vorhandenen Zweige und Reparaturen; Draft-MR 202 ist die inhaltsgleiche
Diagnose- und CI-Kopie. Kein Main-Merge, Force-Push oder Branch-Delete.

Die vorherige gemeinsame Dateibasis ist GitHub
`d680784f82e721242ed079dd3d9e6c80c18232c1`, Tree
`7636b74a7599bb31361dd059a3da67d85e661f59`; GitLab
`4ab10ae5079ec89d04d36ba15ffedfbffb57b571` besitzt denselben Tree,
aber ausdrücklich eine andere Commit-Identität.

Die neuen Arbeiten sind separat gesichert: lokale Android-Werkzeugkette,
Core-/Bodenkontakt-Reparaturen, Charakteradapter, Cloud-Controller und Publisher,
isolierte Frontier-Diagnosen sowie die parallel entwickelte GitHub-Release-Retention.
Die Integration erhält die echten GitHub-Eltern der Teilzweige. Frontier-Kandidaten
unter Dokumentations-/Evidenzpfaden sind nicht automatisch aktive Runtime-Dateien.

## Aktuelle vollständige Referenzinventur

Die beigefügte branch_inventory.json stammt aus vollständig paginierten,
authentifizierten GitHub-/GitLab-Abfragen. Bei dieser Beobachtung: 289 GitHub- und
228 GitLab-Zweige; 210 identische Spitzen, 76 auf GitLab fehlende Namen, drei
abweichende gleichnamige Spitzen, 15 GitLab-only-Namen einschließlich Sicherungen.
Alle 75 verschiedenen Spitzen der 76 fehlenden Namen wurden zusätzlich direkt
im GitLab-Commitendpoint abgefragt: jeweils HTTP 404 Commit Not Found.

Das bedeutet fehlende aktive Originalobjekte/Referenzen, nicht zwingend fehlende
Dateiinhalte. PR 223 ist bereits als anderer Commit mit gleichem Tree migriert;
PR 224 und die 137 GitLab-Reparaturpfade wurden in der vorhandenen Basis integriert.
Ein vorhandenes Paketarchiv oder ein API-Dateibaum ersetzt keine Originalreferenz.

Die neu entdeckten GitLab-Spitzen
`5770b64c5abc0105d11a464d79683e23da5d889f` und
`f25d54fb9a9c40ae721c378f85fcf1e3567bfa4c` sind zusätzlich unter
`archive/pre-convergence-20261130/ci/source-standard-migration-20261130` und
`archive/pre-convergence-20261130/feature/chatgpt-apk-retention-20261130`
gesichert und zurückgelesen. Damit sind neun historische eigene/divergente
GitLab-Spitzen gesichert. Die Inventur bleibt eine datierte Beobachtung; spätere
konkurrierende Änderungen müssen vor der nächsten Synchronisierung erneut gelesen werden.

## Tatsächlich repariert und geprüft

- Core: vertikales Hineindrücken in bereits erreichten Boden entfernt; Schwerkraft,
  horizontale Geschwindigkeiten und Kollisionsprüfungen bleiben erhalten.
  Der reproduzierte Run-Loop-Sprung sank von 41,897 mm auf 28,557 mm bei
  unverändertem 30-mm-Limit. Die 69 Loop-Prüfungen bestanden.
- Core-Treppenwechsel: der gemessene Sprung sank von 185 mm auf 38,610 mm bei
  unverändertem 120-mm-Limit.
- Oberkörper: getrennte native Übergangsslots mit korrekter Clipzeit;
  die bestehende zusätzliche Zwölf-LOD-Prüfung bleibt erhalten.
- Militärischer Fußkontakt: reale Weltanker, tatsächliche native Sohlengeometrie
  und echte Kontaktmessung. 12.068 Assertions, zwölf originale LODs, 10.800
  beobachtete Posen; vollständige Quellen- und Messquittung im Evidenzverzeichnis.
- Messung: korrekte History-/Loop-Anbindung und CharacterCore-Adapter mit
  46 nativen Wiring-/Negativprüfungen. Ein bestandener Messproduzent bedeutet
  nicht, dass alle von ihm gemessenen Produktwerte bestanden sind.
- Android: tatsächliche Manifestversion wird mit den versionierten Sollwerten
  verglichen. Der neue Stand verlangt versionCode 2026113001 und
  versionName 0.8.0-cloud-20261130.1.
- Der bestehende Dialog-Payload-Negativtest erhält dieselben neuen Versionsfelder
  in seiner synthetischen Fixture, damit er wieder den beabsichtigten Dialogfehler
  erreicht. Danach wurden 297 Android-Kontrollen mit Exitcode 0 tatsächlich
  ausgeführt. Der flüchtige Original-Sammellog ging beim Laufzeitreset verloren;
  beobachteter SHA-256: 164829ddbdd981177c7c066443b66c87dcf52ef19419abd48b1f79af5b7f0c89.
  Dieser Text gibt keinen weiterhin verfügbaren Originallog vor.

Die detaillierten tatsächlichen Testquittungen der wiederhergestellten Teilzweige
bleiben erhalten. Offene Frontier-Rockverformungen, vollständige Ausrüstungs-/
Bewegungsfamilien, R4-Welt-/LOD-Anbindung und tatsächliche Geräteabnahme dürfen
nicht durch diese gezielten Erfolge als erledigt ausgegeben werden.

## Reproduzierbare lokale Werkzeugkette und Verlust temporärer Umgebung

Der neue Installer verwendet versions- und originalhashgebundene Godot-4.7.2-
Engine und passende Templates, Temurin 17.0.21.1+2 sowie direkt gepinnte
Android-SDK-Pakete. Er umgeht keine Zugangssperre; er ersetzt den unversionierten
zusätzlichen android-cli/latest-Nachladeweg durch die verifizierten offiziellen
Paketarchive. Unvollständige oder veränderte Caches werden abgewiesen.

Die vier Komponenten wurden hier tatsächlich installiert und ihre vollständige
Dateiliste zweimal geprüft: 11.805 Dateien, 1.124.580.970 Bytes.
Die vollständige lokale Installationsquittung hatte 5.952.406 Bytes und SHA-256
05d0fb29aec5189bc47143980b80f251f551c348d410183dcb1daa9c218cddfd.
Anschließend wurde die Laufzeit erneut zurückgesetzt; Toolkit und Quittungsdatei
sind deshalb kein aktuell vorhandener Buildnachweis. Die Installerquellen und
Konfigurationen wurden vorher vollständig bytegeprüft auf GitHub gesichert.
Eine Werkzeuginstallation wird nicht als APK-Erstellung ausgegeben.

## Tatsächliche Cloud-Ausführung und Freigabegrenzen

Die bestehenden verbindlichen GitLab-Source-/APK-/Visual-Gates bleiben streng.
Der fehlende authentifizierte native Git-Push und der hier deaktivierte
Repository-Push mit CI_JOB_TOKEN sind Berechtigungs-/Transportgrenzen;
keine Projekteinstellung wurde dafür geändert.

Die zusätzlichen manuellen Jobs canonical-source-diagnostic und
canonical-source-test-candidate checken die echte GitHub-Produktrevision frisch
aus und erfassen getrennt den tatsächlichen GitLab-Controllercommit. Sie behaupten
keine identische ursprüngliche GitLab-Referenz und keine erfolgreiche volle
Dual-Plattform-Abnahme. Der Kandidat besitzt die separate QA-Paketkennung und
liefert offene Motion- sowie Gerätebefunde mit. Er ersetzt keinen roten Releasebau.

Der Generic-Package-Transport lädt nur validierte APK- und kleine Provenienzdateien
in den projektspezifischen QA-Paketspeicher. Er liest die vollständigen übertragenen
Bytes wieder zurück. Rohmodelle, private Archive und Schlüssel sind keine
Downloadbeigaben. Zugangstokens gelangen nicht in die Produktprozesse oder Berichte.

GitHub Actions scheiterte beim vorherigen kanonischen Stand bereits vor der
Jobausführung an einer beobachteten Kontosperre wegen Abrechnung. GitLab
Pipeline 3130954871 führte die strengen Kontrollen tatsächlich aus und blockierte
die unterschiedliche Commit-Identität. Keiner der Befunde ist ein bestandener
aktueller Produktbau.

Render besitzt in der gelesenen Accountinventur keinen IMPERATHEN-Dienst.
Blueprint und Adapter sind versionierte Vorbereitung; es wurde kein neuer
Dienst provisioniert und keine gebührenpflichtige Leistung aktiviert.
Ein verbleibendes kostenloses Kontingent ist nicht durch einen allgemeinen
Gratis-Tarif belegt. Claude kann die versionierten Git-/Linux-Anweisungen nutzen;
eine neue native Claude-Cloud-Verbindung wurde nicht eingerichtet.

## Ein Aufbewahrungsgrundsatz, vorhandener Altbestand

Die lokalen, GitHub-Release- und GitLab-QA-Adapter dürfen gute APKs erst nach
vollständiger Speicherung und Byte-Readback einer neueren Fassung verdrängen.
Die Grenzen der getrennten Backends bleiben sichtbar. Fünf je Backend sind
kein Beleg für insgesamt fünf APKs.

Die parallele historische GitHub-Inventur dokumentiert 13 APK-Assets in zwölf
Releases, noch ohne neue Retention-Marker. Diese Dateien sind nicht anhand ihrer
Namen oder API-Hashes nachträglich als geprüft eingestuft. Bis zur tatsächlichen
Zuordnung und Migration bleibt die globale Fünfer-Begrenzung offen; keine
Speichereinsparung oder echte Löschung wird erfunden. Quellhistorie, Originalassets,
kleine Prüfbelege, Signaturidentität und Spielstände bleiben erhalten.

## Noch notwendige Abnahme

Den tatsächlichen neuen GitLab-Lauf und gegebenenfalls eine neue APK mit exakten
Source-/Controller-Commits, Paket, Version, Signaturfingerprint, Größe, SHA-256,
Download-Readback und Testergebnissen ergänzen. Eine installierbare, gestartete,
physisch geprüfte APK sowie kompatible Übernahme bestehender Spielstände müssen
gesondert nachgewiesen werden. Ohne diese Ergebnisse keine Gesamtfreigabe,
keine Behauptung eines Nullstands und kein erfundener Downloadlink.

## Erneute gemeinsame Werkzeugprüfung vor dem Cloud-Build

Die zusammengeführten Quellen wurden zusätzlich in einem frischen lokalen
Prüfcheckout auf der GitHub-Basis d680 und exakt dokumentierten Datei-Overlays geprüft.
Der erste Sparse-Checkout enthielt notwendige versionierte Asset-Metadaten noch
nicht; die daraus entstandenen Eingabefehler wurden erhalten. Anschließend wurden
die tatsächlichen Metadaten nachmaterialisiert, ohne Produktdateien zu verändern.
Der abschließende Android-Lauf bestand 298 Tests. Danach waren die Asset-Dateien
gegenüber der Git-Basis unverändert.

Weitere tatsächliche Läufe: 71 Retention-/Publisher-Anschlusskontrollen,
46 vorhandene Dual-Platform-Provenienzkontrollen, 22 Cloud-Workflowkontrollen,
sieben Kandidatenstatuskontrollen, 14 Registry-Publisherkontrollen und sechs
Archiv-/Toolchainkontrollen. Die Architekturprüfung bestand 14 Kontrollen und
bestätigte den Index für 280 Laufzeitskripte. Diese Gruppen überschneiden sich
teilweise; ihre Zahlen werden nicht als Anzahl verschiedener Produktprüfungen addiert.

Ein unabhängiger Review fand, dass die spätere Registry-Signaturprüfung zunächst
den veralteten globalen JAVA_HOME statt des gepinnten JDK geerbt hätte. Die
Korrektur übergibt ausschließlich den geprüften JAVA_HOME, os.defpath und C.UTF-8.
Der HTTP-Jobtoken ist kein Teil dieser Signaturumgebung. Der zusammengeführte
Registry-/JDK-Lauf bestand 30 Registry- und zwölf Controllerkontrollen.

Eine zusätzliche lesende Vorprüfung verwendet die vorhandenen tatsächlichen
GET-/job- und vollständig paginierten Projektpaket-Metadatenoperationen, bevor
Toolchain-Download und Build beginnen. Fehlende Jobzuordnung oder Leserechte
brechen davor ab. Diese Vorprüfung behauptet weder Schreibrechte, verifizierte
APK-Downloads noch Retention oder Produktfreigabe. Ihre 15 Controllerkontrollen
einschließlich des negativen Abbruchs vor jedem Build bestanden.

Komprimierte Originalprotokolle und die Quittung für 1.681 tatsächlich vorhandene
Quell-/Metadatendateien einschließlich 63 exakter Overlays stehen unter
evidence/cloud_consolidation_20261130/. Diese Quittung bindet die dort genannten
früheren Werkzeugläufe, nicht automatisch eine spätere Runtime-Korrektur.

## Korrektur einer früheren Frontier-Erfolgsinterpretation

Die unabhängige Rawlog-Prüfung fand GDScript-Fehler im älteren V5-Lauf trotz
1.077 Assertions ohne Zählerfehler. Diese Läufe sind fehlgeschlagene native
Ausführungen. Ein grüner Passmarker ersetzt niemals einen fehlerfreien Log.
Auch die Sichtbarkeit eines gesamten Characters durfte die Fußsteuerung nicht
dauerhaft deaktivieren. Die echten Codeursachen werden in den isolierten
Folgequellen repariert; alte Rohlogs und Messdateien bleiben unverändert erhalten.
Nur ein neuer vollständiger Lauf ohne Script-/Enginefehler kann diese Befunde
schließen. Ältere positive Zahlen dürfen nicht nachträglich als Abnahme des
korrigierten Quellstands verwendet werden.

## Sichtbarkeit im echten Bauablauf und aktueller Branchschutz

Der gewöhnliche Engine-Prüflauf enthält jetzt character_visibility; der manuelle
Snapshot führt ihn zusammen mit den bestehenden CharacterCore-, Kontakt-, Gait-,
History- und Loopprüfungen aus. Beide betroffenen Familienlisten im Motion-Vertrag
verlangen die Sichtbarkeitsprüfung. Keine numerische Bewegungsgrenze wurde geändert.
Der vollständige Releaseworkflow bleibt bytegleich. Der Snapshot-Pin wurde nach
Prüfung dieser Änderung absichtlich auf
646cb5b83d9da89614778fa6c123ef079ceb104094cb3909ecd3dbfede4828c6 aktualisiert.
Die 22 Workflow- und 15 Controllerkontrollen bestanden erneut; das vollständige
Originalprotokoll ist als snapshot-visibility-contract.log.gz erhalten (SHA-256
vor Kompression 23e240fc2105a395ffd77805c9a31f04eed6bc6e660f2bb5444b76975e802371).

Die direkte GitHub-Branchabfrage am 30.11.2026 zeigte main auf
e9e1bb16da02de9217e422fa013fdafdb5b80a80 mit protected=false und deaktivierten
Required-Status-Checks. Der GitLab-Reparaturbranch war ebenfalls ungeschützt.
Das ist ein offener administrativer Zustand, kein eingerichteter Branchschutz.
Es wurden weder Account-Berechtigungen noch Schutzregeln verändert. Nachvollziehbare
Integrationsbranches, Draft PR und Draft MR ersetzen den noch fehlenden serverseitigen
Schutz nicht. Der aktuelle GitHub-Zielbranch stand weiterhin auf
75b2eed6e233e38282d21e6da80cfe8a16733b08; seine neueren Änderungen sind im
Governance-Recovery-Parent erhalten.

## Integrationscheckpoint vor dem tatsächlichen Diagnosejob

Dieser Checkpoint ist ausdrücklich nicht zur APK-Produktion oder Gesamtfreigabe
abgenommen. Die aktiven Frontier-Runtime-Dateien bleiben vorerst auf dem früheren
Stand; die neueren V7-Kandidaten und tatsächlichen Pass-/Fail-Belege sind als
nachvollziehbare Entwicklungsnachweise erhalten. Der Originaltest core_visibility_test.gd
ist zusätzlich im gewöhnlichen Testverzeichnis vorhanden und an den Runner gebunden.

Die neue Kontaktserie über Frontier0 und zwölf militärische LODs bestand 14.118
Assertions ohne native Engine-/Scriptfehler; Visibility 25/0, die vier Equipmentfälle
je 117/0 und Meshy-Core 1821/0 ebenfalls. Diese Belege gelten für ihre jeweiligen
aufgezeichneten Kandidatbytes, nicht für einen behaupteten fertigen APK-Bau.
Die unveränderte Loopprüfung entdeckte dagegen eine reale Run-Naht von 72,312 mm
bei weiterhin höchstens 30 mm. Der Fehler ist offen. Ein Terrainversuch endete mit
SIGKILL (-9) und liefert keine gültige Produktmessung; daraus wird keine gesicherte
OOM-Ursache abgeleitet. Der Diagnosejob untersucht nur Quelle, Werkzeugverträge und
Registry-Leserechte; der APK-Job darf erst nach den notwendigen Produktreparaturen
und Prüfungen gestartet werden.

Der zusätzlich identifizierte Zweig integration/github-gitlab-quality-local-apk-20261130
auf 9d91f9d20a87213b051153daf7221f4961c13789 ist ein früherer eigener Sammelstand.
Seine 24 zusätzlichen Berichts-/Belegdateien werden unverändert erhalten und durch
den Merge-Parent nachverfolgbar. Sie dokumentieren frühere lokale Werkzeugläufe und
Framebufferblockaden; sie sind keine aktuellen Freigaben. Der neue offizielle
Produktquellzweig bleibt integration/github-gitlab-quality-20261130.

Der lokale Speicher wurde mit dem getrennten Cache-Schema imperathen.apk-local-cache/v1
präzisiert. Er behält die individuelle komplette Datei-, Signatur- und Downloadprüfung
sowie den sicheren signer_environment-Eingang. Er behauptet keine Autorität über
veröffentlichte Versionen. Alte Schema-Stores werden ohne automatische Migration
oder Löschung abgewiesen. 33 lokale Cache-, 30 Registry- und 15 aktuelle Controllerkontrollen
bestanden zusammen erneut; der Rawlog-SHA-256 lautet
f031da6fdc9054e548f6847280176c5c73f58dccd8009ae248eb74ad5521872e.
Ein tatsächlicher öffentlicher GET des projektspezifischen imperathen-qa-apk-Namensraums
lieferte am 30.11.2026 HTTP 200 mit null Paketen. Damit sind weder die späteren
Jobtoken-Schreibrechte noch ein erzeugter APK-Download nachgewiesen.
