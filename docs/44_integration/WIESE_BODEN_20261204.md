# Boden und Wiese der offenen Welt (04.12.2026)

Auftrag des Eigentümers: keine Schachbrettmuster auf der Wiese, eine echte grüne Wiese mit Grashalmen und Wind.

## Befund vorher

- **Schachbrett:** `land_meadow()` hellte und dunkelte die Wiese mit `sin(0,21x + 0,14z) · sin(0,30z − 0,09x)` um ±18 % ab. Das ergibt ein regelmäßiges Rautenraster von etwa 25 m, sichtbar auf Dorfboden, Regionalgelände und Fernrelief. Die Körnung `land_grain()` bestand aus drei geraden Sinuswellen (Streifen).
- **Brauner Boden statt Wiese:** Mit `imperathen/art/terrain_material_source="cc0"` (Projektvorgabe seit 29.11.) überschrieb `LandSurface` die grüne Grasnarbe `meadow_sod` überall mit dem Poly-Haven-Waldboden `forest_floor` (Herbstlaub, 2,1-m-Kachel). Dessen Mittelfarbe (sRGB 0,64 / 0,51 / 0,35) färbte auch die Ferne braun.
- **Kachelwiederholung:** Die Bodentextur lag ungebrochen alle 2,1 m (Dorf) bzw. bis 150 m (Gelände) im Bild; der Dorfboden hatte keinen Übergang zur Ferne.
- **Grashalme ohne Wind auf Android:** Der Android-Pfad (`safe_grass.gdshader`) bewegte seit dem Hotfix vom 26.11. keinen Halm.

## Änderung

| Datei | Änderung |
|---|---|
| `land_surface.gdshaderinc` | Wertrauschen (`land_hash`, `land_noise`) statt Sinus; `land_patches()` (5–40 m unregelmäßige Flecken) statt Rautenraster; `land_grain()` aus Rauschen; `land_turf_color/relief()`: zweite, um 37° gedrehte Kopie der Narbe übernimmt in unregelmäßigen Flecken (keine sichtbare Wiederholung), Normalen der gedrehten Kopie zurückgedreht; `land_wooded()` als eigene Funktion; `land_cover()` mit `floor_shown`. |
| `terrain.gdshader` | Narbe ohne Wiederholung; Waldboden (`litter_*`) nur auf bewaldeten Hängen in Kameranähe, mit Lichtungen; dort tritt der flache Kronenfarbton zurück. |
| `ground.gdshader` (Dorf) | Dieselbe Narbe ohne Wiederholung; ab 45–150 m Übergang auf den Mittelwert wie im Gelände. |
| `far_relief.gdshader` | nur neue Signatur von `land_cover`. |
| `land_surface.gd` | Grüne Narbe `assets/village/look/meadow_sod_*` ist Standard für alles offene Land in beiden Quellwahlen (auch Rom-Umland ohne Dorf); CC0-`forest_floor` wird als Waldboden angeschlossen statt als Wiese. |
| `safe_grass.gdshader` | Wind: nur der obere Halm bewegt sich, Wurzeln fest, Ausschlag hart auf 12 cm begrenzt, Böenfronten laufen über die Wiese. |
| `vegetation_field.gd` | Wetterwind, Jahreszeit und Windzeit erreichen auf Android das Gras; Bäume und Krautkarten bleiben dort unbewegt. |
| `vegetation_ecology.gd` | **Fehlerbehebung:** Die Pflanzhöhe kam außerhalb des flachen Dorfs immer als 0,0 zurück. `game_world.gd` baut die Bodenquelle (`VegetationGround`, RefCounted) als lokale Variable; ein `Callable` hält sein Objekt nicht am Leben. Gras und Bäume im Regionalgelände standen deshalb auf Höhe 0 unter dem Boden (an der Weide rund 9.000 Büschel „sichtbar“ gezählt, im Bild keines). Die Ökologie hält jetzt das Objekt hinter dem Callable. |

## Prüfungen

- Ingame-Messung (Headless, echtes Spiel nach dem Vorspann), Pflanzhöhe gegen `Plan.terrain_height`:
  vorher 0,0 an allen Regionalpunkten; nachher (150,100) 0,66/0,71 · (330,190) 19,34/19,39 · (520,330) 35,12/35,18 ·
  (900,−1400) 17,34/17,40 m. Abweichung ≤ 0,15 m (Dreiecksnetz gegen Formel).
- `cc0_materials_test` 66 Prüfungen, 0 Fehler. `vegetation_test` 261 Prüfungen, 0 Fehler.
- `vegetation_safe_test` (Android-Pfad, echter Compatibility-Bildpuffer, Windrahmen gegen ruhigen Rahmen,
  Ausschlag ≤ 12 cm): 4.060 Prüfungen, 0 Fehler.
- Bilder (Android-Pfad, Profil `high`, 6 feste Ansichten, alte gegen neue Shader), selbst angesehen:
  - Dorfwiese: Herbstlaub weg, Boden grün-oliv mit Flecken; die Grasbüschel stehen weiter als helle Inseln.
  - Weidenhof und offenes Land nah: vorher sandiger Laubboden ohne einen Halm, nachher dichte grüne Wiese.
  - Aufsicht aus 30 m: vorher deutliches Schachbrett, nachher unregelmäßige Fläche ohne Raster.
  - Am Weidenhof wächst Gras über den Feldweg (heller, trockener Streifen statt freiem Weg).
  - Ende der Halme bei etwa 42 m als weiche Linie sichtbar.
  - Bilder privat (`pruefbilder_wiese_vorher_20261204`, `pruefbilder_wiese_nachher_20261204`).
- Nicht gerätegeprüft.

## Offen

- **Windfolge** im Bild steht aus; Gerät (Fold7) steht aus.
- **Grasbudget:** Profil `high` misst im Test bis 539k Gras-Dreiecke (Grenze 700k gesamt); kein Test begrenzt `high`.
- **Büschel-Look:** Einzelne helle Büschel wirken wie Inseln; dichter Rasenteppich fehlt.
- Durch die Fehlerbehebung stehen Bäume und Gras im Regionalgelände jetzt auf dem Boden. Bäume dort haben damit auch
  wirksame Kollision. Wege und Siedlungen dort im Bild prüfen.

- **Gerät:** Wind auf dem Fold7 nicht geprüft. Der Hotfix vom 26.11. hatte jede Verschiebung abgeschaltet, ohne Ursache am Gerät nachzuweisen. Der neue Wind verschiebt nur Eckpunkte des CPU-gebackenen Grases, begrenzt auf 12 cm. Falls am Gerät wieder gestreckte Dreiecke erscheinen: `wind_strength` 0 setzen.

## Nachtrag 05.12.2026

- **Gras auf Karrenwegen:** Die Wiese kannte nur die vier Wege am Dorf. Die Karrenwege zwischen den Orten (Fußweg zum
  Steinbruch, Abzweig zum Weiler, Fernstraßen; `CartTrack` in `regional_footpath.gd`) waren überwachsen.
  - `regional_footpath.gd` gibt die Wegstücke jetzt über `track_links()` heraus.
  - `vegetation_ecology.gd` fragt sie über `way_distance()` ab, mit einem 64-m-Raster.
  - Auf der Lauffläche (1,6 m beiderseits) wächst kein Gras; bis 2,6 m wird es dichter.
  - Bild am Weidenhof selbst angesehen: Weg vorher zugewachsen, nachher frei, mit Grasrand.
- **Android ohne Pflanzen ab 2 km:** `Safe.valid_transform` verwarf jede Pflanze weiter als 2.000 m vom Ursprung (Grenze
  aus der Zeit der kleinen Dorfkarte). Neue Grenze: 30.000 m (40-km-Welt samt Ecken). Die zusammengefügten Grasstücke
  rechnen in örtlichen Koordinaten; es geht keine Genauigkeit verloren.
- Prüfungen:
  - `vegetation_test` 264/0 (neu: Weg frei, Abstand wächst neben dem Weg);
  - `vegetation_safe_test` 4.061/0 (neu: Pflanze in der fernen Weltecke bleibt);
  - `regional_terrain_test` 9.223/0;
  - `regional_footpath_test` (feste 60 Bilder/s wie in CI) 0 Fehler.
