# Kalkhof: von Valdoras Osttor zur Herberge und zurück

Der fiktive Umschlagplatz aus [Ullmann27/Imperathen#261](https://github.com/Ullmann27/Imperathen/pull/261) liegt **nicht** im Dorf an den Ostbrüchen. Von Valdoras Osttor `(46, −13)` der bestehenden Steinbruchstraße am Abzweig zum Weidenhof vorbei bis zur Kehre `(430, −149)` folgen. Zwischen Wegweiser und Trog in den Hof gehen, vor der Herberge rechts durch ihre offene Tür bei `(446, −141)`. Zurück durch dieselbe Tür und über die Kehre zum Osttor. Karte: **Kalkhof · Herberge**, zurück **Valdora**. Kein Reisebutton versetzt den Spieler.

Vorschau und Kampagne instanzieren **dieselbe** Hofszene aus der PR: Herberge, Speicher, Marktstand, Trog, Ladetafel, Rastbank, Waldrand und Sackware. Nur die Vorschau hat ihren eigenen Gast, ihre Kamera und ihren flüchtigen Modellzustand. Die Kampagne lädt den Hof bei Annäherung und räumt Geometrie und Kollision beim Entfernen ab. Die echte Kalenderuhr stellt die Ware von 07:00 bis vor 18:00 am Stand aus, sonst im Speicher. In der Herberge bucht die Kontextaktion die Wartezeit bis 18:00 bzw. 09:00 im vorhandenen Zeitkonto; ein laufender Angriff verhindert die Rast. Händler und Wirt sind **abwesend**, kein Handel mit einem leeren Stand.

| Nachweis | Aussage und Grenze |
|---|---|
| Produktionsphysik, Godot 4.7.2 | Echter `GameWorld`-Spielerkörper, Osttor, gestreamtes Gelände, Hof und Tür. Ohne Versetzen unterwegs: **1.153,48 m** hin und zurück, **0** Bodenverluste, **0,096 m** Abweichung am Osttor. Im Hof Rast und Wechsel in den echten Speicher geprüft. Kein Kampagnenstart und kein Darstellernachweis. |
| Begehbare Originalvorschau | Vier lokale Bilder **während** eines durchgehenden Gangs, nicht von versetzten Kameras: Straße, Hof, Innenbank, Ausgangspunkt. Rund 204 m, kein Bodenverlust, beide Türen, Innenwand, Morgen/Abend. Die letzten 54 m vor der Kehre sind nicht die ganze Anreise aus Valdora. |
| Reguläres Spiel | Aus frischem Profil im echten Menü **Ein neues Leben** wählen. Im öffentlichen Stand fehlen Julia und Silvanus. Eine ununterbrochene Kampagnenreise ist damit nicht belegt. Privat mit freigegebenen Originalen nachholen; auch für Westliche Höfe, Ostbrüche, Ripa und die sechs Rheinorte fehlt die Kampagnenabnahme. Keine Figuren-, Kampf-, Geräte- oder APK-Freigabe. |

Die folgenden Aufnahmen gehören in einen bereits vorhandenen **privaten** Ordner außerhalb des Repositorys. Keine Prüfbilder oder Spielstände hochladen.

```sh
godot --headless --path prototype --fixed-fps 60 -s res://tests/regional_footpath_test.gd -- --kalkhof
godot --path prototype --fixed-fps 60 -s res://tests/kalkhof_walk_test.gd -- "$PRIVATER_BILDORDNER"
IMPERATHEN_ISOLATED_TEST=1 godot --path prototype -s res://tests/menu_review.gd -- "$PRIVATER_BILDORDNER" kampagne --campaign-entry
```

Godot-Testprofil für den Menüversuch isolieren; kein vorhandenes Leben ersetzen. Ohne Testskript bleibt `res://scenes/east_road/kalkhof.tscn` die eigenständige Vorschau aus der PR (WASD/Pfeile, Umschalt, Rechtsziehen; auf Touch der vorhandene Geh- und Blickbereich). Keine zweite Steinbruchstraße, kein zweiter Steinbruch und keine neuen Modelle.
