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

**Bildprüfung (selbst angesehen): nicht bestanden.** Regen und Schnee sind im Dorfbild kaum zu sehen.
- 208 Striche bzw. Flocken sichtbar (Profil `high`); zwischen Regen- und Schneebild unterscheiden sich 0,4 % der Pixel.
- Ursache: Der vorhandene Niederschlag ist zu dünn (höchstens 244 kurze Striche von 22 cm, 3-cm-Flocken).
- Nächster Schritt: dichterer, sichtbarer Niederschlag (mehr Teilchen um die Kamera, längere Regenstriche,
  größere Flocken), Schneedecke auf dem Boden, Himmel und Licht bei Schnee.

## Nicht in diesem Schritt

- Schneedecke auf Boden und Pflanzen.
- Kälte für die Figur (Frieren, Kraft und Lebenspunkte, Unterschlupf, Lagerfeuer): braucht die laufende Uhr (Astra)
  und für die Bewegungen Meshy-Clips (Freigabe Heinz).
- Gerät: nicht geprüft.
