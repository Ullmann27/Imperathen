# AETERNA Evolution: geprüfte Produktionsfehler und Reparatur

Stand: 30. November 2026. Basis `bd4b711560ca798d6163f2f30682d41ebef2606a`,
mit den hier aufgeführten lokalen Änderungen. Kein neuer APK-Build und keine
Remote-Schreiboperation wurden durch diesen Audit ausgeführt.

## Registry: ungültige Seitengröße tatsächlich reproduziert

Die Paketliste enthielt beim Audit genau ein passendes QA-Paket: ID `78582540`,
Version `bd4b711560ca798d6163f2f30682d41ebef2606a-18493189240`. Seine acht Dateien
bestehen gemäß bestehendem Paketvertrag aus sieben Nutzdateien (APK und sechs
Belege) plus `REGISTRY_MANIFEST.json`.

`Client.pages()` setzte bisher für sämtliche Endpunkte `per_page=100`.
Der tatsächliche Aufruf

```
GET https://gitlab.com/api/v4/projects/89577832/packages/78582540/pipelines?per_page=100&page=1
```

lieferte HTTP 400 mit `{"error":"per_page does not have a valid value"}`.
Der gleiche Endpunkt mit `per_page=20&page=1` lieferte HTTP 200 und bestätigte
Pipeline `3133151518` sowie Controllercommit
`f88d3b1026958920cd92715b32c705a1ba88cceb`.

Die [offizielle GitLab-Dokumentation](https://docs.gitlab.com/api/packages/#list-package-pipelines)
beschreibt für Package-Pipelines höchstens 20 Datensätze pro Seite. Das ist
eine endpunktspezifische Grenze; sie darf nicht aus dem allgemeinen
100er-Paginierungswert abgeleitet werden.

**Reparatur:** `tools/ci/apk_registry_retention.py` akzeptiert eine explizite
Seitengröße. Nur Package-Pipelines verwenden 20. Die Abbruchbedingung nutzt
dieselbe Seitengröße, damit eine volle erste Seite ohne Next-Page-Header nicht
zu einem abgeschnittenen Provenienzvergleich führt. ID-Duplikatprüfung,
Seitensequenzprüfung, vollständige APK-Readbacks, Signaturbindung, fünf neuere
Nachfolger und die begrenzte Löschung einzelner APK-Dateien bleiben erhalten.

Die verbesserte Providerfixture verweigert jetzt ebenfalls 100er-Seiten an
diesem Endpunkt. Eine Regression legt den tatsächlichen Controller erst auf
Seite 2 ab. Vor der Reparatur scheiterte sie mit `blocked_http`/400; danach
prüft sie beide Seiten und bestätigt die richtige Provenienz ohne DELETE.
Auch der reparierte echte Client wurde ausschließlich lesend aufgerufen und
bestätigte den tatsächlichen Controller.

Die historische `registry-retention.json` des alten Jobs war wegen des
fehlgeschlagenen Job-Artefaktuploads nicht abrufbar. Deshalb ist die genaue
damalige interne Exception nicht behauptet. Der heute reproduzierte Fehler
blockiert den unveränderten Retentioncode unabhängig davon zuverlässig.

## Job-Artefakt: nachgewiesene HTTP-413-Ursache

Der tatsächlich verwendete GitLab-Controller `f88d3b1026958920cd92715b32c705a1ba88cceb`
hatte in seiner isolierten `.gitlab-ci.yml` den APK-Ausschluss entfernt. Der
Pfad `artifacts/canonical-source-candidate/` umfasste dadurch auch die
1.158.523.435-Byte-APK. Das Job-ZIP wurde mit HTTP 413 abgewiesen, obwohl die
APK zuvor vollständig in der Paketregistry lag und der Cacheupload erfolgreich war.

Der führende GitHub-Quellstand hatte bereits einen Ausschluss speziell für
QA-Kandidaten. Er wird in `.gitlab/ci/canonical-source.yml` auf
`artifacts/**/*.apk` erweitert, damit auch das vollständige Release-Rezept keine
große Roh-APK in das begrenzte Job-ZIP aufnimmt. Eine Regression wendet die
konkreten Muster auf beide Kandidatenpfade an und prüft gleichzeitig, dass
Build-JSON und Zertifikatsbeleg nicht ausgeschlossen werden.

`gitlab-r5-controller-artifact-repair.yml` ist eine **vorbereitete**, nicht
deployte Kopie der tatsächlichen alten Controllerdatei mit dem zusätzlichen
APK-Ausschluss. Nach der QA-Recovery-Reparatur enthält sie außerdem 30 Tage
Belegaufbewahrung und den eng begrenzten verschlüsselten Backupcachepfad.
Sie darf nur auf einem isolierten Nachfolger
dieses Controllers verwendet werden. Sie ersetzt nicht die führende
GitHub-CI oder deren strenge Pflichtgates.

## Signatur: keine Wiederherstellung der alten QA-Identität behaupten

Das tatsächlich benutzte `.github/workflows/fold7-playable-snapshot.yml`
erzeugt bei jedem Lauf bedingungslos `qa-debug.jks`. `cloud_workflow.run_job()`
setzt `RUNNER_TEMP` auf einen privaten `TemporaryDirectory` außerhalb der
Produktquelle. Dieser wird noch vor der Registry-Publikation entfernt.
Der alte Controllercache speichert ausschließlich Kandidatendateien und
öffentliche JSON-Belege. Das Job-API liefert nur den Trace; der Job-ZIP fehlt.
In diesem Weg ist deshalb kein wiederverwendbarer `.4`-QA-Keystore erhalten.

Die APK `.4` trägt den Zertifikats-SHA-256
`bba738f28288ac4335f922e9e52f928b516478721fc74ff9a4c1068015f3e659`.
Ein neuer Schlüssel kann diese Identität nicht wiederherstellen. Es gibt
keine bestätigte Updatekompatibilität zur früheren separat signierten QA-App.
Die reguläre Produktionsidentität wird nicht ersetzt.

Es existiert bereits ein anderes projektbezogenes Sicherungsverfahren in
`.github/workflows/android-prototype.yml`: CMS-Verschlüsselung mit
AES-256-GCM gegen `tools/android_signing_recovery_public.crt`.
Der tatsächlich geprüfte öffentliche Empfänger hat SHA-256
`8244758115f8c88e14acc8d4b441833aa005e924edaadbb9369b08009eabf8c2`
und ist vom 22.11.2026 bis 19.11.2036 gültig. Das Snapshot-Rezept hat diese
Sicherung bislang nicht ausgeführt. Die Verfügbarkeit des passenden privat
verwahrten Entschlüsselungsschlüssels ist in diesem Workspace nicht belegt.

Für die nächste QA-Identität ist ein wiederverwendbarer projektbezogener
Keystore außerhalb des Repositories zu hinterlegen, mit festem öffentlichem
Zertifikatspin in den Prüfbelegen. Nur verschlüsselte CMS-Sicherungen dürfen
in dauerhaft gesicherten Artefakten liegen. Vor behaupteter Wiederherstellbarkeit
ist eine Entschlüsselungs- und Zertifikatsvergleichsprobe erforderlich.
Weder ein neuer Schlüssel noch eine Secret- oder Berechtigungsänderung wurde
in dieser Untersuchung ausgeführt.

Der konkrete weitere Persistenzplan steht in
`QA_SIGNING_CONTINUITY_PLAN_20261130.md`. Die Fähigkeiten und ausgewählten
Projektmetadaten sind in `ci-secret-capability-audit.json` festgehalten.

Die anschließend autorisierte frische QA-Strecke wurde lokal repariert:
`qa_signing_backup.py` verschlüsselt den vorhandenen Snapshot-Keystore vor
Tempcleanup gegen das feste vorhandene Projektzertifikat. Ein vollständiger
Commit-/Dateihashbeleg, zwei öffentliche Zertifikate und der CMS-Container
werden separat erhalten. Die APK muss mit demselben öffentlichen Signer
verifiziert worden sein. Roh-Keys, beliebige zusätzliche CMS-Dateien,
fremde Quellcommits sowie zusätzliche Klartextfelder im Bundle werden nicht
akzeptiert. Es wurde kein echter QA-Key erzeugt und keine vorhandene private
Identität gelesen. Die Tests verschlüsseln ausdrücklich bekannte Nicht-Key-
Fixturebytes mit OpenSSL; sie behaupten keine private Entschlüsselungsprobe.

## Ausführungsweg nach der Integration

1. Geprüfte Quelländerungen über einen nachvollziehbaren PR in den vorhandenen
   Integrationsref übernehmen; keine Veränderung von `main`.
2. Der produktive Controller liest fest
   `refs/heads/integration/github-gitlab-quality-local-apk-20261130` von GitHub.
   Ein anderer Arbeitsbranch wird dadurch nicht automatisch gebaut.
3. Produkt und Controller müssen bytegleiches `canonical_source.py` verwenden.
   Der Controllercommit bleibt ausdrücklich vom Produktcommit getrennt.
4. Vorhandener erfolgreicher Transportadapter:
   `tools/ci/gitlab_registry_transport.py` aus Controller `f88d3b1026958920cd92715b32c705a1ba88cceb`.
   Er führt `preflight` und `build` aus und wiederholt keinen unklar bestätigten
   Upload blind. Der vorbereitete Nachfolger muss den APK-Ausschluss erhalten.
5. Zuerst eine getrennte visuelle/numerische Abnahme desselben Quellcommits;
   danach genau einen benötigten Kandidatenbau. Bestehende passende APKs
   zuerst suchen. Ein Transportfehler rechtfertigt keinen erneuten Vollbau.
6. Original-APK unabhängig sichern; bereitgestellte Datei vollständig
   zurückladen; Bytes, SHA-256, ABI, PCK/Ressourcen, Version und Signatur prüfen.
   Registry-Retention mit erhaltenen Belegen durchführen. Geräteprüfung bleibt
   unabhängig davon ausdrücklich offen, solange kein echtes Gerät verwendet wurde.

Das Exportpreset der Basis steht noch auf Version `0.8.0-cloud-20261130.4`,
Code `2026113004`. Eine neue Produktrevision benötigt vor dem Bau eine monotone
versionierte Erhöhung und erneute Identitätsprüfung.

## Tatsächliche Prüfungen und Grenzen

`python3 -B -W error::ResourceWarning -m unittest tests.apk_registry_retention_test tests.canonical_source_test -v`
bestand: **71 Tests**, 1,377 Sekunden. `git diff --check` bestand für die vier
Produktions-/Testdateien. Dies sind Toolingregressionen, keine Gameplay-,
APK-, Signatur-, Installations-, Visual- oder Geräteabnahme.

Nach Integration des Kamera-Nachfolgers und der CMS-Reparatur bestand die
erweiterte Suite aus `tests.qa_signing_backup_test`,
`tests.android_test_snapshot_test`, `tests.cloud_workflow_test`,
`tests.canonical_source_test` und `tests.apk_registry_retention_test`:
**121 Tests**, 2,255 Sekunden, keine Fehler. Log:
`qa-signing-recovery-regressions.log`. Der Snapshot-Hash ist auf den übernommenen
Kamera-Gates und der neuen Sicherung aufgebaut, nicht auf einen alten Workflow
zurückgesetzt: `ab65e4218df4c73c0ee6ee06d22258bc555f8d43793274ee1f150e316234710c`.
Die neuen Backupkontrollen sind ebenfalls Teil des Canonical-Controller-Gates.

Kompakte Belege liegen neben diesem Dokument; ausführliches Log unter
`artifacts/evolution/production/retention-controller-regressions.log`.
