# Fabrica R4: verbindliche Bau- und Ressourcenanbindung

Basis: `033c143c7049b450bca1e0bc9fd2b57e933f9353`. Der neue Quellstand
bindet die tatsächlichen R4-Originale an den bestehenden Workplace-Bau. Er ist
keine APK-, Sicht- oder Nullstandfreigabe. Die laufenden Prüfungen der Basis
wurden dafür nicht verändert.

## Tatsächlich angebundene Inhalte

Das Hauptmodell hat 26.173.932 Bytes und SHA-256
`3f0693b5186000fc8c326d830f0150415cb83900d537e243ac27a12358188c31`.
Der vorhandene Katalog verwendet jetzt diesen Hash. Gebäude-ID, Weltposition,
82 Meshes, 67.267 Dreiecke, Zugänge, Arbeitsorte, statische Kollisionsautorität,
Qualitätsprofile und WorldModel bleiben erhalten. Die enthaltene vollständige
Werkstatteinrichtung gehört bereits zur Hauptgeometrie.

Neun separate Originalressourcen kommen hinzu: acht Werkzeuge mit ihren
Griffmarkern und der animierte Doppelblasebalg. Die zehn GLBs ergeben zusammen
50.452.264 Bytes. Die unveränderten Originalbytes liegen in 29 versionierten
Teilen unter `production_payloads/fabrica_r4/`; das Runtime-Manifest bindet jede
Größe, Reihenfolge, Teilprüfsumme und Gesamtprüfsumme. Das ursprüngliche Blend-
und Produktionsarchiv bleibt Herkunftsquelle und wird nicht ersetzt.

Die Teile wurden auf GitHub unter
`bed753e3b6ae52bc378d5979030c9075210d9f2b` gespeichert und anschließend vollständig
über commitgebundene Rohdatei-URLs zurückgelesen. Alle 29 Gitblob-IDs, SHA-256-
Werte und Größen sowie alle zehn zusammengesetzten Originale stimmen überein.
Der Originalbeleg steht in `evidence/fabrica_r4_runtime_20261130/remote-payload-byte-readback.json`.

## Ausführbarer Anschluss

`stage_nullstand_build_inputs.py` rekonstruiert R4 aus dem aktuellen Checkout.
Es prüft alle Teile, alle vollständigen Originale und sämtliche vorhandenen
Zieldateien, bevor es eine fehlende Datei anlegt. Ein vorhandenes R3 wird
abgewiesen und erhalten. Das ältere GitHub-Artefakt bleibt ausschließlich die
Quelle der unveränderten Taberna; dessen frühere Fabrica kann R4 nicht ersetzen.
Der GitLab-/lokale Adapter verwendet denselben R4-Materialisierer und behält
seinen bisherigen, exakt gepinnten öffentlichen Taberna-Eingang.

Der vorhandene native Workplace-Baker prüft zusätzlich die neun tatsächlichen
Godot-Importe: Meshes, Flächen, Dreiecke, eindeutige Griffmarker und den benannten
Pumpclip. Seine Abschlussquittung enthält diese Ergebnisse und den Hash des
R4-Manifests. Eine fehlende Ressource verhindert einen erfolgreichen Bake.
Die nachfolgende Python-Prüfung kontrolliert diese Quittung gegen den aktuellen
Quellbestand. Der neue fokussierte Godot-Test ist im bestehenden vollständigen
Prototyp-Prüfer registriert.

Der APK-Prüfer fordert das Manifest und alle neun wiederverwendbaren Ressourcen.
Direkte GLB-Dateien müssen den exakten Originalhash besitzen. Kompilierte
Importe werden an die aktuelle native `.import`-Zuordnung, ihre tatsächliche
`.scn`-Datei, SHA-256 und die von Godot erzeugten Quell-/Ziel-Frischestempel
gebunden. Die Stempel sind eine zusätzliche Frischeprüfung, kein Ersatz für
SHA-256. Ohne verfügbare Importidentität bleibt die Herkunftsprüfung
`incomplete`. Ein gleichzeitig mitgeliefertes korrektes Roh-GLB kann einen
beschädigten aktiven Import nicht verdecken.

Diese Änderung stellt die Standalone-Animation bereit und prüft sie. Der
vorhandene Workplace-Manager verwendet in diesem Commit noch die statische
Blasebalg-Geometrie des Hauptgebäudes. Eine sichtbare, laufende Pumpbewegung in
der Spielwelt oder neue Werkzeuginteraktionen werden hier nicht behauptet.

## Tatsächliche Prüfungen und offene native Abnahme

Die ursprünglichen Originaldateien wurden vollständig wieder gelesen; alle elf
Staging-Eingänge einschließlich Taberna stimmen. Die Android-Vertragsprüfungen
enthalten die neuen negativen Fälle für Teilverlust, falsche Reihenfolge,
beschädigte Bytes, Vorgängerbestand, fehlende Einzelwerkzeuge, Symlinks,
Dateien anstelle von Zielordnern sowie fehlerhafte APK-Importidentitäten. Die
endgültigen Testzahlen und Befehle stehen im begleitenden Prüfbeleg.

Beide neuen beziehungsweise erweiterten GDScript-Prüfprogramme wurden mit der
tatsächlich installierten Godot-Version `4.7.2.stable.official.ed1daf0bf`
erfolgreich kompiliert (`--check-only`, Exit 0). Das bestätigt die Syntax und
referenzierten Skriptverträge, keine ausgeführte Gebäudelaufzeit.

Mehrere lokale Importversuche endeten mit SIGKILL (`-9`). Nach dem belegten
Freimachen eigener temporärer Kopien und seriellen Importen bestanden sechs
frische Originalimporte. Der nächste Prozess wurde bei 664.844 KiB gemessenem
RSS und ungefähr 1,18 GB gemeldetem verfügbarem Hostspeicher beendet. Es gab
keinen durch den Prüfcontroller ausgelösten Timeout; die genaue Instanz, die
das Signal sandte, ist nicht nachgewiesen. Alle fehlgeschlagenen Logs bleiben
erhalten. Aus diesen Abbrüchen wird kein Produktfehler abgeleitet.

An sechs vollständig erzeugten Importen wurden die tatsächlichen Godot-
Frischestempel gegen die Original- und `.scn`-Bytes bestätigt. Die vollständige
R4-Import-, Bake-, Kollisions-, Tür-/Wand- und Morphanimationsprüfung ist
lokal noch nicht abgeschlossen. Die frühere Gebäudeprüfung mit 558 Checks
gehört zum älteren Assetprüfstand und ersetzt diese neue Integrationsabnahme
nicht. Der unveränderte fokussierte Test muss auf einer verfügbaren Umgebung
fertig ausgeführt werden; vollständige Welt-, Render- und Geräteprüfungen
bleiben gesondert erforderlich.

## Drei Prüfperspektiven

1. **Architektur:** eine vorhandene Workplace-Autorität; unveränderte Platzierung,
   Kollisionen und Save-Zuständigkeit. R4 wird über feste Originaldaten gebunden.
2. **Fehlerprüfung:** die unabhängige Prüfung reproduzierte einen ungebundenen
   kompilierten APK-Import und eine teilweise Staging-Ausgabe bei einem
   Dateikonflikt im Zielpfad. Beide Ursachen sowie der verwandte doppelte
   Roh-/Importfall sind repariert und durch Negativtests gesichert.
3. **Integration:** beide vorhandenen Transportwege führen denselben R4-
   Materialisierer aus; Originalquellen und ältere Belege bleiben erhalten.
   Native Abbrüche, synthetische Werkzeugtests und tatsächliche Engine-Ergebnisse
   sind getrennt dokumentiert. Keine Veröffentlichung nach `main`.
