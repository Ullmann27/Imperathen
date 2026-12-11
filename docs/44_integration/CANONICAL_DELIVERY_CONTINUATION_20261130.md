# Fortsetzung des kanonischen Android-Baus und QA-Downloads

Stand: 30.11.2026. Lokale Basis
`ae9321e4779555e9b10c69d1fd42231945e1c98e`, Arbeitszweig
`fix/canonical-production-delivery-20261130`.
Diese Änderung integriert die tatsächlich liegengebliebenen Controller- und
Transportarbeiten. Die zugehörigen Prüfungen sind Werkzeugtests mit ausdrücklich
synthetischen APK-/HTTP-Fixtures; sie erteilen keine Spiel- oder APK-Freigabe.

## Ausführbare Änderungen

`tools/ci/canonical_source.py` erhält die ausdrücklich wählbaren Modi
`release-build` und `release-visual`. Die zwei zusätzlichen manuellen GitLab-Jobs
führen das bestehende vollständige Release-Rezept aus. Quellcommit, Tree,
GitLab-Steuercommit, Pipeline, Job und jeder originale Workflowschritt bleiben
gebunden. Ein fehlgeschlagener Releasejob wechselt nicht zum Testkandidaten.
Nur der Release-Build kann die vollständigen vier Originalsignierwerte erhalten;
Quellabgleich, Kontrolltests, Bootstrap und Visualjob erhalten sie nicht.

Der bereits ausdrücklich getrennt vorgesehene `candidate`-Modus erhält nach
erfolgreicher Prüfung den vorhandenen Generic-Registry-Transport. Sein Ziel ist
ausschließlich Projekt `89577832`, Paket `imperathen-qa-apk`. Versionen binden
den vollständigen GitHub-Quellcommit und die tatsächliche GitLab-Job-ID. Die
unabhängige Job-API-Prüfung, sämtliche Dateiidentitäten, die bereits geprüfte
QA-Signatur und vollständige HTTP-Downloads sind verpflichtend. Sieben Nutz- und
Nachweisdateien werden vollständig übertragen und zurückgelesen; erst danach
folgt das achte Manifest. APK-Bytes werden in begrenzten Blöcken verarbeitet.

Die neue Registry-Aufbewahrung liest Quell-, Workflow-, Pipeline-, Signatur- und
Dateinachweise erneut. Nur die vollständig bestätigte eigene QA-Paketkohorte
darf nach fünf nachweislich neueren erfolgreichen Fassungen ausgedünnt werden.
Dabei wird ausschließlich die exakt gebundene APK-Datei entfernt. Das ursprüngliche
Paket, sein Manifest und sämtliche kleinen Originalnachweise bleiben erhalten;
der HTTP-Client weist eine Löschung des ganzen Pakets zurück. Jede Löschabsicht
wird vor der Anfrage protokolliert; erfolgreiche HTTP-Antwort, tatsächliche
APK-Abwesenheit, die sieben erhaltenen kleinen Dateien und die neueren
Nachfolger werden erneut geprüft. Bereits ausgemusterte Fassungen erhalten
einen ausdrücklichen Zustand und keine erfundene frische APK-Signaturprüfung.
Unvollständige Pakete, fremde Dateien, unklare Identitäten und verweigerte Rechte
bleiben ausdrücklich blockiert. Diese Erweiterung verändert keine Rechte und
erteilt keine globale Fünfergarantie über andere Provider oder unverwaltete
historische APKs.

Der QA-Download verwendet weiterhin `at.heinz.imperathen.qa`, enthält die offenen
Produktbefunde und behauptet weder Produktionsupdate-Kompatibilität noch
Geräteabnahme. Der Generic-Transport akzeptiert keine vollständige Release-APK.
Die neuen vollständigen Releasejobs behalten ihre getrennten internen Artefakte;
ihre Eignung für das tatsächliche GitLab-Artefaktgrößenlimit ist gesondert zu prüfen.

## Konkrete Integrationskorrekturen

- Der kanonische Zweig bleibt
  `integration/github-gitlab-quality-local-apk-20261130`; die ältere
  Publisher-Vorlage darf ihn nicht zurücksetzen.
- Die bestehende GitLab-Rootkonfiguration und alle Includes bleiben bytegleich.
- Die Registrytests verwenden die tatsächlich vorhandene Datei
  `tests/apk_retention_local_test.py` (vormals
  `tests/apk_retention_local_store_test.py`, im Integrationszweig umbenannt;
  alle Testmethoden sind erhalten).
- Der lokale Cache behält sein eigenes Schema
  `imperathen.apk-local-cache/v1` und wird nicht zur Release-Autorität. Seine
  Prüf-API erhält nur die optionale explizite Signiererumgebung, damit die
  Registryprüfung das bereits geprüfte JDK benutzt und keinen Jobtoken an einen
  Signiererprozess weitergibt.
- Drei reproduzierte Vorabprüfungsfehler im Publisher sind behoben: ein
  65-stelliger Digest durfte nicht als 64-stelliger Teiltreffer gelten; fehlende
  und nicht fortlaufende `Signer #`-Zeilen dürfen nicht akzeptiert werden. Die
  Negativfälle scheiterten vor der Korrektur und bestehen danach.
- Die unabhängige Schlussprüfung fand und reproduzierte die ursprüngliche
  Löschung ganzer Registry-Pakete. Die Korrektur bindet jede Löschung an die
  konkrete APK-Datei-ID und erhält die kleinen Originalbelege einschließlich
  ihrer tatsächlichen Bytes. Wiederaufnahme, manipulierte Belege und
  unbekannte zusätzliche Dateien sind gesondert geprüft.
- Ein selbst ausgemusterter Eingangsstand konnte trotz erfolgreicher Rotation
  noch seine alte Download-URL als Erfolg ausgeben. Der Controller verlangt
  jetzt die eindeutige erhaltene Paket-ID und Version sowie
  `current_state=retained`. Andernfalls bleibt er fehlgeschlagen, nennt den
  Zustand und entfernt sämtliche `download_url`-Felder aus seinem eingebetteten
  Ergebnis. Er veröffentlicht keine Ersatzdatei. Der Publisher verweigert
  zusätzlich das Wiederauffüllen fehlender Dateien einer bereits manifestiert
  abgeschlossenen Version; intakte Wiederholungen und unvollständige Uploads
  ohne Abschlussmanifest bleiben möglich. Beide Fehler wurden vor der
  Korrektur reproduziert und mit Negativregressionen gesichert.
- Der tatsächliche lokale Build erreichte nach 298 bestandenen Androidtests
  und erfolgreicher Blenderprobe den nächsten verpflichtenden Assetdownload.
  Dort entfernte der Cloudadapter die vorhandene Host-Proxykonfiguration und
  verursachte den belegten DNS-Fehler. Seine enge Korrektur erhält ausschließlich
  die acht vorhandenen Standardproxyvariablen; Tokens und die ursprüngliche
  Signaturtrennung bleiben geschützt. Der ursprüngliche Build, die HEAD-Proben
  und die drei neuen Unterprozessregressionen sind getrennt in
  `LOCAL_BUILD_NETWORK_REPAIR_20261130.md` dokumentiert. Der Adapter ist dadurch
  ausdrücklich nicht mehr bytegleich zur Ausgangsbasis.
- Beide vorhandenen Retention-CI-Jobs erhalten zusätzlich die neuen
  Registry-/Transporttests. Keine bisherigen Tests werden entfernt.

## Tatsächliche lokale Prüfung

| Bereich | Bestandene Tests |
|---|---:|
| Kanonischer Controller, Release-/QA-Trennung, Quell- und Umgebungsbindung | 29 |
| Generic-Pakettransport, Rücklesen und Signiererbeleg | 17 |
| Registry-Aufbewahrung, Belegerhalt, Fehler-/Abbruchfälle und Signaturbindung | 40 |
| Erhaltene lokale und GitHub-Aufbewahrung sowie Publishergrenzen | 73 |
| Cloudadapter einschließlich tatsächlicher Unterprozessumgebung | 25 |
| **Gesamt** | **184** |

Alle fünf Suiten wurden auf dem gemeinsamen finalen Arbeitsbaum mit
`-B -W error::ResourceWarning` ausgeführt. Die unveränderten Originalprotokolle,
vollständigen Befehle, Dateihashes und Laufzeiten liegen unter
`evidence/canonical_delivery_continuation_20261130/`.
Die Registryserie wurde zusätzlich gegen den tatsächlichen aktuellen
Manifestkonstruktor des Publishers ausgeführt. HTTP-, APK- und Signiererantworten
bleiben ausdrücklich synthetische Testgrenzen. Die Quellhashes wurden vor und
nach sämtlichen Suiten auf Identität geprüft.
Die drei bearbeiteten YAML-Dateien wurden geparst; `git diff --check` ist sauber.
Der Architekturindex bestätigt weiterhin 280 Runtime-Skripte.

Bytevergleich zur Basis bestätigt insbesondere die unveränderten ursprünglichen
Release- und Snapshot-Rezepte, GitLab-Rootkonfiguration, GitHub-Releasepublisher,
Remote-Retentionpolicy und Motion-Gate.

## Drei Prüfperspektiven

1. **Architektur:** bestehende Ausführungs- und Veröffentlichungszuständigkeiten
   erhalten; keine Spielcode-, Node-, Asset- oder Saveänderung.
2. **Fehlerprüfung:** konkrete Fixture-/Signerfehler reproduziert und repariert;
   Negativfälle für Quelle, Signatur, Download, Tokenübergabe, Abbruch und
   konkurrierende Bestandsänderungen ausgeführt.
3. **Integration:** vollständige final gebundene Tests, YAML- und Diffprüfung,
   erhaltene Originalrezept-Hashes sowie getrennte ehrliche Ergebnisquittungen.

Dies sind dokumentierte Prüfperspektiven; sie ersetzen keine reale Engine- oder
Geräteprüfung. Die lokale Werkzeugquittung enthält keinen Remotejob, keine
gebaute oder hochgeladene APK und keine tatsächlich entfernte Remote-APK.
Der gesondert dokumentierte vorherige lokale Buildversuch ist keine Abnahme
dieser neuen gemeinsamen Revision. GitHub- und GitLab-Ausführung sowie der
tatsächliche Download folgen auf der veröffentlichten gemeinsamen Revision.
`release_approved` und
`same_commit_dual_platform_acceptance` bleiben `false`.
