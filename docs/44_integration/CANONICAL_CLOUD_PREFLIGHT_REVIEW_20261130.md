# Vorabprüfung des kanonischen Cloud-Baus – 30.11.2026

## Ergebnis und Reichweite

Die lesende Prüfung der unten gebundenen Dateien ergab keinen zusätzlichen belegten Ausführungsblocker für den ergänzenden GitLab-QA-Bau. Geprüft wurden Quellauflösung, das feste Rezept, Prozessumgebungen, Signaturwerkzeuge, Registry-Veröffentlichung und die Aufbewahrungsreihenfolge. Es wurden keine neuen Testläufe, Engineprozesse, APK-Downloads oder Buildjobs gestartet und keine Laufzeit-, Controller- oder Berechtigungsdateien geändert.

Dies ist eine Codeprüfung des konkret genannten Arbeitsbaumstands, keine Cloud-, APK-, Produkt- oder Geräteabnahme. Der eigentliche neue Job muss seine Berechtigungen, Eingänge und Ergebnisse selbst belegen. Der vollständige maschinenlesbare Bericht liegt unter [canonical_cloud_review.json](evidence/cloud_consolidation_20261130/canonical_cloud_review.json).

## Gebundene Quellen

| Datei | SHA-256 |
|---|---|
| `tools/ci/canonical_source.py` | `72c92c52138d9fc781fbafaf7d555cf2034208c574ef1de7483f78f77243c402` |
| `tools/ci/cloud_workflow.py` | `ba301b81cc720f0eae85e3b87d403a71391c389ebec56c6276e81c7d82c65fc4` |
| `tools/ci/gitlab_candidate_package.py` | `7133c0f2f0fa055cc4a471ebd4ebc06eeec1fd39f161e43aac63643dd324228e` |
| `tools/ci/apk_registry_retention.py` | `0923c92fbde9a604e9e2474e61884ab9345d17a207b9a0778177b5d16b72ff50` |
| `tools/ci/apk_retention.py` | `158f8e10373abaa1a20ee001fe2b60e3a8678a6df174b8e0e2eb57a00e39e471` |
| `.gitlab/ci/canonical-source.yml` | `e529f69166c639152e1557138133dc514f7638d881eb8f793aa34c9a7c09a439` |

Der tatsächliche Workflow `.github/workflows/fold7-playable-snapshot.yml` hat SHA-256 `646cb5b83d9da89614778fa6c123ef079ceb104094cb3909ecd3dbfede4828c6`. Seine 30 Schritte und das ursprüngliche Zweistundenlimit sind ausdrücklich behandelt. Der GitLab-Job hat zusätzlich Zeit für Vorbereitung, unabhängige Nachprüfungen und Übertragung.

## Konkrete Prüfungen

- **Quellen und Rezept:** Frischer GitHub-Checkout, Commit/Tree, tatsächliche versionierte Dateibytes und Controller-Werkzeuge werden verglichen. Der Rezept-Hash muss exakt passen. Ein während des Baus vorgerückter kanonischer Zweig verhindert die Veröffentlichung dieser alten Revision.
- **Tokenabgrenzung:** Produkt-Shellschritte erhalten eine explizite Umgebungs-Positivliste. Repository-Token und beliebige Tokenaliase werden nicht übernommen. Die beiden historischen GitHub-Token-Eingänge sind durch die bereits geprüften, gepinnten Eingangsadapter ersetzt. Die Veröffentlichung und die Retentionsprüfung erhalten den Jobtoken direkt im Controllerprozess.
- **JDK und Signatur:** Der Bau setzt beide Java-Variablen auf das tatsächlich geprüfte JDK. Auch der frische Signaturnachtest erhält dieses JDK über `signer_environment`; der Wert erreicht `verify_signing_identity(environment=...)`. Die zuvor gefundene Abhängigkeit vom falschen globalen Java-Pfad ist in diesem Aufrufpfad behoben.
- **GitLab-Metadaten:** `GET /job` und die verwendeten Packages-API-Endpunkte entsprechen der aktuellen offiziellen Schnittstelle. Die Zuordnung nutzt die paketbezogene Pipeline-API und deren tatsächliche Projekt-/Commit-Felder. Der neue Preflight prüft Leserechte vor dem teuren Bau; Upload- und Löschrechte werden damit nicht vorgetäuscht.
- **Veröffentlichung und Rotation:** Erst vollständige Payload-Downloads, dann das Abschlussmanifest und seine Zuordnung zu konkreten Paket-/Datei-IDs. Vor Entfernung alter Pakete werden APK und Berichte erneut vollständig gelesen und die echte APK-Signatur geprüft. Fünf streng neuere bestätigte Fassungen müssen verbleiben; fehlende Berechtigung, veränderte Bytes oder unvollständiger Nachweis ergeben einen blockierten Status.
- **Behauptete Freigabe:** Eigene QA-Paketkennung, keine Gesamtfreigabe, keine identische plattformübergreifende Abnahme und kein Geräteergebnis. Die Registry erklärt nur ihren verwalteten Namensraum. Der historische GitHub-Bestand bleibt Teil der noch offenen globalen Fünfermigration.

## Dokumentierte API-Grundlage

Die aktuelle [GitLab-Jobtoken-Dokumentation](https://docs.gitlab.com/ci/jobs/ci_job_token/) nennt die zulässigen Endpointgruppen. Die [Jobs API](https://docs.gitlab.com/api/jobs/) dokumentiert den tatsächlichen Jobabruf mit Jobtoken. Die [Packages API](https://docs.gitlab.com/api/packages/) dokumentiert paginierte Paket-/Dateimetadaten, SHA-256, paketbezogene Pipelinezuordnung und Entfernung. Projektbezogene Einschränkungen bleiben erst durch reale Antworten im neuen Job nachgewiesen.

## Offene Nachweise und parallele Änderung

Der reale GitLab-Bau, neue APK-Bytes, Signatur, Upload und kompletter Download müssen noch ausgeführt werden. Die ursprüngliche vollständige Dual-Plattform-Abnahme und tatsächliche Android-Geräteprüfungen werden durch diesen Bericht nicht ersetzt.

Der lokale Cache-Helfer wird gesondert mit seiner älteren ausdrücklichen Cache-Rolle zusammengeführt; die Weiterleitung von `signer_environment` bleibt erforderlich. Dieser Bericht bindet ausschließlich den oben genannten Helper-Hash und behauptet keine Prüfung späterer ungesehener Bytes.
