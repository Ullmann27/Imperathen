# Technische Ergänzung: Quellidentität auf GitHub und GitLab

Der verbindliche Projektstandard steht unverändert in [DUAL_PLATFORM_RELEASE_STANDARD.md](../DUAL_PLATFORM_RELEASE_STANDARD.md).
Diese Anleitung ergänzt ihn mit ausführbaren Prüfschritten für den Quellvergleich.
Die hier erzeugten Dateimanifeste sind zusätzliche Rohbelege für den gemeinsamen
`game.dual-ci-provenance/v1`-Vertrag, keine konkurrierende Freigabevorgabe und keine Produktabnahme.

## Ausführbare Quellprüfung

`tools/ci/source_identity.mjs` verwendet ausschließlich Node-Standardbibliotheken und Git. Der Recorder verlangt einen vollständigen Commit, einen unveränderten Index/Arbeitsbaum und vorhandene versionierte Dateien. Er lehnt noch unaufgelöste LFS-Zeiger, unversionierte Laufzeitdateien und nicht unterstützte Submodule ab. Symbolische Links werden als Linktexte erfasst; private Linkziele werden nicht gelesen. Für jede Datei werden Pfad, Git-Modus, tatsächliche Bytezahl und SHA-256 gespeichert. Commit, Tree-ID und ein SHA-256 über das sortierte vollständige Dateimanifest bilden den Vergleich.

```sh
node --test tools/ci/source_identity.test.mjs
node tools/ci/source_identity.mjs record github "$GITHUB_SHA" artifacts/ci-provenance/github-source.json
node tools/ci/source_identity.mjs record gitlab "$CI_COMMIT_SHA" artifacts/ci-provenance/gitlab-source.json
node tools/ci/source_identity.mjs compare github-source.json gitlab-source.json
```

Die `record`-Befehle laufen jeweils auf ihrer tatsächlichen Plattform. Beim PR-Workflow wird ausdrücklich der PR-Head ausgecheckt; ein synthetischer GitHub-Merge-Commit darf nicht mit dem Branch-Head auf GitLab verglichen werden. Der Recorder überschreibt keinen vorhandenen Beleg. Belege für den Vergleich direkt aus den passenden unveränderten Jobartefakten holen und Run-ID/Job-ID sowie Plattformstatus prüfen. JSON-Dateien sind keine kryptografisch signierten Plattformattestierungen.

Der bestehende Architekturindex und seine 14 Generatorprüfungen bleiben angeschlossen. Der neue GitHub-Workflow `.github/workflows/source-identity.yml` prüft den Standard bei betroffenen Änderungen und lässt sich für **jeden** Integrations-/Auslieferungskandidaten gezielt starten. Seine Pathfilter vermeiden vollständige zusätzliche Prüfläufe bei sachfremden Einzeländerungen.

### GitLab-Include ohne Verlust bestehender Jobs

Die aktive GitHub-Basis besitzt noch keine `.gitlab-ci.yml`; die neuere GitLab-Migrationslinie hat eigene wichtige Build-/Visual-/Reportjobs. Diese Datei wird deshalb nicht durch eine vereinfachte neue Rootdatei ersetzt. Bei der nachweisbaren Rückführung der Migration den lokalen Include in die vorhandene Rootkonfiguration aufnehmen:

```yaml
include:
  - local: '.gitlab/ci/source-standard.yml'
```

Bestehende Includes, Workflow-Regeln, Signaturprüfungen und `nullstand-*`-Jobs erhalten. Der Zusatzjob läuft in `.pre`, benutzt `GIT_STRATEGY: clone`, keinen Buildcache und prüft die Verfügbarkeit exakt desselben Commits im führenden GitHub-Repository. Die tatsächlichen Node-/Git-Versionen landen im Quellbeleg. Das Container-Tag ist eine Werkzeugquelle, kein reproduzierbarer Image-Digest; einen verwendeten Image-Digest zusätzlich aus dem Runnerprotokoll im Buildnachweis festhalten. Eine erfolgreiche einzelne Quellprüfung ist keine vollständige unabhängige Android-Bauprüfung.

Die Aufnahme des Includes muss auf GitHub erfolgen und anschließend mit derselben Commit-ID gespiegelt werden. Solange die GitLab-Migrationsänderungen nicht zurückgeführt und beide Plattformen erneut geprüft sind, ist der Zweiplattform-Standard **noch nicht vollständig aktiviert**. Diesen offenen Status ausdrücklich führen und nicht durch einen isolierten grünen Job verdecken.

## Einführung am 30.11.2026

GitHub-Ausgangsbasis: `e5e1ae6b356655cd76c1e8cfd09aa74cb9b923eb` auf `integration/nullstand-four-chats-20261129`.
Beim Abgleich beobachteter GitLab-Migrationshead: `6cb237a996b33658c3c6b275ad8e1ae68008d006` auf `integration/nullstand-complete-20261130`.
Diese unterschiedlichen Revisionen werden nicht als synchron bezeichnet. Dieser Standard ändert keine Runtime- oder Assetbytes und führt keine Main-Merges aus. Die Migration einschließlich eigener GitLab-Reparaturen bleibt zur fachlich geprüften Rückführung offen.


## Additive Aktivierung auf dem vorhandenen GitLab-Migrationszweig

Der auf GitHub versionierte Patch `.gitlab/ci/activate-existing-migration.patch`
enthält ausschließlich den zusätzlichen lokalen Include. Seine geprüfte Ausgangsdatei
stammt aus GitLab-Commit `6cb237a996b33658c3c6b275ad8e1ae68008d006`;
ihr SHA-256 ist `6b95bdb982c62659d0c5be869ac30c28fb65c3e6ee6f8bb2489003e9ffade8d8`.
Nach dem Patch lautet der Datei-SHA-256
`5c60e29918a689c54c790b84d3323100989e87c2a58a6edfb36aba1f09cec974`.

Alle bisherigen Root-Schlüssel, Workflow-Regeln, Variablen, Artefaktvorgaben sowie
die vier Jobs `nullstand-source-contract`, `nullstand-apk`, `nullstand-visual` und
`nullstand-report` bleiben unverändert. Die Quellprüfung wird als zusätzlicher
`.pre`-Job tatsächlich angeschlossen; sie ersetzt keine bestehende Produktprüfung.
Die Prüfung der Patchanwendung vergleicht die vollständige YAML-Struktur ohne
den neuen Include mit der ursprünglichen Struktur.

Eine isolierte Aktivierung auf `ci/source-standard-migration-20261130` ist nur
ein überprüfbarer Migrationsschritt. Der Branchname liegt außerhalb der vorhandenen
Push-Workflow-Regeln; ein `[skip ci]`-Commit startet keine teuren Android-/Visualjobs.
Keine Merge-Request-Pipeline wird für diesen Schritt automatisch angefordert.

Ein über die GitLab-Datei-API angelegter Commit hat eine eigene Git-ID. Der
Zusatzjob verlangt unverändert, dass genau `CI_COMMIT_SHA` als Originalcommit auf
GitHub existiert. Solange diese Identität fehlt, muss der Job vor jeglicher
Quell- oder Produktfreigabe fehlschlagen. Eine angeschlossene, aber aufgrund
dieser Quellgrenze noch blockierte Prüfung ist keine erfolgreiche Zweitplattformabnahme.
Der aktuelle GitLab-Aktivierungscommit und der zugehörige GitHub-Patchcommit werden
im Integrations-PR dokumentiert. Die vollständige Rückführung der übrigen
GitLab-Migration und die spätere Spiegelung desselben gemeinsamen Originalcommits
bleiben verbindliche Voraussetzungen. Main und wertvolle Entwicklungszweige
werden hierbei nicht verändert.
