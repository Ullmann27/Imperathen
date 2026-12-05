# Wetter: Temperatur und Schnee (05.12.2026)

Teil von Heinz' Auftrag „Wind und Regen, verschiedene Wetterlagen, Winter mit Frieren“. Bereich Claude (Aufteilung:
`UEBERGABE_ASTRA_OFFENE_WELT_20261204.md`, Abschnitt 3).

## Temperatur im Wettermodell

`local_weather.gd` liefert in `sample()` zwei neue Werte. Alle bisherigen Werte bleiben unverändert, alte Spielstände
brauchen nichts Neues (die Werte werden aus Datum und Uhrzeit berechnet, nicht gespeichert).

- `temperature_c`: Lufttemperatur auf Meereshöhe.
  - Monatsmittel einer erfundenen Klimareihe im Rahmen der heutigen oberen Adria-Ebene (Januar 3 °C … Juli 23,5 °C),
    zwischen den Monatsmitten weich überblendet.
  - Tagesgang: am wärmsten um 15 Uhr, am kältesten um 3 Uhr; bei klarem Himmel ±5,5 °C, bei Bewölkung, Regen und Nebel
    weniger.
  - Wetterlage: bedeckt −1 °C, Regen −2,5 °C, Gewitter −4 °C; beim Wetterwechsel überblendet wie Regen und Wind.
  - Höhe: `at_height()` zieht 6,5 °C je 1.000 m ab (für Astras Gebirge).
- `snow`: Anteil des Niederschlags, der als Schnee fällt; ganz Schnee unter −1 °C, ganz Regen über +2 °C.

`local_weather_test`: 4.413 Prüfungen, 0 Fehler. Neu geprüft:
- klare Januarnacht unter 0 °C, klarer Juli-Nachmittag über 27 °C;
- Nacht mehr als 10 °C kälter als Nachmittag; Gewitter kühlt;
- Höhenabnahme; Schneeanteil;
- Temperatur Sekunde für Sekunde und an Wetterblockgrenzen stetig;
- im Tiefland schneit es im Jahr mindestens einmal, von Mai bis September nie.

## Schneefall im Bild

`drizzle.gdshader` (der vorhandene Niederschlag) nimmt `snow` an: Die Regenstriche werden zu langsamen, weißen,
pendelnden Flocken (Ausschlag höchstens 0,3 m, Android-Regel „kleine begrenzte Verschiebung“ eingehalten).
`village_scenery.gd` reicht den Wert weiter.

**Erste Bildprüfung (selbst angesehen): nicht bestanden.** Regen und Schnee waren im Dorfbild kaum zu sehen
(0,4 % abweichende Pixel; höchstens 244 kurze Striche von 22 cm, die Flocken waren eckige Dreiecke).

**Zweiter Stand (05.12.):**
- Mehr Teilchen um die Kamera: 1.400 Stellen, Budget `low`/`balanced`/`high`/`very_high` = 280/640/1.000/1.400,
  96 Bodenproben je Physikschritt.
- Ein Viereck mit UV statt eines Dreiecks: weicher, 70 cm langer Strich, der nach oben ausläuft; bei Schnee eine
  runde Flocke von etwa 5 cm.
- Striche und Flocken drehen sich um die Hochachse zur Kamera.
- Beleuchtet statt `unshaded`: Niederschlag wird nachts und unter Wolken dunkler und leuchtet nicht.
- Prüfbild über denselben Weg wie `game_world._sync_world_light` (`look.set_conditions` und
  `scenery.set_weather_state`), Schneebild im Winter. Je Wetter ein Vergleichsbild ohne Niederschlag.

**Bildprüfung zweiter Stand (selbst angesehen, Dorfwiese, Profil `high`, 850 Teilchen):**
- Regen: sichtbar. Grauer Himmel, gedämpftes Licht, deutliche Striche. 2,1 % der Pixel weichen um mehr als
  12 Stufen vom Bild ohne Regen ab (vorher 0,4 %).
- Schnee: runde weiße Flocken vor grauem Himmel, 2,7 % abweichende Pixel.
- Noch schwach:
  - Regenstriche fallen senkrecht (Wind neigt sie kaum) und wirken nah am Boden teils zu hell.
  - Der Schneefall ist leicht.
  - Im Winterbild bleibt die Wiese grün; eine Schneedecke fehlt.

Tests: `art/village/verify.gd` → `VILLAGE_SCENERY errors []` (Regen auf gemessener Oberfläche, Budget je Profil);
`i00_weather_test` 44 Prüfungen, 0 Fehler.

## Nicht in diesem Schritt

- Schneedecke auf Boden und Pflanzen.
- Kälte für die Figur (Frieren, Kraft und Lebenspunkte, Unterschlupf, Lagerfeuer): braucht die laufende Uhr (Astra)
  und für die Bewegungen Meshy-Clips (Freigabe Heinz).
- Gerät: nicht geprüft.
