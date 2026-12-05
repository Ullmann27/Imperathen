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
