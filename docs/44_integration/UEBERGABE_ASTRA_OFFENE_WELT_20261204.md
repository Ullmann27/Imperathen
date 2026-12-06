# Übergabe an Astra: offene Welt (Stand 04.12.2026, abends)

Ergänzt [`UEBERGABE_ASTRA_20261204.md`](UEBERGABE_ASTRA_20261204.md). Dessen Regeln (Abschnitte 0.3 und 11) gelten
weiter. Bei Widerspruch gilt diese Datei, weil sie jünger ist.

## 1. Auftrag von Heinz

Astra arbeitet **nur an der offenen Welt**. **Figuren, Animationen, Gesichter, Besetzung und Meshy werden nicht
angefasst.** Das ist Claudes Bereich; Astra hat keinen Meshy-Zugang.

Heinz' Ziel (04.12.2026), sinngemäß:
- Realistische, detailreiche offene Welt.
- Keine Schachbrettmuster: echte Wiese mit Grashalmen.
- Wind, Regen und verschiedene Wetterlagen.
- Tag und Nacht mit realistischer Länge: Die Nacht ist nicht künstlich kürzer oder länger.
- Winter, Sommer, Frühling mit fließenden Übergängen nach der Spieluhr.
- Größere Welt mit Gebirgszügen, Tälern und Landschaft.
- Auswirkungen auf die Figur: Kälte kostet Kraft und Lebenspunkte; Schutz in Unterschlupf, am Lagerfeuer oder zu
  Hause. Die Frier-Animationen kommen später von Claude aus Meshy.

## 2. Was Claude bis heute Abend gemacht hat

| Schritt | Stand | Beleg |
|---|---|---|
| Realistische Figuren und NPCs | eingebaut | `449f061e`, frühere Übergaben |
| Realistische Häuser (23 Meshy-Gebäude) | eingebaut | `3da4a01b`, `GEBAEUDE_MESHY_20261204.md` |
| Boden und Wiese (Phase A) | eingebaut, technisch geprüft; Bildabnahme offen | `WIESE_BODEN_20261204.md` |

Kurz zu Phase A:
- Das Schachbrett ist weg.
- Die grüne Grasnarbe ersetzt den braunen Waldboden auf Wiesen.
- Die Kachelwiederholung ist gebrochen.
- Gras bewegt sich auf Android im Wind, begrenzt auf 12 cm.
- Ein Fehler ist behoben: Gras und Bäume im Regionalgelände lagen unter dem Boden.

## 3. Aufteilung, damit nichts doppelt gemacht wird

| Bereich | Wer | Dateien (Schwerpunkt) |
|---|---|---|
| Gelände: Gebirge, Pässe, Täler, Seen, Flüsse, Furten und Brücken, Weltkarte | **Astra** | `world/world_stream_plan.gd`, `world/land/regional_relief.gd`, `regional_terrain.gd`, `far_relief.gd`, `regional_waters.gd`, `regional_footpath.gd`, `regional_map.gd` und deren Tests |
| Uhr, Tag/Nacht, Sonnenstand, Jahreszeiten-Übergänge | **Astra** | `domain/world_clock.gd`, `story/village_childhood.gd` (Uhr-Sperre), `rendering/village_look.gd` (Sonne/Licht), `assets/village/look/look_values.json`, `game_world.gd` (Abtastung Licht/Jahreszeit) |
| Bodenshader, Gras, Vegetation, Schnee auf dem Boden | Claude | `world/land/*.gdshader*`, `land_surface.gd`, `village/ground.gdshader`, `vegetation/*` |
| Wetter mit Temperatur, Regen und Schnee im Bild, Kälte, Lagerfeuer, HUD-Wärme | Claude | `domain/local_weather.gd`, `village_scenery.gd`, `player_survival.gd`, HUD |
| Figuren, Animationen, Meshy | Claude | – |

Muss Astra eine Claude-Datei ändern, z. B. eine Shader-Signatur: Die Änderung klein halten und in der Commit-Nachricht
nennen.

## 4. Arbeitsplan für Astra

### 4.1 Gebirge (Phase B)

Befunde aus Claudes Code-Analyse vom 04.12. Sie sind nur gelesen; Godot lief dafür nicht.
- **Eine einzige Höhenquelle:** `Plan.terrain_height` in `world_stream_plan.gd`. Gelände-Mesh, Kollision, Platzierung,
  Fernrelief und Karte lesen sie. Berge **nur dort** einbauen, sonst passen Bild, Boden und Karte nicht zusammen.
- **Heute gibt es keine echten Berge:**
  - Der Grat erreicht höchstens 315 m (75 + 240) mit etwa 13° Hang.
  - Ein Test begrenzt jede Höhe auf 320 m.
  - Etwa 24 % der Region ist trockener Boden unter Meereshöhe.
- **Flüsse hängen nur von z ab** (`regional_relief.gd`). Sie können so nicht durch Bergtäler fließen. Talsohlen und
  Entwässerung brauchen eine neue Form, nicht nur höhere Gipfel.
- **Fehler:** Die Oststraße läuft bei (1172, −510) 3,8 m unter Wasser durch den Quellfluss, ohne Furt und ohne Brücke.
  Furt oder Brücke bauen.
- **Grenzen, die gleich mitwachsen müssen:**
  - Gespeicherte Höhe nur −100 bis 500 m (`set_player_position` ignoriert alles andere still).
  - Beim Laden kein Bodenfang.
  - Spielerhang höchstens 45° (Godot-Vorgabe).
  - Kein Springen, kein Stufensteigen.
  - Schatten nur 85 m weit (`high`).
- **Geschützte Orte:**
  - Dorf, Quelle, Oststraße und Steinbruch sind heute nur durch Abstand geschützt, nicht durch eine Maske.
  - Tests verlangen exakt 0 m an vier Dorfpunkten und bei (−28, 4).
  - Diese Orte mit einer echten Maske schützen.
- **Ziel:**
  - Begehbare Gebirgszüge mit Pässen von etwa 20–30° Hang.
  - Täler mit Flüssen, die bergab fließen.
  - Seen.
  - Ein Hochgebirge im Norden als Kulisse; begehbar nach Heinz' Entscheidung.
  - Leistung im Rahmen von `fold7_quality_policy.gd`: 700k Primitive, 550 Draw Calls.
- **Tests anpassen, nicht abschwächen:**
  - `world_stream_plan_test`, `regional_terrain_test`, `regional_map_test`.
  - `regional_footpath_test` läuft heute in keinem aktiven CI-Workflow.
  - Neue Grenzen mit Begründung in der Commit-Nachricht.

### 4.2 Uhr, Tag/Nacht, Jahreszeiten (Phase C)

- **Die Uhr steht im freien Spiel still:**
  - `world_clock.gd` liefert `village_seconds` = 0, solange `village.childhood` existiert.
  - Ein Test sichert das ab.
  - Folge: Tag, Nacht, Wetter und Jahreszeit ändern sich beim Herumlaufen nie.
- **Vorschlag an Heinz (noch nicht beantwortet):** 1 Spieltag = 1 Stunde Echtzeit; 10 Spieltage je Jahreszeit.
  - Als **Konstanten** einbauen, damit Heinz sie ändern kann.
  - Die Uhr läuft nicht in Dialogen, im Vorspann und in Missionen mit fester Uhrzeit. Diese Stellen zuerst suchen und
    auflisten.
- **Tageslänge:**
  - Heute 4 feste Jahreszeit-Voreinstellungen.
  - Übers Jahr 46,1 h Tag gegen 49,9 h Nacht.
  - Am 1. Mai 12,2 h statt real etwa 14,3 h bei 45,6° N.
  - Ziel: astronomischer Sonnenstand aus Tag im Jahr und Breite (Deklination, Auf- und Untergang, Azimut).
  - Die Breite 45,6° N steht nur in einem `about`-Text von `look_values.json`; bei Heinz bestätigen.
- **Licht wird nur alle 5 Spielminuten neu gesetzt** (`game_world.gd`, Abtastung `second/300`). Bei laufender Uhr
  springt die Sonne sichtbar. Interpolieren.
- **Jahreszeiten wechseln heute in 4 harten Stufen.** Ziel: fließend überblenden.
  - Pflanzen: `vegetation_field.apply_season` nimmt heute einen Index; eine Überblendung braucht einen Anteil.
  - Diese Schnittstelle mit Claude abstimmen: Astra liefert Jahrestag und Anteil, Claude färbt Boden und Gras.
- **Spielstände:**
  - `world_state` nimmt neue optionale Schlüssel an.
  - Die Survival- und Zeitbuch-Strukturen verlangen exakte Felder; dort keine Felder anhängen.
  - Alte Spielstände müssen laden.
- **NPC-Abend:** heute fest 18:00–05:00. An die echte Dämmerung koppeln.

### 4.3 Reihenfolge

1. Umgebung melden: Läuft Godot 4.7.2 headless? Was nicht läuft, als ungeprüft melden.
2. Phase B: Furt oder Brücke an der Oststraße, dann das Gebirge.
3. Phase C: Uhr, Sonne, Übergänge.
4. Je Schritt: Tests, Bilder (soweit möglich), nur benannte Dateien committen, auf GitHub pushen.

## 5. Abnahme

- Gelände ohne Löcher, begehbar, Kollision deckt das Bild.
- Straßen trocken oder mit Furt oder Brücke.
- Bilder: Gipfelblick, Pass, Tal, Dorf. Jeweils bei Tag, Dämmerung und Nacht, sofern Godot läuft.
- Leistung im Fold7-Rahmen. Gerätegeprüft erst mit Gerätebeleg.

## 6. Regeln in Kurzform

- Kein Push auf `main`, kein Store, keine Käufe.
- Nur benannte Dateien, nie `.import`, nie `git add -A`.
- Die erzeugten Kataloge `city_catalog.json`, `vegetation/manifest.json` und `valdora_walk_grid.json` **nicht**
  committen.
- Keine Prüfschranke senken. Die Besetzungssperre bleibt an.
- Nichts erfinden; Ungeprüftes als ungeprüft melden.
- Vor jedem Push `git fetch` und Claudes neue Commits übernehmen (mergen, nie force-push). Claude arbeitet parallel im
  selben Zweig an den Bereichen aus Abschnitt 3.
