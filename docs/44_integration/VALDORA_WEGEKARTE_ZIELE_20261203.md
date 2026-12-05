# Wegekarte · Heimat, Weizenhof und Reisen

Die bisherige Wegekarte zeigt die neuen begehbaren Ziele unter **Orte**. Valdora führt zum Dorfplatz statt irrtümlich zum Osttor. „Familienhaus“ führt zur vorhandenen Haustür. Nach Abschluss von I‑03 erscheinen auch der Weizenhof und die Handdrehmühle. Die Marker verwenden dieselben Ortsdaten wie das GPS und die Arbeitsstellen. Beim Antippen bleibt die Figur an ihrem Platz.

| Ziel | GPS-Endpunkt in Weltmetern x / z |
| --- | ---: |
| Valdora, Dorfplatz | 0 / 0 |
| Familienhaus, Eingang | −13 / 14,7 |
| Weizenhof, östliches Beet | 12,5 / −14,1 |
| Handdrehmühle, Arbeitsseite | 15,6 / −7,7 |
| Aquileia, Ostia oder Capua, Zugang zum Tross | 241 / 117,25 |

Die letzten Meter zu Haus, Feld und Mühle umgehen den Vorratsspeicher, die Rampenwangen und die neuen Arbeitsgeräte. Die beiden Ränder der Zugangsrampe bleiben unverändert. Die lange Route nutzt weiter die bestehende A*- und Wegpunkte-Logik.

**Reisen ab Weidenhof** ist eine eigene Gruppe im Orte-Menü. Aquileia, Ostia und Capua sind keine neuen Punkte im begehbaren Weltkoordinatensystem. **Zum Tross** merkt die gewählte Stadt vor und setzt den Fußweg nur bis an die tatsächlich begehbare Seite des Weidenhof-Stands. Erst dort eröffnet die normale Interaktion die vorhandenen, berechtigten Fahrten. Es wird niemals direkt auf der Karte gebucht. Frühe Missionen, Gefahrenlage und fehlende Originalbesetzung sperren eine Reise weiterhin mit dem tatsächlichen Grund. Der Atlas und seine geplanten Orte bleiben davon getrennt.

## Prüfen

```sh
IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype --script res://tests/valdora_places_map_main_test.gd
godot --headless --path prototype --script res://tests/regional_map_test.gd
```

Für Main einen leeren separaten `XDG_DATA_HOME` und die echten Projektassets verwenden. Optional zeichnet `IMPERATHEN_PLACES_CAPTURE_PATH=/absolut/ausgabe` im grafischen Main-Lauf die echte Kartenoberfläche auf. Die native Prüfung wählt über die tatsächlichen Kartenaktionen Ziele, vergleicht Markerpunkte und GPS-Enden, prüft die statische Kapselhülle auf den örtlichen Pfaden und verifiziert, dass die Auswahl weder den Spieler versetzt noch eine Reise bucht. Kein Geräte- oder APK-Nachweis.
