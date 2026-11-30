# IMPERATHEN – Einstieg für Claude Code und Cloud-Agenten

Zuerst `AGENTS.md`, `ARCHITEKTUR_INDEX.md` und
`docs/engineering/CLOUD_ANDROID_PRODUCTION.md` lesen. Diese Datei fügt keine
abweichende Architektur oder Berechtigung hinzu.

- Ausschließlich `Ullmann27/Imperathen`; GitLab-Projekt `89577832`.
- GitHub führt den Quellstand; gemeinsamer Integrationszweig
  `integration/github-gitlab-quality-20261130`, nachvollziehbare PRs, kein Main-Merge.
- Vor jeder Änderung aktuelle Köpfe und parallele Arbeiten prüfen. Kein Force-Push,
  keine Löschung wertvoller Zweige, keine fremden Projektdateien oder Schlüssel.
- Gemeinsame Bauwege: `tools/ci/cloud_workflow.py`; reproduzierbare Android-Werkzeuge:
  `tools/ci/bootstrap_local_android.py`. Der tatsächliche Provider und die Produkt-
  revision bleiben getrennt; keine gefälschten CI-Umgebungswerte.
- Alle Produktgates bleiben erhalten. Ein Testkandidat ist keine vollständige Freigabe.
- GitLab-Reparaturen mit Originalnachweisen über GitHub-PR zurückführen, anschließend
  dieselbe Revision auf beiden Plattformen erneut prüfen.
- Keine neuen bezahlten API-Aufrufe oder Dienste. Ein dokumentierter Workflow ist
  keine tatsächlich eingerichtete Claude-Cloud-, GitLab- oder Render-Verbindung.
- APK-Bestand: höchstens fünf verifizierte aktuelle Dateien, älteste erst nach
  Speicherung und Byte-Readback der neuen löschen. Kleine Provenienzbelege erhalten.

## APK-Produktion und direkte Auslieferung – 30.11.2026

Vor APK-, Download- oder Sicherungsaufgaben den [gemeinsamen Produktions- und
Auslieferungsstandard](docs/APK_PRODUCTION_AND_DELIVERY.md) und das
[konkrete Projektprofil](PROJECT_APK_PROFILE.md) lesen. Der dort dokumentierte
Ablauf gehört zur Projektgrundlage: vorhandenen geeigneten Bauweg und Signierer
verwenden, unveränderte Originalbytes prüfen, den direkten APK-Download vollständig
zurücklesen und Herkunft sowie unabhängige Sicherung nachvollziehbar festhalten.

Bauanbieter, Downloadanbieter, Archivierung und Geräte-/Produktabnahme getrennt
nachweisen. Eine Dateibereitstellung erklärt offene Entwicklungs- oder
Qualitätsaufträge nicht für abgeschlossen. Alle bisherigen Quell-, Ressourcen-,
Daten-, Signatur-, Kosten- und Branchschutzregeln bleiben erhalten. Dieser
Dokumentationszusatz startet keinen Build, ändert keine Kandidatenpins und
bewirkt keinen automatischen Merge oder eine automatische Handyinstallation.
