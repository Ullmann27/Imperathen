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

## Schneedecke (05.12.)

**Modell (`local_weather.gd`):**
- `snow_cover(jdn, second, origin)`: liegender Schnee von 0 (blank) bis 1 (geschlossen).
- Stündlich über die letzten 120 Stunden des deterministischen Wetters gerechnet. Kein neuer Spielstandwert, alte
  Spielstände laden unverändert.
- Aufbau: Niederschlag × Schneeanteil × 0,35 je Stunde.
- Abbau: 0,03 je Stunde und Grad über +0,5 °C, dazu Regen auf Schnee mit 0,15 je Stunde.
- `sample()` liefert `snow_cover` mit; ohne Uhr (Alt-Spielstand) ist sie 0.
- Erstes Kampagnenjahr, mittags gemessen: an 20 Tagen liegt Schnee (Dezember 5, Januar 10, Februar 5), an einem Tag
  ist die Decke geschlossen.

**Bild:**
- Boden (`terrain.gdshader`, Dorf `ground.gdshader`, gemeinsame Funktion `land_snow` in
  `land_surface.gdshaderinc`): auf flachem Boden geschlossen, ab etwa 17–27° Hang abnehmend, beim Aufbauen und
  Tauen fleckig, auf Wegen grauer Matsch, nicht unter Wasser.
- Gras (`breeze`, `safe_grass`, `vegetation_grass`): bis 80 % niedergedrückt, Halme oben weiß.
- Kräuter- und Grasbüschel-Karten (`safe_card`, `vegetation_card`): 40 % niedergedrückt (Schneelast), oben weiß.
- Karrenwege: gemeinsames Material `LandSurface.track_material()` mit `cart_track.gdshader`. Ohne Schnee wie das
  frühere `StandardMaterial3D`, mit Schnee festgetretener grau-weißer Schnee, Spuren dunkler.
- Weiterleitung: `village_scenery.set_weather_state` → Boden, Dorfgras, Wege; `vegetation_field.set_weather_state`
  nimmt einen optionalen dritten Wert. In `game_world.gd` (Astras Bereich) reichen die zwei bestehenden Aufrufe
  `snow_cover` weiter; in `regional_footpath.gd` (Astras Bereich) ersetzt eine Zeile das Wegmaterial.

**Bildprüfung (selbst angesehen, Profil `high`, Android-sichere Vegetation):**
- Dorf, volle Decke: Boden geschlossen weiß, Gras und Büschel niedergedrückt und verschneit, Schneefall. Glaubwürdig.
- Dorf, Tauwetter (45 %): fleckige Schneereste, dazwischen brauner Boden. Glaubwürdig.
- Weidenhof, volle Decke: Halme mit weißen Spitzen ragen aus dem Schnee; ferne Hügel weiß.
- Mängel:
  - **Die Dorfbäume (`visuals/grove.gd`) reagieren nicht auf die Jahreszeit** und tragen im Winter volles grünes
    Laub. Das gilt im Spiel, nicht nur im Prüfbild.
  - Der Karrenweg war im ersten Weidenhof-Bild sandgelb im Schnee. Mit dem neuen Wegmaterial ist er festgetretener,
    grau-weißer Schnee und bleibt als Weg erkennbar. Sommeransicht 07 vorher/nachher: Der Weg sieht gleich aus
    (5,95 % der Pixel weichen um mehr als 12 Stufen ab, durch Wind und Wolken; 0,29 % um mehr als 40).
  - Das Schneebild ist insgesamt sehr hell.

Tests: `local_weather_test` 4.417/0 (neu: Decke in 0…1 und stetig, im Winter mindestens einmal geschlossen, Mai bis
September nie, Alt-Spielstand 0); `vegetation_safe_test` 4.061/0; `vegetation_test` 264/0;
`art/village/verify.gd` `VILLAGE_SCENERY errors []`; `regional_footpath_test` `failures []`;
`regional_terrain_test` 9.223/0.

## Nicht in diesem Schritt

- Laubfall der Dorfbäume im Winter (`grove.gd`).
- Schnee auf Dächern, Zäunen und Bäumen.
- Fernrelief (`far_relief`): nur die vorhandene Höhen-Schneegrenze, keine Wetterdecke.
- Kälte für die Figur (Frieren, Kraft und Lebenspunkte, Unterschlupf, Lagerfeuer): braucht die laufende Uhr (Astra)
  und für die Bewegungen Meshy-Clips (Freigabe Heinz).
- Gerät: nicht geprüft.
