# Lokaler Cache für fünf geprüfte IMPERATHEN-APKs

Stand: 30.11.2026. `tools/ci/apk_retention.py` verwaltet einen ausdrücklich
initialisierten, ausschließlich dafür bestimmten lokalen APK-Speicher unter
Linux. Nach einer abgeschlossenen Transaktion bleiben die fünf neuesten
unterschiedlichen APK-Bytefolgen nach dem UTC-Bauzeitpunkt erhalten. Gleiche
Zeitpunkte werden deterministisch nach SHA-256 geordnet. Die Zahl ist fest fünf;
es gibt keinen Schalter zum Überspringen von Prüfungen.

## Abgrenzung zur veröffentlichten APK-Inventur

Das Schema dieses lokalen Speichers ist `imperathen.apk-local-cache/v1`.
Er verwaltet eigene verifizierte lokale Kopien und bestätigt deren Transport.
Er ist kein Veröffentlichungsinventar: `release_inventory_authority=false`,
`global_storage_limit_verified=false` und `product_release_approved=false`
bleiben verbindlich. Unterschiedliche, jeweils vollständig geprüfte IMPERATHEN-
Paket-/Signaturvarianten dürfen im Cache nebeneinander liegen. Daraus folgt keine
Update-Kompatibilität. Jede einzelne vorgegebene Signaturidentität, Dateiprüfsumme
und verpflichtende Validatorprüfung bleibt weiterhin erforderlich.

Die unabhängigen Veröffentlichungswege behalten ihre eigenen strengen Regeln:
`tools/apk_retention.py` für GitHub Releases und
`tools/ci/apk_registry_retention.py` für das feste GitLab-QA-Paket.
Dieser Cache verändert oder ersetzt keine dieser Regeln. Alte
`imperathen.apk-retention/v1`-Speicher werden ohne automatische Migration,
Bereinigung oder Löschung zurückgewiesen.

## Aufnahme in den lokalen Cache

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
Geräte, Verzeichnisse anstelle von Dateien und harte Links auf verwaltete Dateien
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
Pakete sind keine Library-Löschziele. Der separate bewachte Registry-Vertrag wird von
`tools/ci/apk_registry_retention.py` umgesetzt. Dessen Ergebnis muss unabhängig
ausgeführt und überprüft werden; dieser lokale Cache behauptet keine Registry-Rotation.

## Tatsächlich ausgeführte Regression

Aktuelle Ausführung: `python3 -B -W error::ResourceWarning tests/apk_retention_local_test.py -v`.
Die 33 lokalen Kontrollen und die 86 zusammen geprüften Registry-/Publisher-/
Release-Kontrollen sind mit exakten ausgeführten Quellhashes unter
`docs/44_integration/evidence/local_cache_convergence_20261130/` erhalten.
Das frühere `docs/engineering/evidence/apk_retention_20261130.log` bleibt ein
Originalprotokoll der damaligen Revision und wird nicht als Test dieser neuen
Quelle umgedeutet.

Der gemeinsame `verify_reports(..., signer_environment=...)`-Eingang bleibt
unverändert bis `verify_signing_identity(environment=...)` durchgereicht. Damit
verwendet der Registry-Guard weiterhin den unabhängig gepinnten JDK-Pfad und
seine explizit tokenfreie Signaturprozessumgebung.

Die Tests führen reale lokale Lese-, Schreib-, Lock-, Rename- und Löschoperationen
in eigenen temporären Verzeichnissen aus. Sie prüfen 6→5, Rückdatierung,
Duplikate, falsche APK-/Berichts-/Signatur-/Library-Identitäten, fehlende
Pflichtchecks, vollständige Readbacks, TLS-Downgrade/Teilantworten, fremde Dateien,
Symlinks/Traversal, veränderte Nachfolger und manipulierte Löschziele. Echte
Kindprozesse werden an sechs Transaktionsgrenzen mit `os._exit` beendet,
einschließlich einer nur halb geschriebenen APK; Recovery und Wiederholung
werden danach in einem neuen Prozesszustand ausgeführt.

Signaturergebnisse und Providerantworten sind in dieser isolierten Regression
explizite Test-Doubles; HTTP-Antwortbytes durchlaufen den tatsächlichen
Streaming-/Hashcode. Die Fixture-Dateien sind als synthetische Bytes markiert.
Diese Tests behaupten weder einen kryptographisch geprüften Produktbau noch
einen echten Library-Upload oder eine Geräteabnahme. Im Produktaufruf wird der
vorhandene reale `apksigner`-Prüfpfad ohne Test-Doubles verwendet.

Die tatsächlichen Kontrollen belegen die lokale Cache- und Protokollfunktion mit
den ausdrücklich genannten Test-Doubles. Sie belegen keinen ausgeführten
Publisher-Anschluss. Eine globale Fünfergrenze oder eine entfernte Löschung
bleibt ohne die getrennten echten Providerbelege offen.
