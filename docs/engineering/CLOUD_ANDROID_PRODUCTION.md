# IMPERATHEN: gemeinsame Quelle und ausführbare Cloud-Produktion

Verbindliche Ergänzung des Nutzerauftrags vom 30.11.2026. Geltungsbereich:
**ausschließlich Ullmann27/Imperathen**, GitLab-Projekt **89577832**. Fremde Spiele,
deren Dienste, Assets, Zugangsdaten und Signaturen gehören nicht zu diesem Auftrag.

## Quelle, Branches und Verantwortung

GitHub ist die verbindliche Quellautorität. Der gemeinsame Integrationszweig ist
`integration/github-gitlab-quality-20261130`; die Rückführung erfolgt über Draft-PR
[#227](https://github.com/Ullmann27/Imperathen/pull/227). Der bestehende Zielzweig
`integration/nullstand-four-chats-20261129` und `main` werden nicht automatisch
ersetzt oder zusammengeführt. Vor jedem neuen Auftrag sämtliche aktuellen Köpfe,
offenen PRs/MRs und laufenden Builds erneut lesen. Ein datierter Branchname ist
kein Ersatz für diesen Livevergleich.

Eigene Aufgaben erhalten isolierte `feature/`, `fix/` oder `ops/`-Zweige. Bereits
entstandene GitLab-Arbeiten werden vor Integration auf zusätzlichen Archivzweigen
erhalten. Normales Git ist der bevorzugte Transport. `tools/ci/sync_development_refs.py`
arbeitet zunächst lesend; sein expliziter Schreibmodus erlaubt nur nachgewiesene
Fast-Forwards und neue Referenzen, keine Löschung, keinen Force-Push und keine
Änderung an Main. Abweichende Historien brauchen eine gesonderte Integration.

Gleiche Dateibäume mit unterschiedlichen Commit-IDs heißen **Inhaltsgleichheit**.
Eine Datei-API-Migration darf niemals als Übertragung des Originalcommits gelten.
Die beiden unveränderten strengen Quellenprüfungen bleiben verbindlich. Solange
native Schreibauthentifizierung beziehungsweise Originalobjekte fehlen, bleibt die
vollständige Referenzsynchronisierung ausdrücklich offen. Keine Umgehung durch
gefälschte `CI_COMMIT_SHA`- oder Providerwerte und keine eigenmächtige Rechteänderung.

## Vier Ausführungsorte, ein Produktstand

| Ort | Aufgabe | Ausführbarer Einstieg |
|---|---|---|
| GitHub Actions | Primäre Prüfungen und reguläre Android-Produktion | bestehender `fold7-city-apk.yml`; gesonderter manueller `fold7-playable-snapshot.yml` |
| GitLab CI | Frische unabhängige Prüfung; zusätzliche gezielte Fehlerprüfungen; alternativer Bau | erhaltene Rootpipeline und zusätzlicher manueller kanonischer Quellenbau |
| ChatGPT-/Codex-Linuxumgebung | Bevorzugter zusätzlicher Bauort, wenn Werkzeuge und Speicher tatsächlich verfügbar sind | `bootstrap_local_android.py` und `cloud_workflow.py --provider local` |
| Render | Zusätzliche isolierte Linux-Baumöglichkeit nach nachgewiesener kostenloser Kapazität | projektbezogene `render.yaml` und `infra/render/` |

`tools/ci/cloud_workflow.py` prüft den vollständigen GitHub-Commit und Tree unabhängig
über GitHub und liest die tatsächlichen versionierten Dateibytes. Der Produktcheckout
muss frisch sein. Die tatsächliche CI-Steuerrevision bleibt getrennt protokolliert.
Ein GitLab-Job kann so die kanonische GitHub-Revision ausführen, obwohl sein eigener
GitLab-Steuercommit eine andere ID hat. Dieser Zusatz ist ein ehrlicher unabhängiger
Prüfweg und behebt nicht rückwirkend fehlende Repository-Objekte.

Der Adapter führt die nach SHA-256 gesperrten vorhandenen Produktionsschritte aus.
Es gibt keinen automatischen Wechsel von `release` zu `playable-snapshot` nach
einem Produktfehler. Ein Testkandidat wird ausdrücklich als solcher angefordert.
Eine erfolgreiche lokale oder Render-Ausführung ersetzt keine fehlende Pflichtprüfung
auf GitHub oder GitLab und setzt keine vollständige Freigabe.

## Fehlerbehandlung und automatische Grenzen

| Befund | Folgerung |
|---|---|
| Produktfehler oder rotes Qualitätsgate | Reproduzieren, Ursache reparieren, gleiche unveränderte Grenze erneut prüfen; keine automatische Plattformflucht |
| Runner-/Dienststart fehlgeschlagen | Infrastrukturblockade mit Originalstatus; derselbe Commit darf auf einem verfügbaren autorisierten Host geprüft werden |
| Token, 401/403 oder Kontensperre | Berechtigungs-/Kontenblockade; keine Zugangsdaten aus anderen Projekten und keine Rechte-/Billingänderung |
| Zu wenig RAM, Platte oder Laufzeit | Gemessene Ressourcenblockade; eigene reproduzierbare temporäre Dateien nach Sicherung räumen oder vorhandenen geeigneten Host wählen |
| Download-/Netzwerkfehler | Gepinnten Eingang erneut übertragen; Hashabweichung niemals akzeptieren |

Keine unbeschränkte Retry- oder Buildschleife. Identische Builds nicht gleichzeitig
starten. Die lokalen Buildwerkzeuge, GitLab-Controller und Render-Konfiguration
erzeugen keinen zeitgesteuerten Hintergrundauftrag. Manuelle Builds bleiben
kontrollierte Ereignisse; nach einem eindeutigen Pflichtfehler wird der Export
blockiert. Diagnoseberichte bleiben dabei verfügbar.

## Reproduzierbare Android-Werkzeuge

`config/local-android-toolchain.json` bindet Godot **4.7.2.stable**, passende offizielle
Android-Templates und Temurin **17.0.21.1+2** an exakte Größen und SHA-Werte.
`config/android-sdk-packages.lock.json` bindet API 35, Build-Tools 35.0.1 und
Platform-Tools 37.0.3. Der bestehende APK-Template-Export benötigt hier weder
Gradle noch ein NDK; Flutter ist keine Komponente dieses Godot-Projekts.

Der neue direkte SDK-Installer vermeidet die tatsächlich beobachtete Weiterleitung
des bisherigen `sdkmanager` auf eine ungepinnte `android-cli/latest`-Datei. Er lädt
die konkret geprüften offiziellen Google-Archive, prüft vollständige Größe,
SHA-1/SHA-256, ZIP-Integrität und die installierten Paketrevisionen. Die JDK- und
Godot-Archive werden ebenfalls vollständig geprüft. Installation und Werkzeuge
liegen außerhalb des Quellbaums; private Schlüssel gehören nie in Git oder Logs.

Beispiel auf einer bereits für IMPERATHEN autorisierten Linuxumgebung:

```sh
python3 -B tools/ci/bootstrap_local_android.py \
  --provider local \
  --tool-root /tmp/imperathen-toolchain \
  --download-cache /tmp/imperathen-tool-downloads \
  --receipt /tmp/imperathen-toolchain.json \
  --components engine jdk sdk templates

python3 -B tools/ci/cloud_workflow.py \
  --provider local --source-root "$PWD" \
  --expected-source-sha "$(git rev-parse HEAD)" \
  --recipe playable-snapshot --kind build \
  --toolchain-receipt /tmp/imperathen-toolchain.json \
  --output /tmp/imperathen-build-receipt
```

Die Befehle sind auf einem **frischen vollständig materialisierten GitHub-Checkout**
auszuführen. Der Adapter verweigert einen geänderten oder unvollständigen Quellbaum.
Der Installationsbeleg nennt sämtliche tatsächlichen JDK-/SDK-/Template-Dateien,
deren vollständige Prüfsummen und die benutzten Hostwerkzeuge. Bereits installierte
Komponenten werden ausschließlich mit vollständiger erneuter Byteprüfung verwendet.
Ein Toolchain-Beleg ist noch kein Build- oder Funktionstest.

Cache-Schlüssel müssen mindestens Commit beziehungsweise Ressourcenmanifest,
Engineversion und Plattform enthalten. Importcaches nie zwischen unterschiedlichen
Quellen übernehmen. Die neue Installation löscht ihre eigenen vollständig geprüften
Downloadarchive nach erfolgreicher Extraktion; keine wertvollen Originalressourcen.

## Ressourcen und Prüfungen

Der aktuelle Testkandidatenbau übernimmt dieselben ersten 22 Produktionsschritte
wie der vollständige Fold7-Releasebau: exakte Workplace-Originale, alle vorgesehenen
Modellfamilien, Originaljugendlicher und Zivilableitung, aufgezeichnete Animationen,
Marcus, Stadt, Kollisionsdaten, Vegetation, Kicks und bereits erzeugte deutsche
Sprachaufnahmen. Es wird keine kostenpflichtige Neuproduktion gestartet.

Vor dem Export laufen die bestehenden 20 Funktionsgruppen sowie die zusätzlich
angebundenen Core-, Kontakt-, Gait-, Übergangs-, History-, Loop- und Adapterprüfungen.
Die native Bewegungsmessung läuft ebenfalls; ihre unveränderten numerischen und
Vollständigkeitsfehler werden vollständig in `DELIVERY_STATUS.json` gebunden.
Fehlende oder fehlerhafte Messproduzenten, unechte Logs, andere Quellfingerprints
oder widersprüchliche Statusdateien blockieren auch den Testexport.

Der vollständige Releaseweg und seine Grenzwerte bleiben erhalten. Drei zusätzliche
vollständige Kontrolldurchgänge gehören zur späteren Gesamtfreigabe. Architektur,
kritische Fehleranalyse und Integration sind getrennt zu dokumentieren. Echte
Unteragentenprüfungen und simulierte Perspektiven dürfen nicht gleichgesetzt werden.
Solange Pflichtprüfungen fehlen oder tatsächliche Produktfehler bestehen, gibt es
keinen Nullstand.

## APK-Identität, Download und höchstens fünf aktuelle Dateien

Das versionierte Android-Exportpreset ist die Autorität für Version und Buildnummer.
Der neue Kandidat trägt `0.8.0-cloud-20261130.1`, Build `2026113001`. Weitere geplante
Buildrevisionen erhöhen die committed Nummer monoton; erneute Ausführung desselben
Commits verwendet dieselbe Nummer. Der Builder vergleicht die tatsächlich dekodierte
APK-Version mit dem Quellpreset vor Übernahme der neuen Datei.

Ein reguläres Update verwendet ausschließlich die bisher autorisierte Produktions-
signatur. Fehlt sie, wird keine neue Produktionsidentität angelegt. Ein ausdrücklich
angeforderter Testkandidat verwendet `at.heinz.imperathen.qa` und eine isolierte
QA-Signatur. Das erhält die reguläre installierte App und deren Spielstände; es
beweist keine Updatekompatibilität mit einer früheren separat signierten QA-App.

Vor Angebot eines Downloads tatsächliche APK-Größe, SHA-256, Paket, Version,
ARM64-Payload, Ressourcen und Signatur prüfen. Installierbarkeit, Appstart,
Touchsteuerung, Audio, Geräteleistung, Thermik und Spielstanderhalt sind gesonderte
Geräteprüfungen und werden nicht aus einer Desktopprüfung abgeleitet.

Der Nutzer verlangt **höchstens die fünf neuesten erfolgreich geprüften und sicher
abrufbaren IMPERATHEN-APKs**. Die sechste verdrängt die älteste erst nach vollständiger
Speicherung und erfolgreichem Byte-Readback des neuen Downloads. Ein fehlgeschlagener
oder beschädigter neuer Build löscht keine funktionierende ältere Version. Kleine
Quell-/Signatur-/Prüfquittungen bleiben erhalten; Git-Branches, Modelle, Ursprungs-
archive, andere Projekte und Schlüssel gehören nicht zur APK-Rotation.

`config/apk-retention.json`, `tools/apk_retention.py` und der bestehende Release-
Publisher sind der maßgebliche dauerhafte Downloadbestand. Seine Reihenfolge ist
GitHubs Veröffentlichungszeit, danach die Release-ID. Erst die vollständige,
gebundene Rückleseprüfung erlaubt die Löschung genau der ältesten verwalteten
APK-Asset-ID. Fremde oder unmarkierte Altdateien werden nicht automatisch adoptiert.

`tools/ci/apk_retention.py` bleibt ein ausdrücklich untergeordneter lokaler Cache-
und Transportbaustein mit eigenem Schema `imperathen.apk-local-cache/v1`. Er ist
nicht an den Publisher angeschlossen, erteilt keine Produktfreigabe und entscheidet
nicht über den veröffentlichten Fünfer-Bestand. Seine lokalen Bauzeitstempel und
QA-Pakete ersetzen weder die serverseitige Reihenfolge noch eine Release-Freigabe.
Alte lokale Ledger werden unverändert abgelehnt, nicht stillschweigend migriert.

Entfernte Speicher brauchen eine tatsächlich verfügbare Löschfunktion und exakt
gebundene Objekt-IDs. Ein erzeugter Löschplan oder eine abgelaufene Artefaktfrist
ist keine ausgeführte globale Fünferrotation. Ohne bestätigte Speicherung/Readback
oder ohne Löschberechtigung bleibt die entsprechende Rotation offen. Solange
unverwalteter historischer APK-Bestand vorhanden ist, gilt keine globale Fünfer-
Garantie für sämtliche Altdateien.

## Claude, Codex und Render

Claude Code kann dieselben Befehle in einer autorisierten Linuxumgebung verwenden.
GitHub-Anbindung, vorhandene GitLab-MCP-Werkzeuge und regulärer Git-Zugriff sind
getrennte Zugangswege. Ein vorhandener MCP-Connector bedeutet nicht automatisch
native Pushrechte oder eine eingerichtete Claude-Cloud-Verbindung. Keine bezahlte
Claude-API oder zusätzlichen Abonnements ohne gesonderten Auftrag aktivieren.
Die offizielle Claude-Cloud-Dokumentation beschreibt die native GitHub-Anbindung;
für GitLab ist reguläres Git in einer geeigneten Umgebung der nachvollziehbare
Ausweichweg. Keine wiederholten vollständigen ZIP-Migrationen für dieses große Projekt.

Die Render-Bestandsaufnahme fand keinen eindeutig IMPERATHEN zugeordneten Dienst.
Andere vorhandene Dienste werden nicht verwendet. Die neue Blueprint-Datei ist
eine prüfbare Konfiguration, keine Behauptung eines bereitgestellten Dienstes.
Automatische Deployments bleiben aus. Vor erster Bereitstellung tatsächliche
verbleibende Minuten, Speicher und Ausgabenbegrenzung prüfen. Unbekannte Kontingente
berechtigen nicht zu einem möglicherweise kostenpflichtigen Initialbuild.

Offiziell dokumentiert Render für Starter-Pipelines 2 CPUs, 8 GB RAM, 16 GB Platte
und 120 Minuten pro Build; Hobby enthält 500 Pipeline-Minuten pro Monat. Das
kontoweite Restbudget ist separat festzustellen. Kostenlose Webdienste haben ein
flüchtiges Dateisystem und sind deshalb kein dauerhafter APK-Speicher. Der kleine
GitLab-Linuxrunner hat offiziell 2 CPUs, 8 GB RAM und 30 GB Platte; vorhandene
Kontingente werden dadurch nicht als unbegrenzt zugesichert.

Primärquellen, abgerufen am 30.11.2026:

- https://render.com/docs/build-pipeline
- https://render.com/docs/free
- https://docs.gitlab.com/ci/runners/hosted_runners/linux/
- https://code.claude.com/docs/en/claude-code-on-the-web
- https://code.claude.com/docs/en/gitlab-ci-cd

## Statusnachweise

Der Integrationsbericht `docs/44_integration/GITHUB_GITLAB_CONVERGENCE_20261130.md`
und die jeweils zugehörigen `evidence/`-Verzeichnisse enthalten historische und
aktuelle Nachweise. Jeder neue Ausfall, verlorene Rohbericht und nicht ausführbare
Prüfschritt muss ausdrücklich gekennzeichnet werden. Zusammenfassungen ersetzen
keine verlorenen vollständigen Frame-Traces. Ein Downloadlink wird erst nach
tatsächlichem vollständigem Readback als verfügbar bezeichnet.
