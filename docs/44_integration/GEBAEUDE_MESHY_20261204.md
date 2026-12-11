# Meshy-Gebäude in den Regionalsiedlungen (04.12.2026)

## Herkunft

- 28 Gebäude und Bauten wurden am 03.12.2026 bei Meshy als image-to-3d erzeugt und bereits bezahlt. Für diesen Schritt fielen keine neuen Credits an.
- 5 der 28 lagen schon als Weltrequisiten vor (`world_prop_profiles.json`): drei Marktstände, der Wegschrein und die Feldmauer. Sie wurden nicht neu gebaut.
- Die übrigen 23 sind in `prototype/assets/meshy/world_building_profiles.json` erfasst. Jeder Eintrag hat:
  - Meshy-Task,
  - SHA-256 der Quelle,
  - genau ein reales Maß (Höhe, Länge oder Tiefe).

## Bau

```
blender -b -P tools/art/build_meshy_world_props.py -- --source-dir DIR --kind buildings
```

- Derselbe Bauweg wie bei den Requisiten:
  - metrische Größe aus dem einen Maß,
  - Ursprung unter der Mitte der Grundfläche,
  - drei Stufen `<id>_0/_1/_2.glb` mit 100 / 45 / 16 % der Dreiecke und 1024 / 512 / 256 px Textur.
- Bericht mit Größen, Dreieckszahlen und Prüfsummen: `docs/20_meshy_assets/world-building-build.json`.
- Die 69 Stufendateien sind **privat** (`.gitignore`, `prototype/assets/meshy/buildings/`). Sie liegen nur in der privaten Sicherung `gebaeude_gebaut_20261204` (GitLab-Commit e52b4a39, zusätzlich auf Google Drive) und in autorisierten QA-Bauten.
- Maßstab geprüft am Bild neben einer 1,75-m-Figur: Türen, Stockwerke und Theken passen. Es wurde kein Maß geändert.

## Einbau

- Lader: `prototype/scripts/visuals/meshy_world_buildings.gd`.
  - Fügt die drei Stufen mit anschließenden Sichtweiten zusammen: 0–45 m, 45–140 m, 140–600 m.
  - Ohne Übergangsränder: Ohne Überblendung nutzt Godot die Ränder als Hysterese. Ein Gebäude, das 41–49 m oder 136–144 m vor der Kamera neu erscheint, wäre dann in keiner Stufe zu sehen. Gegenprobe im Bild: Mit 4-m-Rändern blieb ein frisch gesetztes Lagerhaus bei 44, 46, 48, 138 und 142 m unsichtbar, ohne Ränder ist es überall sichtbar.
  - Erzeugt einen Wandkasten. Seine Grundfläche ergibt sich aus den Punkten zwischen 0,3 und 1,7 m Höhe, damit Dachkanten und Vordächer niemanden an einer unsichtbaren Wand stoppen.
  - Fehlen die privaten Dateien, liefert er `null`.
- Regionalsiedlungen (`settlement_yard.gd`, `roman_yards.gd`):
  - `Yard.building()` setzt die Meshy-Hülle.
  - Fehlt sie, steht dort **unverändert** das bisherige Gebäude an seinem bisherigen Platz, oder bei Ergänzungen nichts.
  - Nähe (LOD0): ein Wandkasten statt eines Trimesh aus 11–14k Dreiecken.
  - Mittlere Entfernung: Meshy-Stufe 1.
  - Ferne: der bisherige Umriss aus Kasten und Dach mit den Maßen des Derivats.
- Die Gebäude sind geschlossene Hüllen. Sie werden nie betreten und ersetzen kein begehbares Haus, keine Werkstatt und keinen Zählbestand der Simulation.

| Ort | Meshy-Gebäude | statt bisher |
|---|---|---|
| Westliche Höfe (-1250, 250) | 2 Dorfhäuser, 1 Bauernhaus | 3 × `road_inn` |
| | Steinscheune | `village/storehouse` |
| | Speicher auf Stelzen | neu |
| Dorf an den Ostbrüchen (10000, 500) | 2 Dorfhäuser, 2 Lehmhütten | 4 × `road_inn` |
| | Steinscheune | `village/storehouse` |
| | Schenke am Ortseingang | neu |
| Ripa Frumentaria (-8052, 10500) | 4 Mietshäuser | 4 × `insula_lod%d` |
| | 2 Domus | 2 × `atrium_house` |
| | Tempel, Bäckerei, Schenke | neu |

Lageanpassungen gegenüber dem bisherigen Platz (nur für die Meshy-Hülle):
- Ripa, Domus Nordost: 0,6 m nach Norden (−z). Sonst sperrt der Wandkasten die Gassenecke bei z = −36 für einen Läufer.
- Ripa, drittes Mietshaus: 2 m nach Süden. Der Querweg bei z = 6 lief schon durch das bisherige Mietshaus.

Die Siedlungen werden auch im Rom-Umland (`imperial_outskirts.gd`, 100 n. Chr.) genutzt. Dort gelten dieselben Hüllen.

Hafenviertel der Kampagnenbesuche (`port_district.gd`, Kai 24 × 32 m):

| Ort | Meshy-Gebäude | statt bisher |
|---|---|---|
| Aquileia | 3 Steinscheunen als Lagerhäuser | 3 × `waystation/storehouse` |
| | kleiner Laden | `taberna_lod1` |
| Ostia | Schenke | `waystation/road_inn` |

- Gleicher Platz und gleiche Drehung wie bisher; ohne die privaten Dateien stehen die bisherigen Modelle dort.
- Das Mietshaus in Ostia bleibt: Die Meshy-Insula (11 × 13,5 × 8,7 m) passt nicht auf den Kai.
- Der Karren in Aquileia steht jetzt frei auf dem Kai (−2,3 / 4,6). Mit seinen Deichseln ist er 6 m lang und ragte am alten Platz (−5 / 3,7) in die Lagerhausfronten; nach den Maßen auch in das bisherige Lagerhaus.

## Prüfungen (Headless, kein Gerätebeleg)

- `meshy_world_buildings_test` (neu): 1.673 Prüfungen, 0 Fehler. Geprüft werden:
  - Profile gegen den Bericht und SHA-256 jeder Stufe;
  - drei lückenlose Sichtweiten ohne Hystereseränder und ein Wandkasten innerhalb des Gebäudes;
  - in allen drei Siedlungen: jeder Weg mit mindestens 0,45 m Abstand von seiner Mittellinie, keine Feldreihe und keine Überschneidung mit einem anderen Gebäude;
  - an beiden Kais: die Hüllen stehen, kein Wandkasten schneidet einen anderen festen Körper, die drei Gesprächspunkte haben ebenen Boden und ein Läufer kommt die Kaimitte entlang. Gegenprobe: Mit dem Karren am alten Platz meldet der Test 2 Fehler.
  - Ohne die privaten Stufen wird nichts gemessen; dieser Lauf zählt dann nicht als bestanden (gemessen: 193 Prüfungen, 24 Fehler, nur die Installationsprüfungen).
- `regional_settlements_test`: 60 Prüfungen, 0 Fehler, mit den privaten Dateien und ohne sie (Ordner für den Lauf aus dem Projekt genommen).
- `regional_yard_walk_test` (ein Läufer durch alle Gassen und Höfe und zurück):
  - mit den privaten Dateien: normal (9 Orte), `--stadtland` (Rom-West, Rom-Ost) und `--fernwege` (4 Fernstraßen, zusammen 53,5 km) 0 Fehler, kein Läufer verloren;
  - ohne sie: normal (9 Orte) und `--stadtland` 0 Fehler. `--fernwege` lief ohne sie nicht; dort stehen dann die bisherigen Gebäude.
- Kai ohne die privaten Dateien: bisherige Modelle, ebener Boden an den drei Gesprächspunkten, Läufer kommt die Kaimitte entlang (Messskript, 0 Fehler); Bild angesehen.
- `port_cast_district_test` scheitert unabhängig von den Gebäuden: Die vier Hafenfiguren sind in diesem Arbeitsstand nicht installiert. Ohne Figur überspringt der Test seine Bodenprüfung; deshalb prüft `meshy_world_buildings_test` den Kai selbst.
- Ingame-Bilder aller drei Siedlungen und beider Kais wurden angesehen. Sie sind privat abgelegt (`pruefbilder_hoefe_gebaeude_20261204`, `pruefbilder_hafen_gebaeude_20261204`).

## Nicht in diesem Schritt

- **Valdora:** Die 20 begehbaren Familienhäuser, das Atriumhaus, Schmiede, Taberna und Fabrica bleiben prozedural. Innenräume und die I-01-Abläufe hängen daran. Ein Dorfhaus mit gemalter Tür ist kein Ersatz.
- **Stadt Rom:** 240 Wohnhäuser und 63 Stände sind im Stadt-GLB gebacken und durch Tests gezählt.
  - Der leere Tempelplatz ist in der Freigabeprüfung auf Task 629bd668 festgelegt. Die Sicherungsliste vom 25.11. verzeichnet für diesen Task fehlgeschlagene Downloads.
  - Ein Ersatz durch den Tempel von 03.12. braucht die Entscheidung des Eigentümers.
- **Lager, Tore, Stadtmauern:**
  - Lagerwall, Lagertor, Wachturm, Feldherrnzelt und Zelt stehen seit 05.12. als Feldposten bei den westlichen Höfen (Nachtrag unten). Stadttor, beide Mauerstücke und der Mauerturm sind weiter nicht gesetzt.
  - Stadtmauer und Tore der Stadt tragen das Jahr 271 und sind 58 v. Chr. ausgeblendet.
  - Tor-Hüllen brauchen eigene Kollision für den Durchgang.
- **Capua:** Tausch ist möglich, aber noch nicht gemacht.
- **APK-Bewegungsprüfung** (`tools/motion_quality_gate.py`): Die privaten Stufen sind wie die privaten Figuren `story_*` nicht in `quality/motion_contract.json` registriert. Für einen APK-Bau mit diesen Dateien muss das entschieden werden.

## Nachtrag 05.12.2026: bisher nicht eingebaute Meshy-Bauten

Code: `roman_yards.gd`, `settlement_yard.gd`, `rhine_yards.gd`, `imperial_outskirts.gd`. Keine neuen Meshy-Aufträge, keine neuen Dateien, keine geänderten Prüfschranken.

| Ort | neu gesetzt |
|---|---|
| Westliche Höfe | Feldposten einer Zenturie (späte Republik): Lagerwall (8 Stücke), Lagertor, Wachturm, Feldherrnzelt, 8 Zelte; Unterstand; Meshy-Bauernkarren statt Waystation-Karren |
| Dorf an den Ostbrüchen | Kalkofen; Tisch mit Bänken vor der Schenke; Meshy-Karren |
| Ripa Frumentaria | Kurie, Tabernen, Garküche; Meshy-Karren |
| Rhein-Siedlungen mit Schmiede | Eisenerz neben dem Holzstapel am Südtor (5 Orte) |

- Der Feldposten steht nur in der Welt von 58 v. Chr. (`Roman.build(y, id, republic)`); im Rom-Umland von 100 n. Chr. stehen Hof, Unterstand und Kalkofen ohne Lager.
- Fernstufe (LOD2): Lagerteile als niedrige Erdblöcke ohne Dach statt kleiner Häuser.
- Tor und Wall schließen jetzt ohne Lücke; die Lücken der Palisade an den Wallstößen stammen aus dem Modell. Die hintere Lücke von 6,28 m bleibt begehbar; Flutprobe mit 0,30-m-Kapsel: mit geschlossener Lücke ist das Innere unerreichbar.
- Nicht gesetzt: Stadttor, Mauerstücke, Mauerturm, Ton, Kupfererz, Übungspfahl.
- Offen für Heinz: ob der Feldposten nur in bestimmten Feldzugsjahren stehen soll; Größe der Kurie (20 m) in einer Flussstadt.
- Leistung: gezeichnete LOD0-Dreiecke am Desktop gezählt (Höfe 477k, davon Feldposten und Unterstand rund 231k; Ripa 817k). Bildzeit auf Android ist nicht gemessen.

Prüfungen (Headless, kein Gerätebeleg): `meshy_world_buildings_test` 3.889 Prüfungen, 0 Fehler; `regional_settlements_test` 60/0; `settlement_geometry_test` 1.851/0; `regional_yard_walk_test` normal, `--stadtland` und `--fernwege` ohne Fehler, kein Läufer verloren; `regional_survey_test`, `world_stream_plan_test`, `regional_footpath_test`, `regional_map_test` ohne Fehler. `roman_city_routes_test` hat vorher wie nachher dieselben 28 Fehler der Stadt Rom (Stände und Gartenpinie durchquerbar, Bordsteine 0,11 statt 0,16 m). Bilder aus Augenhöhe, Luft und Fernstufe wurden angesehen.
