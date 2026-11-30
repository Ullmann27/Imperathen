# Fünf vollständig verifizierte IMPERATHEN-APKs

Stand: 30.11.2026. `tools/ci/apk_retention.py` verwaltet einen ausdrücklich
initialisierten, ausschließlich dafür bestimmten lokalen APK-Speicher unter
Linux. Nach einer abgeschlossenen Transaktion bleiben die fünf neuesten
unterschiedlichen APK-Bytefolgen nach dem UTC-Bauzeitpunkt erhalten. Gleiche
Zeitpunkte werden deterministisch nach SHA-256 geordnet. Die Zahl ist fest fünf;
es gibt keinen Schalter zum Überspringen von Prüfungen.

## Ein Vertrag, getrennte Provideradapter

Die gleichzeitig entwickelte GitHub-Release-Aufbewahrung wird erhalten:
[Quellstand aedf9eec9823a6acf975ba32d15e2effe4895b17](https://github.com/Ullmann27/Imperathen/commit/aedf9eec9823a6acf975ba32d15e2effe4895b17)
mit `tools/apk_retention.py`, dem bestehenden strengen Publisher und
`config/apk-retention.json`. Sie bleibt der kanonische Release-Backend
für tatsächlich freigegebene Produktfassungen. Dieses Dokument ergänzt den
lokalen Speicher-/Library-Adapter unter `tools/ci/apk_retention.py`
und den ausdrücklich gekennzeichneten Registry-Prüfbauweg.

Jeder lokale Speicher hält genau eine Paket-/Signaturkohorte; eine andere
Paketkennung oder ein anderes tatsächlich verifiziertes Zertifikat darf die
vorhandenen APKs nicht verdrängen. Ein separater Speicher für eine andere
Kohorte ist in der globalen Gesamtinventur weiterhin mitzuzählen.

Für alle Wege gilt derselbe Fünfervertrag: nur bestätigte vollständige Bytefolgen,
unveränderte Quellen-/Signaturbindung, echte Rücklese vor Verdrängung, fünf
streng neuere bestätigte Fassungen vor jeder altersbedingten Löschung und
Bewahrung unbekannter oder sachfremder Dateien. Die globale Datei-/Speicherbilanz
muss sämtliche realen Speicherorte und den historischen Altbestand einbeziehen.
Fünf lokal plus fünf Releases plus fünf Registry-Pakete sind keine belegte
globale Fünfer-Begrenzung. Ein Hash identifiziert dieselben APK-Bytes; zusätzliche
Kopien verbrauchen weiterhin Speicher und sind in der Gesamtinventur auszuweisen.

Dieser Adapter meldet deshalb `scope: managed_local_apk_store` und
`global_storage_limit_verified: false`. Er überschreibt weder die
Release-Policy noch deren Abnahmeguard. Die lokale Regression heißt nun
`tests/apk_retention_local_test.py`, damit die erhaltenen unabhängigen
Release-Protokolltests unter `tests/apk_retention_test.py` bestehen bleiben.
Der Registry-Adapter ist auf den neuen Paketnamen beschränkt und darf weder
historische Assetpakete noch Releases oder Library-Dateien löschen. Eine
systemweite Freigabe benötigt die zusammengeführte Bestands- und Löschquittung.

## Verbindlicher Auslieferungsablauf

**Bauen → vollständigen Validator und Signatur prüfen → neue Datei speichern/hochladen
→ vollständigen Download zurücklesen → lokal aufnehmen → älteste überzählige
verwaltete APK entfernen → gegebenenfalls den konkret bewachten entfernten
Dateieintrag löschen.** Ein fehlgeschlagener Bau, eine fehlgeschlagene Aufnahme
oder ein unvollständiger Download verdrängt keine vorherige APK. Die sechste APK
und ihre vollständige Provenienz werden vor einer Löschung dauerhaft geschrieben.
Bei einem Prozessabbruch dürfen deshalb vorübergehend sechs verwaltete Dateien
vorliegen; die explizite Wiederherstellung schließt die bereits bestätigte
Transaktion ab. Ein fehlgeschlagener neuer Versuch führt diese alte Löschung
nicht beiläufig aus.

Die vorhandenen Werkzeuge `tools/build_android_prototype.py`,
`tools/validate_android_apk.py` und `tools/android_signing_identity.py` bleiben
unverändert. Der vollständige Baubericht und der vollständige Validatorbericht
werden zusammen mit ihren SHA-256-Werten gespeichert. Beide müssen exakt Größe
und SHA-256 der vorliegenden APK nennen; Paket, ABI, Quellcommit und Quellfingerprint
werden geprüft. Alle als verpflichtend bezeichneten Validatorprüfungen müssen
bestanden sein; die grundlegenden Paket-/Manifest-/ZIP-/Godot-/Signaturprüfungen
dürfen nicht fehlen. Der bestehende Signaturhelfer ruft `apksigner` frisch auf und
vergleicht tatsächliche Zertifikatsfingerprints und APK-Hash mit dem Baubericht.
Eine vorhandene Zertifikat-Pin-Vorgabe bleibt verbindlich. Private Schlüssel
werden nicht gelesen, kopiert oder gelöscht.

`verified_test_snapshot_apk` ist ein gekennzeichneter Prüfbau und wird ebenso
inhaltlich/signaturbezogen verifiziert. Die Aufnahme erteilt **keine** Spiel-,
Geräte-, Plattform- oder Releasefreigabe. Der Ergebniswert
`product_release_approved` bleibt ausdrücklich `false`.

## Lokaler Aufruf und Wiederherstellung

Der übergeordnete Ordner muss vorhanden sein; der neue Speicher muss leer sein.
Alle Pfade müssen wirkliche Verzeichnisse/Dateien sein. Weder eine vorhandene
Quellablage noch ein allgemeines Downloadverzeichnis als Speicher initialisieren.

```sh
python3 tools/ci/apk_retention.py init --store "$IMPERATHEN_APK_STORE"
python3 tools/ci/apk_retention.py add \
  --store "$IMPERATHEN_APK_STORE" \
  --apk "$IMPERATHEN_APK_FILE" \
  --build-report "$IMPERATHEN_BUILD_REPORT" \
  --validation-report "$IMPERATHEN_VALIDATION_REPORT" \
  --apksigner "$IMPERATHEN_APKSIGNER" \
  --download-url "$IMPERATHEN_APK_HTTPS_URL"
python3 tools/ci/apk_retention.py status --store "$IMPERATHEN_APK_STORE"
```

`add` liest den HTTPS-Inhalt selbst vollständig bis EOF. HTTP 206, Content-Range,
HTTP-Weiterleitungen ohne TLS, andere Bytezahlen und jeder abweichende Hash werden
abgewiesen. Es gibt keinen Schalter für ungeprüfte TLS-Verbindungen. Übermittelte
URLs und vollständige Providerantworten können befristete Zugriffsinformationen
enthalten; die Laufzeitprovenienz gehört in den geschützten Artefaktspeicher,
nicht in ein öffentliches Quellrepository.

Nach einer unterbrochenen Transaktion:

```sh
python3 tools/ci/apk_retention.py recover --store "$IMPERATHEN_APK_STORE"
```

Eine unterbrochene Kopie wird verworfen; ihre kleine Quittung darf erhalten
bleiben. Derselbe Kandidat kann danach neu aufgenommen werden. Eine vollständig
verifizierte, bereits vorbereitete Kopie wird atomar aufgenommen. Vor der
Löschung werden sämtliche fünf verbleibenden APKs und ihre vollständigen
Provenienzen erneut lokal gehasht. Ein beschädigter Nachfolger blockiert die
Löschung. Die Operation ist nach einem Abbruch zwischen Rename, Ledger-Commit
und Unlink wiederholbar.

Die Umsetzung benutzt einen exklusiven Prozess-Lock, Dateideskriptoren,
`O_NOFOLLOW`, atomare Metadatenersetzung sowie `fsync` für Dateien und Verzeichnis.
Jeder Pfadbestandteil wird ohne Symlinkverfolgung geöffnet. `..`, Symlinkziele,
Geräte, FIFOs, Verzeichnisse anstelle von Dateien und harte Links auf verwaltete Dateien
werden abgewiesen. Gelöscht werden ausschließlich durch das Journal belegte
Kopierstufen und kanonische `<sha256>.apk`-Einträge dieser Projektablage.
Quellen, Ressourcen, Schlüssel, fremde APKs und kleine Provenienzberichte werden
nicht durch Dateimuster eingesammelt oder bereinigt.

Der Speicher samt Ledger und Provenienz muss über Veröffentlichungen hinweg
persistieren. In einem frischen CI-Job ist er zuerst aus dem bestehenden
verwalteten Bestand vollständig wiederherzustellen. Ein leerer temporärer
Speicher beweist keine Begrenzung historischer entfernter Dateien. Frühere
Artefakte werden nur mit vollständigen tatsächlichen Berichten, Signaturprüfung
und neuem Readback aufgenommen; unbekannte Altdateien werden nicht automatisch
gelöscht.

## Tatsächlicher Library-Readback und bewachter Löschplan

Bei einer authentifizierten Library-Rückgabe kann alternativ die tatsächlich
zurückgelieferte lokale Datei angegeben werden:

```sh
python3 tools/ci/apk_retention.py add \
  --store "$IMPERATHEN_APK_STORE" \
  --apk "$IMPERATHEN_APK_FILE" \
  --build-report "$IMPERATHEN_BUILD_REPORT" \
  --validation-report "$IMPERATHEN_VALIDATION_REPORT" \
  --apksigner "$IMPERATHEN_APKSIGNER" \
  --library-attestation "$IMPERATHEN_LIBRARY_RECEIPT" \
  --library-returned-file "$IMPERATHEN_LIBRARY_DOWNLOADED_FILE"
```

Die JSON-Quittung muss folgende tatsächliche Werte enthalten:

| Feld | Verbindlicher Inhalt |
| --- | --- |
| `schema` / `project` | `imperathen.library-readback/v1` / `IMPERATHEN` |
| `library_file_id` | Exakte stabile ID aus der authentifizierten Providerantwort |
| `apk_sha256` / `apk_size_bytes` | SHA-256 und vollständige Bytezahl der APK |
| `api_tool` | Tatsächlich ausgeführter `mcp__codex_apps__library_…`-Vorgang |
| `api_response` | Vollständiges originales JSON-Antwortobjekt mit dieser Datei-ID |
| `api_response_sha256` | Hash von `encoded(api_response)` aus diesem Modul: sortiertes JSON, UTF-8, Einrückung 2, abschließender Zeilenumbruch |
| `readback_complete` / `verified_utc` | Erst nach tatsächlicher vollständiger Rückgabe `true`; Zeitpunkt mit Zeitzone |
| `download_url` | Zusätzlich erforderlich, wenn die Quittung mit `--download-url` kombiniert wird |

Python liest jede zurückgegebene Dateibyte selbst und lehnt den ursprünglichen
Input oder einen harten Link darauf als angeblich unabhängigen Download ab.
**Die Authentizität der Provideroperation ist die Vertrauensgrenze des verbundenen
Kontos.** Das Werkzeug überprüft Antwortbindung und Dateibytes, kann aber eine von
einem Aufrufer erfundene JSON-Providerantwort nicht kryptographisch als echt
erkennen. Ein handgeschriebenes Erfolgsflag ersetzt den Originalvorgang nicht.
Jeder neue APK-Hash braucht eine neue Library-ID; alte IDs dürfen weder
überschrieben noch für neue Versionen wiederverwendet werden.

Für einen tatsächlich überzähligen Library-Eintrag enthält `remote_delete_plan`
die exakte Datei-ID, APK-SHA/Bytezahl, Provenienzhash und die fünf bestätigten
Nachfolger. Der aufrufende, authentifizierte Connector muss die Original-ID,
Projektzuordnung, vollständigen entfernten Bytes und weiterhin gespeicherten
Nachfolger frisch bestätigen. Erst dann darf er
`mcp__codex_apps__library_manage_library` mit einer einzelnen Operation
`delete` und `target.kind="file"`, `target.library_file_id=<geprüfte ID>`
ausführen. Nie nach Namen oder Verzeichnissen löschen, nie eine andere ID
substituieren, nie einen zwischenzeitlich geänderten Hash akzeptieren. Der
Originalstatus jeder Provideroperation und die nachfolgende Kontrolle bleiben
als getrennte Ausführungsquittung erhalten. Diese Quittung verhindert eine
unbegründete Wiederholung bereits bestätigter Löschvorgänge.

Das Python-Werkzeug führt keine Remote-Löschung aus und quittiert sie auch nicht.
`remote_deletion_performed_by_this_tool=false`; bei ausstehendem konkreten Plan
ist `remote_rotation_complete=false`, sonst `null` (keine Remote-Aussage).
Die Einträge im lokalen Ledger dokumentieren von Python erzeugte Aufträge,
keinen nachträglich beobachteten Connectorstatus. Der veröffentlichende Ablauf
muss beides getrennt zusammenführen. Beliebige HTTPS-Quellen und GitLab-Registry-
Pakete sind keine Library-Löschziele. Ein separater bewachter Registry-Vertrag
wird zusätzlich entwickelt; dieser Stand behauptet dort keine Rotation.

## Tatsächlich ausgeführte Regression

Ausführung: `python3 tests/apk_retention_local_test.py`. Das vollständige kleine
Originalprotokoll steht unter `docs/engineering/evidence/apk_retention_20261130.log`.
Der Protokollkopf bindet ausgeführte Quelle, Testdatei und unveränderten
Signaturhelfer durch SHA-256.

Die Tests führen reale lokale Lese-, Schreib-, Lock-, Rename- und Löschoperationen
in eigenen temporären Verzeichnissen aus. Sie prüfen 6→5, Rückdatierung,
Duplikate, falsche APK-/Berichts-/Signatur-/Library-Identitäten, fehlende
Pflichtchecks, vollständige Readbacks, TLS-Downgrade/Teilantworten, fremde Dateien, Paket-/Signaturkohorten,
FIFOs ohne blockierendes Öffnen, Symlinks/Traversal, veränderte Nachfolger und manipulierte Löschziele. Echte
Kindprozesse werden an sechs Transaktionsgrenzen mit `os._exit` beendet,
einschließlich einer nur halb geschriebenen APK; Recovery und Wiederholung
werden danach in einem neuen Prozesszustand ausgeführt.

Signaturergebnisse und Providerantworten sind in dieser isolierten Regression
explizite Test-Doubles; HTTP-Antwortbytes durchlaufen den tatsächlichen
Streaming-/Hashcode. Die Fixture-Dateien sind als synthetische Bytes markiert.
Diese Tests behaupten weder einen kryptographisch geprüften Produktbau noch
einen echten Library-Upload oder eine Geräteabnahme. Im Produktaufruf wird der
vorhandene reale `apksigner`-Prüfpfad ohne Test-Doubles verwendet.

Die drei getrennten simulierten Reviews dieses Tool-Changes: Architekturprüfung
bestätigt den Publisher-Anschluss nach dem Upload und die unveränderten
Runtime-/Signierschnittstellen; Fehlerprüfung ergänzt konkrete Abbruch-, Alias-,
ID-Wiederverwendungs- und Integritätsgegenbeispiele; Integrationsprüfung bindet
Code und Testlog und hält Remote-Ausführung/Produktabnahme getrennt. Kein neuer
Runtime-Pfad und keine Runtime-Signatur wurden für diese Retention ergänzt;
der Architekturindex wird durch diese vier Tool-/Test-/Dokumentdateien nicht
verändert. Die gemeinsame Integrationsrevision wird vom führenden PR erneut
geprüft.
