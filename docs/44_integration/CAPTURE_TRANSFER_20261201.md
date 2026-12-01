# Vollständige Evolution-Aufnahmen im kanonischen GitLab-Artefakt

Stand: 1. Dezember 2026. **41 lokale Kontrolltests bestanden, Exitcode 0.**
Der Controller bewahrt jetzt die vollständig geprüften Evolution-Aufnahmen
zusammen mit ihrem Manifest. Es wurde kein Provider angesprochen, kein
Aufnahmelauf gestartet und keine APK gebaut oder veröffentlicht.

## Belegter Fehler

`tools/ci/canonical_source.py::collect_diagnostics()` sammelte bisher nur
JSON, Text, Logs, TSV, PNG, WebP und Prüfsummendateien. Der neue Aufnahmeweg
erzeugt außerdem fünf `capture.mp4` und die JPEG-Bilder der drei
Motionfamilien unter `artifacts/test-snapshot/evolution-capture/`.
Diese Dateien wären als nicht unterstützte Diagnoseformate ausgelassen
worden. Die GitLab-Konfiguration übernimmt die kanonischen Ausgabeordner,
nicht den vollständigen temporären Produktcheckout. Das ausgelieferte
Manifest hätte daher auf fehlende Mediendateien verwiesen.

## Korrektur und Grenzen

Der vorhandene vollständige `validate_capture()`-Prüfer wird bei einem als
abgeschlossen gemeldeten Manifest erneut aufgerufen. Er prüft die tatsächliche
Quellbindung, Runtimebelege, Bildfolgen und dekodierten Videos. Erst danach
nimmt der Sammler zusätzliche MP4-/JPEG-Dateien ausschließlich aus der
Manifestliste unter dem festen Evolution-Aufnahmeordner an. Es gibt keine
globale Freigabe dieser Dateiendungen.

Jede übernommene Datei wird weiterhin mit dem bestehenden Kopierweg übertragen
und vollständig über SHA-256 zurückgelesen. Für Aufnahmebytes kommen die
Prüfung gegen Manifestgröße und Manifesthash sowie der vollständige Vergleich
der übernommenen Dateiliste hinzu. Auch das Manifest selbst wird gebunden.
Absolute, nicht kanonische oder aus dem Verzeichnis führende Pfade,
Symlinks und nicht unterstützte Dateitypen wie Schlüsseldateien werden
abgewiesen. Ungebundene zusätzliche MP4-/JPEG-Dateien werden ausgelassen.

Fehlt die Aufnahme, ist sie unvollständig oder lehnt ihr bestehender Prüfer
sie ab, bleiben normale Fehlerprotokolle weiterhin übernehmbar. Der
Diagnosebericht nennt dann `not_available`, `incomplete` oder `rejected`.
Ein Kandidatenlauf verlangt vor der Veröffentlichung ausdrücklich
`copied_and_verified`; andernfalls werden weder Publikation noch
Registry-Retention aufgerufen. Eine Aufnahme bleibt `captured_unreviewed`
und erhält keine visuelle Freigabe.

## Tatsächlich ausgeführte Regressionen

```sh
python3 -B -m unittest discover -s tests -p canonical_source_test.py -v
```

Die Suite umfasst 41 Tests, darunter elf neue Fälle. Die neuen
Transferprüfungen kopieren tatsächliche lokale Dateibytes und lesen sie
zurück. Die Medienbytes sind ausdrücklich synthetische Transferfixtures;
der native Captureprüfer ist in diesen Tests kontrolliert ersetzt. Diese
Tests behaupten keine Godot-, Renderer-, Video-, APK- oder Serverabnahme.

- Vollständige Übernahme aller fünf Video- und drei beispielhaften
  JPEG-Framepfade einschließlich PNG, Logs, Quittung und Manifest.
- Keine globale Übernahme fremder MP4-Dateien; Ausschluss ungebundener JPEGs.
- Erhalt von Fehlerlogs bei fehlendem Manifest, unvollständiger Aufnahme,
  zurückgewiesener nativer Quittung und fehlendem gebundenem Video.
- Zurückweisung von Symlinks, Pfadausbrüchen und privaten Dateitypen.
- Erkennung geänderter Quellmedien nach Prüfung und korrumpierter Zielbytes.
- Tatsächlicher Controllerabbruch vor Publikation/Retention bei jedem
  unvollständigen Aufnahmestatus.

Der erste Lauf erreichte die neue korrekte frühe Controllersperre. Drei
Unterfälle scheiterten danach an einer älteren Testhelper-Annahme, nach der
Retention immer aufgerufen werden müsse. Der Helper unterscheidet jetzt
frühe Ablehnung und bisherigen Erfolgsweg: Bei Ablehnung wird explizit kein
Retentionaufruf zugelassen; die bisherigen Erfolgsprüfungen bleiben erhalten.
Der zweite vollständige Lauf bestand mit 41 Tests und null Fehlern in
0,657 Sekunden gemeldeter Testzeit. Beide Originallogs und die jeweils
unveränderten Quellhashes stehen unter
`evidence/capture_transfer_20261201/`. `SHA256SUMS.txt` bindet diese Belege
und den vorliegenden Bericht. Das erste Originallog liegt verlustfrei als
`canonical-source-test-attempt1.log.gz` vor; die Laufquittung enthält Größe
und SHA-256 seiner vollständig zurückgelesenen unkomprimierten Bytes.

## Noch nicht vollzogener Produktionsschritt

Die vorhandene Controller-/Produkt-Bytegleichheit in `execute()` bleibt
verbindlich: Vor einem späteren echten GitLab-Lauf muss dieser konkrete
Controllerstand regulär auf den bereits autorisierten Controllerzweig
übernommen werden. Diese Synchronisierung wurde hier **nicht** ausgeführt.
Der Hauptbearbeiter meldete für den aktuellen GitLab-Zugang HTTP 403,
`Your account has been blocked`; diese Teilaufgabe hat den Zugang nicht
erneut geprüft. Lokaler Kopier-Readback ist kein GitLab-Upload- oder
Download-Readback. Die tatsächliche externe Abrufbarkeit bleibt bis zum
entsprechenden erfolgreichen Providerlauf und vollständigen Rücklesen offen.

Der bereits bekannte globale APK-Ausschluss im vollständigen Releasezweig
ist nicht Gegenstand dieser engen Medienkorrektur. Release-, Signatur-,
Kosten-, Quell- und Gerätegates bleiben bestehen.
