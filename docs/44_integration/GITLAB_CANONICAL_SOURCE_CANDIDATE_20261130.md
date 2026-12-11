# Manueller GitLab-Prüfbau aus der kanonischen GitHub-Quelle

Diese Ergänzung ist eine ausdrücklich manuell gestartete Diagnose beziehungsweise
ein isolierter Android-Testkandidat. Sie ist keine Reparatur der noch abweichenden
Commit-Historie und keine erfolgreiche doppelte Plattformabnahme.

## Zwei getrennte Jobs

- canonical-source-diagnostic: frischer vollständiger GitHub-Checkout, unabhängiger
  GitHub-Commit-/Tree-Readback, materialisierte Git-/LFS-/Submoduleingänge, exakte
  Rezeptbindung und kleine negative Vertragstests. Kein Engineimport und kein APK-Bau.
- canonical-source-test-candidate: derselbe frische Quellnachweis, neue anhand
  offizieller vollständiger Archive bytegeprüfte Engine, Android-Templates, JDK
  und SDK. Danach das vollständig gepinnte aktuelle Snapshot-Rezept mit sämtlichen
  22 Fold7-Vorproduktionsschritten, Funktionsprüfungen, CharacterCore-Regressionen,
  tatsächlichen Motion-Produzenten, unverändertem Motion-Gate und separater QA-APK.

Beide Jobs haben needs: [] und laufen ausschließlich nach manuellem Start. Ihre
optionale GitLab-Einstellung verhindert eine neue Pflicht zum Auslösen dieser
Zusatzdiagnose. Sie ändert keine Abhängigkeit und keinen Fehlerstatus der bestehenden
strengen Quell-, APK- oder Visualjobs. Innerhalb der Zusatzjobs beendet jeder
fehlgeschlagene Pflichtschritt die Ausführung mit Fehler. Ein solches Ergebnis
veröffentlicht keine Kandidaten-APK. Ein erfolgreicher Zusatzjob kann die weiterhin
fehlende identische GitHub-/GitLab-Commit-Provenienz nicht ersetzen.

## Feste Quelle und tatsächliche Identitäten

Die ausführbare Zuordnung steht in tools/ci/canonical_source.py:

- Repository: https://github.com/Ullmann27/Imperathen.git
- Ref: refs/heads/integration/github-gitlab-quality-20261130
- GitLab-Projekt: 89577832

Der Job liest den vollständigen GitHub-SHA mit git ls-remote, holt diese Ref frisch,
prüft FETCH_HEAD gegen den gelesenen SHA und checkt detached aus. Ein erneuter
Ref-Readback nach der Materialisierung erkennt zwischenzeitliche Änderungen.
Danach prüft der bestehende Quellenprüfer den SHA und Tree unabhängig gegen die
GitHub-Commit-API und liest die tatsächlichen versionierten Dateibytes sowie LFS
und rekursive Submodule. Der Quellenadapter selbst muss bytegleich zur GitHub-
Revision sein. Vor der APK-Veröffentlichung wird die führende Ref nochmals gelesen;
bei einer zwischenzeitlichen neuen Revision bleiben nur die alten Belege erhalten.

CI_COMMIT_SHA, CI_PROJECT_DIR, Job-/Pipeline-IDs und URLs bleiben die tatsächlichen
GitLab-Werte. Der kontrollierende GitLab-Commit und der gebaute GitHub-Commit stehen
getrennt in jeder Quittung. Es gibt keine Pipelinevariablen zum Umleiten der Quelle,
keine künstlichen CI-Werte, keinen Token-Push und keine Berechtigungsänderung.
Die GitHub-Namen, die das erhaltene Shellrezept benötigt, bezeichnen ausschließlich
den echten Produktcheckout; es wird kein GitHub-Actions-Lauf behauptet.

## Pflichtprüfungen und begrenzte Kandidatenfreigabe

Das vollständige Fold7-Release-Rezept bleibt unverändert. Das aktuelle Snapshot-
Rezept übernimmt seine 22 Vorproduktionsschritte vollständig. Das betrifft unter
anderem Workplace-Pakete, 19 Figurenfamilien, Original-Jugendmodelle, Zivilmodelle,
Marcus, Bakes und die aktuellen sowie vier quellgebundenen Sprachaufnahmen.

Die vorhandenen Funktions-, Core-, Import-, Messproduzenten-, Paket-, Ressourcen-
und Signaturprüfungen müssen erfolgreich sein. Der unveränderte numerische
Motion-Gatebericht wird zusätzlich tatsächlich erzeugt. Seine offenen Produkt-
und Coverage-Befunde werden mit Quellenfingerprint und Dateiprüfsumme vollständig
in DELIVERY_STATUS.json übernommen. Ein solcher Kandidat behält release_approved:
false und same_commit_dual_platform_acceptance: false. Messungen und Desktoptests
ersetzen keine Sicht- oder echte Fold7-Geräteabnahme.

Der Builder verwendet das isolierte QA-Paket at.heinz.imperathen.qa und ein neu
erzeugtes QA-Zertifikat. Es ist kein Update mit dem Schlüssel der installierten
Produktanwendung. Private Schlüssel sind kein Artefakt und bleiben außerhalb des
Produktcheckout; der Job stellt keine ursprüngliche Signaturidentität wieder her.

## Artefakte, Ressourcen und tatsächlicher Ausführungsstatus

Nur nach erfolgreicher vollständiger Rezeptausführung und erneutem Lesen der
APK-Bytes, Build-/Paketquittung, Signaturidentität und aktuellen offenen Befunde
entsteht verified-candidate/. Die große APK wird innerhalb derselben Jobpartition
hart verlinkt, anschließend anhand Größe und SHA-256 erneut gelesen. Die große APK wird ausdrücklich aus den GitLab-Job-Artefakten ausgeschlossen.
Der fest zugeordnete Generic-Package-Publisher lädt ausschließlich diese APK und
die sechs gebundenen kleinen Begleitdateien nach Projekt 89577832,
Paket imperathen-qa-apk. Danach liest er jede Datei vollständig über HTTPS zurück
und vergleicht Größe und SHA-256. REGISTRY_MANIFEST.json wird erst als letzte
Datei veröffentlicht. Paket- und Datei-IDs werden zusätzlich frisch gelesen.
Die Job-Artefakte enthalten nur die Diagnose- und Transferbelege; eine alte oder
fehlgeschlagene Roh-APK wird nicht darin angeboten.

Fehlschläge bewahren Quellenquittungen, tatsächlich erzeugte Kontrollen, Logs und
ausgewählte echte Diagnoseberichte. Sie exportieren keine Roh-APK aus einem
fehlgeschlagenen Bau. Es werden weder APKs früherer Läufe gelöscht noch Schlüssel,
Modelle, Paketarchive oder andere fremde Dateien in die Diagnosesammlung übernommen.
Der getrennte Registry-Retentionsguard prüft ausschließlich die vollständig
bestätigte imperathen-qa-apk-Kohorte und begrenzt sie auf fünf Versionen. Er löscht
kein fremdes Paket und keine ursprünglichen Ressourcen. Eine verweigerte Löschung
bleibt ausdrücklich blockiert; vorhandene Berechtigungen werden nicht verändert.
Die globale Fünfergrenze über andere Provider und die streng getrennte ursprüngliche
App ist damit noch nicht nachgewiesen. Ihre Migration blockiert den ersten
beauftragten isolierten QA-Testkandidaten nicht.

Beide Jobs verwenden frische Arbeitsverzeichnisse ohne früheren Importcache.
Die vollständige Quelle hat rund 1,17 GB; ein früherer vollständiger APK-Bau liegt
in der Größenordnung von 1 GB. Gitobjekte, zusätzliche Arbeitskopie, Importcache,
offizielle Templates, SDK/JDK, Blender-Bakes und Exportzwischenstände kommen hinzu.
Die tatsächliche Runnerkapazität und Dauer müssen im neuen Lauf gemessen werden;
diese Konfiguration bestätigt weder freien Speicher noch verfügbare CI-Minuten.
Es werden keine kostenpflichtigen Render-Instanzen oder Berechtigungsänderungen
automatisch ausgelöst.

Die Ergänzung ist Quellcode für einen nachvollziehbaren Ausführungsweg. Erst
vorhandene neue Job-IDs, native Logs, bestandene Pflichtprüfungen, tatsächliche
Signatur-/APK-Readbacks und ein realer Artefaktlink belegen einen ausgeführten Bau.
Die manuellen Jobs werden durch das Anlegen dieser Dateien nicht gestartet.

GitLab-Semantik: https://docs.gitlab.com/ci/jobs/job_control/#types-of-manual-jobs
und https://docs.gitlab.com/ci/yaml/#needs .



## Geprüfter Quellcheckpoint

Die aktuelle vollständige Snapshot-Datei ist an SHA-256
e3e5b5d6e312e3ddd32991d4dce21ce815e7f2d8bcca78854c55edc9c144ac0d
gebunden. Sie umfasst 30 Schritte; die ersten 22 sind unverändert identisch zum
vollständigen Release-Rezept. Der Core-Block enthält zusätzlich die echte
Loop-Regression (elf Gruppen einschließlich Import). Das vollständige Release-
Rezept bleibt bei SHA-256
7844e1b4ff7a0f1480c09e0480d17d18df22101ebf563d62871d88021857da29.

Die kleine lokale Kontrolle besteht aus elf neuen Transport-/Publikationsprüfungen,
22 Cloudadapterprüfungen und sieben Kandidatenstatusprüfungen. Die echten Logs und
Hashes sämtlicher dafür verwendeter Eingänge stehen unter
evidence/canonical_source_controls_20261130/. Dazu kommen Python-AST-, YAML- und
Bash-Syntaxkontrollen der Docker-RUN-Blöcke. Diese Tests führen keine Engine,
keinen APK-Export und keine GitLab-Pipeline aus.

Der additive Recoverybranch enthält die neuen Jobs und Adapterdateien. Vor einem
realen Lauf muss die kanonische Integrationsrevision außerdem die separat
gesicherte aktuelle Snapshot-Datei, den portablen Installer, beide Werkzeug-
Sperrdateien und den strengen Kandidatenstatusprüfer enthalten. Die zugehörige
Root-Sicherung ist Commit 96d0d4df77672dd650cd86484d6a970417503f36. Ein geänderter
Rezept-Pin bei einer noch alten Workflowdatei wird absichtlich abgewiesen.


## Ergänzter Registry-Transport

Der ausführbare Vertrag und das tatsächliche HTTP-Sicherheitsverhalten stehen in
[QA_GENERIC_PACKAGE_TRANSPORT_20261130.md](QA_GENERIC_PACKAGE_TRANSPORT_20261130.md).
Die zusätzliche lokale Schlussserie enthält 54 kleine Kontrollen: 14
Registry-Protokollprüfungen, elf Controllerprüfungen, 22 Cloudadapterprüfungen und
sieben Statusprüfungen. Die Protokolltests verwenden künstliche Übertragungsbytes
und simulierte HTTP-Antworten. Sie behaupten weder einen echten Registry-Upload
noch eine neue Android-Abnahme. Logs und genaue Quellhashes stehen unter
evidence/registry_publisher_controls_20261130/. Der separate Retentionsguard hat
einen eigenen Prüfbericht; ein gemeinsamer tatsächlicher CI-Lauf folgt erst.
