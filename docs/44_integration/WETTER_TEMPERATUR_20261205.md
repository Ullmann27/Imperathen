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
- Gras (`breeze`, `safe_grass`, `vegetation_grass`): bis 80 % niedergedrückt, Halme oben weiß. *(Ersetzt am
  05.12., siehe „Bäume, Gras und Dächer im Winter“: Halme sinken jetzt ein.)*
- Kräuter- und Grasbüschel-Karten (`safe_card`, `vegetation_card`): 40 % niedergedrückt (Schneelast), oben weiß.
  *(Ebenfalls ersetzt: sinken ein.)*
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
  - ~~Die Dorfbäume (`visuals/grove.gd`) reagieren nicht auf die Jahreszeit und tragen im Winter volles grünes
    Laub. Das gilt im Spiel, nicht nur im Prüfbild.~~ **Korrektur (05.12.): falsch.** In Valdora zeichnet
    `vegetation_field.gd` die Bäume, und das hat schon eine Jahreszeit-Steuerung (Winter: 18 % Restlaub). Das grüne
    Laub im Prüfbild kam vom Prüfskript: `game_world._sync_world_light` setzt bei jedem Abgleich die Jahreszeit aus
    dem Kalender (1. Mai) zurück, das Skript hatte nur `_apply_season(3)` aufgerufen. `grove.gd` wird nur bei Starts
    außerhalb Italiens verwendet.
  - Der Karrenweg war im ersten Weidenhof-Bild sandgelb im Schnee. Mit dem neuen Wegmaterial ist er festgetretener,
    grau-weißer Schnee und bleibt als Weg erkennbar. Sommeransicht 07 vorher/nachher: Der Weg sieht gleich aus
    (5,95 % der Pixel weichen um mehr als 12 Stufen ab, durch Wind und Wolken; 0,29 % um mehr als 40).
  - Das Schneebild ist insgesamt sehr hell.

Tests: `local_weather_test` 4.417/0 (neu: Decke in 0…1 und stetig, im Winter mindestens einmal geschlossen, Mai bis
September nie, Alt-Spielstand 0); `vegetation_safe_test` 4.061/0; `vegetation_test` 264/0;
`art/village/verify.gd` `VILLAGE_SCENERY errors []`; `regional_footpath_test` `failures []`;
`regional_terrain_test` 9.223/0.

## Bäume, Gras und Dächer im Winter; Regen im Wind (05.12.)

**Prüfweg korrigiert:** Die Prüfbilder stellen jetzt das Kalenderdatum um (Winter 15. Januar, Herbst 20. Oktober,
11 Uhr) statt nur die Jahreszeit. Das Log bestätigt je Bild `season=3` bzw. `season=2`. Die Datumsanzeige oben
rechts zieht im Prüfbild nicht nach, weil das Skript nur die Spieluhr umstellt.

**Änderungen:**
- Laubbäume im Hain für Starts außerhalb Italiens (`visuals/grove.gd`, `canopy_wind.gdshader`): Die Eiche färbt
  sich im Herbst gelb-braun und behält im Winter 40 % trockenes Laub (Flaum-Eiche hält ihr Laub). Kiefer und Olive
  bleiben grün.
- Ferne Bäume (`safe_impostor`, `vegetation_impostor`): Kahle Kronen erscheinen im Winter als dünner, grau-brauner
  Zweigschleier mit wenigen trockenen Blättern statt als volle Herbstkrone. Im Sommer unverändert
  (`leaf_presence` 1 → kein Effekt).
- Gras (`breeze`, `safe_grass`, `vegetation_grass`) und Kräuterkarten (`safe_card`, `vegetation_card`): sinken um
  die Schneetiefe (22 cm × Decke) in den Boden statt senkrecht gestaucht zu werden. Kurzes Gras und flache Rosetten
  liegen unter dem Schnee, hohe Büschel ragen leicht bereift heraus. Die frühere Stauchung ließ flache Pflanzen als
  dunkle Sterne auf dem Schnee liegen (selbst im Bild gesehen).
- Dächer (`valdora_house.gdshader`, `valdora_house_family.set_snow_cover`): Schnee nur auf den Dachziegel-Schichten
  (`tegula`, `tegula_old`) und nur auf nach oben weisenden Flächen; Wände, Böden und Möbel im Haus bleiben frei.
  Bei Tauwetter fleckig wie der Boden.
- Regen (`drizzle.gdshader`): Der Wind neigt Regen und Schnee in die gemeinsame Windrichtung von Gras und Bäumen.
  Bisher neigte er jeden Tropfen nur um 0,7° (Wind 1) bis 1,7° (Wind 2,5), und zwar in dessen eigene, zufällige Drehrichtung. Jetzt etwa 9° bei Wind 1
  und 22° bei Wind 2,5, Flocken treiben weiter. Die Neigung wächst mit der Höhe über dem Auftreffpunkt, jeder Tropfen
  landet weiterhin genau auf seiner gemessenen Dach- oder Bodenstelle. Striche dünner (2,6 statt 4 cm) und
  durchscheinender. Sie laufen auf den letzten 80 cm und innerhalb von 2,5 m vor der Kamera aus, statt als weiße
  Stäbe in der Wiese zu stehen.

**Bildprüfung (selbst angesehen, Profil `high`, Android-sichere Vegetation, Dorfwiese und Dorf von oben):**
- Winter (15. Januar, volle Decke): Laubbäume fast kahl mit etwas trockenem braunem Laub. Glaubwürdig.
- Herbst (20. Oktober): Laub gelb-braun und etwas gelichtet, Gras trockener. Glaubwürdig.
- Regen Wind 1 und 2,5: alle Striche in derselben Richtung schräg, im Sturm deutlich. Nach der Korrektur keine
  weißen Stäbe mehr am Boden.
- Schneetreiben Wind 2,5 (Decke 60 %): Flocken treiben schräg, bleiben aber spärlich; der Schneefall ist leicht.
- Kontrollbild Dorfwiese, volle Decke, nach dem Einsinken der Kräuterkarten: keine dunklen Sterne mehr, nur hohe
  Büschel ragen leicht bereift heraus.
- Dorf von oben, volle Decke: Die Dächer der Valdora-Häuser sind weiß, Wände frei. Tauwetter (45 %): fleckige
  Dachreste.
- Mängel:
  - Einige Dächer bleiben orange (das große Haus links außerhalb des Rings und einzelne Gebäude im Ort): andere
    Modelle ohne `valdora_house.gdshader`.
  - Laubbäume in mittlerer Entfernung (Detailstufen-Meshes, nicht Impostor-Karten) wirken im Winter noch
    ockerfarben belaubt, dichter als die nahen. Die Zweigschleier-Änderung der Impostor-Karten ist im Kontrollbild
    von oben nicht klar nachweisbar; die Bäume am Horizont stehen kahl. Geparkt.
  - Das Winterbild bleibt sehr hell und dunstig.

Tests: `vegetation_safe_test` 4.061/0; `vegetation_test` 264/0; `house_interiors_test` 8.037/0;
`art/village/verify.gd` `VILLAGE_SCENERY errors []`; `art/landscape/verify.gd` Exit 0. Gerät: nicht geprüft.

## Nicht in diesem Schritt

- Schnee auf Zäunen, Bäumen und auf Dächern anderer Gebäudemodelle (nur `valdora_house.gdshader` hat ihn). Ein
  allgemeiner Überzug ist nicht eingebaut: `frontier_house` hat Tisch und Bank in dieselbe Fläche wie die Dachbretter
  gebacken, ohne Abdeckungsprüfung läge Schnee dann auch auf dem Tisch im Haus.
- Fernrelief (`far_relief`): nur die vorhandene Höhen-Schneegrenze, keine Wetterdecke.
- Kälte für die Figur (Frieren, Kraft und Lebenspunkte, Unterschlupf, Lagerfeuer): braucht die laufende Uhr (Astra)
  und für die Bewegungen Meshy-Clips (Freigabe Heinz).
- Gerät: nicht geprüft.
