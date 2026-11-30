# Gemeinsamer Entwicklungs- und Auslieferungsstandard

Verbindlicher Auftrag des Projektinhabers vom 30.11.2026.

| Rolle | Repository |
| --- | --- |
| Führende Entwicklung, Assets und Integration | `https://github.com/Ullmann27/Imperathen` |
| Unabhängige zweite Prüfung | `https://gitlab.com/Ullmann27/Imperathen`, Projekt `89577832` |

## Ein gemeinsamer Entwicklungsstand

1. Aktuelle GitHub-Integrationslinie, `AGENTS.md`, Architekturindex, aktive PRs und Leases prüfen. Der historisch leere `main` ist keine geeignete neue Entwicklungsbasis.
2. Code und Assetquellen auf einem isolierten GitHub-Branch entwickeln. Parallele Arbeiten erhalten, fachlich gezielt prüfen und mit nachvollziehbaren Commits und PR integrieren. Bestehende Main-/Freigabegrenzen gelten weiter.
3. Nach erfolgreicher Erstprüfung den **exakten Git-Commit** mit allen Git-Objekten, benötigten LFS-Nutzdaten und gebundenen externen Produktionsressourcen nach GitLab übertragen. Keine neu erzeugten Kopiercommits als identischen Git-Stand bezeichnen. Einzelne Dateien, gleichnamige Branches oder gleiche Dateianzahl sind kein Synchronisierungsnachweis.
4. GitLab baut aus einem frischen Checkout ohne übernommene `.godot`-, Android- oder APK-Ausgaben. Die eigenen Godot-, Android-, Ressourcen-, Sicherheits- und Integrationsprüfungen bleiben verbindlich. Abhängigkeiten dürfen aus geprüften Downloadcaches kommen; ein alter Export darf keine neue Prüfung ersetzen.
5. Jeden GitLab-Befund reproduzieren und klassifizieren. Produktfehler auf einem nachvollziehbaren Fixbranch beheben und über einen GitHub-PR in die führende Integration zurückführen. Eine GitLab-Korrektur ist bis dahin ein offener Rückführungsbefund, keine zweite Hauptlinie.
6. Den korrigierten GitHub-Stand erneut exakt nach GitLab übertragen. Beide Plattformen prüfen den **gleichen korrigierten Commit**. Frühere grüne Läufe gelten nur für ihre tatsächlich geprüften Revisionen.
7. Nach Integration und drei weiteren unabhängigen Kontrolldurchgängen ausliefern, sofern keine nachgewiesenen Integrationsfehler oder ungeklärten Pflichtprüfungen offen sind. Infrastruktur- oder Berechtigungsblockaden mit konkretem nächsten Schritt dokumentieren; sie gelten niemals als bestandene Produktprüfung.

Keine unkontrollierten Force-Pushes, kein `push --mirror` auf produktive Repositories, keine Löschung wertvoller Branches und keine Überschreibung paralleler Änderungen. Einen Kandidaten auf einem neuen gemeinsamen Branch übertragen und bestehende divergierende Historien zunächst vergleichen. Keine Secrets im Code, keine Sichtbarkeitsänderung als Zugriffsumgehung. Ausschließlich bestehende kostenlose Ressourcen verwenden; Kosten oder zusätzliche Dienste benötigen Freigabe.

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

## Verbindlicher APK-Nachweis

Der Liefernachweis enthält die folgenden tatsächlich ermittelten Werte und Belege:

- GitHub-/GitLab-Commit, Tree-ID, identische Quellmanifest-SHA-256 sowie Run-/Pipeline-/Joblinks mit Ergebnissen.
- Tatsächliche Godot-Version und ausführbare Engine, Android-Exportvorlagen, JDK, SDK/Build-Tools/NDK, Abhängigkeitssperren und Runner-/Containeridentität.
- Alle externen Inputs mit unveränderlicher Herkunft, Größe und SHA-256; GLBs, Texturen, Shader, Audio, Importmanifest und tatsächlichen PCK-/APK-Inhalt. Der Quellrecorder deckt externe oder erst beim Build erzeugte Dateien allein nicht ab.
- Unverwechselbare Versionsnummer, Paketidentität, vorhandener Signaturfingerprint, APK-Dateiname, Bytezahl, SHA-256 und geprüfter Download. Keine private Signaturdatei in Repository oder öffentlichen Artefakten.
- Tatsächliche Installation, Update über vorhandene Installation, Save-Kompatibilität, Offlinebetrieb, Spielstart, Missionen, Audio, Speichern/Laden, Lebenszyklus und benötigte Geräteleistungsnachweise. Übersprungene oder mangels ARM64-/KVM-Gerät nicht ausgeführte Prüfungen als offen markieren.
- Drei weitere unabhängig ausgeführte Kontrolldurchgänge mit Prüfer, exaktem Stand, Befunden, Reparaturen und Wiederholungsnachweis. Simulierte Rollenreviews entsprechend kennzeichnen.

`source_identity_passed` ist lediglich ein überprüfter Quellvergleich. Der Recorder setzt `release_approved` ausdrücklich immer auf `false`. Die vorhandenen Engine-, Motion-, Sprach-, Asset-, Signatur- und Android-Gates werden nicht abgesenkt. Erfolgreicher Build und vollständige Funktionsfreigabe sind getrennte Nachweise.

## Fehler- und Ressourcenbehandlung

| Klasse | Beispiele | Pflichtreaktion |
| --- | --- | --- |
| Produktfehler | Parser-/Runtimefehler, fehlende Ressource, unerreichbarer Spielstart, falscher Save | Reproduzieren, auf GitHub reparieren, passende Regression und beide gemeinsamen Kandidatenprüfungen wiederholen |
| Infrastruktur | Runnerkontingent, Plattenplatz, Netzwerk, Artefaktgrenze, fehlendes KVM | Tatsächlichen Fehler/Job dokumentieren, zulässige kostenlose Alternative prüfen; kein Produkt-PASS behaupten |
| Berechtigung | Private Quelle/Artefakt liefert 403, fehlende Tokenfreigabe | Minimale offiziell unterstützte Leseerlaubnis im betroffenen Projekt einrichten oder Kontoinhaber mit exakter Einstellung informieren |

Während der Entwicklung gezielte Prüfungen nutzen. Vollständige Engine-/Androidläufe für gemeinsame Integrations- und Auslieferungskandidaten reservieren; bereits laufende gleiche Jobs nicht doppelt starten. Dateigrößen, temporären Speicher und Artefaktgrenzen vor dem Export erfassen. Ein fehlgeschlagener Kontingentjob ohne ausgeführten Buildschritt ist kein Codefehler. Keine neuen Bezahlrunner oder Kontingentkäufe ohne Freigabe.

## Einführung am 30.11.2026

GitHub-Ausgangsbasis: `e5e1ae6b356655cd76c1e8cfd09aa74cb9b923eb` auf `integration/nullstand-four-chats-20261129`.
Beim Abgleich beobachteter GitLab-Migrationshead: `6cb237a996b33658c3c6b275ad8e1ae68008d006` auf `integration/nullstand-complete-20261130`.
Diese unterschiedlichen Revisionen werden nicht als synchron bezeichnet. Dieser Standard ändert keine Runtime- oder Assetbytes und führt keine Main-Merges aus. Die Migration einschließlich eigener GitLab-Reparaturen bleibt zur fachlich geprüften Rückführung offen.
