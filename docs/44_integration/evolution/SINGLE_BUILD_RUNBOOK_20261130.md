# AETERNA Evolution: genau ein geprüfter Snapshot-Bau

Status: vorbereiteter Ausführungsweg. Durch den Audit wurde **kein neuer
Build, Commit, Remote-Ref oder CI-Secret** erzeugt. Alle Commit- und Job-IDs
unten unterscheiden Produktquelle und Buildcontroller.

## Feste bestehende Autoritäten

| Zweck | Tatsächliche Referenz |
| --- | --- |
| Führendes Produktrepository | `https://github.com/Ullmann27/Imperathen.git` |
| Vom Controller fest gelesener Produktref | `refs/heads/integration/github-gitlab-quality-local-apk-20261130` |
| Bisheriger Vergleichsquellcommit | `bd4b711560ca798d6163f2f30682d41ebef2606a` |
| GitLab-Projekt | `89577832`, `Ullmann27/Imperathen` |
| Bewährter isolierter Controllerref | `integration/github-gitlab-quality-r5-delivery-20261130` |
| Controllerbasis | `f88d3b1026958920cd92715b32c705a1ba88cceb` |
| Bewährter Controllerjob | `18493189240`, Pipeline `3133151518` |
| Bewährter Transport | `tools/ci/gitlab_registry_transport.py` aus dieser Controllerbasis |
| Einzige neue APK-Rezeptauswahl | `playable-snapshot`, `build`, über `canonical_source.py candidate` |

Der bisherige Job kompilierte und publizierte die alte APK, endete aber wegen
nachfolgender Auslieferungs-/Artefaktfehler insgesamt fehlgeschlagen. Seine
APK ist nicht der neue Produktstand und wird nicht erneut gebaut.

## 1. Produktquelle abschließen und nachvollziehbar sichern

Zuerst den gemeinsamen Stand einschließlich `3a8dabceaf6a14831fb5303f9ffc25237be5e493`
als zusätzlichem Merge-Elterncommit sichern. Hauptzweige bleiben unverändert.
WIP-Checkpoint und Draft-PR verwenden `[skip ci]` im Head-Commit, damit dessen
`push`-/`pull_request`-Workflows keinen zweiten vollständigen APK-Bau starten.
Dies ist keine bestandene Prüfung; erforderliche Checks bleiben gegebenenfalls
ausstehend. Die vorhandenen unabhängigen Produktgates sind gesondert auszuführen.
GitHub dokumentiert dieses Verhalten für genau diese beiden Ereignisse:
[Skipping workflow runs](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/skip-workflow-runs).

Nach geprüfter Integration den bestehenden Produktref nachvollziehbar auf den
geprüften Commit fortschreiben. Keine freie Ref-Umgebungsvariable, kein
Controller-Bypass und kein Force-Push. Den danach tatsächlich gelesenen vollen
Quell-SHA sowie die neue monotone Version aus `prototype/export_presets.cfg`
protokollieren. Während dieses einen Baus bleibt dieser Produktref unverändert;
der bestehende Controller prüft ihn vor und nach Ausführung erneut.

Vor einem Build aktuelle Pipelines und Registry-Belege prüfen. Existiert
derselbe passende geprüfte Quellstand bereits als APK, nur dessen Auslieferung
fortsetzen. Ein laufender passender Job wird beobachtet, nicht dupliziert.

## 2. Einen isolierten Nachfolgecontroller atomar vorbereiten

Vorgeschlagener neuer, bislang nicht angelegter Ref:
`integration/github-gitlab-quality-r6-evolution-20261130`.
Zuerst seine tatsächliche Existenz lesen. Bei vorhandener gleichnamiger Arbeit
deren Commit prüfen; keinen fremden Ref überschreiben.

Der geeignete verfügbare Connector ist `mcp__codex_apps__gitlab_create_commit`.
Ein neuer Branch kann in einem einzigen Commit mit `start_sha` auf der festen
Controllerbasis angelegt werden; `force` bleibt `false`. Bestehende Dateien
verwenden `action=update`, die zwei neuen QA-Backup-Dateien `action=create`.

Die Commitaktionen übernehmen die **finalen** lokalen Bytes folgender Dateien:

- `.gitlab-ci.yml`: Inhalt von `docs/44_integration/evolution/gitlab-r5-controller-artifact-repair.yml`.
- `tools/ci/canonical_source.py`, `tools/ci/cloud_workflow.py` und `tools/ci/apk_registry_retention.py`.
- `.github/workflows/fold7-playable-snapshot.yml` und die dazu passenden Hashpins.
- `tests/canonical_source_test.py`, `tests/cloud_workflow_test.py` und `tests/apk_registry_retention_test.py`.
- Neu: `tools/ci/qa_signing_backup.py` und `tests/qa_signing_backup_test.py`.

Der alte funktionierende Registrytransport und seine Tests bleiben in der
Controllerbasis erhalten. `canonical_source.py` muss in Controller und finaler
Produktquelle bytegleich sein. Danach sämtliche übertragenen Controllerbytes
per readback prüfen. Es wird keine ID für einen noch nicht angelegten Controller
behauptet.

Die vorbereitete `.gitlab-ci.yml` lässt ausschließlich
`CI_PIPELINE_SOURCE == "api"` zu. Ein Push startet dort keinen Job; das ist die
eigentliche Trennung von Checkpoint und ausdrücklich gestartetem Bau. Keine
Änderung der führenden vollständigen CI-Gates und keine globalen Berechtigungs-
oder Pipelinevariablenänderungen. Quelle:
[GitLab workflow rules](https://docs.gitlab.com/ci/yaml/workflow/).

## 3. Genau einmal ausdrücklich starten

Erst nach Prüfung von Produktref, Controllerbytes, Versionsnummer, Gates und
bereits laufenden Jobs genau einen folgenden Connectoraufruf ausführen:

```json
{
  "project_id": "89577832",
  "ref": "integration/github-gitlab-quality-r6-evolution-20261130"
}
```

Tool: `mcp__codex_apps__gitlab_create_pipeline`. Keine Variablen oder Inputs
hinzufügen. Das Projekt meldet `no_one_allowed` für Pipelinevariablen-Overrides;
der bestehende Weg benötigt sie nicht. Auf dieser API-Pipeline existiert genau
der Job `canonical-source-test-candidate`, mit `retry: 0` und dem bestehenden
gemeinsamen `resource_group: imperathen-canonical-source-candidate`.

Sein Ablauf bleibt: bestehendes Bootstrap → Transport-Regression →
`gitlab_registry_transport.py preflight` → vorhandene Systemabhängigkeiten →
`gitlab_registry_transport.py build`. Der Wrapper führt den frischen kanonischen
Produktstand durch dessen unveränderte erforderliche Snapshot-Gates. Ein
Transportfehler nach erfolgreichem Bau berechtigt nicht zu einem zweiten Bau.

Mit `list_pipeline_jobs` und `get_job` die zurückgegebenen echten IDs verfolgen.
Keine Job-/Trace-API-Antwort ungefiltert ausgeben; Traces können Uploadtokens
enthalten. Keine parallele lokale, GitHub- oder Render-Komplettkompilierung.

## 4. APK und verschlüsselte Schlüsselsicherung zurückholen

Das erwartete lokale Originalverzeichnis im Job ist
`artifacts/canonical-source-candidate/verified-candidate/`. Der bestehende
Publisher liefert nach vollständigem Uploadreadback die tatsächliche URL in
`registry-receipt.json`; keine URL aus einer nicht vorhandenen neuen Job-ID
konstruieren. Die Retentionprüfung muss diese Version als erhalten bestätigen.

Der neue Job-Artefaktfilter schließt alle Roh-APKs aus, behält aber kleine
Belege. Die isolierte Controllerdatei bewahrt zusätzlich das verschlüsselte
Recovery-Bundle im Cache und im regulären Jobartefakt unter:

`artifacts/canonical-source-candidate/evidence/artifacts/signing-recovery/`

Dort werden `qa-keystore.cms`, zwei öffentliche Zertifikatdateien und
`recovery-receipt.json` erwartet. Diese vier Dateien vor Ablauf des Artefakts
unabhängig sichern; der tatsächliche authentifizierte Artefaktzugriff ist nach
Jobabschluss zu prüfen. Für ihn ist derzeit kein GitLab-Artefaktdownloadtool
im Connector verfügbar. Keine erfolgreiche externe Recovery-Sicherung behaupten,
solange das Bundle nicht wirklich zurückgeholt und gehasht wurde.

Die APK vollständig in `/home/imperathen-production/` als Originalkopie
zurückholen und noch einmal separat vollständig von der bereitgestellten URL
lesen. Größe und SHA-256 müssen jeweils den CI-Originalbelegen entsprechen.
ARM64, Package, Version, Ressourcen/PCK und APK-Signatur erneut prüfen; den
öffentlichen Signer mit dem Recovery-Beleg vergleichen. Nach geprüfter
Unabhängigsicherung gelten weiterhin die fünf neuesten verifizierten APKs;
Quell-/Asset-/Recoverybestände werden nicht als APK-Retention behandelt.

Eine CMS-Formatprüfung ist kein Entschlüsselungstest. Die neue QA-Signatur
ist nicht als Update zur alten `.4` bestätigt. Echtes Android-Gerät, visuelle
Mission und Bewegungsqualität bleiben eigene Abnahmekategorien.

## Lokale Werkzeuglage

Die vorhandene Projekttoolchain liegt jetzt unter
`/home/agent/imperathen-android-toolchain`; der alte `/tmp`-Pfad ist ein gültiger
Symlink. Engine, JDK und Templates wurden erneut vollständig gegen ihren
passenden Lock gehasht: 458 Dateien, 712.760.990 Bytes. Das SDK fehlt; diese
Toolchain ist daher noch keine vollständige lokale Android-Bauumgebung.
Der GitLab-Controller verwendet sein bestehendes vollständiges Bootstrap.
Es gibt keinen Grund, die bereits geprüften lokalen Komponenten erneut zu laden.

Beleg: `existing-toolchain-audit.json`. Generierte Assetmaterialisierung,
Workplace-Bakes und Katalogsortierung sind separat dokumentiert und werden
nicht ungeprüft als neue Produktimplementierungen committed.
