# IMPERATHEN · Westweg von Valdora

Der bestehende Weststeg über den Dorfbach führt jetzt über den Eichenweg, eine Lichtung und den bewaldeten Höhenrücken zu einem Aussichtspunkt. Die Strecke ist 601,65 m lang. Sie benutzt den vorhandenen Weg westlich des Dorfs und erweitert ihn ab x = −304 m. Sie ist eine erste zusammenhängende Landschaftserweiterung, keine Behauptung, die 32-km-Planungsfläche sei ausgebaut.

| Gebauter Ort | Karten-ID | X/Z in m | Fußweg ab Ostseite des Weststegs |
| --- | --- | --- | --- |
| Eichenweg | `west_wood_edge` | −322 / 6 | 301,57 m |
| Westliche Lichtung | `west_wood_glade` | −405 / 45 | 394,25 m |
| Felsblick über Valdora | `west_ridge_outlook` | −574 / −24 | 601,65 m |

Die Landschaft nutzt die originale Eichen-, Hainbuchen-, Ahorn-, Hasel- und Weißdornbibliothek. Die Stämme werden nur in den normalen Physik-Sektoren solide. Die Standorte sind an das globale X/Z-Raster gebunden, nicht an Spielerrichtung oder Ladefolge. Ein tatsächlicher Höhenrücken hebt die Aussicht auf 24,55 m, ohne Höhen am Dorfsteg, beim Steinbruch oder an der Weidenhof-Quelle zu ändern. Felsen stehen neben der Route und sind im Nahbereich solide. Der Pfad ist ein sehr schmaler visueller Streifen auf demselben Kollisionsgelände, keine zweite Bodenfläche. Keine neue Furt, keine Tier-, Jagd-, Versorgungs- oder Storymarkierungen. Die bestehenden hypothetischen Orte bleiben unverändert hypothetisch.

Die Karte konsumiert `valdora_west_trail.gd::landscape_places()` und `route_points()` in derselben X/Z-Koordinate wie das Gelände. Die Landschaft selbst vergibt keine Missions-, Speicher- oder Zugangsfreigabe. Optische Wetter- und Jahreszeitenwerte stammen weiter von der vorhandenen Welt. Die Android-sichere Materialvariante verzichtet auf kundenspezifische GPU-Instanzattribute. Das ist keine FPS- oder Fold7-Geräteabnahme.

## Reproduzieren

```sh
godot --headless --path prototype --fixed-fps 60 --script res://tests/valdora_west_trail_test.gd
IMPERATHEN_VEGETATION_SAFE=1 godot --headless --path prototype --fixed-fps 60 --script res://tests/valdora_west_trail_test.gd
godot --headless --path prototype --fixed-fps 60 --script res://tests/valdora_west_trail_walk_test.gd
xvfb-run -a godot --audio-driver Dummy --path prototype --rendering-method gl_compatibility \
  --resolution 1280x720 --script res://tests/valdora_west_trail_capture.gd -- --out=PFAD
```

- **Architektur** · Regionalplan, Bodenmesh, Karte und Kollisionsschicht lesen denselben Ausbau. Waldgeometrie gehört zu normalen Sektoren, nicht zur globalen Figuren- oder Weltzustandsverwaltung.
- **Native QA** · 529,245 m neue und weiterführende Landstrecke in drei Bodenspuren ab Ende des bestehenden Dorfgrundes. Höchste gemessene Steigung 26,92°, maximaler Abstand zwischen angefragter und tatsächlicher Kollisionshöhe 0,041 mm. Produktionsgroße Kapsel geht am Aufstieg 31,54 m bei 10,94 m Höhengewinn, mit Bodenkontakt an allen 1.518 Ticks. Der vollständige Weg mit der echten `GameWorld`-Spielersteuerung führt von der Dorfinnenseite über den bestehenden Steg zu allen 68 Punkten: 604,92 m tatsächlich gelaufen, vier Sektoren, kein Bild ohne Boden, 4,13 cm größter Kapselversatz gegenüber der senkrechten Bodenprobe am Hang. Identische Wuchsorte nach Entladen und Wiederkehr. 494 Stämme und 211.444 Baum-/Strauchdreiecke waren auf der niedrigen Stufe in vier Waldsektoren geladen, davon nur ein Waldsektor mit Trunk-Kollision in der gemessenen Aussichtposition. Geladene Dreiecke sind keine Render- oder FPS-Zahlen.
- **Integration** · Vorhandene Terrain- und Steinbruch-Prüfungen bleiben unverändert. Die QA-Kamera zeigt im echten `GameWorld` Originalgelände ab 1,60 m über Boden. Die 32°-Detailansicht ist separat vom normalen 54°-Sichtfeld beschriftet. Die Aufnahme ist keine Figur-, Kampagnen- oder Geräteabnahme.
