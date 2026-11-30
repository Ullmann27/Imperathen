# Exaktes Quellpaket und Git-Patch

`package_source_delta.py` erstellt ein überprüftes Quellpaket aus zwei vorhandenen Git-Commits. Die Quelle ist immer der bestätigte Commitinhalt. Nicht gespeicherte Änderungen und unversionierte Dateien werden weder übernommen noch verändert. 3D-Binärdateien werden als eigene geprüfte Asset-Pakete ausgeliefert.

```sh
python3 tools/integration/package_source_delta.py \
  --repo /absolute/Imperathen \
  --base f1c8bff0f3c821a9c0c3f461efa5289e6a6a3f01 \
  --head CONFIRMED_COMMIT_SHA \
  --output /absolute/new-delivery-directory
```

`CONFIRMED_COMMIT_SHA` ist durch die tatsächliche gewünschte Commit-ID zu ersetzen. Das Ausgabeziel muss neu sein. Ein vorhandener Ausgabeordner wird abgewiesen und vollständig erhalten.

## Inhalt

- ZIP mit geänderten oder hinzugefügten Quelltexten unter ihren exakten Repositorypfaden.
- `_PACKAGE_MANIFEST.json` mit Basis-, Ziel- und Baum-IDs, Dateimodi, Git-Blob-IDs, SHA256 und Löschungen.
- `_AETERNA_SOURCE.patch` mit dem exakten vollständigen Commitdelta; derselbe Patch liegt zusätzlich außerhalb des ZIPs vor.
- `SHA256SUMS.txt` für sämtliche übrigen ZIP-Mitglieder.
- `PACKAGE_RECEIPT.json` mit ZIP-/Patch-Prüfsummen und den tatsächlichen Integritätsnachweisen.

Gelöschte Dateien werden im Manifest und Patch aufgeführt. Sie werden nicht als leere Ersatzdateien in das ZIP geschrieben. Das Archiv enthält ausschließlich die freigegebenen Textdateitypen. Symlinks, andere Objekttypen, ungültiges UTF-8 und NUL-Daten werden vor Erzeugen der Lieferung zurückgewiesen. Diese Prüfung gilt sowohl für die alte als auch für die neue Commitseite, damit auch der Patch keine alten Binärdaten einschleusen kann.

## Tatsächliche Verifikation

Ein separater temporärer Git-Index wird aus der Basis befüllt. Der erzeugte Patch muss zunächst `git apply --check --cached` bestehen und nach Anwendung exakt den Zielbaum erzeugen. Branch, normale Indexdatei und Arbeitsdateien bleiben unverändert. Danach werden ZIP-CRC, Dateimenge und jedes gespeicherte Byte gegen die zuvor gelesenen Commit-Blobs geprüft. Auf einen Fehler folgt ein ausdrücklich gekennzeichnetes `FAILED.json`; daraus wird kein bestandenes Paket abgeleitet.

Das ist eine Integritätsprüfung der Lieferung. Die technische und visuelle Freigabe der enthaltenen Änderungen steht in `docs/44_integration/SESSION_HANDOFF.md`, den Engine-Berichten und dem Asset-Freigaberegister. Das Vorhandensein eines ZIPs ersetzt diese Freigaben nicht.

Der Patch gehört ausschließlich zu seiner im Manifest benannten Basis. Vor einer Übernahme in einen anderen Arbeitsstand ist dessen tatsächlicher Git-Kontext zu prüfen. Der vorhandene Entwurfs-PR enthält dieselben Quelländerungen mit ihrer regulären Review-Historie.

Die acht Regressionen unter `tests/test_package_source_delta.py` benutzen echte isolierte Git-Repositories und ZIP-Dateien. Sie prüfen unter anderem unveränderte nicht gespeicherte Benutzerarbeit, Dateimodi, Löschungen, vorhandene Ausgabeordner, Symlinks sowie neue, gelöschte und ersetzte Binärdaten.
