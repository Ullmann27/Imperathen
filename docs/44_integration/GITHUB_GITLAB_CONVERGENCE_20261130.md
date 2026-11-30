# IMPERATHEN: Zusammenführung und zweifache Qualitätsprüfung

Stand: 30. November 2026. Dieser Bericht bezeichnet belegte Quellen und offene
Abnahmen getrennt. Er ist keine Freigabe einer neuen APK.

## Tatsächlich untersuchte Quellen

| Quelle | Vollständiger Commit | Bedeutung |
|---|---|---|
| GitHub PR #223 | `d9cad7507ecd55beb8718e42c954c8b30d295785` | Gepinnte Sprach-/Gebäude-Eingänge und APK-Paketverträge |
| GitHub PR #224 | `9e707d4e9f66a41d77eeb697fc600d20ec394a7b` | Getrennte Blender-Bridge, Fabrica-R4-Werkzeuge und Produktionsbelege |
| GitLab ursprünglicher fehlgeschlagener Lauf | `f63fec7e14ee73ae656d6b585795e4df6bbb094f` | Pipeline 3130493428, APK-Job 18474714739 |
| GitLab zwischenzeitliche Reparaturen | `6cb237a996b33658c3c6b275ad8e1ae68008d006` | Sechs weitere Commits: Welt-/Landschaftsfehler, echte Nachweise, unapplied Upper-Transition-Vorschlag |
| GitLab ursprüngliche Dateimigration | `8bb252a42987a434f831ffece3fe4eec337a532d` | Nachgewiesener Inhalt von PR #223 bei anderer Historie |
| Paralleler GitHub-Standard | `1296c4507a47b92c1fb62109455b86f45c8e8d6e` | Source-Identity-Werkzeuge und gemeinsame Governance einschließlich `6329abfaf592408daeb62b98eca0d9714e049fec` |

PR #223 und die genannte GitLab-Migration besitzen denselben Root-Tree
`0710f68464425ee75c3c0677ec35b53b288a14d1`. Das wurde mit den tatsächlichen Gitobjekten
erneut geprüft. Die ursprüngliche Commit-ID ist damit nicht automatisch auf GitLab
vorhanden. Die Integration der Originalabstammung erzeugte lokal keine einzige
Änderung am bereits reparierten GitLab-Tree
`d622fb70cec8d983c28a112a843d04a8fdae1c8f`.

PR #224 ist anschließend ohne Inhaltskonflikt hinzugefügt worden: 28 zusätzliche
oder ergänzte Werkzeug-/Dokumentationsdateien. Alle 137 Änderungen von GitLab
`6cb237a` gegenüber PR #223 werden für den Rückführungs-PR erhalten, einschließlich
der originären Logs, Produktionsadapter, Workplace-Anschlüsse und Motionprüfungen.
Die zusätzliche Standardarbeit bewahrt die gleichzeitig entstandenen anderen
GitHub-Standardzweige und deren ausführbare Prüfungen.

## Branchinventur und Sicherungen

Die erste tatsächliche Inventur ergab 280 GitHub- und 217 GitLab-Zweige: 210 gleiche
Spitzen, 68 fehlende GitLab-Zweige, zwei abweichende gleichnamige Spitzen und fünf
GitLab-exklusive Entwicklungszweige. Während der Arbeit kamen zwei weitere
GitHub-Standardzweige hinzu. Die frische zweite Inventur umfasst 282 GitHub- und
224 GitLab-Zweige; sieben GitLab-Zweige davon sind die neu angelegten Sicherungen.

Sieben additive Archivzweige unter `archive/pre-convergence-20261130/` sichern die
fünf GitLab-exklusiven und die zwei abweichenden Spitzen. Alle sieben wurden
anschließend über die GitLab-API erneut gelesen und auf identische SHA geprüft.
Keine bestehende Spitze wurde dadurch verändert.

Die zwei Abweichungen sind unterschiedlich: `candidate/aeterna-i02-basket-20261128`
hat unterschiedliche Historie, aber denselben Tree
`790717cefb13a4b6fe35ea12d906bee835ab5418`. Bei
`feat/kimi-3d-special-operations-20261127` ist eine normale Vorwärtsübertragung
möglich. Der neue lesende Prüfer `tools/ci/sync_development_refs.py` bildet diese
Unterschiede ab. Sein optionaler Schreibmodus erzeugt ausschließlich atomare
Neuanlagen und Fast-Forwards, prüft die Referenzen unmittelbar davor erneut und
liest alle übertragenen Spitzen zurück. Main, Divergenzen und GitLab-eigene
Arbeiten bleiben erhalten. Sechs gezielte Sicherheitsregressionen prüfen dies.

## Ressourcen: neu geprüfte Inhalte und Grenzen

- Der unabhängig gelesene PR-224-Quellbestand umfasst 5.725 Dateieinträge und
  1.173.776.157 Bytes. 5.017 unterschiedliche Gitblobs wurden vollständig nach
  SHA-1 und SHA-256 nachgerechnet. Darunter sind 1.615 Assetdateien mit
  628.008.697 Bytes. Keine fehlenden/korrumpierten Objekte, LFS-Pointer oder
  Submodule wurden in diesem konkreten Quellstand festgestellt. Das ist kein
  pauschaler LFS-Befund über jede historische Entwicklungsrevision.
- Alle 42 in der GitLab-Sprachsperrdatei gebundenen Eingänge wurden jetzt erneut
  vom tatsächlichen Paketserver gelesen: 14.155.546 Bytes, jede Größe und SHA-256
  korrekt; außerdem 32 ZIP-Integritätsprüfungen und zehn JSON-Prüfungen. Alte
  GitHub-Metadaten bleiben historische Herkunft, keine aktuellen Testresultate.
- Das separat erhaltene Fabrica-R4-Archiv hat 99.823.086 Bytes und SHA-256
  `b228d47bc762d325d5af24abe404ac7052872f905f5b2a9e560948ec61c0c399`.
  Seine zehn GLBs und ZIP-Integrität wurden neu geprüft. Das Haupt-GLB hat
  26.173.932 Bytes und SHA-256
  `3f0693b5186000fc8c326d830f0150415cb83900d537e243ac27a12358188c31`.
  Der bisherige Workplace-Bau bleibt an den früheren Produktionspayload gebunden.
  Ein Quellmerge von PR #224 behauptet daher ausdrücklich keine schon erfolgte
  R4-Weltplatzierung, LOD- oder Android-Abnahme.
- Der ältere GitLab-Transferjob hat ein Quellarchiv von 960.114.466 Bytes und ein
  Gitbundle von 1.082.478.215 Bytes mit 705 Referenzen abgelegt. Ein vorhandenes
  Bundle beweist nicht, dass dessen Referenzen im aktiven Repository angelegt sind.

## Originalbefund und Reparaturumfang

Die ursprüngliche APK-Pipeline scheitert im Motion-Gate vor dem APK-Export:
540 Blocker bei 100 vermessenen Assets und null Inventarblockern. Die erfolgreichen
Quell- und Visualjobs ersetzen dieses fehlgeschlagene Gate nicht. Außerdem waren
Welt-/Landschaftsprüfungen betroffen. Deren sechs neuere GitLab-Reparaturcommits
werden erhalten und nach GitHub zurückgeführt.

Der Core-Upper-Transition-Fehler ist als tatsächlicher Runtimefehler eingegrenzt:
ein Oberkörperclip wurde während laufender Zeit ersetzt, ohne sauberen Neustart
und native Überblendung. Der vorhandene Vorschlag ist kein bereits ausgeführter
Fix. Die anschließende konkrete Implementierung erhält eigene native Belege und
wird nur mit ihren tatsächlich bestandenen Regressionen integriert.

Fußkontakte, weitere Messfamilien, Ausrüstung, quellgebundene Sichtabnahmen und
die physische Fold7-Abnahme bleiben getrennt zu bewerten. Kein offener Vertrag
und keine Messgrenze wird allein zur Erzeugung eines erfolgreichen Builds entfernt.

## Technische Verankerung des neuen Standards

`AGENTS.md` verbindet die erhaltene Governance mit
`docs/engineering/GITHUB_GITLAB_STANDARD.md`. Beide Quellenprüfer bleiben lesend.
Der zusätzliche Python-Prüfer bindet den vollständigen Commit und Tree unabhängig
an GitHub, prüft materialisierte Git-/LFS-/Submodulbytes und kann quellgebundene
externe Eingänge sowie zwei Providerquittungen vergleichen. Sein Metadatenmodus
ist ausdrücklich keine Asset-, Spiel- oder APK-Abnahme.

Die vorhandene GitLab-Rootpipeline wird ergänzt. Die Quellenprüfung ist eine echte
Voraussetzung der bestehenden Quell-, Build- und Visualjobs. Die originale
Fold7-Workflowdatei behält alle Produktionsschritte; nur der neue gemeinsame
Integrationsbranch wird in die Auslösung aufgenommen. Ihr im GitLab-Adapter
gebundener SHA-256 wird nach genau dieser überprüften Triggeränderung aktualisiert.
Die historische Sprach-Eingangsrevision wird ausdrücklich als historische
Eingangsquelle und nicht als aktueller kanonischer Buildcommit bezeichnet.

## Reale Blocker und Abnahmegrenze

Der verbundene API-Zugang kann neue Branches, Dateien, Commits und PRs erstellen.
Der native Git-Push auf beiden Plattformen hat im aktuellen Executor jedoch keine
konfigurierte Authentifizierung. GitLab erlaubt außerdem keinen Repository-Push
mit `CI_JOB_TOKEN`; Pipelinevariablen können nicht überschrieben werden. Diese
beobachteten Projekteinstellungen wurden nicht verändert. Eine Datei-API-Migration
kann Inhalte erhalten, ersetzt aber nicht die ursprünglichen Commit-IDs.

Deshalb darf die noch fehlende vollständige native Referenzübertragung nicht als
erledigt behauptet werden. Die neue strenge Quellenprüfung weist genau solche
abweichenden Commit-Provenienzen zurück. GitHub-Runnerfehler vor dem ersten
ausgeführten Schritt sind Infrastruktur-/Kontenbefunde, keine Produktprüfung.

Die lokale Ausführungsumgebung fiel während der Analyse aus und wurde neu gestartet.
Der Quellstand wurde anschließend aus den tatsächlichen Gitobjekten erneut
rekonstruiert. Vorherige flüchtige Dateien werden nicht als noch vorhandene Belege
ausgegeben; wesentliche Resultate und neu ausgeführte Regressionen werden im
Rückführungs-PR versioniert. Eine neue vollständig abgenommene signierte APK und
ein entsprechender Downloadlink sind erst nach sämtlichen verbindlichen Gates
zulässig.
