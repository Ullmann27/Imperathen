# Wiederverwendbare QA-Signatur: konkreter Umsetzungsplan

Stand: 30. November 2026. **Persistenzplan und implementierte verschlüsselte
Sicherung; keine erzeugte oder installierte Produktionsidentität.** Dieser
Audit hat keine Signierschlüssel erzeugt, keine CI-Variablen angelegt, keine
Berechtigungen geändert und keinen Build gestartet. Er ersetzt keine
Entschlüsselungsprobe und keinen tatsächlichen APK-Signaturvergleich.

## Für diesen Auftrag zulässiger QA-Weg

Die anschließende, ausschließlich lesende Suche in projektbezogenen
Drive-/Produktionsmetadaten und den aktuellen Projektpfaden fand keine
wiederverwendbare QA-Keyquelle. Umfang und Grenzen stehen in
`qa-key-metadata-search.json`; Archivinhalte wurden nicht als vollständig
untersucht ausgegeben. Der Root-Auftrag erlaubt dafür ausdrücklich den
bekannten frischen QA-Signaturweg, sofern dessen Schlüssel vor der
Tempbereinigung mit dem bestehenden CMS-Verfahren gesichert wird.

Diese Absicherung ist jetzt im Snapshot-Rezept implementiert:
`tools/ci/qa_signing_backup.py` erzeugt selbst keinen Schlüssel. Es prüft und
verschlüsselt den bereits vorhandenen isolierten QA-Keystore gegen den festen
Projektempfänger, bindet den öffentlichen Signer und das verschlüsselte Bundle
an den Quellcommit und prüft das authentifizierte AES-256-GCM-CMS-Format.
`cloud_workflow.verify_candidate()` verlangt denselben Signer in der tatsächlich
verifizierten APK. `canonical_source.collect_diagnostics()` bewahrt genau
dieses geprüfte Bundle; sonstige CMS-/Keystore-Dateien bleiben ausgeschlossen.
Die vorbereitete isolierte Controllerdatei behält das Bundle zusätzlich im
Jobcache; Belegartefakte sind für 30 Tage vorgesehen.

Dies löst den Verlust vor Tempcleanup. Es ist noch keine Einrichtung eines
dauerhaften CI-Geheimnisspeichers und kein Nachweis, dass der externe private
Recovery-Schlüssel verfügbar ist. Der langfristige Wiederverwendungsplan
unten bleibt deshalb offen. Keine Updatekompatibilität zur alten `.4` wird
daraus abgeleitet.

## Gesicherter Ausgangspunkt

Der bekannte QA-Kandidat `0.8.0-cloud-20261130.4` trägt den öffentlichen
Zertifikats-SHA-256
`bba738f28288ac4335f922e9e52f928b516478721fc74ff9a4c1068015f3e659`.
Das benutzte Snapshot-Rezept erzeugte den privaten Keystore bedingungslos in
`RUNNER_TEMP`; der Workflow-Executor entfernt dieses temporäre Verzeichnis
vor der Registry-Publikation. Der untersuchte Controllercache enthält nur
Kandidatendateien und Belege. Der Job-Artefaktupload scheiterte mit HTTP 413.
In diesem nachgewiesenen Produktionsweg ist kein privater `.4`-Keystore
erhalten. Eine unbekannte externe Sicherung kann dieser Audit nicht
ausschließen; es wurde keine solche Sicherung nachgewiesen.

Eine neue QA-Identität ist deshalb nicht als kompatibles Update zu `.4`
auszugeben. Die bestehende reguläre Produktionsidentität und ihre
`IMPERATHEN_UPDATE_*`-Variablen bleiben unangetastet.

## Dauerhafte Ablage und einmalige Einrichtung

Die neue QA-Identität gehört ausschließlich zu GitLab-Projekt `89577832`,
`Ullmann27/Imperathen`. Erst den tatsächlichen sicheren Schreibzugang und die
Wiederherstellbarkeit herstellen, dann den eigenen QA-Keystore einmalig
erzeugen beziehungsweise einen bereits passenden eigenen QA-Keystore
übernehmen. Kein Schlüssel anderer Projekte und kein stiller neuer Schlüssel
bei einem später fehlgeschlagenen oder unvollständigen Abruf.

Vorgesehene separate Projektvariablen:

| Name | Inhalt | Behandlung |
| --- | --- | --- |
| `IMPERATHEN_QA_KEYSTORE_B64` | Einzeilige Base64-Kodierung des privaten Keystores | Maskiert und verborgen bei Anlage; Expansion aus; nur für geprüfte QA-Produktion |
| `IMPERATHEN_QA_KEY_PASSWORD` | Zufälliges projektspezifisches Keystore-/Schlüsselpasswort | Maskiert und verborgen bei Anlage; Expansion aus; nie in Argumentlisten oder Belegen |
| `IMPERATHEN_QA_KEY_ALIAS` | Festgelegter Alias der QA-Identität | Öffentliche Metadaten; ausdrücklich geprüft |
| `IMPERATHEN_QA_SIGNER_SHA256` | SHA-256 des tatsächlich exportierten DER-Zertifikats | Öffentlicher Pin; bei jeder Nutzung geprüft |

Vor Anlage die vorhandenen Namen und Metadaten prüfen; keine vorhandenen
Variablen ungeprüft überschreiben. Schutz und Environment-Scope müssen zur
tatsächlich freigegebenen Controllerbranch passen. Ein geschütztes Secret
auf einem ungeschützten Produktionsref wäre nicht verfügbar; das ist kein
Grund, Schutzmechanismen pauschal abzuschalten. Der konkrete Branchzugriff
muss vor der Einrichtung nachvollziehbar festgelegt werden.

GitLab dokumentiert Maskierung, verborgene Werte, deaktivierbare Expansion
und die Beschränkung geschützter Variablen auf geschützte Refs. Verbergen
ist nur bei Neuanlage möglich. Eine Variable darf höchstens 10.000 Zeichen
umfassen; die tatsächliche Kodierung ist vor der Auswahl dieser Ablage zu
messen. Überschreitet sie die Grenze, ist ein geeigneter sicherer Dateispeicher
erforderlich. Maskierung allein ist keine Zugriffskontrolle für Jobskripte.
Quellen: [CI/CD variables](https://docs.gitlab.com/ci/variables/) und
[Project variables API](https://docs.gitlab.com/api/project_level_variables/).

## Bestehendes Recovery-Verfahren wiederverwenden

`.github/workflows/android-prototype.yml` verwendet bereits CMS mit
AES-256-GCM und `tools/android_signing_recovery_public.crt`. Der tatsächlich
geprüfte Empfängerzertifikat-SHA-256 ist
`8244758115f8c88e14acc8d4b441833aa005e924edaadbb9369b08009eabf8c2`;
Gültigkeit: 22. November 2026 bis 19. November 2036.

Die Verschlüsselung des Keystores soll dieses vorhandene Verfahren nutzen.
Zusätzlich müssen Alias, Passwort und Zertifikatspin wiederherstellbar sein:
ein verschlüsselter Keystore mit verlorenem Passwort reicht nicht aus.
Ein kleines Recovery-Paket kann Keystore und erforderliche Metadaten im
privaten temporären Bereich enthalten und anschließend vollständig als CMS
verschlüsselt werden. Nur die verschlüsselte Datei, das öffentliche
Empfängerzertifikat, das öffentliche Signaturzertifikat sowie Hash- und
Provenienzbelege dürfen in gesicherte Artefakte gelangen. Unverschlüsselte
Keystore- oder Passwortdateien bleiben außerhalb des öffentlichen Repositories.

Vor der Behauptung einer wiederherstellbaren Identität ist mit dem separat
verwahrten passenden privaten Recovery-Schlüssel eine Entschlüsselungsprobe
erforderlich. Deren Ergebnis muss denselben Keystore-Inhalt und denselben
DER-Zertifikatspin liefern. Die Verfügbarkeit dieses privaten Recovery-Schlüssels
wurde hier nicht belegt. Ein neues Empfängerzertifikat ohne sicher verwahrten
privaten Gegenpart wäre keine belastbare Reparatur.

## Änderungen am vorhandenen Ausführungsweg

1. Einen kleinen QA-Keystore-Loader im bestehenden CI-Werkzeugbereich ergänzen:
   vollständige Vierergruppe verlangen, Base64 streng dekodieren, maximale
   Größe prüfen, Datei nur unter privatem `RUNNER_TEMP` mit Modus `0600`
   schreiben, Alias und tatsächliches Zertifikat prüfen. Fehlende, teilweise
   oder widersprüchliche Eingaben müssen vor dem Export abbrechen.
2. In `.github/workflows/fold7-playable-snapshot.yml` die bedingungslose
   `keytool -genkeypair`-Stelle durch diesen Loader ersetzen. Kein
   Generierungsfallback. SDK-Vorbereitung bleibt erhalten. Der vorhandene
   Exporter erhält den geprüften Keystore und Alias; die endgültige APK muss
   erneut gegen den Pin geprüft werden.
3. `tools/ci/cloud_workflow.py` nur um die ausdrücklich geprüfte QA-Zuordnung
   im Snapshot-Rezept erweitern. Die vorhandene Ablehnung fremder bzw.
   regulärer Produktionsschlüssel in Testläufen bleibt bestehen. QA-Secrets
   nicht global in `SAFE_ENV` für beliebige Werkzeuge aufnehmen.
4. `tools/ci/canonical_source.py` nur für den passenden Snapshot-Buildmodus
   um die eng begrenzte QA-Weitergabe erweitern. Gitabfragen, normale Tests,
   visuelle Prüfungen, Registry-Publisher und Retention benötigen keinen
   privaten Signierschlüssel. Controller und Produkt müssen weiter
   bytegleiches `canonical_source.py` verwenden.
5. Die vorhandenen Workflow-Hashpins und Übersetzungsprüfungen konsistent
   aktualisieren. Änderungen durch PR, unabhängige Review und Regressionen
   absichern. Erst danach den neuen produktiven Controller festlegen.

Eine Persistenzprobe muss denselben sicheren Input in zwei getrennten
temporären Loader-Läufen nutzen und denselben Zertifikatspin bestätigen.
Negative Prüfungen benötigen mindestens: keine Eingaben, jede unvollständige
Gruppe, ungültiges Base64, falschen Alias, falschen Pin und den Versuch,
reguläre Produktionsschlüssel in die QA-Strecke einzuschleusen. Die gesamte
Testausgabe ist auf private Werte zu prüfen. Erst ein tatsächlich signierter
APK-Kandidat belegt die abschließende APK-Signatur.

## Heute tatsächlich verfügbarer Zugriff

Die verfügbaren GitLab-MCP-Funktionen bieten keine Project-Variables- oder
Secure-Files-Verwaltung. Die geprüften benannten nativen Zugangsdaten sind
nicht vorhanden. Der GitHub-Fetch-Connector verweigert Secrets-Endpunkte.
Projektmetadaten melden
`ci_pipeline_variables_minimum_override_role=no_one_allowed` und
`ci_push_repository_for_job_token_allowed=false`.

Es wurden keine Projektvariablenwerte angefordert oder ausgegeben. Ein
allgemeiner API-Aufruf zum Auflisten von Variablen wäre keine reine
Namensabfrage: die dokumentierte Antwort enthält auch Werte. Die aktuelle
Fähigkeitsgrenze darf nicht durch offengelegte Secrets, Pipelineparameter
oder abgeschaltete Projektbeschränkungen ersetzt werden. Die autorisierte
Root-Arbeit kann einen vorhandenen passenden sicheren Projektzugang nutzen;
die Einrichtung bleibt bis zur tatsächlich beobachteten Möglichkeit offen.

Beleg: `ci-secret-capability-audit.json`. Eine visuelle CI-Prüfung benötigt
keinen Signierschlüssel. Der autorisierte frische QA-Weg oben kann nach den
erforderlichen Produktgates verwendet werden; die dauerhafte CI-Persistenz
und die tatsächliche Recovery-Probe bleiben ausdrücklich getrennte offene Punkte.
