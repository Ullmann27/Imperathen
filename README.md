# IMPERATHEN – Bau-Ergänzung für Commit e188da73 (öffentlich seit 05.12.2026)

Dieser Zweig (`figuren-archiv-20261205`) enthält genau die Dateien, die im lokalen Arbeitsstand des
Spielzweigs `qa/imperathen-valdora-playable-kuwojo` (Commit `e188da73`) zusätzlich zum versionierten Stand
lagen, als der lokale QA-Testkandidat `IMPERATHEN-Valdora-TEST-e188da73.apk` gebaut wurde:

- per `.gitignore` ausgeschlossene Laufzeitdateien (Meshy-Figuren einschließlich des Meshy-Jungen
  `story_player_youth_0-3`, Bewegungspakete, Werkstätten, Gebäude, Vegetationstafeln) mit ihren `.import`-Dateien;
- nicht versionierte Dateien unter `prototype/`;
- lokal geänderte versionierte Dateien (Stadtkatalog mit den Figureneinträgen, Vegetationsmanifest mit
  Fernbild-Daten, Laufraster sowie die beim Import angepassten `.import`-Dateien).

Heinz hat am 05.12.2026 entschieden, dass die Figuren öffentlich liegen dürfen und ein GitLab-Bau sie aus
den Archivzweigen holen darf (Entscheidung vom 04.12.2026 gilt weiter).

Nicht enthalten: Signierschlüssel, Zugangsdaten, der Godot-Cache `prototype/.godot/`.

## Verwendung

`runtime/` spiegelt die Repository-Pfade. Ein Checkout von `e188da73` plus `cp -a runtime/prototype/. prototype/`
ergibt den Quellstand des Testkandidaten. Prüfen: `sha256sum -c MANIFEST.sha256` im Wurzelverzeichnis dieses
Zweigs. Der GitLab-Job `valdora-qa-candidate` verwendet diesen Zweig über einen festen Commit.

## Ergänzung vom 11.12.2026 (Zweig `figuren-archiv-20261211`, Elterncommit `b79405f4`)

Auftrag von Heinz vom 11.12.2026: APK mit allen Neuerungen. Gegenüber `b79405f4` ändern sich genau zwei
Dateien; die übrigen 3254 Einträge des Manifests sind bytegleich.

- `runtime/prototype/assets/meshy/characters/story_player_youth_0.glb` – Detailstufe 0 des Meshy-Jungen mit
  den fünf Gesichtsformen `Blink_L`, `Blink_R`, `JawOpen`, `Smile` und `BrowDown` (Mimik-Ausnahme vom
  10.12.2026; gebaut mit `tools/characters/add_face_shapes.py --lid-closes 1.0 --lower-rim-mm 0.8`).
  6 495 244 Bytes, SHA-256 `efd7445ba25757cd9bd422d32c81d33357cb6b4cff64f70a5179131a5550d112`.
  Gegenüber `b79405f4` geprüft gleich: 72 Knoten mit Namen und Lage, Skin mit 70 Gelenken und denselben
  Bindematrizen, die 7 eingebetteten Animationen (Daten bytegleich), Material und die 3 eingebetteten Bilder.
  Anders: Das Körpernetz hat 27 644 statt 22 808 Ecken und trägt die 5 Gesichtsformen. Die Stufen 1–3
  bleiben ohne Gesichtsformen. Sicherung: Google Drive, Ordner `meshy-junge-gesichtsformen-20261210`,
  Datei `story_player_youth_0.lid10.glb`.
- `runtime/prototype/assets/meshy/characters/face_binding.json` (neu) – die Gesichtsbindung zu diesem Modell:
  Eintrag für das Körpernetz mit 27 644 Ecken, Stufen 1–3 wie im versionierten Stand. Sie ersetzt beim Bau
  die versionierte Datei, deren Eintrag für Stufe 0 zum Modell aus `b79405f4` gehört.

Die Freigabe `tools/characters/story_player_youth_release.json` (Archiv `b79405f4`, ohne Gesichtsformen) und
die GitHub-Abläufe bleiben auf `b79405f4`. Nur der GitLab-Job `valdora-qa-candidate` verwendet diesen Commit.
Ändert sich die versionierte `face_binding.json` später, muss dieser Archivstand nachgezogen werden, weil der
Bau sie mit der hier liegenden Datei überschreibt.
