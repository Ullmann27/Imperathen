# GitLab-Transport des ausdrücklich beauftragten QA-Kandidaten

## Ausführung und Grenzen

tools/ci/gitlab_candidate_package.py ist ausschließlich der abschließende Transport
des bereits erfolgreich geprüften isolierten QA-Kandidaten. Der manuelle Job
canonical-source-test-candidate führt zuvor das vollständige aktuelle gepinnte
Snapshot-Rezept aus. Fehlerhafte Pflichtprüfungen verhindern diesen Aufruf.
Die ursprünglichen Releasegates und der parallele GitHub-Releasepublisher für
at.heinz.imperathen bleiben erhalten.

Die fest codierte Zieladresse ist das vorhandene Projekt 89577832 auf gitlab.com,
Paketname imperathen-qa-apk. Die Version besteht aus vollständigem GitHub-Quell-SHA,
Bindestrich und tatsächlicher positiver GitLab-Job-ID. Es gibt keine Argumente
zum Umleiten auf ein anderes Projekt oder Paket.

Vor dem ersten PUT wird der aktuelle Job unabhängig über GET /api/v4/job gelesen.
Seine echte Job-ID, pipeline.project_id, Pipeline-ID und Commit-ID müssen zum
aufgezeichneten GitLab-Steuerkontext passen. GitHub-Produktcommit und GitLab-
Steuercommit bleiben getrennt. PUBLICATION.json enthält diese tatsächlichen
API-Felder unter gitlab_job_api_readback mit ihrem Herkunftspfad.

## Acht ausdrücklich gebundene Dateien

REGISTRY_MANIFEST.json nennt genau sieben Nutz-/Belegdateien:

- die tatsächliche neu gebaute QA-APK;
- ihren vollständigen ursprünglichen .build.json-Bericht;
- ihren ursprünglichen .validation.json-Bericht;
- DELIVERY_STATUS.json einschließlich sämtlicher offener Produkt-/Coveragebefunde;
- certificate-proof.txt aus dem tatsächlichen apksigner verify --print-certs;
- SHA256SUMS.txt;
- PUBLICATION.json mit Quell-/Controller-, Workflow-, Signatur- und Dateibindung.

Jede der sieben Dateien wird zuerst vollständig zurückgelesen. Erst danach wird
das unveränderliche Manifest als achte Datei hochgeladen und ebenfalls vollständig
zurückgelesen. Die zusätzlichen Paketmetadaten werden vollständig paginiert
gelesen. Genau eine Paket-ID, genau acht eindeutige Datei-IDs und Dateinamen sowie
die serverseitigen Bytezahlen/SHA-256 müssen zum tatsächlichen GET passen.
Originalmodelle, ZIP-Eingänge und private Schlüssel gehören niemals zur Liste.

Die APK wird in begrenzten Blöcken übertragen; es gibt keine zweite 1-GB-Kopie
und keinen vollständigen Speicherpuffer. Vor und während PUT werden die lokalen
Bytes erneut geprüft. Ein vorhandenes gleiches Paketfile wird vollständig gelesen
und wiederverwendet. Abweichende Bytes, mehrdeutige Metadaten oder vorhandene
Dateinamen mit nicht lesbarem Payload blockieren; sie werden nicht überschrieben.
Die eindeutige Jobversion und die bestehende GitLab resource_group serialisieren
die beauftragten Schreibvorgänge. Es werden keine serverseitigen Einstellungen
zur Zulassung doppelter Dateien verändert.

## Authentifizierung und Download

Nur der Controller erhält den tatsächlichen CI_JOB_TOKEN in-memory. Er wird
ausschließlich als HTTP-Header an die feste GitLab-API gesendet. Die
Produktprozesse und ihre Shellrezepte erhalten ihn nicht. URLs, Logs und
Quittungen enthalten ihn nicht. Downloads versuchen zuerst den öffentlichen
Zugriff und danach gegebenenfalls den zulässigen authentifizierten Zugriff.
Die Quittung nennt die tatsächliche Zugriffsart. Eine nötige GitLab-Anmeldung
wird nicht als anonym verfügbarer Download ausgegeben.

Bei Redirects werden nur die ausdrücklich geprüften HTTPS-Speicherhosts
gitlab.com beziehungsweise dessen Subdomains, storage.googleapis.com und dessen
Subdomains sowie amazonaws.com-Subdomains akzeptiert. Authentifizierungsheader
werden keinem Redirectziel übergeben. Unbekannte Hosts, HTTP, Benutzerinfo in
URLs, falsche Größen/Hashes, Teilantworten und unvollständige Downloads blockieren.
Die kanonische Download-URL in der Quittung enthält keine signierten
Speicherparameter und keinen Jobtoken.

## Retention und belegbarer Status

Die lokale registry-receipt.json verwendet das Schema
imperathen.qa-registry-receipt/v1. Sie bindet Projekt, Paket, Version,
package_id, source_commit/source_tree, echten Controller, Pipeline/Job,
Manifesthash und jede Datei-ID mit komplettem tatsächlichem GET-Readback.

Erst danach wird der separat geprüfte Guard
tools/ci/apk_registry_retention.py mit apply=True ausgeführt. Sein zulässiger
Löschbereich ist ausschließlich die bestätigte imperathen-qa-apk-Kohorte.
Er muss neue und alte Kandidaten samt Originalberichten, Signatur, GitHub-Quelle
und unabhängiger Pipelinezuordnung prüfen. Eine verweigerte Löschung bleibt
blocked_permissions; der Controller behauptet keine abgeschlossene Rotation.

Die globale Fünfergrenze über GitHub-Releases, lokale Ablage, andere Provider und
die ursprüngliche App wird hier ausdrücklich als noch nicht nachgewiesen
gekennzeichnet. Der erste neue QA-Prüfbau wartet nicht auf eine Migration alter
GitHub-APKs. Die bestehenden Originaldateien und strengen Release-Verträge bleiben
erhalten. Ein fehlgeschlagener Transfer kann unvollständige Remote-Dateien
hinterlassen; ohne vollständiges Manifest und Readback gibt es keine bestätigte
Registry-Lieferung und keine automatische Übernahme in die Löschkohorte.

Es wird kein neuer Render-Dienst erstellt und keine Abrechnungseinstellung oder
Berechtigung verändert. Die QA-Signatur ist kein Schlüssel für Produktionsupdates.
release_approved und same_commit_dual_platform_acceptance bleiben false.

## Tatsächlich ausgeführte kleine Prüfungen

Die lokale Schlussserie hat 54 Kontrollen bestanden. Davon prüfen 14 die
HTTP- und Veröffentlichungsgrenzen mit bewusst synthetischen Übertragungsdateien:
vollständige und verkürzte GETs, falsche Größe/SHA, sichere Redirects, begrenztes
Streaming, 201-Antwort, unveränderte Quelle, Wiederverwendung ohne PUT,
Überschreibungsverbot, vollständige Pagination, tatsächliche Jobfeldbindung,
fremde/mehrdeutige Paketmetadaten, Manifest zuletzt und kein abgeschlossener
Status nach einem fehlerhaften Download. Die übrigen 40 Kontrollen prüfen den
Controller, die unveränderte Rezeptausführung und den strengen Kandidatenstatus.
Diese Kontrollserie ist kein echter Upload-, APK-, Signatur- oder Geräteprüflauf.
Der vollständige Inputhash- und Lognachweis liegt unter
evidence/registry_publisher_controls_20261130/.

Offizielle Schnittstellen:
https://docs.gitlab.com/user/packages/generic_packages/
https://docs.gitlab.com/api/packages/
https://docs.gitlab.com/ci/jobs/ci_job_token/
https://docs.gitlab.com/user/gitlab_com/
