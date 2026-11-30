# Verbindlicher Entwicklungsstandard: GitHub und GitLab

Gültig ab 30.11.2026 für dieses Spieleprojekt und seine bestehenden Entwicklungszweige.
Die tatsächlichen Repository-Zuordnungen stehen in `config/dual-platform.json`.

## Zehn verbindliche Regeln

1. **GitHub führt den Quellstand.** Entwicklung, fachliche Integration und nachvollziehbare Pull Requests erfolgen dort. GitLab ist eine unabhängige zweite Build- und Qualitätsinstanz. Ein Plattformname garantiert keine bessere Fehlererkennung; entscheidend sind die tatsächlich ausgeführten Prüfungen.
2. **Vor jeder Integration neu inventarisieren.** Alle aktuellen Branches, ihre vollständigen Commit-Hashes, den gemeinsamen Ausgangsstand und bereits laufende Prüfungen auf beiden Plattformen lesen. Eigene GitLab-Reparaturen und fremde uncommittete Änderungen zuerst erhalten.
3. **Verlustfrei übertragen.** Fehlende relevante Branches und Objekte übertragen. Bestehende Zweige nur bei nachgewiesenem Fast-Forward aktualisieren. Divergierende Arbeiten auf isolierten Integrationszweigen zusammenführen. Kein Force-Push, keine Branchlöschung, keine Überschreibung neuerer Änderungen und keine eigenmächtige Änderung von Sichtbarkeit, Berechtigungen, Signierschlüsseln oder Tarifen.
4. **Commit und Inhalt gemeinsam nachweisen.** Für die gemeinsame Abnahmerevision müssen vollständiger Commit-SHA, Root-Tree-SHA und Dateibaum übereinstimmen. Dateimodi, Symlinks und Gitlinks gehören zum Vergleich. Ein Archiv mit ähnlichen Dateien, ein erfolgreicher Importstatus oder derselbe Branchname ersetzen diesen Nachweis nicht. Bei Migrationen mit neuer Historie den Inhaltsabgleich getrennt dokumentieren und anschließend die kanonischen GitHub-Objekte übernehmen.
5. **Alle benötigten Eingänge prüfen.** Quellcode, Szenen, Modelle, Texturen, Animationen, Audio, LFS-Objekte, rekursive Submodule, externe Pakete, Engine-/Export-Templates und Build-Abhängigkeiten vollständig materialisieren. Vorhandene Pins, Bytezahlen und SHA-256-Prüfungen beibehalten. Ein LFS-Zeiger ist kein Modell, ein Paketarchiv ist noch kein nachgewiesener Laufzeitanschluss.
6. **Ursachen reparieren und Gates erhalten.** Originalprotokolle lesen, Fehler reproduzieren und die Ursache beheben. Keine Tests löschen, fehlschlagende Pflichtprüfungen überspringen oder Messgrenzen lockern, um einen grünen Status zu erhalten. Korrekturen an einer nachweislich falschen Messfixture brauchen einen getrennten Beleg; Produktqualität bleibt unverändert gefordert.
7. **GitLab-Reparaturen zurückführen.** Bestätigte Korrekturen über einen klar abgegrenzten GitHub-Pull-Request mit GitLab-Ausgangsrevision, Ursache, Diff und Originalnachweisen zurückbringen. Danach die gemeinsame Revision erneut auf beiden Plattformen prüfen. Keine dauerhafte nur auf GitLab existierende Produktarchitektur.
8. **Nur frische Ergebnisse derselben Revision zählen.** Jeder Nachweis nennt Repository, Commit, Tree, Pipeline-/Run-ID, tatsächliche Schritte und Resultate. Alte grüne Läufe, übersprungene Jobs, Runner-Startfehler und erfolgreiche reine Metadatenprüfungen sind keine neue Spiel- oder APK-Abnahme.
9. **Die APK gesondert abnehmen.** Bestehende native, visuelle, Lern-, Bewegungs-, Audio-, Paket-, Identitäts-, Signatur-, Backup-/Update- und Android-Gates erhalten. APK-Inhalt und eingebetteten nativen Pin prüfen; Version, Paketname, Zertifikatsfingerprint, Dateigröße und SHA-256 dokumentieren. Private Schlüssel bleiben außerhalb des Repositorys. Eine tatsächlich gebaute APK darf nur unter ihren belegten Freigaben angeboten werden.
10. **Ehrlich abschließen.** Übertragene Inhalte, erhaltene Reparaturen, Plattformunterschiede, finale Hashes, tatsächlich ausgeführte Tests, reale Downloadlinks und offene Geräteprüfungen nennen. Die physische ARM64-/Fold7-/Thermik-/Touch-/Audioabnahme bleibt getrennt von Desktop und Emulator. Keine weitergehende Abnahme behaupten.

## Drei unterschiedliche Fehlerklassen

| Klasse | Beispiel | Zulässige Folgerung |
|---|---|---|
| Produktfehler | falsche Bewegung, fehlendes Modell, kaputter Save, Audioabsturz | Ursache im Produkt oder einem nachweislich falschen Testaufbau reparieren und die relevanten bestehenden Gates erneut ausführen |
| Infrastrukturfehler | Runner startet nicht, Zeit-/Speicherlimit, Download vor Testbeginn fehlgeschlagen | Kein Produkt-Testergebnis; unveränderte Quelle sichern, Infrastrukturursache belegen und über einen vorhandenen autorisierten Ausführungsweg prüfen |
| Berechtigungs-/Kontenfehler | HTTP 403, gesperrter Runner, fehlende Freigabe | Betroffene Aktion und tatsächlichen Blocker nennen; keine Tokens, Rechte, Konten oder Abrechnungsgrenzen eigenmächtig verändern |

## Ausführbare Quellenprüfung

`tools/ci/source_parity.py` arbeitet lesend. Es prüft den Checkout gegen einen
vollständigen erwarteten GitHub-Commit und dessen Root-Tree. Mit `--verify-github`
wird die Commit-/Tree-Zuordnung unabhängig von der öffentlichen GitHub-API gelesen.
Unverifizierte lokale Aufzeichnungen können keine plattformübergreifende
Gleichheitsprüfung bestehen.

Die GitHub-Datei `.github/workflows/dual-platform-provenance.yml` führt die
Negativtests und eine bewusst begrenzte Prüfung mit `--metadata-only` aus.
Das Artefakt trägt `scope: git_source_metadata`, `game_tests_accepted: false`
und `apk_accepted: false`. Es belegt keine heruntergeladenen LFS- oder
externen Modellbytes und ersetzt keinen bestehenden Buildjob.

Die Datei `.gitlab/ci/dual-platform-provenance.yml` ist ein ergänzender
`.pre`-Job für die vorhandene GitLab-Pipeline. Den Include in der bestehenden
GitLab-Konfiguration ergänzen und deren Workflow-Regeln, Jobs und Abhängigkeiten
erhalten. Falls die führende GitHub-Revision noch keine GitLab-Konfiguration
besitzt, zuerst die vorhandene GitLab-CI über den Rückführungs-PR bewahren;
keine allein grün werdende Ersatzpipeline einsetzen. Der Include allein
ändert keine DAG-Abhängigkeiten bereits bestehender Jobs mit `needs`.
Die verantwortliche Integrationsänderung bindet die Prüfung ausdrücklich an die
vorhandenen nachgelagerten Build-/Freigabejobs.

Die Prüfung auf GitLab erwartet, dass `CI_COMMIT_SHA` als derselbe kanonische
Commit auf GitHub existiert. Ein noch nicht zurückgeführter GitLab-Migrations-
oder Reparaturcommit fällt deshalb durch den Quellenvergleich. Diesen Fehler
durch korrekte Synchronisierung beheben, nicht durch einen anderen Soll-Hash.

## Vollständig materialisierte Build-Eingänge

Vor der gemeinsamen Build-Abnahme den Prüfer **ohne** `--metadata-only`
ausführen. Zusätzlich `--resources` mit einer vom bestehenden Materialisierer
erzeugten JSON-Quittung übergeben. Die Quittung muss enthalten:

- `schema_version: 1`, `source_commit` und `source_tree` der tatsächlich geprüften Revision.
- `coverage: all_build_required_external_inputs`.
- `files`: alle benötigten externen Eingänge mit kanonischem relativem `path`,
  vollständigem `sha256` und exakter `bytes`-Zahl.
- Nur wenn tatsächlich keine externen Eingänge existieren:
  eine leere Dateiliste und ausdrücklich `no_external_inputs: true`.

Die Vollständigkeit dieser Liste bleibt an den vorhandenen Ressourceninventaren,
Lockdateien und Paket-/Laufzeittests zu prüfen. Der Quellenprüfer kann nicht
unbekannte Laufzeitabhängigkeiten aus einer unvollständigen Liste erschließen.
Er liest jede deklarierte Datei vollständig zurück, lehnt fehlende, abweichende,
doppelte und aus dem Checkout herausführende Pfade ab und prüft zusätzlich
sämtliche materialisierten Gitblobs, LFS-Nutzdaten und rekursiven Submodule.

Die GitHub-Quittung wird in der GitLab-Ausführung mit `--compare` eingelesen.
Nur gleiche Commit-/Tree-Identität, Dateibauminventur, Abhängigkeitseingänge und
tatsächliche Ressourcen-, LFS- und Submodulwerte ergeben einen erfolgreichen
Vergleich. Reine Metadatenquittungen werden für diese vollständige Prüfung
abgewiesen. Die eigentlichen Spiel-, Signatur- und Gerätegates bleiben darüber
hinaus erforderlich.

## Bestehende projektspezifische Verträge

Aktive Entwicklungszweige, gemeinsame Flutter-/Godot-Pins, Engineversionen,
Produktionsmodelle, Spielstände, Paketidentität und vorhandene Signierung werden
durch diesen Standard nicht verändert. Leitdateien wie `AGENTS.md`,
`CODEX_START.md`, `CLAUDE.md` und aktuelle Übergaben bleiben für ihre jeweiligen
fachlichen Inhalte maßgeblich. Für Plattformführung, Übertragung und belegte
Abnahme gilt die vorliegende Ergänzung. Änderungen nach `main` und eine
Veröffentlichung erfolgen nur innerhalb des tatsächlich erteilten Auftrags.


## Konsolidierung paralleler Arbeiten am 30.11.2026

Die bestehenden Regeln in `docs/DUAL_PLATFORM_RELEASE_STANDARD.md` und der Vertrag
`game.dual-ci-provenance/v1` bleiben erhalten. Der parallele Quellenprüfer
`tools/ci/source_identity.mjs` und seine echten Git-Regressionen werden ebenfalls
übernommen. `source_parity.py` ergänzt dessen Byteinventur um den unabhängigen
GitHub-Commit-/Tree-Readback, quellgebundene externe Ressourcen und den Vergleich
zweier Providerquittungen. Keiner der beiden Quellnachweise ersetzt die bestehende
Produktabnahme. Die ursprünglichen Governance-Zweige werden nicht gelöscht.
